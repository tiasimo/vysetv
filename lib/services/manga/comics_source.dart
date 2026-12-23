import 'package:flutter/foundation.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

import '../../models/manga/manga.dart';
import '../../models/manga/manga_chapter.dart';

/// Atlas: the comics libraries (American comics, in English), read the way the Mihon extensions
/// do it (keiyoushi/extensions-source: en/readcomicsonline on the mmrcms theme, and
/// en/comichubfree). Series and chapter ids are `rco:<path>` and `chf:<path>`.
class ComicsSource {
  static const _ua =
      'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36';
  final http.Client _client = http.Client();

  static bool owns(String id) => id.startsWith('rco:') || id.startsWith('chf:');

  // ── the libraries ──

  static const rcoBase = 'https://readcomicsonline.ru';
  static const chfBase = 'https://comichubfree.com';

  /// The image request headers a comics host wants (null: not a comics host).
  static Map<String, String>? imageHeaders(String url) {
    if (url.contains('readcomicsonline')) return const {'User-Agent': _ua, 'Referer': '$rcoBase/'};
    if (url.contains('comichubfree')) return const {'User-Agent': _ua, 'Referer': '$chfBase/'};
    return null;
  }

  Future<dom.Document> _doc(String url, String referer) async {
    final r = await _client
        .get(Uri.parse(url), headers: {'User-Agent': _ua, 'Referer': referer, 'Accept-Language': 'en-US,en;q=0.9'})
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode} for $url');
    return html_parser.parse(r.body);
  }

  /// The most read comics of [library] ('readcomicsonline' or 'comichubfree').
  Future<List<Manga>> browse(String library, {int page = 1}) => library == 'comichubfree'
      ? _chfList('$chfBase/popular-comic?page=$page')
      : _rcoList('$rcoBase/comic-list?sort=views&page=$page');

  Future<List<Manga>> search(String library, String text, {int page = 1}) => library == 'comichubfree'
      ? _chfList('$chfBase/search-comic?key=${Uri.encodeQueryComponent(text)}&page=$page')
      : _rcoSearch('$rcoBase/advanced-search?name=${Uri.encodeQueryComponent(text)}&page=$page');

  Future<List<MangaChapter>> chapters(String seriesId) =>
      seriesId.startsWith('chf:') ? _chfChapters(seriesId) : _rcoChapters(seriesId);

  Future<List<String>> pages(String chapterId) async {
    try {
      return chapterId.startsWith('chf:') ? await _chfPages(chapterId) : await _rcoPages(chapterId);
    } catch (e) {
      debugPrint('[Comics] pages: $e');
      return const [];
    }
  }

  // ── ReadComicsOnline ──

  static String? _img(dom.Element? img, String base) {
    if (img == null) return null;
    String? pick(String a) {
      final v = img.attributes[a]?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    final src = pick('data-background-image') ?? pick('data-cfsrc') ?? pick('data-lazy-src') ?? pick('data-src') ?? pick('src');
    if (src == null) return null;
    if (src.startsWith('//')) return 'https:$src';
    if (src.startsWith('/')) return '$base$src';
    return src;
  }

  static String _path(String href) {
    final p = Uri.parse(href).path;
    return p.endsWith('/') && p.length > 1 ? p.substring(0, p.length - 1) : p;
  }

  /// The cover a series page would show when the list has none.
  static String _rcoCover(String path, String? found) => found == null || found.endsWith('no-image.png')
      ? '$rcoBase/uploads/manga/${path.split('/').last}/cover/cover_250x350.jpg'
      : found;

  Future<List<Manga>> _rcoList(String url) async {
    final doc = await _doc(url, '$rcoBase/');
    final out = <Manga>[];
    for (final e in doc.querySelectorAll('div.comic-list-layout .grid > .group')) {
      final a = e.querySelector('a.block.text-sm.font-semibold') ?? e.querySelector('a[href*="/comic/"]');
      final href = a?.attributes['href'];
      if (a == null || href == null) continue;
      final path = _path(href);
      final cover = _rcoCover(path, _img(e.querySelector('img'), rcoBase));
      out.add(Manga(id: 'rco:$path', title: a.text.trim(), coverSmall: cover, coverNormal: cover, type: 'Fumetto', url: '$rcoBase$path'));
    }
    return out;
  }

  Future<List<Manga>> _rcoSearch(String url) async {
    final doc = await _doc(url, '$rcoBase/');
    final out = <Manga>[];
    final seen = <String>{};
    for (final a in doc.querySelectorAll('a')) {
      final href = a.attributes['href'];
      final img = a.querySelector('img');
      final p = a.querySelector('p');
      if (href == null || img == null || p == null || !href.contains('/comic/')) continue;
      final path = _path(href);
      if (!seen.add(path)) continue;
      final cover = _rcoCover(path, _img(img, rcoBase));
      out.add(Manga(id: 'rco:$path', title: p.text.trim(), coverSmall: cover, coverNormal: cover, type: 'Fumetto', url: '$rcoBase$path'));
    }
    return out;
  }

  Future<List<MangaChapter>> _rcoChapters(String seriesId) async {
    final path = seriesId.substring(4);
    final doc = await _doc('$rcoBase$path', '$rcoBase/');
    final title = doc.querySelector('h1.text-2xl')?.text.trim() ?? '';
    final out = <MangaChapter>[];
    for (final a in doc.querySelectorAll('.overflow-hidden.border-ink-600 > a')) {
      final href = a.attributes['href'];
      if (href == null) continue;
      var name = (a.querySelector('.text-brand-400')?.text ?? a.text).trim();
      if (title.isNotEmpty && name.startsWith(title)) name = name.substring(title.length).trim();
      final cpath = _path(href);
      out.add(MangaChapter(id: 'rco:$cpath', number: _issue(name), name: null, url: '$rcoBase$cpath', rawName: name.isEmpty ? 'Numero' : name));
    }
    return out;
  }

  Future<List<String>> _rcoPages(String chapterId) async {
    final doc = await _doc('$rcoBase${chapterId.substring(4)}', '$rcoBase/');
    var imgs = doc.querySelectorAll('#reader-all img');
    if (imgs.isEmpty) imgs = doc.querySelectorAll('#all > img.img-responsive');
    return [for (final i in imgs) ?_img(i, rcoBase)];
  }

  // ── ComicHubFree ──

  Future<List<Manga>> _chfList(String url) async {
    final doc = await _doc(url, '$chfBase/');
    final out = <Manga>[];
    for (final e in doc.querySelectorAll('.movie-list-index > .cartoon-box')) {
      if (e.querySelector('.detail') == null) continue;
      final a = e.querySelector('a');
      final href = a?.attributes['href'];
      final title = e.querySelector('h3')?.text.trim();
      if (href == null || title == null) continue;
      final path = _path(href);
      final cover = _img(e.querySelector('img'), chfBase);
      out.add(Manga(id: 'chf:$path', title: title, coverSmall: cover, coverNormal: cover, type: 'Fumetto', url: '$chfBase$path'));
    }
    return out;
  }

  Future<List<MangaChapter>> _chfChapters(String seriesId) async {
    final out = <MangaChapter>[];
    var url = '$chfBase${seriesId.substring(4)}';
    for (var guard = 0; guard < 40; guard++) {
      final doc = await _doc(url, '$chfBase/');
      for (final tr in doc.querySelectorAll('div.episode-list > div > table > tbody > tr')) {
        final a = tr.querySelector('a');
        final href = a?.attributes['href'];
        if (a == null || href == null) continue;
        final name = a.text.trim();
        final cpath = _path(href);
        out.add(MangaChapter(id: 'chf:$cpath', number: _issue(name), name: null, url: '$chfBase$cpath', rawName: name));
      }
      final next = doc.querySelectorAll('ul.pagination a[rel=next]').where((e) => !e.attributes.containsKey('hidden')).firstOrNull;
      final href = next?.attributes['href'];
      if (href == null || href.isEmpty) break;
      url = href.startsWith('http') ? href : '$chfBase$href';
    }
    return out;
  }

  Future<List<String>> _chfPages(String chapterId) async {
    final doc = await _doc('$chfBase${chapterId.substring(4)}/all', '$chfBase/');
    final seen = <String>{};
    return [
      for (final i in doc.querySelectorAll('img.chapter_img'))
        if (_img(i, chfBase) case final src? when seen.add(src)) src,
    ];
  }

  /// The issue number in a chapter's name: "#12", "Issue 12", or the last number.
  static double? _issue(String name) {
    final hash = RegExp(r'#\s*([0-9]+(?:\.[0-9]+)?)').firstMatch(name);
    if (hash != null) return double.tryParse(hash.group(1)!);
    final all = RegExp(r'([0-9]+(?:\.[0-9]+)?)').allMatches(name).toList();
    return all.isEmpty ? null : double.tryParse(all.last.group(1)!);
  }
}
