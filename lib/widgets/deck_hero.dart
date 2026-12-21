import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/layout.dart';
import '../core/theme.dart';

/// One card of a [DeckHero].
class DeckSlide {
  const DeckSlide({
    required this.key,
    required this.image,
    required this.label,
    required this.title,
    required this.onOpen,
    this.meta = '',
    this.overview = '',
    this.action = 'Apri',
    this.actionIcon = Icons.arrow_forward_rounded,
  });

  final String key;
  final String? image;
  final String label; // "Popolari · 1", "Continua a leggere"
  final String title;
  final String meta; // "Film · 2026 · ★ 6.7"
  final String overview;
  final String action;
  final IconData actionIcon;
  final VoidCallback onOpen;
}

/// Atlas: the top of the Film / Serie TV / Anime / Manga pages. A deck of posters (the front one
/// big, the next three tucked behind it to the right), what it is under it, a button to open
/// it, arrows and dots. Swipe or let it turn by itself. [tint] gets the front poster's colour,
/// for the page's glow behind.
class DeckHero extends StatefulWidget {
  const DeckHero({super.key, required this.slides, this.tint});

  final List<DeckSlide> slides;
  final ValueNotifier<Color?>? tint;

  @override
  State<DeckHero> createState() => _DeckHeroState();
}

class _DeckHeroState extends State<DeckHero> {
  static const _turn = Duration(seconds: 8);
  static const _move = Duration(milliseconds: 520);
  int _i = 0;
  Timer? _auto;
  double _drag = 0;

  int get _n => widget.slides.length;

