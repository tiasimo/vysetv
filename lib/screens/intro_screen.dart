import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../data/tmdb.dart';
import 'shell.dart';

/// Atlas: the boot film (the A and its orbits forming among the stars, up to "100%"), then the
/// app. A tap skips it. Where the system can't play video (Windows, Linux) the mark fades in
/// over the same night sky instead.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  /// The film's own night, behind it while it loads and around it on wide screens.
  static const sky = Color(0xFF070D16);

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> with SingleTickerProviderStateMixin {
  static bool get _canPlay =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  VideoPlayerController? _video;
  bool _ready = false;
  bool _leaving = false;
  Timer? _guard;
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void initState() {
    super.initState();
    HomeFeed.instance.warmUp();
    if (_canPlay) {
      _startFilm();
    } else {
      _fade.forward().whenComplete(_goHome);
    }
    // never stuck here, whatever the player does
    _guard = Timer(const Duration(seconds: 14), _goHome);
  }

  Future<void> _startFilm() async {
    final v = VideoPlayerController.asset(
      'assets/brand/atlas_intro.mp4',
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _video = v;
    try {
      await v.initialize();
      await v.setVolume(0); // silent: the film has no sound track any more, and never plays one
      if (!mounted) return;
      v.addListener(_watch);
      setState(() => _ready = true);
      await v.play();
    } catch (_) {
      if (mounted) _fade.forward().whenComplete(_goHome);
    }
  }

  void _watch() {
    final v = _video;
    if (v == null || !v.value.isInitialized) return;
    if (v.value.hasError) {
      _goHome();
      return;
    }
    final left = v.value.duration - v.value.position;
    if (v.value.duration > Duration.zero && left <= const Duration(milliseconds: 150)) _goHome();
  }

  void _goHome() {
    if (_leaving || !mounted) return;
    _leaving = true;
    _guard?.cancel();
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 650),
      pageBuilder: (_, _, _) => const AppShell(),
      transitionsBuilder: (_, a, _, child) {
        final t = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: t,
          child: ScaleTransition(scale: Tween(begin: 1.03, end: 1.0).animate(t), child: child),
        );
      },
    ));
  }

  @override
  void dispose() {
    _guard?.cancel();
    _video?.removeListener(_watch);
    _video?.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = _video;
    return Scaffold(
      backgroundColor: IntroScreen.sky,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goHome,
        child: _ready && v != null
            ? SizedBox.expand(
                child: FittedBox(
                  // a phone fills the screen with it; a wide screen shows it whole, on its sky
                  fit: MediaQuery.sizeOf(context).aspectRatio < 1 ? BoxFit.cover : BoxFit.contain,
                  child: SizedBox(width: v.value.size.width, height: v.value.size.height, child: VideoPlayer(v)),
                ),
              )
            : _canPlay
            ? const SizedBox.expand()
            : Center(
                child: FadeTransition(
                  opacity: CurvedAnimation(parent: _fade, curve: const Interval(0, .5, curve: Curves.easeOut)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(40),
                    child: Image.asset('assets/brand/atlas_mark.png', width: 180, height: 180),
                  ),
                ),
              ),
      ),
    );
  }
}
