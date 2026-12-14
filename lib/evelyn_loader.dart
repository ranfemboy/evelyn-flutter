import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Loader bertema EVELYN: logo pulse + bar equalizer naik-turun.
/// Murni visual (repeat 1 detik), tidak menambah delay loading.
class EvelynLoader extends StatefulWidget {
  final String? label;
  final double size;
  const EvelynLoader({super.key, this.label, this.size = 64});
  @override State<EvelynLoader> createState() => _EvelynLoaderState();
}

class _EvelynLoaderState extends State<EvelynLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
  static const _phase = [0.0, 0.33, 0.66];

  @override void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext c) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      // Logo bernapas (scale 0.9–1.08)
      ScaleTransition(scale: Tween(begin: 0.9, end: 1.08).animate(
        CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: Opacity(opacity: 0.9,
          child: Image.asset('assets/logo.png', width: widget.size, height: widget.size,
            fit: BoxFit.contain))),
      const SizedBox(height: 14),
      // Tiga bar equalizer (tinggi 6–22dp, bergeser fase)
      AnimatedBuilder(animation: _c, builder: (_, __) => Row(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 3; i++)
            Container(width: 5, height: 6 + 16 * (0.5 + 0.5 * math.sin((_c.value * 2 * math.pi) + _phase[i] * 2 * math.pi)),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.85 - 0.25 * i),
                borderRadius: BorderRadius.circular(3))),
        ])),
      if (widget.label != null) ...[
        const SizedBox(height: 10),
        Text(widget.label!, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ],
    ]);
  }
}
