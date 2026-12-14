import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class PlaylistPosterPage extends StatefulWidget {
  final String name;
  final List songs;
  const PlaylistPosterPage({super.key, required this.name, required this.songs});
  @override
  State<PlaylistPosterPage> createState() => _PlaylistPosterPageState();
}

class _PlaylistPosterPageState extends State<PlaylistPosterPage> {
  final _key = GlobalKey();
  late final List<Map> all;
  List<int> sel = [];
  File? photo;
  bool busy = false;
  Color accent = const Color(0xFF3A2A4A);

  static const _slots = [
    [14.0, 24.0, -0.12],
    [188.0, 66.0, 0.10],
    [22.0, 205.0, 0.08],
    [182.0, 226.0, -0.07],
  ];

  String _t(Map m, String k) => (m[k] ?? '').toString();

  @override
  void initState() {
    super.initState();
    all = widget.songs.whereType<Map>().toList();
    sel = List.generate(all.length < 4 ? all.length : 4, (i) => i);
    _loadAccent();
  }

  Color _tint(Color c) {
    final h = HSLColor.fromColor(c);
    return h.withLightness(h.lightness.clamp(0.12, 0.30).toDouble()).toColor();
  }

  Future<void> _loadAccent() async {
    if (sel.isEmpty) return;
    final th = _t(all[sel.first], 'thumbnail');
    if (th.isEmpty) return;
    try {
      final p = await PaletteGenerator.fromImageProvider(
          NetworkImage(th),
          size: const Size(120, 120),
          maximumColorCount: 12);
      final base = p.vibrantColor?.color ?? p.dominantColor?.color;
      if (base != null && mounted) setState(() => accent = _tint(base));
    } catch (_) {}
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1600, imageQuality: 90);
      if (x != null && mounted) setState(() => photo = File(x.path));
    } catch (_) {}
  }

  void _pickSongs() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setM) {
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Pilih lagu (${sel.length}/4)',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: all.length,
                itemBuilder: (_, i) {
                  return CheckboxListTile(
                    value: sel.contains(i),
                    title: Text(_t(all[i], 'title'),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(_t(all[i], 'artist'),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onChanged: (v) {
                      if (v == true && sel.length >= 4) return;
                      setM(() {
                        if (v == true) {
                          sel.add(i);
                        } else {
                          sel.remove(i);
                        }
                      });
                      setState(() {});
                      _loadAccent();
                    },
                  );
                },
              ),
            ),
          ]),
        );
      }),
    );
  }

  Future<void> _share() async {
    if (busy || sel.isEmpty) return;
    setState(() => busy = true);
    try {
      final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/evelyn_pl_poster_${DateTime.now().millisecondsSinceEpoch}.png');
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

  Widget _ph() => Container(
      color: accent,
      child: const Icon(PhosphorIconsRegular.musicNotes, color: Colors.white54, size: 32));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Poster playlist'),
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
              OutlinedButton.icon(
                onPressed: _pickSongs,
                icon: const Icon(PhosphorIconsRegular.queue),
                label: Text('Lagu (${sel.length}/4)'),
              ),
              OutlinedButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(PhosphorIconsRegular.image),
                label: const Text('Foto'),
              ),
              if (photo != null)
                TextButton(
                  onPressed: () => setState(() => photo = null),
                  child: const Text('Hapus foto'),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: (busy || sel.isEmpty) ? null : _share,
                icon: const Icon(PhosphorIconsRegular.share),
                label: Text(busy ? 'Memproses...' : 'Bagikan poster'),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _poster() {
    return ClipRect(
      child: Stack(fit: StackFit.expand, children: [
        if (photo != null)
          Image.file(photo!, fit: BoxFit.cover)
        else
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [accent, const Color(0xFF0A0A0A)],
              ),
            ),
          ),
        Container(color: Colors.black.withOpacity(photo != null ? 0.28 : 0.0)),
        for (int i = 0; i < sel.length; i++)
          Positioned(
            left: _slots[i][0],
            top: _slots[i][1],
            child: Transform.rotate(angle: _slots[i][2], child: _card(all[sel[i]], i)),
          ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 10,
          child: Text('${widget.name.toUpperCase()}  -  EVELYN',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 9, letterSpacing: 4, color: Colors.white70)),
        ),
      ]),
    );
  }

  Widget _card(Map m, int i) {
    final th = _t(m, 'thumbnail');
    final fr = [0.35, 0.6, 0.45, 0.7][i % 4];
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          width: 118,
          height: 140,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.16),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.32)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 100,
                height: 82,
                child: th.isEmpty
                    ? _ph()
                    : Image.network(th, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _ph()),
              ),
            ),
            const SizedBox(height: 6),
            Text(_t(m, 'title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
            Text(_t(m, 'artist'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9, color: Colors.white70)),
            const Spacer(),
            SizedBox(
              height: 3,
              child: Stack(children: [
                Positioned.fill(child: Container(color: Colors.white24)),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: fr,
                  child: Container(color: Colors.white),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
