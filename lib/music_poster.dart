import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'main.dart' show hdr, apiUrl;

// Poster EVELYN — render di VPS. Kartu kaca 3D & mode teks besar diadaptasi
// dari kode "Poster Music" (bot WhatsApp) karya Sinjuganteng; kredit asli
// dipertahankan di sisi server (poster-render.js / poster-text.js).

enum _Mode { card, cardVideo, text, textVideo }

class PosterPage extends StatefulWidget {
  final Map s;
  final List<Map>? songs;
  const PosterPage({super.key, required this.s, this.songs});
  @override
  State<PosterPage> createState() => _PosterPageState();
}

class _PosterPageState extends State<PosterPage> {
  static const cw = 360.0, ch = 640.0;
  final _tc = TextEditingController();
  _Mode mode = _Mode.card;
  bool busy = false;
  File? photo;
  Uint8List? result;
  bool resultIsVideo = false;
  double posFrac = 0.15;
  double videoSec = 10;
  Offset cardPos = const Offset(0.5, 0.42);
  double cardScale = 1.0;
  Offset _p0 = Offset.zero, _f0 = Offset.zero;
  double _s0 = 1;

  @override
  void initState() {
    super.initState();
    _tc.text = (widget.s['title'] ?? '').toString();
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  String get _artist {
    final a = (widget.s['artist'] ?? '').toString();
    return a.isEmpty ? 'EVELYN' : a;
  }

  String get _title => (widget.s['title'] ?? '').toString();

  String? get _thumb => (widget.s['thumbnail'] ?? '').toString();

  double? _durMs() {
    final d = widget.s['duration'];
    if (d is num && d > 0) return d * 1000;
    return null;
  }

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 2)));
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 80);
      if (x != null && mounted) {
        setState(() {
          photo = File(x.path);
          result = null;
        });
      }
    } catch (_) {}
  }

  String _modeStr() {
    switch (mode) {
      case _Mode.card:
        return 'image';
      case _Mode.cardVideo:
        return 'video';
      case _Mode.text:
        return 'text';
      case _Mode.textVideo:
        return 'text_video';
    }
  }

  Future<void> _render() async {
    if (busy) return;
    if ((mode == _Mode.text || mode == _Mode.textVideo) &&
        _tc.text.trim().isEmpty) {
      _snack('Teks besar masih kosong');
      return;
    }
    setState(() => busy = true);
    try {
      String? photoB64;
      if (photo != null) {
        photoB64 = base64Encode(await photo!.readAsBytes());
      }
      final dm = _durMs();
      final body = <String, dynamic>{
        'mode': _modeStr(),
        'track': {
          'title': _title,
          'artist': _artist,
          'coverUrl': _thumb,
          'durationMs': dm ?? 0,
          'positionMs': dm != null ? (dm * posFrac).round() : 0,
        },
        if (photoB64 != null) 'photo': photoB64,
        if (mode == _Mode.card || mode == _Mode.cardVideo)
          'layout': {
            'x': cardPos.dx.clamp(0.0, 1.0),
            'y': cardPos.dy.clamp(0.0, 1.0),
            'scale': cardScale.clamp(0.6, 1.6),
          },
        if (mode == _Mode.text || mode == _Mode.textVideo) 'caption': _tc.text.trim(),
        if (mode == _Mode.cardVideo || mode == _Mode.textVideo)
          'videoSeconds': videoSec.round(),
      };
      final r = await http
          .post(Uri.parse('$apiUrl/poster/render'),
              headers: {...hdr, 'Content-Type': 'application/json'},
              body: jsonEncode(body))
          .timeout(const Duration(minutes: 3));
      if (r.statusCode == 200) {
        if (!mounted) return;
        setState(() {
          result = r.bodyBytes;
          resultIsVideo = (r.headers['content-type'] ?? '').contains('video');
        });
      } else if (r.statusCode == 429) {
        _snack('Video baru saja dibuat, tunggu 3 menit');
      } else if (r.statusCode == 503) {
        _snack('Server sedang merender poster lain');
      } else {
        _snack('Render gagal (${r.statusCode})');
      }
    } catch (_) {
      _snack('Render gagal, cek koneksi');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<File?> _toTemp() async {
    if (result == null) return null;
    final dir = await getTemporaryDirectory();
    final ext = resultIsVideo ? 'mp4' : 'jpg';
    final f = File(
        '${dir.path}/evelyn_poster_${DateTime.now().millisecondsSinceEpoch}.$ext');
    await f.writeAsBytes(result!);
    return f;
  }

  Future<void> _save() async {
    if (busy || result == null) return;
    setState(() => busy = true);
    try {
      final f = await _toTemp();
      if (f == null) throw 'no file';
      if (resultIsVideo) {
        await Gal.putVideo(f.path, album: 'EVELYN');
      } else {
        await Gal.putImage(f.path, album: 'EVELYN');
      }
      _snack('Tersimpan di galeri');
    } catch (_) {
      _snack('Gagal menyimpan');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _share() async {
    if (busy || result == null) return;
    setState(() => busy = true);
    try {
      final f = await _toTemp();
      if (f == null) throw 'no file';
      await Share.shareXFiles([XFile(f.path)]);
    } catch (_) {
      _snack('Gagal membagikan');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _bgPreview() {
    final base = const Color(0xFF14141A);
    if (photo != null) {
      return Image.file(photo!, fit: BoxFit.cover, width: cw, height: ch);
    }
    final th = _thumb ?? '';
    if (th.isNotEmpty) {
      return Image.network(th,
          fit: BoxFit.cover,
          width: cw,
          height: ch,
          errorBuilder: (_, __, ___) => Container(color: base));
    }
    return Container(color: base);
  }

  Widget _previewCanvas() {
    final kids = <Widget>[Positioned.fill(child: _bgPreview())];
    if (mode == _Mode.card || mode == _Mode.cardVideo) {
      kids.add(Positioned(
          left: cardPos.dx * cw - 75 * cardScale,
          top: cardPos.dy * ch - 138 * cardScale,
          width: 150 * cardScale,
          height: 276 * cardScale,
          child: Container(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22 * cardScale),
                border: Border.all(
                    color: Colors.white.withOpacity(0.7), width: 1.4),
                color: Colors.white.withOpacity(0.08)),
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.music_note_rounded,
                  size: 34 * cardScale, color: Colors.white.withOpacity(0.85)),
              const SizedBox(height: 6),
              Text(_title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12 * cardScale,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.none)),
              Text(_artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 10 * cardScale,
                      color: Colors.white70,
                      decoration: TextDecoration.none)),
            ]),
          )));
    } else {
      kids.add(Center(
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                  _tc.text.trim().isEmpty ? 'TEKS BESAR' : _tc.text.trim(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.w900,
                      height: 0.95,
                      color: Colors.white,
                      decoration: TextDecoration.none)))));
    }
    return SizedBox(
        width: cw,
        height: ch,
        child: ClipRect(child: Stack(children: kids)));
  }

  @override
  Widget build(BuildContext context) {
    final isCard = mode == _Mode.card || mode == _Mode.cardVideo;
    final isVideoMode = mode == _Mode.cardVideo || mode == _Mode.textVideo;
    final dm = _durMs();
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0F),
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('Poster musik')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Center(
                      child: FittedBox(
                          child: GestureDetector(
                              onTapDown: isCard
                                  ? (d) => setState(() => cardPos =
                                      Offset(d.localPosition.dx / cw,
                                          d.localPosition.dy / ch))
                                  : null,
                              onScaleStart: isCard
                                  ? (d) {
                                      _p0 = cardPos;
                                      _s0 = cardScale;
                                      _f0 = d.localFocalPoint;
                                    }
                                  : null,
                              onScaleUpdate: isCard
                                  ? (d) => setState(() {
                                      cardPos = Offset(
                                          (_p0.dx +
                                                  (d.localFocalPoint.dx -
                                                          _f0.dx) /
                                                      cw)
                                              .clamp(0.0, 1.0),
                                          (_p0.dy +
                                                  (d.localFocalPoint.dy -
                                                          _f0.dy) /
                                                      ch)
                                              .clamp(0.0, 1.0));
                                      cardScale =
                                          (_s0 * d.scale).clamp(0.6, 1.6);
                                    })
                              : null,
                              child: _previewCanvas()))))),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      ChoiceChip(
                          label: const Text('Kartu 3D'),
                          selected: mode == _Mode.card,
                          onSelected: (_) => setState(() => mode = _Mode.card)),
                      ChoiceChip(
                          label: const Text('Video 3D'),
                          selected: mode == _Mode.cardVideo,
                          onSelected: (_) =>
                              setState(() => mode = _Mode.cardVideo)),
                      ChoiceChip(
                          label: const Text('Teks besar'),
                          selected: mode == _Mode.text,
                          onSelected: (_) => setState(() => mode = _Mode.text)),
                      ChoiceChip(
                          label: const Text('Video teks'),
                          selected: mode == _Mode.textVideo,
                          onSelected: (_) =>
                              setState(() => mode = _Mode.textVideo)),
                    ]),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      OutlinedButton.icon(
                          onPressed: _pickPhoto,
                          icon: const Icon(Icons.photo_library_rounded),
                          label: Text(photo == null
                              ? 'Pilih foto'
                              : 'Ganti foto')),
                    ]),
                    if (mode == _Mode.text || mode == _Mode.textVideo) ...[
                      TextField(
                          controller: _tc,
                          maxLines: 2,
                          maxLength: 140,
                          decoration:
                              const InputDecoration(labelText: 'Teks besar')),
                    ],
                    if (dm != null) ...[
                      Row(children: [
                        const SizedBox(
                            width: 110, child: Text('Posisi lagu')),
                        Expanded(
                            child: Slider(
                                value: posFrac,
                                min: 0,
                                max: 0.95,
                                onChanged: (v) =>
                                    setState(() => posFrac = v))),
                      ]),
                    ],
                    if (isVideoMode) ...[
                      Row(children: [
                        const SizedBox(
                            width: 110,
                            child: Text('Durasi video')),
                        Expanded(
                            child: Slider(
                                value: videoSec,
                                min: 5,
                                max: 15,
                                divisions: 10,
                                label: '${videoSec.round()}s',
                                onChanged: (v) =>
                                    setState(() => videoSec = v))),
                      ]),
                    ],
                    if (isCard)
                      const Text(
                          'Geser / cubit kartu untuk posisi dan ukuran',
                          style:
                              TextStyle(fontSize: 12, color: Colors.white54)),
                    const SizedBox(height: 4),
                    Row(children: [
                      Expanded(
                          child: FilledButton.icon(
                              onPressed: busy ? null : _render,
                              icon: busy
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : const Icon(Icons.auto_awesome_rounded),
                              label: Text(busy
                                  ? 'Merender...'
                                  : 'Buat poster'))),
                    ]),
                    if (result != null) ...[
                      const SizedBox(height: 6),
                      Center(
                          child: Text(
                              resultIsVideo
                                  ? 'Video siap'
                                  : 'Poster siap',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.white54))),
                      if (!resultIsVideo)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                        maxHeight: 180),
                                    child: Image.memory(result!,
                                        fit: BoxFit.contain)))),
                      const SizedBox(height: 6),
                      Row(children: [
                        Expanded(
                            child: FilledButton.tonalIcon(
                                onPressed: busy ? null : _save,
                                icon: const Icon(Icons.download_rounded),
                                label: const Text('Simpan ke galeri'))),
                        const SizedBox(width: 10),
                        Expanded(
                            child: FilledButton.icon(
                                onPressed: busy ? null : _share,
                                icon: const Icon(Icons.ios_share_rounded),
                                label: const Text('Bagikan'))),
                      ]),
                    ],
                  ]),
            ),
          ),
        ]),
      ),
    );
  }
}
