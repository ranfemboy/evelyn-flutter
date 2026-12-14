import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'playlists.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class MusicCardPage extends StatefulWidget {
  final Map s;
  const MusicCardPage({super.key, required this.s});
  @override
  State<MusicCardPage> createState() => _MC();
}

class _MC extends State<MusicCardPage> {
  final key = GlobalKey();
  int st = 0;
  bool busy = false;
  Color bg = const Color(0xFF2A2A2A);
  static const names = ['Kaca', 'Gelap', 'Sampul'];

  @override
  void initState() {
    super.initState();
    _tint();
  }

  Future<void> _tint() async {
    final th = widget.s['thumbnail'];
    if (th is! String) return;
    try {
      final pg = await PaletteGenerator.fromImageProvider(NetworkImage(th),
        size: const Size(96, 96), maximumColorCount: 8);
      final base = pg.darkMutedColor?.color ?? pg.dominantColor?.color;
      if (base == null || !mounted) return;
      final h = HSLColor.fromColor(base);
      setState(() => bg = h
        .withLightness(h.lightness.clamp(0.12, 0.30).toDouble())
        .withSaturation(h.saturation.clamp(0.0, 0.7).toDouble())
        .toColor());
    } catch (_) {}
  }

  Future<void> _share() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final b = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final img = await b.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bd == null) return;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/evelyn_card_${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(bd.buffer.asUint8List());
      await Share.shareXFiles([XFile(f.path)]);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal membuat kartu')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _brand() => Row(mainAxisSize: MainAxisSize.min, children: const [
    Icon(PhosphorIconsRegular.waveform, size: 18, color: Colors.white70),
    SizedBox(width: 6),
    Text('EVELYN', style: TextStyle(fontSize: 12, letterSpacing: 2,
      fontWeight: FontWeight.w800, color: Colors.white70)),
  ]);

  Widget _txt(TextAlign ta) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min, children: [
    Text('${widget.s['title']}', maxLines: 1, overflow: TextOverflow.ellipsis,
      textAlign: ta, style: const TextStyle(fontSize: 22,
        fontWeight: FontWeight.w800, color: Colors.white)),
    const SizedBox(height: 2),
    Text('${widget.s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
      textAlign: ta, style: const TextStyle(fontSize: 15, color: Colors.white70)),
  ]);

  Widget _c0() {
    final hs = HSLColor.fromColor(bg);
    final top = hs.withLightness((hs.lightness + 0.14).clamp(0.0, 1.0).toDouble()).toColor();
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [top, bg, Colors.black])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _brand(),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.12),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.22))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: coverBox(widget.s['thumbnail'], 226, radius: 16)),
            const SizedBox(height: 12),
            _txt(TextAlign.left),
          ])),
      ]));
  }

  Widget _c1() => Container(
    color: Colors.black,
    padding: const EdgeInsets.all(22),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: coverBox(widget.s['thumbnail'], 276, radius: 20)),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _txt(TextAlign.left)),
        const SizedBox(width: 8),
        const Icon(PhosphorIconsRegular.waveform, color: Colors.white54),
      ]),
    ]));

  Widget _c2() {
    final th = widget.s['thumbnail'];
    return Stack(fit: StackFit.expand, children: [
      Container(color: Colors.black),
      if (th is String) ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Image.network(th, fit: BoxFit.cover)),
      Container(color: Colors.black.withOpacity(0.55)),
      Padding(padding: const EdgeInsets.all(22), child: Column(children: [
        Align(alignment: Alignment.centerLeft, child: _brand()),
        const Spacer(),
        coverBox(th, 210, radius: 105),
        const SizedBox(height: 18),
        _txt(TextAlign.center),
        const Spacer(),
      ])),
    ]);
  }

  @override
  Widget build(BuildContext c) {
    final cards = [_c0, _c1, _c2];
    return Scaffold(backgroundColor: Colors.black, body: SafeArea(child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 8),
        child: Row(children: [
          IconButton(icon: const Icon(PhosphorIconsRegular.caretDown, size: 32, color: Colors.white),
            onPressed: () => Navigator.pop(c)),
          const Text('Kartu musik', style: TextStyle(fontSize: 18,
            fontWeight: FontWeight.w800, color: Colors.white)),
        ])),
      Expanded(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(child: FittedBox(child: RepaintBoundary(
          key: key,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(width: 320, height: 400, child: cards[st]()))))))),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < names.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(names[i]),
              selected: st == i,
              onSelected: (_) => setState(() => st = i))),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
        child: GestureDetector(
          onTap: busy ? null : _share,
          child: Container(
            height: 52, alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white,
              borderRadius: BorderRadius.circular(26)),
            child: busy
              ? const SizedBox(width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
              : const Text('Bagikan / Simpan', style: TextStyle(fontSize: 16,
                  fontWeight: FontWeight.w800, color: Colors.black))))),
    ])));
  }
}
