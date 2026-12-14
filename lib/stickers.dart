import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'crop_page.dart';
import 'package:lottie/lottie.dart';
import 'emoji.dart' show recentStickers, clearStickerHistory, rememberSticker;
import 'main.dart' show apiUrl, token, getJ, store;
import 'package:phosphor_flutter/phosphor_flutter.dart';

const kStickerCats = <String, List<String>>{
  'Musik': ['headphone', 'vinyl', 'note', 'eq', 'mic'],
  'Suasana': ['sun', 'moon', 'star', 'cloud', 'flame', 'heart'],
  'Kata': ['oke', 'mantap', 'gass', 'siap', 'santuy', 'wkwk'],
};

class StickerView extends StatelessWidget {
  final String id;
  final double size;
  const StickerView(this.id, this.size, {super.key});
  @override
  Widget build(BuildContext context) {
    // stiker bawaan pack Telegram: id berupa URL file (webp/tgs)
    if (id.startsWith('file:')) return Image.file(File(id.substring(5)),
        width: size, height: size, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    if (id.startsWith('http')) return _NetworkSticker(id, size);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _StickerPainter(id)),
    );
  }
}

/// Stiker bawaan: gambar dari URL; .tgs (Lottie gzip) didekompres lalu
/// dirender Lottie — hanya berjalan saat terlihat (Visibility + autoplay).
class _NetworkSticker extends StatefulWidget {
  final String url; final double size;
  const _NetworkSticker(this.url, this.size);
  @override State<_NetworkSticker> createState() => _NetworkStickerState();
}

class _NetworkStickerState extends State<_NetworkSticker> {
  Uint8List? _bytes; bool _err = false;
  @override void initState() { super.initState(); if (widget.url.endsWith('.tgs')) _load(); }
  Future<void> _load() async {
    try {
      final r = await http.get(Uri.parse(widget.url));
      if (r.statusCode == 200) {
        Uint8List raw = r.bodyBytes;
        try { raw = Uint8List.fromList(gzip.decode(raw)); } catch (_) {}
        if (mounted) setState(() => _bytes = raw);
      } else if (mounted) setState(() => _err = true);
    } catch (_) { if (mounted) setState(() => _err = true); }
  }
  @override
  Widget build(BuildContext context) {
    if (widget.url.endsWith('.tgs')) {
      if (_err) return SizedBox(width: widget.size, height: widget.size);
      if (_bytes == null) return SizedBox(width: widget.size, height: widget.size);
      return SizedBox(width: widget.size, height: widget.size,
        child: Visibility(visible: true, child: Lottie.memory(_bytes!, fit: BoxFit.contain)));
    }
    return Image.network(widget.url, width: widget.size, height: widget.size,
      fit: BoxFit.contain, filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => SizedBox(width: widget.size, height: widget.size));
  }
}

Future<String?> pickSticker(BuildContext c) {
  return showModalBottomSheet<String>(context: c, isScrollControlled: true,
    backgroundColor: Colors.transparent, builder: (_) => const _StickerSheet());
}

class _StickerSheet extends StatefulWidget {
  const _StickerSheet();
  @override
  State<_StickerSheet> createState() => _StickerSheetState();
}

class _StickerSheetState extends State<_StickerSheet> {
  String cat = 'Terbaru';
  List<String> recent = [];
  bool _exp = false; // panel diperbesar (swipe atas) / normal (swipe bawah)
  List<String> mine = []; // stiker pribadi (path file lokal)

  Future<void> loadMine() async {
    try {
      final s0 = await store.read(key: 'user_stickers');
      if (mounted) setState(() => mine = (s0 == null || s0.isEmpty) ? [] : List<String>.from(jsonDecode(s0)));
    } catch (_) {}
  }

