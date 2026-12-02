import 'dart:async';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'main.dart';
import 'playlists.dart';
import 'player_styles.dart';
import 'player_scenes.dart';

class StyleArt extends StatefulWidget {
  final Map s;
  final double side;
  const StyleArt({super.key, required this.s, required this.side});
  @override
  State<StyleArt> createState() => _SA();
}

class _SA extends State<StyleArt> with SingleTickerProviderStateMixin {
  late final AnimationController ac = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));
  StreamSubscription<bool>? sub;
  bool playing = false;

  @override
  void initState() {
    super.initState();
    playing = player.playing;
    sub = player.playingStream.listen((on) {
      if (!mounted) return;
      setState(() => playing = on);
      _sync();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    final calm = MediaQuery.of(context).disableAnimations;
    if (playing && !calm) {
      if (!ac.isAnimating) ac.repeat();
    } else {
      ac.stop();
    }
  }

  @override
  void dispose() {
    sub?.cancel();
    ac.dispose();
    super.dispose();
  }

  Widget _kaset() {
    final w = widget.side;
    final h = w * 0.64;
    return Center(child: SizedBox(width: w, height: h,
      child: AnimatedBuilder(
        animation: ac,
        builder: (_, __) => CustomPaint(
          painter: _KasetP(ac.value * 2 * m.pi),
          child: Align(
            alignment: const Alignment(0, -0.62),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: w * 0.14),
              child: Text('${widget.s['title']}', maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.black87, fontSize: 14,
                  fontWeight: FontWeight.w800))))))));
  }

  Widget _eq() {
    final w = widget.side;
    return Center(child: SizedBox(width: w, child: Column(children: [
      coverBox(widget.s['thumbnail'], w * 0.78, radius: 20),
      const SizedBox(height: 18),
      SizedBox(height: 64, width: w,
        child: AnimatedBuilder(
          animation: ac,
          builder: (_, __) => CustomPaint(painter: _EqP(ac.value, playing)))),
    ])));
  }

  @override
  Widget build(BuildContext c) => ValueListenableBuilder<int>(
    valueListenable: playerStyle,
    builder: (_, v, __) {
      if (v == 2) return SceneArt(s: widget.s, side: widget.side, arc: false);
      if (v == 3) return SceneArt(s: widget.s, side: widget.side, arc: true);
      return Center(child: Hero(tag: 'cover',
        child: coverBox(widget.s['thumbnail'], widget.side, radius: 16)));
    });
}

class _KasetP extends CustomPainter {
  final double a;
  _KasetP(this.a);

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    final f = Paint()..style = PaintingStyle.fill;
    RRect rr(double l, double t, double r, double b, double x) =>
        RRect.fromLTRBR(l, t, r, b, Radius.circular(x));
    c.drawRRect(rr(0, 0, w, h, 18), f..color = const Color(0xFF2A2A2A));
    c.drawRRect(rr(w * 0.08, h * 0.08, w * 0.92, h * 0.46, 8),
      f..color = const Color(0xFFEDEDED));
    c.drawLine(Offset(w * 0.14, h * 0.40), Offset(w * 0.86, h * 0.40),
      Paint()..color = Colors.black26..strokeWidth = 1.5);
    c.drawRRect(rr(w * 0.22, h * 0.50, w * 0.78, h * 0.80, h * 0.14),
      f..color = const Color(0xFF0E0E0E));
    final tr = Path()
      ..moveTo(w * 0.18, h)
      ..lineTo(w * 0.26, h * 0.86)
      ..lineTo(w * 0.74, h * 0.86)
      ..lineTo(w * 0.82, h)
      ..close();
    c.drawPath(tr, f..color = const Color(0xFF1A1A1A));
    for (final o in [Offset(14, 14), Offset(w - 14, 14),
        Offset(14, h - 14), Offset(w - 14, h - 14)]) {
      c.drawCircle(o, 4, f..color = const Color(0xFF555555));
    }
    final r = h * 0.11;
    for (final cx in [w * 0.36, w * 0.64]) {
      final o = Offset(cx, h * 0.65);
      c.drawCircle(o, r, f..color = Colors.white);
      c.drawCircle(o, r * 0.6, f..color = const Color(0xFF0E0E0E));
      final sp = Paint()
        ..color = Colors.white
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(a);
      for (var k = 0; k < 6; k++) {
        c.drawLine(Offset(r * 0.3, 0), Offset(r * 0.6, 0), sp);
        c.rotate(m.pi / 3);
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_KasetP o) => o.a != a;
}

class _EqP extends CustomPainter {
  final double t;
  final bool on;
  _EqP(this.t, this.on);

  @override
  void paint(Canvas c, Size z) {
    const n = 36;
    final bw = z.width / n;
    final p = Paint()..color = Colors.white.withOpacity(0.85);
    for (var i = 0; i < n; i++) {
      final amp = on
          ? 0.2 + 0.8 * m.sin(2 * m.pi * (t * (1 + i % 3)) + i * 0.7).abs()
          : 0.1;
      final bh = z.height * amp;
      c.drawRRect(RRect.fromLTRBR(i * bw + bw * 0.25, (z.height - bh) / 2,
        i * bw + bw * 0.75, (z.height + bh) / 2, Radius.circular(bw * 0.25)), p);
    }
  }

  @override
  bool shouldRepaint(_EqP o) => o.t != t || o.on != on;
}
