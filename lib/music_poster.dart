import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'main.dart' show hdr, apiUrl;

class PosterPage extends StatefulWidget {
  final Map s;
  const PosterPage({super.key, required this.s});
  @override
  State<PosterPage> createState() => _PosterPageState();
}

class _PosterPageState extends State<PosterPage> {
  final _key = GlobalKey();
  int tpl = 0;
  bool textTop = false;
  bool busy = false;
  Color accent = const Color(0xFF3A2A4A);
  File? photo;
  Uint8List? cut;
  bool cutBusy = false;

  static const _names = ['Minimalis', 'Sinematik', 'Editorial', 'Gelap premium', 'Dua lapis'];

  String get title => (widget.s['title'] ?? '').toString();
  String get artist => (widget.s['artist'] ?? '').toString();
  String get thumb => (widget.s['thumbnail'] ?? '').toString();
  String? _opt(String k) {
    final v = widget.s[k];
    if (v == null) return null;
    final t = v.toString().trim();
    return t.isEmpty ? null : t;
  }

  String? get meta {
    final parts = <String>[];
    final a = _opt('album');
    final y = _opt('year');
    if (a != null) parts.add(a);
    if (y != null) parts.add(y);
    return parts.isEmpty ? null : parts.join(' - ');
  }

  @override
  void initState() {
    super.initState();
    _loadAccent();
  }

  Color _tint(Color c) {
    final h = HSLColor.fromColor(c);
    return h.withLightness(h.lightness.clamp(0.12, 0.30).toDouble()).toColor();
  }

  Future<void> _loadAccent() async {
    if (thumb.isEmpty) return;
    try {
      final p = await PaletteGenerator.fromImageProvider(
          NetworkImage(thumb),
          size: const Size(120, 120),
          maximumColorCount: 12);
      final base = p.vibrantColor?.color ?? p.dominantColor?.color;
      if (base != null && mounted) setState(() => accent = _tint(base));
    } catch (_) {}
  }

  Future<void> _share() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/evelyn_poster_${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(bd!.buffer.asUint8List());
      await Share.shareXFiles([XFile(f.path)]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal membuat poster')));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1400, imageQuality: 88);
      if (x != null && mounted) {
        setState(() {
          photo = File(x.path);
          cut = null;
        });
      }
    } catch (_) {}
  }

