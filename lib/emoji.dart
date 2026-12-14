// Tugas 2: emoji gaya Apple dirender sebagai GAMBAR (Android tak punya font
// emoji Apple). Sumber gambar: assets/emoji/<kode>.png (emoji-datasource-apple
// 15.1.2, Unicode 15.1, diunduh oleh tool/fetch_emoji.py di GitHub Actions).
// Ganti set: ubah EmojiSet.assetDir + regenerate lib/emoji_data.dart.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'emoji_data.dart';
import 'main.dart' show store;
import 'stickers.dart' show kStickerCats;
import 'package:phosphor_flutter/phosphor_flutter.dart';

class EmojiSet {
  /// Folder aset gambar emoji (bisa diganti tanpa menyentuh kode lain).
  static const String assetDir = 'assets/emoji';
  /// Resolusi file di disk (px) — dipakai untuk cacheWidth agar hemat RAM.
  static const int filePx = 32;
  /// Cakupan versi Unicode.
  static const String unicodeVersion = '15.1';
  /// Label kategori (urutan = urutan tab).
  static const List<String> categories = [
    'Smileys & Emotion', 'People & Body', 'Animals & Nature', 'Food & Drink',
    'Travel & Places', 'Activities', 'Objects', 'Symbols', 'Flags',
  ];
  static final Map<int, List<Map<String, dynamic>>> byCat = (() {
    final m = <int, List<Map<String, dynamic>>>{};
    for (final e in emojiData) { (m[e['c']] ??= []).add(e); }
    return m;
  })();
  static final Set<String> knownCodes = {for (final e in emojiData) e['u'] as String};
  static Map<String, dynamic>? entryOf(String code) {
    for (final e in emojiData) { if (e['u'] == code) return e; }
    return null;
  }
  static String img(String code) => '$assetDir/$code.png';
}

/// Widget teks dengan emoji gaya Apple sebagai gambar inline.
/// Urutan ZWJ, warna kulit, bendera, keycap, VS16 dipertahankan utuh.
class EmojiText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final double? emojiSize;
  const EmojiText(this.text, {super.key, this.style, this.emojiSize});
  @override
  Widget build(BuildContext context) => RichText(
    text: TextSpan(children: EmojiParser.spans(text,
      base: style ?? DefaultTextStyle.of(context).style, emojiSize: emojiSize)));
}

class EmojiParser {
  static const _vs = 0xFE0F, _zwj = 0x200D;
  static const _skinLo = 0x1F3FB, _skinHi = 0x1F3FF;

  static bool _isBase(int cp) =>
    (cp >= 0x1F000) ||
    (cp >= 0x2600 && cp <= 0x27BF) ||
    (cp >= 0x2B00 && cp <= 0x2BFF) ||
    (cp >= 0x2190 && cp <= 0x21FF) ||
    (cp >= 0x23E9 && cp <= 0x23FA) ||
    (cp >= 0x25AA && cp <= 0x25FE) ||
    cp == 0x00A9 || cp == 0x00AE || cp == 0x203C || cp == 0x2049 ||
    cp == 0x2122 || cp == 0x2139 || cp == 0x231A || cp == 0x231B ||
    cp == 0x2328 || cp == 0x23CF || cp == 0x24C2 || cp == 0x2934 ||
    cp == 0x2935 || cp == 0x3030 || cp == 0x303D || cp == 0x3297 || cp == 0x3299;

  static String _hex(int cp) => cp.toRadixString(16).padLeft(4, '0');

  /// Ubah daftar code point jadi kode file emoji (mis. '1f469-1f3fb-200d-2764-fe0f-200d-1f469').
  static String? _known(List<int> cps) {
    if (cps.isEmpty) return null;
    final full = cps.map(_hex).join('-');
    if (EmojiSet.knownCodes.contains(full)) return full;
    // coba buang komponen belakang (skin / FE0F / ZWJ sisa)
    for (var n = cps.length - 1; n >= 1; n--) {
      final c = cps.sublist(0, n).map(_hex).join('-');
      if (EmojiSet.knownCodes.contains(c)) return c;
    }
    return null;
  }

