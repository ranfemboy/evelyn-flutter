import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'main.dart' show hdr, apiUrl, queue;

// Poster EVELYN. Konsep kartu kaca melayang terinspirasi kode "Poster Music"
// (bot WhatsApp) karya Sinjuganteng; ditulis ulang untuk EVELYN.

class _Item {
  final bool isText;
  final Map? song;
  Offset pos;
  double sc, rot, tx, ty;
  _Item({this.isText = false, this.song, required this.pos, this.sc = 1, this.rot = 0, this.tx = 0, this.ty = 0});
}

class PosterPage extends StatefulWidget {
  final Map s;
  const PosterPage({super.key, required this.s});
  @override
  State<PosterPage> createState() => _PosterPageState();
}

class _PosterPageState extends State<PosterPage> {
  static const cw = 360.0, ch = 640.0, cardW = 150.0, cardH = 276.0;
  final _key = GlobalKey();
  final _tc = TextEditingController();
  int style = 0;
  int sel = 0;
  bool busy = false, cutBusy = false, exporting = false;
  File? photo;
  Uint8List? cut;
  String bigText = '';
  final Map<String, Color> _pal = {};
  List<_Item> items = [];
  Offset _p0 = Offset.zero, _f0 = Offset.zero;
  double _s0 = 1, _r0 = 0;