  /// Pilih gambar dari galeri -> crop 1:1 -> simpan sebagai stiker pribadi
  /// (disimpan lokal di perangkat; tidak ada API penyimpanan stiker server).
  Future<void> createFromGallery() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null || !mounted) return;
    final raw = await x.readAsBytes();
    if (!mounted) return;
    final b = await cropImage(context, raw, ratio: 1, outWidth: 512);
    if (b == null || !mounted) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/user_sticker_${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(b);
      final l = [...mine, 'file:${f.path}'];
      await store.write(key: 'user_stickers', value: jsonEncode(l));
      if (mounted) setState(() { mine = l; cat = 'Buatanku'; packSel = null; });
    } catch (_) {}
  }
  List packs = [];          // pack bawaan dari backend (dicache selama sesi)
  String? packSel;          // id pack aktif (null = tab biasa)
  final Map<String, Future<List>> packItemFutures = {}; // cache future per pack

  Future<void> loadPacks() async {
    try {
      final x = await getJ('/stickers/packs');
      if (mounted && x is List) setState(() => packs = x);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    recentStickers().then((v) { if (mounted) setState(() => recent = v); });
    loadPacks(); loadMine();
  }

  Future<List> _loadItems(String packId) async {
    try { final x = await getJ('/stickers/packs/$packId/items'); return x is List ? x : []; }
    catch (_) { return []; }
  }

  @override
  Widget build(BuildContext context) {
    final ids = cat == 'Terbaru' ? recent
        : cat == 'Buatanku' ? mine : (kStickerCats[cat] ?? const <String>[]);
    final mqH = MediaQuery.of(context).size.height;
    return SafeArea(
      child: GestureDetector(
        // Swipe atas = panel melebar smooth ke ~85% layar; swipe bawah = kembali 340dp
        onVerticalDragEnd: (d) {
          final v = d.velocity.pixelsPerSecond.dy;
          if (v < -300 && !_exp) setState(() => _exp = true);
          else if (v > 300 && _exp) setState(() => _exp = false);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          height: _exp ? mqH * 0.85 : 340,
          decoration: const BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          child: Column(children: [
            // Handle geser 36x4dp — juga ketuk untuk expand/collapse
            GestureDetector(onTap: () => setState(() => _exp = !_exp),
              behavior: HitTestBehavior.opaque,
              child: Container(width: double.infinity, color: Colors.transparent,
                padding: const EdgeInsets.only(top: 10, bottom: 4),
                child: Center(child: Container(width: 36, height: 4,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2)))))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(children: [
              // Tombol buat stiker dari galeri (pojok kiri atas)
              IconButton(tooltip: 'Buat stiker', onPressed: createFromGallery,
                icon: const Icon(PhosphorIconsRegular.images, size: 20, color: Colors.white)),
              ChoiceChip(
                label: const Text('Terbaru'),
                selected: cat == 'Terbaru',
                onSelected: (_) async {
                  final v = await recentStickers();
                  if (mounted) setState(() { cat = 'Terbaru'; recent = v; });
                },
              ),
              ChoiceChip(label: const Text('Buatanku'), selected: cat == 'Buatanku',
                onSelected: (_) => setState(() { cat = 'Buatanku'; packSel = null; })),
              for (final k in kStickerCats.keys)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(k),
                    selected: cat == k,
                    onSelected: (_) => setState(() => cat = k),
                  ),
                ),
              const Spacer(),
              if (cat == 'Terbaru')
                IconButton(icon: const Icon(PhosphorIconsRegular.trash, size: 18),
                  tooltip: 'Hapus riwayat',
                  onPressed: () async {
                    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
                      backgroundColor: Colors.black,
                      title: const Text('Hapus riwayat stiker?', style: TextStyle(color: Colors.white)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(_, false), child: const Text('Batal')),
                        TextButton(onPressed: () => Navigator.pop(_, true), child: const Text('Hapus')),
                      ]));
                    if (ok == true) { await clearStickerHistory(); if (context.mounted) Navigator.pop(context); }
                  }),
            ]),
          ),
          // Baris pack bawaan (urutan: Terbaru, Buatanku di atas, lalu pack)
          if (packs.isNotEmpty)
            SizedBox(height: 44, child: ListView(scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final p in packs)
                  GestureDetector(onTap: () => setState(() { packSel = packSel == p['id'] ? null : p['id']; }),
                    child: Container(width: 40, height: 40, margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: packSel == p['id'] ? Colors.white : Colors.white.withOpacity(0.15), width: 2)),
                      padding: const EdgeInsets.all(3),
                      child: '${p['thumb'] ?? ''}'.isNotEmpty
                        ? Image.network('${p['thumb']}', width: 28, height: 28, fit: BoxFit.contain)
                        : const Icon(PhosphorIconsRegular.puzzlePiece, size: 28, color: Colors.white38))),
              ])),
          Expanded(
            child: packSel != null
              ? FutureBuilder<List>(
                  future: packItemFutures.putIfAbsent(packSel!, () => _loadItems(packSel!)),
                  builder: (_, sn) {
                    final l = sn.data ?? [];
                    if (sn.connectionState != ConnectionState.done) {
                      return const Center(child: SizedBox(width: 24, height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)));
                    }
                    if (l.isEmpty) return const Center(child: Text('Pack kosong',
                      style: TextStyle(color: Colors.white38)));
                    return GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4, mainAxisSpacing: 8, crossAxisSpacing: 8),
                      itemCount: l.length,
                      itemBuilder: (_, i) => GestureDetector(
                        onTap: () { rememberSticker('${l[i]['url']}'); Navigator.pop(context, '${l[i]['url']}'); },
                        child: StickerView('${l[i]['url']}', 68)));
                  })
              : ids.isEmpty
              ? Center(child: Text(cat == 'Terbaru' ? 'Belum ada stiker dikirim'
                  : '', style: const TextStyle(color: Colors.white38)))
              : GridView.count(
              crossAxisCount: 4,
              padding: const EdgeInsets.all(12),
              children: [
                for (final id in ids)
                  GestureDetector(
                    onTap: () { rememberSticker(id); Navigator.pop(context, id); },
                    child: Padding(padding: const EdgeInsets.all(6), child: StickerView(id, 64)),
                  ),
              ],
            ),
          ),
        ],
        ),
        ),
      ),
    );
  }
}