  /// Pecah teks jadi potongan ('t:teks' / 'e:kode-file').
  static List<(String, String)> parse(String text) {
    final out = <(String, String)>[];
    final cps = text.runes.toList();
    var buf = StringBuffer();
    var i = 0;
    void flush() { if (buf.isNotEmpty) { out.add(('t', buf.toString())); buf = StringBuffer(); } }
    while (i < cps.length) {
      final cp = cps[i];
      // keycap: 0-9 # * (+FE0F) + 20E3
      if ((cp >= 0x30 && cp <= 0x39) || cp == 0x23 || cp == 0x2A) {
        if (i + 2 < cps.length && cps[i + 1] == _vs && cps[i + 2] == 0x20E3) {
          final code = _known([cp, _vs, 0x20E3]);
          if (code != null) { flush(); out.add(('e', code)); i += 3; continue; }
        }
        if (i + 1 < cps.length && cps[i + 1] == 0x20E3) {
          final code = _known([cp, 0x20E3]);
          if (code != null) { flush(); out.add(('e', code)); i += 2; continue; }
        }
      }
      // bendera: sepasang regional indicator
      if (cp >= 0x1F1E6 && cp <= 0x1F1FF && i + 1 < cps.length &&
          cps[i + 1] >= 0x1F1E6 && cps[i + 1] <= 0x1F1FF) {
        final code = _known([cp, cps[i + 1]]);
        if (code != null) { flush(); out.add(('e', code)); i += 2; continue; }
      }
      // sekuens emoji umum: base (+FE0F|skin)* (ZWJ (+FE0F) base (+FE0F|skin)*)*
      if (_isBase(cp)) {
        final seq = <int>[cp];
        var j = i + 1;
        while (j < cps.length && (cps[j] == _vs || (cps[j] >= _skinLo && cps[j] <= _skinHi))) {
          seq.add(cps[j]); j++;
        }
        while (j + 1 < cps.length && cps[j] == _zwj && _isBase(cps[j + 1])) {
          seq.add(cps[j]); j++;
          if (cps[j] == _vs && j + 1 < cps.length && _isBase(cps[j + 1])) { seq.add(cps[j]); j++; }
          seq.add(cps[j]); j++;
          while (j < cps.length && (cps[j] == _vs || (cps[j] >= _skinLo && cps[j] <= _skinHi))) {
            seq.add(cps[j]); j++;
          }
        }
        final code = _known(seq);
        if (code != null) { flush(); out.add(('e', code)); i = j; continue; }
        // coba base + FE0F saja (teks-style emoji)
        if (cps.length > i + 1 && cps[i + 1] == _vs) {
          final c2 = _known([cp, _vs]);
          if (c2 != null) { flush(); out.add(('e', c2)); i += 2; continue; }
        }
        // bukan emoji yang dikenal: keluarkan apa adanya sebagai teks
        for (var k = i; k < j; k++) { buf.writeCharCode(cps[k]); }
        i = j;
        continue;
      }
      // teks biasa
      buf.writeCharCode(cp);
      i++;
    }
    flush();
    return out;
  }

  /// Versi publik dari parse() untuk pemakaian luar (mis. baris emoji besar).
  static List<(String, String)> partsOf(String text) => parse(text);

  static List<InlineSpan> spans(String text, {TextStyle? base, double? emojiSize}) {
    final parts = parse(text);
    if (!parts.any((p) => p.$1 == 'e')) return [TextSpan(text: text, style: base)];
    final fs = (emojiSize ?? (base?.fontSize ?? 14)) * 1.28;
    return [for (final p in parts)
      p.$1 == 'e'
        ? WidgetSpan(alignment: PlaceholderAlignment.middle, child: Image.asset(
            EmojiSet.img(p.$2), width: fs, height: fs, cacheWidth: EmojiSet.filePx,
            filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink()))
        : TextSpan(text: p.$2, style: base)];
  }
}

// ==================== RIWAYAT (lokal per akun, secure storage) ====================
const _kEmoji = 'emoji_recent';
const _kSticker = 'sticker_recent';
const _kSkins = 'emoji_skins';

Future<List<String>> recentEmojis() async {
  try {
    final s = await store.read(key: _kEmoji);
    final l = (s == null || s.isEmpty) ? <String>[] : List<String>.from(jsonDecode(s));
    return l.where(EmojiSet.knownCodes.contains).take(32).toList(); // buang emoji yang tak ada di set
  } catch (_) { return []; }
}

