import 'dart:async';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';
import 'main.dart';
import 'playlists.dart';

class SceneArt extends StatefulWidget {
  final Map s;
  final double side;
  final bool arc;
  const SceneArt({super.key, required this.s, required this.side, required this.arc});
  @override
  State<SceneArt> createState() => _SceneS();
}

class _SceneS extends State<SceneArt> with SingleTickerProviderStateMixin {
  late final AnimationController ac = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 4000));
  StreamSubscription<bool>? sub;
  bool playing = false;
  String? _url;
  Color _bg = const Color(0xFF2A2A2A);

  @override
  void initState() {
    super.initState();
    playing = player.playing;
    sub = player.playingStream.listen((on) {
      if (!mounted) return;
      setState(() => playing = on);
      _sync();
    });
    final th = widget.s['thumbnail'];
    if (th is String) _tint(th);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SceneArt old) {
    super.didUpdateWidget(old);
    final th = widget.s['thumbnail'];
    if (th is String) _tint(th);
  }

  void _sync() {
    final calm = MediaQuery.of(context).disableAnimations;
    if (playing && !calm) {
      if (!ac.isAnimating) ac.repeat();
    } else {
      ac.stop();
    }
  }

  Future<void> _tint(String url) async {
    if (url == _url) return;
    _url = url;
    try {
      final pg = await PaletteGenerator.fromImageProvider(NetworkImage(url),
        size: const Size(96, 96), maximumColorCount: 8);
      final base = pg.darkMutedColor?.color ?? pg.dominantColor?.color;
      if (base == null || !mounted || _url != url) return;
      final h = HSLColor.fromColor(base);
      setState(() => _bg = h
        .withLightness(h.lightness.clamp(0.12, 0.30).toDouble())
        .withSaturation(h.saturation.clamp(0.0, 0.7).toDouble())
        .toColor());
    } catch (_) {}
  }

  @override
  void dispose() {
    sub?.cancel();
    ac.dispose();
    super.dispose();
  }

  Widget _turn() {
    final w = widget.side + 32;
    final h = w * 0.9;
    final d = w;
    final hs = HSLColor.fromColor(_bg);
    final top = hs.withLightness((hs.lightness + 0.12).clamp(0.0, 1.0).toDouble()).toColor();
    return Center(child: ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(width: w, height: h, child: Stack(children: [
        Positioned.fill(child: AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [top, _bg])))),
        Positioned(left: -d * 0.14, top: h * 0.05, child: AnimatedBuilder(
          animation: ac,
          builder: (_, __) => Transform.rotate(
            angle: ac.value * 2 * m.pi,
            child: SizedBox(width: d, height: d,
              child: CustomPaint(painter: _VinylP(),
                child: Center(child: coverBox(widget.s['thumbnail'], d * 0.4, radius: d * 0.2))))))),
        Positioned.fill(child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: playing ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 500),
          builder: (_, v, __) => CustomPaint(painter: _ToneP(v)))),
      ]))));
  }

  Widget _arcView() {
    final w = widget.side + 32;
    final dd = w * 0.76;
    final maxLen = w * 0.08;
    final hh = dd + 8 + maxLen + 6;
    return Center(child: SizedBox(width: w, height: hh, child: Stack(children: [
      Positioned(left: (w - dd) / 2, top: 0,
        child: coverBox(widget.s['thumbnail'], dd, radius: dd / 2)),
      Positioned.fill(child: AnimatedBuilder(
        animation: ac,
        builder: (_, __) => CustomPaint(
          painter: _TicksP(ac.value, playing, dd / 2, dd / 2 + 8, maxLen)))),
    ])));
  }

  @override
  Widget build(BuildContext c) => widget.arc ? _arcView() : _turn();
}
