import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

Future<Uint8List?> cropImage(BuildContext c, Uint8List src,
    {required double ratio, required int outWidth, bool circle = false}) =>
  Navigator.of(c).push<Uint8List>(MaterialPageRoute(fullscreenDialog: true,
    builder: (_) => CropPage(src: src, ratio: ratio, outWidth: outWidth, circle: circle)));

class CropPage extends StatefulWidget {
  final Uint8List src;
  final double ratio;
  final int outWidth;
  final bool circle;
  const CropPage({super.key, required this.src, required this.ratio,
    required this.outWidth, this.circle = false});
  @override
  State<CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<CropPage> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _done() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: widget.outWidth / b.size.width);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted) return;
      Navigator.of(context).pop(d?.buffer.asUint8List());
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final w = MediaQuery.of(c).size.width - 32;
    final h = w / widget.ratio;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black, foregroundColor: Colors.white,
        title: const Text('Atur foto'),
        actions: [IconButton(icon: const Icon(PhosphorIconsRegular.check), onPressed: _busy ? null : _done)]),
      body: Column(children: [
        Expanded(child: Center(child: SizedBox(width: w, height: h,
          child: Stack(fit: StackFit.expand, children: [
            RepaintBoundary(key: _key, child: ClipRect(child: InteractiveViewer(
              minScale: 1, maxScale: 6,
              child: Image.memory(widget.src, fit: BoxFit.cover, width: w, height: h)))),
            if (widget.circle) IgnorePointer(child: Container(decoration: BoxDecoration(
              shape: BoxShape.circle, border: Border.all(color: Colors.white70, width: 2)))),
          ])))),
        const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text('Geser dan cubit untuk mengatur', style: TextStyle(color: Colors.white70))),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: SizedBox(width: double.infinity, child: FilledButton(
            onPressed: _busy ? null : _done,
            child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Simpan')))),
      ]));
  }
}