class _StickerPainter extends CustomPainter {
  final String id;
  _StickerPainter(this.id);

  static const _cols = <String, List<Color>>{
    'headphone': [Color(0xFF8E5CFF), Color(0xFF4A6BFF)],
    'vinyl': [Color(0xFF2B2D42), Color(0xFF5C5F7A)],
    'note': [Color(0xFFFF6FA5), Color(0xFFFF9A5C)],
    'eq': [Color(0xFF00C6A7), Color(0xFF1E88E5)],
    'mic': [Color(0xFFFF5C5C), Color(0xFFFF8F5C)],
    'sun': [Color(0xFFFFB300), Color(0xFFFF7043)],
    'moon': [Color(0xFF3F51B5), Color(0xFF1A237E)],
    'star': [Color(0xFFFFCA28), Color(0xFFFB8C00)],
    'cloud': [Color(0xFF64B5F6), Color(0xFF1976D2)],
    'flame': [Color(0xFFFF5252), Color(0xFFD32F2F)],
    'heart': [Color(0xFFFF4D8D), Color(0xFFD81B60)],
    'oke': [Color(0xFF43A047), Color(0xFF1B5E20)],
    'mantap': [Color(0xFFFF7043), Color(0xFFD84315)],
    'gass': [Color(0xFFE53935), Color(0xFFFF8F00)],
    'siap': [Color(0xFF1E88E5), Color(0xFF3949AB)],
    'santuy': [Color(0xFF26A69A), Color(0xFF00796B)],
    'wkwk': [Color(0xFFAB47BC), Color(0xFF6A1B9A)],
  };

