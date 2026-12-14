// Tugas 2: komponen bersama chat — deteksi emoji-saja (gaya Telegram),
// gestur geser-ke-kiri untuk balas, bar balas, dan blok kutipan.
// Ukuran/label di konstanta bawah. Dipakai chat global & chat privat.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'emoji.dart' show EmojiParser, EmojiText;
import 'profile_style.dart' show ProfileStyle;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'stickers.dart' show StickerView;

// ==================== DETEKSI EMOJI-SAJO ====================
/// null = bukan emoji-saja; else jumlah emoji (1-3).
int? emojiOnlyCount(String body) {
  final t = body.trim();
  if (t.isEmpty) return null;
  final parts = EmojiParser.parse(t);
  var n = 0;
  var plain = false;
  for (final p in parts) {
    if (p.$1 == 'e') {
      n++;
    } else if (p.$2.trim().isNotEmpty) {
      plain = true;
    }
  }
  if (n >= 1 && n <= 3 && !plain) return n;
  // Fallback: emoji Unicode yang tidak ada di dataset (regional indicator,
  // simbol, dsb.) — hitung lewat rentang kode, bukan dataset.
  return _unicodeEmojiCount(t);
}

final RegExp _emojiSeqRe = RegExp(
    r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{2190}-\u{21FF}\u{2300}-\u{23FF}\u{FE0F}\u{200D}\u{20E3}\u{1F1E6}-\u{1F1FF}\u{2049}\u{203C}\u{2122}\u{2139}]',
    unicode: true);

int? _unicodeEmojiCount(String t) {
  final seqs = _emojiSeqRe.allMatches(t);
  if (seqs.isEmpty) return null;
  final rest = t.replaceAll(_emojiSeqRe, '').trim();
  if (rest.isNotEmpty) return null; // masih ada karakter lain
  final n = seqs.where((m) => m[0] != '\u{FE0F}' && m[0] != '\u{200D}' && m[0] != '\u{20E3}').length;
  return (n >= 1 && n <= 3) ? n : null;
}

/// Kutipan untuk bar balas / blok kutipan.
Map<String, dynamic> replyPreviewOf(Map m) {
  final type = '${m['type'] ?? 'text'}';
  final kind = type == 'sticker' ? 'sticker' : type == 'image' ? 'image' : 'text';
  final excerpt = kind == 'sticker' ? 'Stiker'
    : kind == 'image' ? 'Foto'
    : '${m['body'] ?? ''}'.replaceAll('\n', ' ').trim();
  return {'sender_name': '${m['sender_name'] ?? ''}', 'kind': kind,
    'excerpt': excerpt.length > 80 ? excerpt.substring(0, 80) : excerpt};
}

// ==================== GESTUR GESER-KE-KIRI ====================
class SwipeReply extends StatefulWidget {
  final Widget child;
  final VoidCallback onReply;
  final bool enabled;
  const SwipeReply({super.key, required this.child, required this.onReply, this.enabled = true});
  @override State<SwipeReply> createState() => _SwipeReplyState();
}

class _SwipeReplyState extends State<SwipeReply> {
  double _dx = 0;
  bool _buzzed = false;

  static const double _max = ReplyStyle.dragMax;   // geser maksimal
  static const double _thr = ReplyStyle.dragThr;   // ambang aktif

  @override
  Widget build(BuildContext c) {
    // Simetris: bubble sendiri (kanan) digeser ke kiri, bubble orang lain
    // (kiri) digeser ke kanan — dua-duanya memicu mode reply.
    final mag = _dx.abs();
    final p = (mag / _max).clamp(0.0, 1.0);
    final toLeft = _dx < 0;
    return Stack(children: [
      // Lingkaran ikon reply di sisi arah geser, membesar & jelas seiring geser
      Positioned(right: toLeft ? 12 : null, left: toLeft ? null : 12,
        top: 0, bottom: 0, child: Center(
        child: Opacity(opacity: 0.15 + 0.85 * p, child: Transform.scale(
          scale: 0.6 + 0.4 * p,
          child: Container(width: 32, height: 32,
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.10), shape: BoxShape.circle),
            child: const Icon(PhosphorIconsRegular.arrowUUpLeft, size: 18, color: Colors.white)))))),
      GestureDetector(
        onHorizontalDragUpdate: widget.enabled ? (d) {
          setState(() {
            _dx = (_dx + d.delta.dx).clamp(-_max, _max);
            // makin berat di ujung
            if (mag > _thr && !_buzzed) { _buzzed = true; HapticFeedback.lightImpact(); }
            if (mag <= _thr) _buzzed = false;
          });
        } : null,
        onHorizontalDragEnd: widget.enabled ? (_) {
          final ok = _dx.abs() >= _thr;
          setState(() => _dx = 0);
          _buzzed = false;
          if (ok) widget.onReply();
        } : null,
        child: Transform.translate(offset: Offset(_dx, 0), child: widget.child),
      ),
    ]);
  }
}

