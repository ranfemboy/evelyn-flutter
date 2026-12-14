import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'main.dart';
import 'playlists.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class LyricCardPage extends StatefulWidget {
  final Map s;
  const LyricCardPage({super.key, required this.s});
  @override
  State<LyricCardPage> createState() => _LCS();
}

class _LCS extends State<LyricCardPage> {
  final key = GlobalKey();
  List<String> lines = [];
  final Set<int> sel = {};
  bool loading = true;
  bool busy = false;
  bool dark = false;
  Color bg = const Color(0xFF2A2A2A);

  @override
  void initState() {
    super.initState();
    _tint();
    _load();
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

  List<String> _clean(String raw) {
    final re = RegExp(r'\[[^\]]*\]');
    final out = <String>[];
    for (final l in raw.split('\n')) {
      final t = l.replaceAll(re, '').trim();
      if (t.isNotEmpty) out.add(t);
    }
    return out;
  }

  Future<void> _load() async {
    final s = widget.s;
    try {
      final qp = <String, String>{
        'title': '${s['title'] ?? ''}',
        'artist': '${s['artist'] ?? ''}',
        'id': '${s['id']}',
      };
      if (s['duration'] != null) qp['duration'] = '${s['duration']}';
      final x = await getJ('/music/lyrics?${Uri(queryParameters: qp).query}');
      if (!mounted) return;
      if (x is Map) {
        final syn = x['synced'];
        final pl = x['plain'];
        List<String> l = [];
        if (syn is String && syn.isNotEmpty) {
          l = _clean(syn);
        } else if (pl is String && pl.isNotEmpty) {
          l = _clean(pl);
        }
        setState(() => lines = l);
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  void _tap(int i) {
    if (sel.contains(i)) {
      setState(() => sel.remove(i));
    } else if (sel.length < 4) {
      setState(() => sel.add(i));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maksimal 4 baris')));
    }
  }

  Future<void> _share() async {
    if (busy || sel.isEmpty) return;
    setState(() => busy = true);
    try {
      final b = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) return;
      final img = await b.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bd == null) return;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/evelyn_lyric_${DateTime.now().millisecondsSinceEpoch}.png');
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

  Widget _card() {
    final idx = sel.toList()..sort();
    final text = idx.map((i) => lines[i]).join('\n');
    final hs = HSLColor.fromColor(bg);
    final top = hs.withLightness((hs.lightness + 0.14).clamp(0.0, 1.0).toDouble()).toColor();
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: dark ? null : LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [top, bg, Colors.black]),
        color: dark ? Colors.black : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: const [
          Icon(PhosphorIconsRegular.waveform, size: 18, color: Colors.white70),
          SizedBox(width: 6),
          Text('EVELYN', style: TextStyle(fontSize: 12, letterSpacing: 2,
            fontWeight: FontWeight.w800, color: Colors.white70)),
        ]),
        const Spacer(),
        Text(text.isEmpty ? 'Pilih baris lirik di bawah' : text,
          style: TextStyle(fontSize: text.length > 110 ? 20 : 26,
            fontWeight: FontWeight.w800, height: 1.3,
            color: text.isEmpty ? Colors.white38 : Colors.white)),
        const Spacer(),
        Row(children: [
          coverBox(widget.s['thumbnail'], 52, radius: 10),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${widget.s['title']}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
                color: Colors.white)),
            Text('${widget.s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Colors.white70)),
          ])),
        ]),
      ]));
  }

  Widget _list() {
    if (loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    if (lines.isEmpty) {
      return Center(child: Text('Lirik belum tersedia',
        style: TextStyle(color: Colors.white.withOpacity(0.7))));
    }
    return ListView.builder(
      itemCount: lines.length,
      itemBuilder: (_, i) {
        final on = sel.contains(i);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _tap(i),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(on ? 0.22 : 0.06),
              borderRadius: BorderRadius.circular(14)),
            child: Text(lines[i], style: TextStyle(fontSize: 15,
              fontWeight: on ? FontWeight.w800 : FontWeight.w500,
              color: Colors.white))));
      });
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(backgroundColor: Colors.black, body: SafeArea(child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
        child: Row(children: [
          IconButton(icon: const Icon(PhosphorIconsRegular.caretDown, size: 32, color: Colors.white),
            onPressed: () => Navigator.pop(c)),
          const Expanded(child: Text('Kartu lirik', style: TextStyle(fontSize: 18,
            fontWeight: FontWeight.w800, color: Colors.white))),
          ChoiceChip(label: const Text('Warna'), selected: !dark,
            onSelected: (_) => setState(() => dark = false)),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Gelap'), selected: dark,
            onSelected: (_) => setState(() => dark = true)),
        ])),
      SizedBox(height: 300, child: Center(child: FittedBox(child: RepaintBoundary(
        key: key,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: SizedBox(width: 320, height: 400, child: _card())))))),
      const SizedBox(height: 8),
      Expanded(child: _list()),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
        child: GestureDetector(
          onTap: (busy || sel.isEmpty) ? null : _share,
          child: Container(
            height: 52, alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(sel.isEmpty ? 0.3 : 1.0),
              borderRadius: BorderRadius.circular(26)),
            child: busy
              ? const SizedBox(width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
              : const Text('Bagikan / Simpan', style: TextStyle(fontSize: 16,
                  fontWeight: FontWeight.w800, color: Colors.black))))),
    ])));
  }
}