  @override
  void initState() {
    super.initState();
    _schedule();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tintNow());
  }

  @override
  void didUpdateWidget(DeckHero old) {
    super.didUpdateWidget(old);
    if (_i >= _n) _i = 0;
    if (old.slides.isEmpty || _n == 0 || old.slides.first.key != widget.slides.first.key) {
      _i = 0;
      _tintNow();
    }
  }

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  void _schedule() {
    _auto?.cancel();
    _auto = Timer.periodic(_turn, (_) {
      if (mounted && _n > 1) _go(1);
    });
  }

  void _go(int by) {
    if (_n == 0) return;
    setState(() => _i = (_i + by) % _n); // Dart's % never goes negative
    _tintNow();
  }

  static final _tints = <String, Color>{};

  Future<void> _tintNow() async {
    final t = widget.tint;
    if (t == null || _n == 0) return;
    final s = widget.slides[_i];
    final url = s.image;
    if (url == null) return;
    final known = _tints[url];
    if (known != null) {
      t.value = known;
      return;
    }
    try {
      final scheme = await ColorScheme.fromImageProvider(
        provider: CachedNetworkImageProvider(url, maxWidth: 120),
        brightness: Brightness.dark,
      );
      final c = scheme.primary;
      _tints[url] = c;
      if (mounted && widget.slides.isNotEmpty && widget.slides[_i].image == url) t.value = c;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_n == 0) return const SizedBox.shrink();
    final phone = Layout.isPhone(context);
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final cardW = phone ? w * .5 : (w * .26).clamp(200.0, 300.0);
      final cardH = cardW * 1.5;
      final step = cardW * .22;
      final s = widget.slides[_i];
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: s.onOpen,
          onHorizontalDragStart: (_) => _auto?.cancel(),
          onHorizontalDragUpdate: (d) => _drag += d.delta.dx,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (_drag < -40 || v < -300) {
              _go(1);
            } else if (_drag > 40 || v > 300) {
              _go(-1);
            }
            _drag = 0;
            _schedule();
          },
          child: SizedBox(
            height: cardH,
            width: double.infinity,
            child: Stack(clipBehavior: Clip.none, children: [
              // back to front: the three behind, then the front one; the one just left fades out
              ..._cards(cardW, cardH, step),
            ]),
          ),
        ),
        SizedBox(height: phone ? 22 : 26),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (c, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(a), child: c),
          ),
          layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topLeft, children: [...prev, ?cur]),
          child: Column(
            key: ValueKey(s.key),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: VyseColors.accent)),
              const SizedBox(height: 8),
              Text(
                s.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: phone ? 30 : 36, fontWeight: FontWeight.w800, letterSpacing: -1.1, height: 1.08, color: VyseColors.text),
              ),
              if (s.meta.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(s.meta, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: VyseColors.textDim)),
              ],
              if (s.overview.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: phone ? double.infinity : 640,
                  child: Text(
                    s.overview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, height: 1.4, color: VyseColors.textDim),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(children: [
          _Primary(label: s.action, icon: s.actionIcon, onTap: s.onOpen),
          const SizedBox(width: 10),
          _Round(
            icon: Icons.chevron_left_rounded,
            onTap: () {
              _go(-1);
              _schedule();
            },
          ),
          const SizedBox(width: 8),
          _Round(
            icon: Icons.chevron_right_rounded,
            onTap: () {
              _go(1);
              _schedule();
            },
          ),
          const SizedBox(width: 14),
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (var k = 0; k < _n; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    margin: const EdgeInsets.only(right: 5),
                    width: k == _i ? 22 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: k == _i ? VyseColors.accent : VyseColors.pick(0x40FFFFFF, 0x30000000),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ]);
    });
  }

  /// Back to front: up to three behind, the front one, and the one that just left (fading out);
  /// each slide once.
  List<Widget> _cards(double w, double h, double step) {
    final used = <int>{};
    final order = <int>[];
    for (final p in [0, 1, 2, 3, -1]) {
      final k = ((_i + p) % _n + _n) % _n;
      if (used.add(k)) order.add(p);
    }
    order.sort((a, b) => (b < 0 ? 4 : b).compareTo(a < 0 ? 4 : a)); // gone one at the very back
    return [for (final p in order) _card(p, w, h, step)];
  }

  /// The card [p] places from the front (0 front, 1–3 behind, -1 just gone).
  Widget _card(int p, double w, double h, double step) {
    final k = ((_i + p) % _n + _n) % _n;
    final s = widget.slides[k];
    final scale = p <= 0 ? 1.0 : 1 - .1 * p;
    final left = p < 0 ? -w * .35 : (p == 0 ? 0.0 : w - w * scale + step * p);
    final top = (h - h * scale) / 2;
    return AnimatedPositioned(
      key: ValueKey('deck/${s.key}'),
      duration: _move,
      curve: Curves.easeOutCubic,
      left: left,
      top: top,
      width: w * scale,
      height: h * scale,
      child: AnimatedOpacity(
        duration: _move,
        opacity: p < 0 ? 0 : 1,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28 * scale),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: p == 0 ? .45 : .3), blurRadius: 24, offset: const Offset(-6, 10)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28 * scale),
            child: Stack(fit: StackFit.expand, children: [
              ColoredBox(color: VyseColors.surfaceHi),
              if (s.image != null)
                CachedNetworkImage(
                  imageUrl: s.image!,
                  fit: BoxFit.cover,
                  fadeInDuration: const Duration(milliseconds: 200),
                  errorWidget: (_, _, _) => const SizedBox.shrink(),
                ),
              // the ones behind sink a little into the page
              if (p > 0) ColoredBox(color: Colors.black.withValues(alpha: .12 * p)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Primary extends StatelessWidget {
  const _Primary({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: VyseColors.strong,
    borderRadius: BorderRadius.circular(22),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 15),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 20, color: VyseColors.onStrong),
          const SizedBox(width: 10),
          Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: VyseColors.onStrong)),
        ]),
      ),
    ),
  );
}

class _Round extends StatelessWidget {
  const _Round({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: VyseColors.pick(0x1FFFFFFF, 0x14000000),
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(11), child: Icon(icon, size: 24, color: VyseColors.text)),
    ),
  );
}

/// The page's glow in the colour of the poster in front: soft, from the top.
class DeckGlow extends StatelessWidget {
  const DeckGlow({super.key, required this.tint});
  final ValueNotifier<Color?> tint;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ValueListenableBuilder<Color?>(
      valueListenable: tint,
      builder: (context, c, _) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: c ?? VyseColors.accent),
        duration: const Duration(milliseconds: 900),
        builder: (context, col, _) => Container(
          height: 900,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                (col ?? VyseColors.accent).withValues(alpha: VyseColors.light ? .16 : .24),
                (col ?? VyseColors.accent).withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