Future<void> rememberEmoji(String code) async {
  try {
    final l = await recentEmojis()..remove(code);
    l.insert(0, code);
    await store.write(key: _kEmoji, value: jsonEncode(l.take(32).toList()));
  } catch (_) {}
}

Future<List<String>> recentStickers() async {
  try {
    final s = await store.read(key: _kSticker);
    final l = (s == null || s.isEmpty) ? <String>[] : List<String>.from(jsonDecode(s));
    // stiker bawaan (id) + stiker pack (URL) + stiker pribadi (file:)
    return l.where((id) => id.startsWith('http') || id.startsWith('file:') ||
        kStickerCats.values.expand((x) => x).contains(id)).take(20).toList();
  } catch (_) { return []; }
}

Future<void> rememberSticker(String id) async {
  try {
    final l = await recentStickers()..remove(id);
    l.insert(0, id);
    await store.write(key: _kSticker, value: jsonEncode(l.take(20).toList()));
  } catch (_) {}
}

Future<void> clearEmojiHistory() async { try { await store.delete(key: _kEmoji); } catch (_) {} }
Future<void> clearStickerHistory() async { try { await store.delete(key: _kSticker); } catch (_) {} }

/// Pilihan warna kulit diingat per emoji dasar.
Future<String> preferredSkin(String base) async {
  try {
    final s = await store.read(key: _kSkins);
    if (s == null) return base;
    return (jsonDecode(s) as Map)[base] as String? ?? base;
  } catch (_) { return base; }
}

Future<void> rememberSkin(String base, String code) async {
  try {
    final s = await store.read(key: _kSkins);
    final m = s == null ? <String, dynamic>{} : Map<String, dynamic>.from(jsonDecode(s));
    m[base] = code;
    await store.write(key: _kSkins, value: jsonEncode(m));
  } catch (_) {}
}

// ==================== PICKER ====================
/// Icon Material per kategori (bukan emoji), urutan = EmojiSet.categories.
const List<IconData> emojiCatIcons = [
  PhosphorIconsRegular.smiley, PhosphorIconsRegular.smiley, PhosphorIconsRegular.pawPrint, Icons.restaurant,
  PhosphorIconsRegular.car, PhosphorIconsRegular.soccerBall, PhosphorIconsRegular.lightbulb,
  PhosphorIconsRegular.tag, PhosphorIconsRegular.flag,
];

/// Ubah kode file emoji ('1f600') jadi karakter unicode asli ('\u{1F600}') agar
/// bisa dimasukkan ke kolom ketik; bubble me-render ulang lewat EmojiParser.
String emojiStr(String code) => String.fromCharCodes(
  code.split('-').map((h) => int.parse(h, radix: 16)));

/// Buka emoji picker gaya iPhone. Mengembalikan kode file emoji yang dipilih (null bila ditutup).
Future<String?> showEmojiPicker(BuildContext c, void Function(String code) onPick) async {
  final code = await showModalBottomSheet<String>(
    context: c, isScrollControlled: true, backgroundColor: Colors.transparent,
    builder: (_) => const EmojiPickerSheet());
  if (code != null) onPick(code);
  return code;
}

class EmojiPickerSheet extends StatefulWidget {
  const EmojiPickerSheet({super.key});
  @override State<EmojiPickerSheet> createState() => _EmojiPickerSheetState();
}

class _EmojiPickerSheetState extends State<EmojiPickerSheet> {
  List<String> recent = [];
  String query = '';
  int cat = 0; // 0 = Terbaru (history), 1..9 = kategori
  final _ctrl = TextEditingController();

  @override void initState() { super.initState(); recentEmojis().then((v) { if (mounted) setState(() => recent = v); }); }

  List<Map<String, dynamic>> get _items {
    if (query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      return emojiData.where((e) =>
        e['n'].contains(q) || (e['s'] as String).contains(q)).toList();
    }
    if (cat == 0) {
      return [for (final c in recent) if (EmojiSet.entryOf(c) != null) EmojiSet.entryOf(c)!];
    }
    return EmojiSet.byCat[cat - 1] ?? const [];
  }

  Future<void> _pick(Map<String, dynamic> e) async {
    final base = e['k'] == null ? null : (e['u'] as String);
    var code = e['u'] as String;
    if (base != null) code = await preferredSkin(base);
    rememberEmoji(code);
    HapticFeedback.selectionClick();
    if (mounted) Navigator.pop(context, code);
  }