  @override
  void initState() {
    super.initState();
    bigText = (widget.s['title'] ?? '').toString();
    _tc.text = bigText;
    _applyPreset();
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  List<Map> _songs() {
    final out = <Map>[Map.from(widget.s)];
    for (final e in queue.value) {
      if (out.length >= 4) break;
      if ('${e['id']}' != '${widget.s['id']}') out.add(Map.from(e));
    }
    return out;
  }

  Future<void> _loadPal(Map s) async {
    final id = '${s['id']}';
    final th = (s['thumbnail'] ?? '').toString();
    if (th.isEmpty || _pal.containsKey(id)) return;
    try {
      final p = await PaletteGenerator.fromImageProvider(NetworkImage(th),
          size: const Size(96, 96), maximumColorCount: 10);
      final base = p.vibrantColor?.color ?? p.dominantColor?.color;
      if (base == null || !mounted) return;
      final h = HSLColor.fromColor(base);
      setState(() => _pal[id] = h.withLightness(h.lightness.clamp(0.18, 0.42).toDouble()).toColor());
    } catch (_) {}
  }

  void _applyPreset() {
    final sg = _songs();
    if (style == 0) {
      const pos = [Offset(104, 212), Offset(246, 236), Offset(104, 440), Offset(248, 480)];
      const rot = [-0.16, 0.1, -0.06, 0.08];
      const ty = [0.28, -0.26, 0.22, -0.2];
      items = [
        for (var i = 0; i < sg.length && i < 4; i++)
          _Item(song: sg[i], pos: pos[i], rot: rot[i], ty: ty[i], sc: 0.9)
      ];
    } else {
      items = [
        _Item(isText: true, pos: const Offset(180, 150)),
        _Item(song: sg.first, pos: const Offset(180, 440), ty: -0.12),
      ];
    }
    sel = 0;
    for (final it in items) {
      final sg2 = it.song;
      if (sg2 != null) _loadPal(sg2);
    }
  }

  void _setStyle(int i) {
    setState(() {
      style = i;
      _applyPreset();
    });
  }

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 2)));
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 88);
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
          .post(Uri.parse('$apiUrl/poster/cutout'),
              headers: {...hdr, 'Content-Type': mime}, body: bytes)
          .timeout(const Duration(seconds: 120));
      if (r.statusCode == 200) {
        if (mounted) setState(() => cut = r.bodyBytes);
      } else {
        _snack('Hapus latar gagal (${r.statusCode})');
      }
    } catch (_) {
      _snack('Hapus latar gagal');
    }
    if (mounted) setState(() => cutBusy = false);
  }

  void _pick(Offset f) {
    if (items.isEmpty) return;
    var best = 0;
    var bd = double.infinity;
    for (var i = 0; i < items.length; i++) {
      final dd = (items[i].pos - f).distance;
      if (dd < bd) {
        bd = dd;
        best = i;
      }
    }
    setState(() => sel = best);
  }

  void _scaleStart(ScaleStartDetails d) {
    _pick(d.localFocalPoint);
    if (sel >= items.length) return;
    final it = items[sel];
    _p0 = it.pos;
    _s0 = it.sc;
    _r0 = it.rot;
    _f0 = d.localFocalPoint;
  }

  void _scaleUpdate(ScaleUpdateDetails d) {
    if (sel >= items.length) return;
    final it = items[sel];
    setState(() {
      it.pos = _p0 + (d.localFocalPoint - _f0);
      it.sc = (_s0 * d.scale).clamp(0.4, 2.6).toDouble();
      it.rot = _r0 + d.rotation;
    });
  }

  Future<File?> _render() async {
    setState(() => exporting = true);
    await WidgetsBinding.instance.endOfFrame;
    try {
      final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bd == null) return null;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/evelyn_poster_${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(bd.buffer.asUint8List());
      return f;
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Future<void> _save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final f = await _render();
      if (f == null) throw 'render';
      await Gal.putImage(f.path, album: 'EVELYN');
      _snack('Tersimpan di galeri');
    } catch (_) {
      _snack('Gagal menyimpan');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _share() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final f = await _render();
      if (f == null) throw 'render';
      await Share.shareXFiles([XFile(f.path)]);
    } catch (_) {
      _snack('Gagal membuat poster');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _ph(Color c) => Container(
      color: c,
      child: const Center(child: Icon(Icons.music_note_rounded, color: Colors.white54, size: 40)));

  Widget _bg() {
    final th = (widget.s['thumbnail'] ?? '').toString();
    final base = _pal['${widget.s['id']}'] ?? const Color(0xFF22222A);
    Widget img;
    if (photo != null) {
      img = Image.file(photo!, fit: BoxFit.cover, width: cw, height: ch);
    } else if (th.isNotEmpty) {
      img = ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Transform.scale(
              scale: 1.4,
              child: Image.network(th, fit: BoxFit.cover, width: cw, height: ch,
                  errorBuilder: (_, __, ___) => Container(color: base))));
    } else {
      img = Container(color: base);
    }
    return Stack(fit: StackFit.expand, children: [
      Container(color: base),
      img,
      Container(color: Colors.black.withOpacity(photo != null ? 0.22 : 0.45)),
    ]);
  }

  Widget _glassCard(Map s) {
    final tint = _pal['${s['id']}'] ?? const Color(0xFF3A3A44);
    final th = (s['thumbnail'] ?? '').toString();
    final title = (s['title'] ?? '').toString();
    final artist = (s['artist'] ?? '').toString();
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(11, 12, 11, 10),
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [tint.withOpacity(0.55), Colors.black.withOpacity(0.35)]),
              border: Border.all(color: Colors.white.withOpacity(0.35), width: 1.1),
              borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
                child: Container(
                    width: 26,
                    height: 3,
                    decoration: BoxDecoration(
                        color: Colors.white54, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 8),
            ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                    width: double.infinity,
                    height: 128,
                    child: th.isEmpty
                        ? _ph(tint)
                        : Image.network(th, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _ph(tint)))),
            const SizedBox(height: 8),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
            Text(artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: Colors.white70)),
            const SizedBox(height: 8),
            Stack(children: [
              Container(
                  height: 3,
                  decoration: BoxDecoration(
                      color: Colors.white24, borderRadius: BorderRadius.circular(2))),
              FractionallySizedBox(
                  widthFactor: 0.38,
                  child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                          color: Colors.white, borderRadius: BorderRadius.circular(2)))),
            ]),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: const [
              Icon(Icons.skip_previous_rounded, size: 22, color: Colors.white),
              Icon(Icons.pause_rounded, size: 28, color: Colors.white),
              Icon(Icons.skip_next_rounded, size: 22, color: Colors.white),
            ]),
            const Spacer(),
            Center(
                child: Row(mainAxisSize: MainAxisSize.min, children: const [
              Icon(Icons.graphic_eq_rounded, size: 11, color: Colors.white70),
              SizedBox(width: 4),
              Text('EVELYN',
                  style: TextStyle(
                      fontSize: 8,
                      color: Colors.white70,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2)),
            ])),
          ]),
        ),
      ),
    );
  }

  Widget _bigText(double w) => Center(
      child: SizedBox(
          width: w,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(bigText.isEmpty ? ' ' : bigText.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 110,
                      fontWeight: FontWeight.w900,
                      height: 0.92,
                      letterSpacing: -3,
                      color: Colors.white.withOpacity(0.93))))));

  Widget _itemW(int i) {
    final it = items[i];
    final w = it.isText ? 320.0 : cardW;
    final h = it.isText ? 150.0 : cardH;
    final m = Matrix4.identity()
      ..setEntry(3, 2, 0.0012)
      ..rotateX(it.tx)
      ..rotateY(it.ty)
      ..rotateZ(it.rot)
      ..scale(it.sc, it.sc, 1.0);
    Widget child = it.isText ? _bigText(w) : _glassCard(it.song!);
    if (i == sel && !exporting) {
      child = Container(
          foregroundDecoration: BoxDecoration(
              border: Border.all(color: Colors.white70, width: 1),
              borderRadius: BorderRadius.circular(it.isText ? 6 : 22)),
          child: child);
    }
    return Positioned(
        left: it.pos.dx - w / 2,
        top: it.pos.dy - h / 2,
        width: w,
        height: h,
        child: Transform(alignment: Alignment.center, transform: m, child: child));
  }

  Widget _footer() => Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 34,
      child: Container(
          color: Colors.black.withOpacity(0.55),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.asset('assets/logo.png',
                    width: 18,
                    height: 18,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.graphic_eq_rounded, size: 18, color: Colors.white70))),
            const SizedBox(width: 7),
            const Text('EVELYN',
                style: TextStyle(
                    fontSize: 10,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3)),
            const Spacer(),
            Text('\u00a9 ${DateTime.now().year} EVELYN',
                style: const TextStyle(fontSize: 8, color: Colors.white54)),
          ])));

  Widget _canvas() {
    final kids = <Widget>[Positioned.fill(child: _bg())];
    for (var i = 0; i < items.length; i++) {
      if (style == 1 && !items[i].isText) continue;
      kids.add(_itemW(i));
    }
    if (cut != null) {
      kids.add(Positioned.fill(
          child: Image.memory(cut!, fit: BoxFit.cover, width: cw, height: ch, gaplessPlayback: true)));
    }
    if (style == 1) {
      for (var i = 0; i < items.length; i++) {
        if (!items[i].isText) kids.add(_itemW(i));
      }
    }
    kids.add(_footer());
    return SizedBox(width: cw, height: ch, child: ClipRect(child: Stack(children: kids)));
  }

  @override
  Widget build(BuildContext context) {
    final it = (sel >= 0 && sel < items.length) ? items[sel] : null;
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0F),
      appBar: AppBar(
          backgroundColor: Colors.transparent, elevation: 0, title: const Text('Poster musik')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Center(
                      child: FittedBox(
                          child: GestureDetector(
                              onTapDown: (d) => _pick(d.localPosition),
                              onScaleStart: _scaleStart,
                              onScaleUpdate: _scaleUpdate,
                              child: RepaintBoundary(key: _key, child: _canvas())))))),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 250),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, children: [
                  ChoiceChip(
                      label: const Text('Kartu melayang'),
                      selected: style == 0,
                      onSelected: (_) => _setStyle(0)),
                  ChoiceChip(
                      label: const Text('Teks raksasa'),
                      selected: style == 1,
                      onSelected: (_) => _setStyle(1)),
                ]),
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(
                      onPressed: cutBusy ? null : _pickPhoto,
                      icon: const Icon(Icons.photo_library_rounded),
                      label: const Text('Pilih foto')),
                  OutlinedButton.icon(
                      onPressed: (photo == null || cutBusy) ? null : _cutout,
                      icon: cutBusy
                          ? const SizedBox(
                              width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.auto_fix_high_rounded),
                      label: Text(cut == null ? 'Hapus latar' : 'Ulangi')),
                  OutlinedButton.icon(
                      onPressed: () => setState(_applyPreset),
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: const Text('Reset')),
                ]),
                if (style == 1)
                  TextField(
                      controller: _tc,
                      maxLines: 2,
                      onChanged: (v) => setState(() => bigText = v),
                      decoration: const InputDecoration(labelText: 'Teks besar')),
                if (it != null) ...[
                  const SizedBox(height: 8),
                  const Text('Geser untuk memindah, cubit untuk ukuran dan putar',
                      style: TextStyle(fontSize: 12, color: Colors.white54)),
                  Row(children: [
                    const SizedBox(width: 70, child: Text('Miring')),
                    Expanded(
                        child: Slider(
                            value: it.ty.clamp(-0.9, 0.9).toDouble(),
                            min: -0.9,
                            max: 0.9,
                            onChanged: (v) => setState(() => it.ty = v))),
                  ]),
                  Row(children: [
                    const SizedBox(width: 70, child: Text('Condong')),
                    Expanded(
                        child: Slider(
                            value: it.tx.clamp(-0.6, 0.6).toDouble(),
                            min: -0.6,
                            max: 0.6,
                            onChanged: (v) => setState(() => it.tx = v))),
                  ]),
                ],
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(
                      child: FilledButton.tonalIcon(
                          onPressed: busy ? null : _save,
                          icon: const Icon(Icons.download_rounded),
                          label: Text(busy ? 'Memproses...' : 'Simpan'))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: FilledButton.icon(
                          onPressed: busy ? null : _share,
                          icon: const Icon(Icons.ios_share_rounded),
                          label: const Text('Bagikan'))),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