  static const _txt = <String, String>{
    'oke': 'OKE', 'mantap': 'MANTAP', 'gass': 'GASS',
    'siap': 'SIAP', 'santuy': 'SANTUY', 'wkwk': 'WKWK',
  };

  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    canvas.scale(s.width / 100, s.height / 100);
    final cols = _cols[id] ?? const [Color(0xFF777777), Color(0xFF555555)];
    final grad = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: cols,
    ).createShader(const Rect.fromLTWH(0, 0, 100, 100));
    final white = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    Paint line(double w) => Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final t = _txt[id];
    if (t != null) {
      final r = RRect.fromRectAndRadius(const Rect.fromLTWH(4, 24, 92, 52), const Radius.circular(18));
      canvas.drawRRect(r, Paint()..shader = grad);
      canvas.drawRRect(
          r.deflate(3),
          Paint()
            ..color = Colors.white.withOpacity(0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
      final fs = (58 / (t.length * 0.64)).clamp(14.0, 30.0).toDouble();
      final tp = TextPainter(
        text: TextSpan(
            text: t,
            style: TextStyle(color: Colors.white, fontSize: fs, fontWeight: FontWeight.w900, letterSpacing: 1)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((100 - tp.width) / 2, (100 - tp.height) / 2));
      canvas.restore();
      return;
    }

    canvas.drawCircle(const Offset(50, 50), 46, Paint()..shader = grad);
    canvas.drawCircle(
        const Offset(50, 50),
        43,
        Paint()
          ..color = Colors.white.withOpacity(0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);

    switch (id) {
      case 'headphone':
        {
          canvas.drawArc(Rect.fromCircle(center: const Offset(50, 54), radius: 22), math.pi, math.pi, false, line(6));
          canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(23, 52, 11, 22), const Radius.circular(5)), white);
          canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(66, 52, 11, 22), const Radius.circular(5)), white);
          break;
        }
      case 'vinyl':
        {
          canvas.drawCircle(const Offset(50, 50), 30, line(3));
          canvas.drawCircle(
              const Offset(50, 50),
              21,
              Paint()
                ..color = Colors.white.withOpacity(0.45)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2);
          canvas.drawCircle(const Offset(50, 50), 9, white);
          canvas.drawCircle(const Offset(50, 50), 2.5, Paint()..color = cols[0]);
          break;
        }
      case 'note':
        {
          canvas.drawOval(Rect.fromCenter(center: const Offset(40, 67), width: 20, height: 15), white);
          canvas.drawLine(const Offset(48, 66), const Offset(48, 28), line(5));
          final f = Path()
            ..moveTo(48, 28)
            ..cubicTo(60, 30, 68, 38, 64, 54);
          canvas.drawPath(f, line(5));
          break;
        }
      case 'eq':
        {
          final hs = [22.0, 40.0, 30.0, 48.0];
          for (int i = 0; i < 4; i++) {
            final x = 29.0 + i * 12;
            canvas.drawRRect(
                RRect.fromRectAndRadius(Rect.fromLTWH(x, 74 - hs[i], 8, hs[i]), const Radius.circular(4)), white);
          }
          break;
        }
      case 'mic':
        {
          canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(40, 22, 20, 34), const Radius.circular(10)), white);
          canvas.drawArc(Rect.fromCenter(center: const Offset(50, 50), width: 38, height: 38), 0, math.pi, false, line(4));
          canvas.drawLine(const Offset(50, 70), const Offset(50, 78), line(4));
          canvas.drawLine(const Offset(40, 78), const Offset(60, 78), line(4));
          break;
        }
      case 'sun':
        {
          canvas.drawCircle(const Offset(50, 50), 13, white);
          for (int i = 0; i < 8; i++) {
            final a = i * math.pi / 4;
            canvas.drawLine(
                Offset(50 + 22 * math.cos(a), 50 + 22 * math.sin(a)),
                Offset(50 + 31 * math.cos(a), 50 + 31 * math.sin(a)),
                line(5));
          }
          break;
        }
      case 'moon':
        {
          final m = Path.combine(
            PathOperation.difference,
            Path()..addOval(Rect.fromCircle(center: const Offset(48, 52), radius: 24)),
            Path()..addOval(Rect.fromCircle(center: const Offset(60, 44), radius: 20)),
          );
          canvas.drawPath(m, white);
          break;
        }
      case 'star':
        {
          final p = Path();
          for (int i = 0; i < 10; i++) {
            final r = i.isEven ? 27.0 : 11.5;
            final a = -math.pi / 2 + i * math.pi / 5;
            final x = 50 + r * math.cos(a);
            final y = 53 + r * math.sin(a);
            if (i == 0) {
              p.moveTo(x, y);
            } else {
              p.lineTo(x, y);
            }
          }
          p.close();
          canvas.drawPath(p, white);
          break;
        }
      case 'cloud':
        {
          canvas.drawCircle(const Offset(38, 56), 12, white);
          canvas.drawCircle(const Offset(52, 47), 16, white);
          canvas.drawCircle(const Offset(67, 57), 11, white);
          canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(28, 56, 50, 13), const Radius.circular(6)), white);
          break;
        }
      case 'flame':
        {
          final p = Path()
            ..moveTo(50, 20)
            ..cubicTo(60, 34, 74, 46, 69, 62)
            ..cubicTo(66, 76, 34, 76, 31, 62)
            ..cubicTo(29, 52, 37, 46, 42, 36)
            ..cubicTo(44, 44, 47, 46, 50, 48)
            ..cubicTo(51, 40, 49, 30, 50, 20)
            ..close();
          canvas.drawPath(p, white);
          canvas.drawOval(
              Rect.fromCenter(center: const Offset(50, 66), width: 16, height: 18),
              Paint()..color = const Color(0xFFFFD54F));
          break;
        }
      case 'heart':
        {
          final p = Path()
            ..moveTo(50, 74)
            ..cubicTo(22, 54, 26, 28, 44, 32)
            ..cubicTo(48, 33, 50, 36, 50, 38)
            ..cubicTo(50, 36, 52, 33, 56, 32)
            ..cubicTo(74, 28, 78, 54, 50, 74)
            ..close();
          canvas.drawPath(p, white);
          break;
        }
      default:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StickerPainter old) => old.id != id;
}
