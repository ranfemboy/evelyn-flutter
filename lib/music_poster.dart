import 'dart:convert';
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
import 'package:phosphor_flutter/phosphor_flutter.dart';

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
  final List<Map>? songs;
  const PosterPage({super.key, required this.s, this.songs});
  @override
  State<PosterPage> createState() => _PosterPageState();
}

class _PosterPageState extends State<PosterPage> {
  static const cw = 360.0, ch = 640.0, cardW = 150.0, cardH = 268.0;
  final _key = GlobalKey();
  final _tc = TextEditingController();
  int style = 0;
  int sel = 0;
  bool busy = false, cutBusy = false, exporting = false;
  bool vidBusy = false;
  int vidSec = 10;
  String vidMsg = '';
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
    final given = widget.songs;
    if (given != null && given.isNotEmpty) {
      return [for (final e in given.take(4)) Map.from(e)];
    }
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

  Future<String?> _upload(Uint8List bytes, String mime) async {
    final r = await http
        .post(Uri.parse('$apiUrl/poster/asset'),
            headers: {...hdr, 'Content-Type': mime}, body: bytes)
        .timeout(const Duration(seconds: 90));
    if (r.statusCode != 200) throw 'upload ${r.statusCode}';
    return (jsonDecode(r.body) as Map)['id']?.toString();
  }

