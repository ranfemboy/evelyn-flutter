import 'dart:async';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'main.dart';
import 'playlists.dart';
import 'lyrics_sync.dart';
import 'player_styles.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class EqLayout extends StatefulWidget {
  final Map s;
  const EqLayout({super.key, required this.s});
  @override
  State<EqLayout> createState() => _EqL();
}

class _EqL extends State<EqLayout> with SingleTickerProviderStateMixin {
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

  Widget _btn(IconData i, VoidCallback f) => GestureDetector(
    onTap: f,
    child: Container(
      width: 56, height: 52,
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(26)),
      child: Icon(i, size: 26, color: Colors.white)));

  @override
  Widget build(BuildContext c) {
    final s = widget.s;
    final id = '${s['id']}';
    return LayoutBuilder(builder: (_, bc) {
      final w = bc.maxWidth;
      final h = bc.maxHeight;
      final r = m.min(w * 0.85, h * 0.46);
      final cx = w * 0.04;
      const gap = 10.0;
      final maxLen = w * 0.07;
      final lyTop = r + gap + maxLen + 20;
      return ClipRect(child: Stack(children: [
        Positioned(left: cx - r, top: -r,
          child: coverBox(s['thumbnail'], r * 2, radius: r)),
        Positioned.fill(child: AnimatedBuilder(
          animation: ac,
          builder: (_, __) => CustomPaint(
            painter: _QTicksP(ac.value, playing, cx, r + gap, maxLen)))),
        Positioned(left: 24, right: 96, top: lyTop,
          child: const LyricLine(size: 26, box: 96)),
        Positioned(left: 24, right: 96, bottom: 78,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min, children: [
            Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Colors.white60)),
            const SizedBox(height: 2),
            Text('${s['title']}', maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                color: Colors.white)),
          ])),
        Positioned(right: 16, bottom: 78,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ValueListenableBuilder<Set<String>>(
              valueListenable: likedIds,
              builder: (_, ids, __) => _btn(
                ids.contains(id) ? PhosphorIconsFill.heart : PhosphorIconsRegular.heart,
                () => toggleLike(Map.from(s)))),
            const SizedBox(height: 12),
            _btn(PhosphorIconsRegular.rewind, () => prevSong()),
            const SizedBox(height: 12),
            StreamBuilder<bool>(
              stream: player.playingStream,
              initialData: player.playing,
              builder: (_, sn) {
                final on = sn.data ?? false;
                return _btn(on ? PhosphorIconsFill.pause : PhosphorIconsFill.play,
                  () => on ? player.pause() : player.play());
              }),
            const SizedBox(height: 12),
            _btn(PhosphorIconsRegular.fastForward, () => nextSong()),
          ])),
        const Positioned(left: 20, right: 20, bottom: 0, child: StylePill()),
      ]));
    });
  }
}

class _QTicksP extends CustomPainter {
  final double t;
  final bool on;
  final double cx;
  final double r0;
  final double maxLen;
  _QTicksP(this.t, this.on, this.cx, this.r0, this.maxLen);

  @override
  void paint(Canvas c, Size z) {
    const n = 28;
    final o = Offset(cx, 0);
    final p = Paint()
      ..color = Colors.white.withOpacity(0.7)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      final th = 0.12 + (m.pi / 2 - 0.02) * i / (n - 1);
      final amp = on
          ? 0.25 + 0.75 * m.sin(2 * m.pi * (t * (1 + i % 3)) + i * 0.9).abs()
          : 0.35 + 0.25 * m.sin(i * 0.8).abs();
      final dir = Offset(m.cos(th), m.sin(th));
      c.drawLine(o + dir * r0, o + dir * (r0 + maxLen * amp), p);
    }
  }

  @override
  bool shouldRepaint(_QTicksP o) => o.t != t || o.on != on;
}