  Future<void> _longPress(Map<String, dynamic> e) async {
    final skins = (e['k'] as List?)?.cast<String>();
    if (skins == null || skins.isEmpty) return;
    final base = e['u'] as String;
    final picks = [base, ...skins.where((s) => s != base)];
    final sel = await showModalBottomSheet<String>(context: context,
      backgroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: Column(
        mainAxisSize: MainAxisSize.min, children: [
          Text('Pilih warna kulit', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final s in picks) GestureDetector(
              onTap: () => Navigator.pop(context, s),
              child: Image.asset(EmojiSet.img(s), width: 40, height: 40, cacheWidth: EmojiSet.filePx)),
          ]),
        ]))));
    if (sel != null && mounted) {
      await rememberSkin(base, sel);
      rememberEmoji(sel);
      Navigator.pop(context, sel);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Container(height: MediaQuery.of(context).size.height * 0.55,
      decoration: const BoxDecoration(color: Color(0xFF141414),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      child: Column(children: [
        // pencarian
        Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 6), child: TextField(
          controller: _ctrl,
          onChanged: (v) => setState(() => query = v),
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(hintText: 'Cari emoji...', hintStyle: TextStyle(color: Colors.white.withOpacity(0.35)),
            prefixIcon: const Icon(PhosphorIconsRegular.magnifyingGlass, color: Colors.white38, size: 20),
            suffixIcon: query.isEmpty ? null : IconButton(
              icon: const Icon(PhosphorIconsRegular.x, size: 18, color: Colors.white54),
              onPressed: () { _ctrl.clear(); setState(() => query = ''); }),
            isDense: true, filled: true, fillColor: Colors.white.withOpacity(0.06),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
        ),
        // tab kategori (ikon Material)
        SizedBox(height: 40, child: Row(children: [
          const SizedBox(width: 4),
          _tab(0, PhosphorIconsRegular.clockCounterClockwise),
          for (var i = 0; i < EmojiSet.categories.length; i++) _tab(i + 1, emojiCatIcons[i]),
          const Spacer(),
          IconButton(icon: const Icon(PhosphorIconsRegular.trash, size: 18, color: Colors.white38),
            tooltip: 'Hapus riwayat',
            onPressed: () async {
              final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
                backgroundColor: Colors.black,
                title: const Text('Hapus riwayat emoji?', style: TextStyle(color: Colors.white)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(_, false), child: const Text('Batal')),
                  TextButton(onPressed: () => Navigator.pop(_, true), child: const Text('Hapus')),
                ]));
              if (ok == true) { await clearEmojiHistory(); recentEmojis().then((v) { if (mounted) setState(() => recent = v); }); }
            }),
          const SizedBox(width: 4),
        ])),
        // header nama kategori
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), child: Align(
          alignment: Alignment.centerLeft,
          child: Text(query.trim().isNotEmpty ? 'Hasil' : (cat == 0 ? 'Terbaru' : EmojiSet.categories[cat - 1]),
            style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 12, fontWeight: FontWeight.w700)))),
        // grid
        Expanded(child: items.isEmpty
          ? Center(child: Text(cat == 0 && query.isEmpty ? 'Belum ada emoji dipakai'
              : 'Tidak ditemukan', style: TextStyle(color: Colors.white.withOpacity(0.35))))
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8, mainAxisSpacing: 2, crossAxisSpacing: 2),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final e = items[i];
                return GestureDetector(
                  onTap: () => _pick(e),
                  onLongPress: () => _longPress(e),
                  child: Center(child: Image.asset(EmojiSet.img(e['u'] as String),
                    width: 30, height: 30, cacheWidth: EmojiSet.filePx,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink())));
              })),
      ]));
  }

  Widget _tab(int i, IconData icon) => GestureDetector(
    onTap: () => setState(() { cat = i; query = ''; _ctrl.clear(); }),
    child: Container(width: 34, height: 34, margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: cat == i ? Colors.white.withOpacity(0.12) : Colors.transparent,
        borderRadius: BorderRadius.circular(8)),
      child: Icon(icon, size: 19, color: cat == i ? Colors.white : Colors.white.withOpacity(0.4))));
}