  Future<void> _cutout() async {
    final f = photo;
    if (f == null || cutBusy) return;
    setState(() => cutBusy = true);
    try {
      final bytes = await f.readAsBytes();
      final lp = f.path.toLowerCase();
      final mime = lp.endsWith('.png')
          ? 'image/png'
          : lp.endsWith('.webp') ? 'image/webp' : 'image/jpeg';
      final r = await http
          .post(Uri.parse('${apiUrl}/poster/cutout'),
              headers: {...hdr, 'Content-Type': mime}, body: bytes)
          .timeout(const Duration(seconds: 120));
      if (r.statusCode == 200) {
        if (mounted) setState(() => cut = r.bodyBytes);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hapus latar gagal (${r.statusCode})')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Hapus latar gagal')));
      }
    }
    if (mounted) setState(() => cutBusy = false);
  }

  Widget _ph() => Container(
      color: accent,
      child: const Icon(Icons.music_note_rounded, color: Colors.white54, size: 48));

  Widget _img(double size, {double radius = 0}) => ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
          width: size,
          height: size,
          child: thumb.isEmpty
              ? _ph()
              : Image.network(thumb, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _ph())));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Poster musik'),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _key,
                    child: SizedBox(width: 320, height: 400, child: _poster()),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (int i = 0; i < _names.length; i++)
                ChoiceChip(
                  label: Text(_names[i]),
                  selected: tpl == i,
                  onSelected: (_) => setState(() => tpl = i),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Wrap(spacing: 8, children: [
              ChoiceChip(
                label: const Text('Teks atas'),
                selected: textTop,
                onSelected: (_) => setState(() => textTop = true),
              ),
              ChoiceChip(
                label: const Text('Teks bawah'),
                selected: !textTop,
                onSelected: (_) => setState(() => textTop = false),
              ),
            ]),
          ),
          if (tpl == 4)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: cutBusy ? null : _pickPhoto,
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const Text('Pilih foto'),
                ),
                OutlinedButton.icon(
                  onPressed: (photo == null || cutBusy) ? null : _cutout,
                  icon: cutBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_fix_high_rounded),
                  label: Text(cut == null ? 'Hapus latar' : 'Ulangi'),
                ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: busy ? null : _share,
                icon: const Icon(Icons.ios_share_rounded),
                label: Text(busy ? 'Memproses...' : 'Bagikan poster'),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _layered() {
    final Widget bg = photo != null
        ? Image.file(photo!, fit: BoxFit.cover, width: 320, height: 400)
        : (thumb.isEmpty
            ? Container(color: accent)
            : Image.network(thumb, fit: BoxFit.cover, width: 320, height: 400,
                errorBuilder: (_, __, ___) => Container(color: accent)));
    final big = Positioned(
      left: 18,
      right: 18,
      top: textTop ? 40 : 110,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(title.toUpperCase(),
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
                fontSize: 96,
                fontWeight: FontWeight.w900,
                color: Colors.white.withOpacity(0.92),
                letterSpacing: -2,
                height: 0.95)),
      ),
    );
    return ClipRect(
      child: Stack(fit: StackFit.expand, children: [
        Container(color: accent),
        bg,
        Container(color: Colors.black.withOpacity(photo != null ? 0.25 : 0.5)),
        big,
        if (cut != null)
          Image.memory(cut!, fit: BoxFit.cover, width: 320, height: 400),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            height: 130,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black.withOpacity(0.8)],
              ),
            ),
          ),
        ),
        Positioned(
          left: 22,
          right: 22,
          bottom: 20,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _txt(artist, 14, Colors.white, w: FontWeight.w700),
                if (meta != null) _txt(meta!, 10, Colors.white60),
                const SizedBox(height: 4),
                _txt('EVELYN', 9, Colors.white60, ls: 5),
              ]),
        ),
      ]),
    );
  }

  Widget _poster() {
    switch (tpl) {
      case 1:
        return _sinematik();
      case 2:
        return _editorial();
      case 3:
        return _premium();
      case 4:
        return _layered();
      default:
        return _minimalis();
    }
  }

  Widget _txt(String t, double size, Color col,
      {FontWeight w = FontWeight.w400,
      double ls = 0,
      int lines = 1,
      TextAlign al = TextAlign.left,
      double h = 1.15}) {
    return Text(t,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        textAlign: al,
        style: TextStyle(
            fontSize: size, color: col, fontWeight: w, letterSpacing: ls, height: h));
  }

  Widget _minimalis() {
    const ink = Color(0xFF1B1B1F);
    final cover = Center(child: _img(228));
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _txt(title, 20, ink, w: FontWeight.w300, lines: 2),
      const SizedBox(height: 4),
      _txt(artist, 12, ink.withOpacity(0.6), w: FontWeight.w300, ls: 0.6),
      if (meta != null) _txt(meta!, 10, ink.withOpacity(0.45), w: FontWeight.w300),
      const SizedBox(height: 8),
      Row(children: [
        Container(width: 18, height: 2, color: accent),
        const SizedBox(width: 8),
        _txt('EVELYN', 9, ink.withOpacity(0.5), ls: 4),
      ]),
    ]);
    return ClipRect(
      child: Container(
        color: const Color(0xFFF6F4F0),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: textTop ? [text, cover] : [cover, text],
        ),
      ),
    );
  }

  Widget _sinematik() {
    final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _txt(title, 32, Colors.white, w: FontWeight.w800, lines: 3, h: 1.05),
          const SizedBox(height: 8),
          _txt(artist, 14, Colors.white70, w: FontWeight.w500),
          if (meta != null) _txt(meta!, 11, Colors.white54),
          const SizedBox(height: 12),
          Container(width: 36, height: 2, color: Colors.white54),
          const SizedBox(height: 8),
          _txt('EVELYN', 9, Colors.white60, ls: 5),
        ]);
    return ClipRect(
      child: Stack(fit: StackFit.expand, children: [
        Container(color: accent),
        if (thumb.isNotEmpty)
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Transform.scale(
              scale: 1.3,
              child: Image.network(thumb, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(color: accent)),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: textTop ? Alignment.bottomCenter : Alignment.topCenter,
              end: textTop ? Alignment.topCenter : Alignment.bottomCenter,
              colors: [Colors.black.withOpacity(0.35), Colors.black.withOpacity(0.88)],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(26),
          child: Align(
            alignment: textTop ? Alignment.topLeft : Alignment.bottomLeft,
            child: text,
          ),
        ),
      ]),
    );
  }

  Widget _editorial() {
    final big = Positioned(
      left: -10,
      right: 0,
      top: textTop ? 40 : null,
      bottom: textTop ? null : 70,
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: 0,
        maxWidth: double.infinity,
        child: Text(title.toUpperCase(),
            softWrap: false,
            maxLines: 1,
            style: const TextStyle(
                fontSize: 120,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: -4,
                height: 0.9)),
      ),
    );
    return ClipRect(
      child: Container(
        color: accent,
        child: Stack(children: [
          Positioned(left: 24, right: 24, top: textTop ? null : 28, bottom: textTop ? 28 : null,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                _img(84, radius: 2),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _txt(artist, 13, Colors.white, w: FontWeight.w600, lines: 2),
                    if (meta != null) _txt(meta!, 10, Colors.white60),
                    const SizedBox(height: 6),
                    _txt('EVELYN', 9, Colors.white60, ls: 5),
                  ]),
                ),
              ])),
          Positioned(left: 24, right: 24, top: textTop ? 190 : 30,
              child: Container(height: 1, color: Colors.white38)),
          big,
        ]),
      ),
    );
  }

  Widget _premium() {
    const gold = Color(0xFFC9A961);
    const silver = Color(0xFFBFC3C9);
    final cover = Container(
      padding: const EdgeInsets.all(1.5),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [gold, silver, gold]),
      ),
      child: _img(190),
    );
    final text = Column(mainAxisSize: MainAxisSize.min, children: [
      _txt(title, 19, Colors.white, w: FontWeight.w300, ls: 1.2, lines: 2, al: TextAlign.center),
      const SizedBox(height: 4),
      _txt(artist, 11, silver, ls: 2, al: TextAlign.center),
      if (meta != null) _txt(meta!, 9, Colors.white38, al: TextAlign.center),
      const SizedBox(height: 8),
      Container(width: 40, height: 1, color: gold),
      const SizedBox(height: 8),
      _txt('EVELYN', 8, gold, ls: 6),
    ]);
    return ClipRect(
      child: Container(
        color: const Color(0xFF0A0A0A),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 26),
        child: Stack(children: [
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [accent.withOpacity(0.55), Colors.transparent]),
              ),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 1, color: gold.withOpacity(0.5)),
              if (textTop) text,
              Center(child: cover),
              if (!textTop) text,
              Container(height: 1, color: silver.withOpacity(0.4)),
            ],
          ),
        ]),
      ),
    );
  }
}