// ==================== BAR BALAS ====================
class ReplyBar extends StatelessWidget {
  final Map preview; // replyPreviewOf(...)
  final VoidCallback onClose;
  const ReplyBar({super.key, required this.preview, required this.onClose});
  @override
  Widget build(BuildContext c) => Container(
    height: ReplyStyle.barH,
    margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(color: Colors.white.withOpacity(0.07),
      borderRadius: BorderRadius.circular(12)),
    child: Row(children: [
      // Garis aksen berwarna di kiri kotak preview (pola WA/TG)
      Container(width: 4, height: 34,
        decoration: BoxDecoration(color: replyAccent(preview),
          borderRadius: BorderRadius.circular(2))),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('Membalas ${preview['sender_name'] ?? ''}',
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
        // Kutipan stiker: tampil thumbnail kecil pengganti cuplikan teks
        '${preview['sticker'] ?? ''}'.isNotEmpty
          ? StickerView('${preview['sticker']}', 26)
          : EmojiText('${preview['excerpt'] ?? ''}', style: TextStyle(
              color: Colors.white.withOpacity(0.5), fontSize: 12),
              emojiSize: 13),
      ])),
      IconButton(icon: const Icon(PhosphorIconsRegular.x, size: 20, color: Colors.white54),
        onPressed: onClose),
    ]));
}

// ==================== BLOK KUTIPAN DI BUBBLE ====================
class QuoteBlock extends StatelessWidget {
  final Map preview; // reply_preview dari server / lokal
  final VoidCallback onTap;
  final Color fg;
  const QuoteBlock({super.key, required this.preview, required this.onTap, required this.fg});
  @override
  Widget build(BuildContext c) => GestureDetector(
    onTap: onTap,
    child: Container(margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        // Garis aksen berwarna di kiri quote (pola WA/TG)
        Container(width: 4, height: 28,
          decoration: BoxDecoration(color: replyAccent(preview),
            borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${preview['sender_name'] ?? ''}', maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
          // Kutipan stiker: thumbnail kecil pengganti cuplikan teks
          '${preview['sticker'] ?? ''}'.isNotEmpty
            ? StickerView('${preview['sticker']}', 26)
            : EmojiText('${preview['excerpt'] ?? ''}', style: TextStyle(
                color: fg.withOpacity(0.65), fontSize: 12), emojiSize: 13),
        ])),
      ])));
}

// Palet aksen reply (warna terang yang kontras di tema gelap).
const List<Color> kReplyAccents = [
  Color(0xFFFF9F43), // oranye
  Color(0xFFFFD166), // amber
  Color(0xFF06D6A0), // mint
  Color(0xFF4CC9F0), // langit
  Color(0xFFB388FF), // ungu
  Color(0xFFFF6FA5), // pink
  Color(0xFFC0EB6A), // lime
];

/// Warna aksen untuk kotak kutipan — "acak" tapi stabil per kutipan
/// (hash sender_name+excerpt), tidak berubah saat widget rebuild.
Color replyAccent(Map preview) {
  final seed = '${preview['sender_name'] ?? ''}|${preview['excerpt'] ?? ''}';
  var h = 0;
  for (final cu in seed.codeUnits) { h = (h * 31 + cu) & 0x7FFFFFFF; }
  return kReplyAccents[h % kReplyAccents.length];
}

// Konstanta gaya reply (setel di sini)
class ReplyStyle {
  static const double dragMax = 72;   // geser maksimal
  static const double dragThr = 56;   // ambang aktif
  static const double barH = 48;      // tinggi bar balas
  static const double bigEmoji1 = 88; // 1 emoji
  static const double bigEmojiN = 40; // 2-3 emoji per item
  static const double bigEmojiGap = 4;
  static const double stickerBig = 160;
  static const double pillPadH = 8, pillPadV = 2;
  static const double pillFont = 11;
}

// Pill waktu (untuk pesan tanpa bubble)
class TimePill extends StatelessWidget {
  final String time; final bool mine;
  const TimePill({super.key, required this.time, required this.mine});
  @override
  Widget build(BuildContext c) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(margin: const EdgeInsets.only(top: 3),
      padding: EdgeInsets.symmetric(horizontal: ReplyStyle.pillPadH, vertical: ReplyStyle.pillPadV),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.45),
        borderRadius: BorderRadius.circular(99)),
      child: Text(time, style: const TextStyle(color: Colors.white,
        fontSize: ReplyStyle.pillFont))));
}