  Future<void> _makeVideo() async {
    if (vidBusy || busy) return;
    if (style == 1 && photo == null) {
      _snack('Pilih foto dulu untuk video gaya Teks raksasa');
      return;
    }
    final cards = [for (final it in items) if (!it.isText && it.song != null) it];
    if (cards.isEmpty) return;
    setState(() {
      vidBusy = true;
      vidMsg = 'Mengunggah...';
    });
    try {
      String? photoId;
      String? cutId;
      final pf = photo;
      if (pf != null) {
        final lp = pf.path.toLowerCase();
        final mime = lp.endsWith('.png')
            ? 'image/png'
            : lp.endsWith('.webp') ? 'image/webp' : 'image/jpeg';
        photoId = await _upload(await pf.readAsBytes(), mime);
      }
      final ct = cut;
      if (ct != null) cutId = await _upload(ct, 'image/png');
      final body = jsonEncode({
        'style': style == 0 ? 1 : 2,
        'text': bigText,
        'duration': vidSec,
        'audioIdx': 0,
        'photoId': photoId,
        'cutoutId': cutId,
        'songs': [
          for (final it in cards)
            {
              'id': it.song!['id'],
              'title': it.song!['title'],
              'artist': it.song!['artist'],
              'thumbnail': it.song!['thumbnail'],
              'duration': it.song!['duration'],
            }
        ],
        'layout': [
          for (final it in cards)
            {
              'cx': it.pos.dx,
              'cy': it.pos.dy,
              'sc': it.sc,
              'rot': it.rot,
              'tx': it.tx,
              'ty': it.ty,
            }
        ],
      });
      final r = await http
          .post(Uri.parse('$apiUrl/poster/video'), headers: hdr, body: body)
          .timeout(const Duration(seconds: 30));
      if (r.statusCode == 429) {
        _snack('Masih ada video yang diproses, atau batas per jam tercapai');
        return;
      }
      if (r.statusCode == 503) {
        _snack('Server sedang sibuk, coba lagi sebentar');
        return;
      }
      if (r.statusCode != 200) {
        _snack('Gagal memulai video (${r.statusCode})');
        return;
      }
      final id = (jsonDecode(r.body) as Map)['jobId'].toString();
      var done = false;
      var noAudio = false;
      final end = DateTime.now().add(const Duration(minutes: 14));
      while (mounted && DateTime.now().isBefore(end)) {
        await Future.delayed(const Duration(seconds: 3));
        final s = await http
            .get(Uri.parse('$apiUrl/poster/video/$id'), headers: hdr)
            .timeout(const Duration(seconds: 20));
        if (s.statusCode != 200) {
          _snack('Status video hilang');
          return;
        }
        final m = jsonDecode(s.body) as Map;
        final st = '${m['status']}';
        if (st == 'error') {
          _snack('Render gagal: ${m['error'] ?? ''}');
          return;
        }
        if (st == 'done') {
          noAudio = m['noAudio'] == true;
          done = true;
          break;
        }
        if (mounted) {
          setState(() => vidMsg =
              st == 'queued' ? 'Antrean ke-${m['position']}' : 'Merender video...');
        }
      }
      if (!done) {
        _snack('Video terlalu lama, coba lagi');
        return;
      }
      if (mounted) setState(() => vidMsg = 'Mengunduh...');
      final d = await http
          .get(Uri.parse('$apiUrl/poster/video/$id?dl=1'), headers: hdr)
          .timeout(const Duration(seconds: 120));
      if (d.statusCode != 200) {
        _snack('Unduh gagal (${d.statusCode})');
        return;
      }
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/evelyn_poster_${DateTime.now().millisecondsSinceEpoch}.mp4');
      await f.writeAsBytes(d.bodyBytes);
      await Gal.putVideo(f.path, album: 'EVELYN');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(noAudio ? 'Video tersimpan (tanpa audio)' : 'Video tersimpan di galeri'),
            action: SnackBarAction(
                label: 'Bagikan', onPressed: () => Share.shareXFiles([XFile(f.path)]))));
      }
    } catch (_) {
      _snack('Gagal membuat video');
    } finally {
      if (mounted) {
        setState(() {
          vidBusy = false;
          vidMsg = '';
        });
      }
    }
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
      child: const Center(child: Icon(PhosphorIconsRegular.musicNotes, color: Colors.white54, size: 40)));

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
    return LayoutBuilder(builder: (_, bc) {
      final w = bc.maxWidth;
      final h = bc.maxHeight;
      final r = w * 0.085;
      final pad = w * 0.075;
      final cov = w * 0.85;
      return Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(r),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.45),
                  blurRadius: w * 0.16,
                  offset: Offset(0, w * 0.07)),
            ]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(r),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Stack(fit: StackFit.expand, children: [
              Container(color: tint.withOpacity(0.2)),
              Opacity(
                  opacity: 0.6,
                  child: Image.asset('assets/evelyn_card_base.png',
                      fit: BoxFit.fill,
                      errorBuilder: (_, __, ___) => Container(color: Colors.white12))),
              DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withOpacity(0.24),
                            Colors.white.withOpacity(0.0),
                            Colors.black.withOpacity(0.16)
                          ],
                          stops: const [0.0, 0.5, 1.0]))),
              Positioned(
                  left: pad,
                  top: h * 0.042,
                  width: cov,
                  height: cov,
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(w * 0.04),
                      child: th.isEmpty
                          ? _ph(tint)
                          : Image.network(th,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _ph(tint)))),
              Positioned(
                  left: pad,
                  right: pad,
                  top: h * 0.545,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: w * 0.085,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    Text(artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: w * 0.065, color: Colors.white70)),
                  ])),
              Positioned(
                  left: pad,
                  top: h * 0.652,
                  width: cov * 0.38,
                  height: h * 0.011,
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.92),
                          borderRadius: BorderRadius.circular(3)))),
              Positioned(
                  left: 0,
                  right: 0,
                  bottom: h * 0.045,
                  child: Center(
                      child: Container(
                          padding: EdgeInsets.symmetric(horizontal: w * 0.06, vertical: w * 0.02),
                          decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(99)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(PhosphorIconsRegular.waveform, size: w * 0.07, color: Colors.white70),
                            SizedBox(width: w * 0.02),
                            Text('EVELYN',
                                style: TextStyle(
                                    fontSize: w * 0.05,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2)),
                          ])))),
              IgnorePointer(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(r),
                          border: Border.all(color: Colors.white.withOpacity(0.5), width: 1.2)))),
            ]),
          ),
        ),
      );
    });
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

  Widget _footer() {
    const sh = [
      Shadow(color: Color(0xCC000000), blurRadius: 3, offset: Offset(0, 0)),
      Shadow(color: Color(0x99000000), blurRadius: 1, offset: Offset(0.6, 0.6)),
      Shadow(color: Color(0x99000000), blurRadius: 1, offset: Offset(-0.6, -0.6)),
    ];
    return Positioned(
        left: 0,
        right: 0,
        bottom: 12,
        child: IgnorePointer(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Image.asset('assets/logo.png',
                    width: 13,
                    height: 13,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(PhosphorIconsRegular.waveform, size: 13, color: Colors.white))),
            const SizedBox(width: 6),
            const Text('EVELYN',
                style: TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                    shadows: sh)),
          ]),
          const SizedBox(height: 2),
          Text('\u00a9 ${DateTime.now().year} EVELYN',
              style: const TextStyle(fontSize: 8, color: Colors.white70, shadows: sh)),
        ])));
  }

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
                      icon: const Icon(PhosphorIconsRegular.images),
                      label: const Text('Pilih foto')),
                  OutlinedButton.icon(
                      onPressed: (photo == null || cutBusy) ? null : _cutout,
                      icon: cutBusy
                          ? const SizedBox(
                              width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(PhosphorIconsRegular.magicWand),
                      label: Text(cut == null ? 'Hapus latar' : 'Ulangi')),
                  OutlinedButton.icon(
                      onPressed: () => setState(_applyPreset),
                      icon: const Icon(PhosphorIconsRegular.arrowClockwise),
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
                          icon: const Icon(PhosphorIconsRegular.downloadSimple),
                          label: Text(busy ? 'Memproses...' : 'Simpan'))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: FilledButton.icon(
                          onPressed: busy ? null : _share,
                          icon: const Icon(PhosphorIconsRegular.share),
                          label: const Text('Bagikan'))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  const Text('Video'),
                  const SizedBox(width: 10),
                  for (final d in const [5, 10, 20])
                    Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                            label: Text('${d}s'),
                            selected: vidSec == d,
                            onSelected: vidBusy ? null : (_) => setState(() => vidSec = d))),
                ]),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                        onPressed: (busy || vidBusy) ? null : _makeVideo,
                        icon: vidBusy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(PhosphorIconsRegular.video),
                        label: Text(vidBusy
                            ? (vidMsg.isEmpty ? 'Memproses video...' : vidMsg)
                            : 'Buat video'))),

              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
