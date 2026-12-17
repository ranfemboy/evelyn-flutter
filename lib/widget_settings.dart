// Settings widget home screen Android: musik (Minimal/Aesthetic) + anime + notifikasi.
// Semua preferensi persisten & langsung diterapkan ke widget (tanpa reinstall).
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'dart:io' show File;
import 'theme.dart';
import 'home_widgets.dart';
import 'anime_notify.dart';
import 'main.dart' show Glass, Backdrop;

const _fonts = ['pacifico', 'lobster', 'playfair', 'roboto'];
const _fontLabel = {
  'pacifico': 'Pacifico (kursif)',
  'lobster': 'Lobster (kursif)',
  'playfair': 'Playfair Display (serif)',
  'roboto': 'Roboto (normal)',
};
const _fontFamily = {
  'pacifico': 'Pacifico', 'lobster': 'Lobster',
  'playfair': 'PlayfairDisplay', 'roboto': 'RobotoWidget',
};
const _gradPresets = [
  ('Hijau ke hitam', Color(0xFF21A366), Color(0xFF0B0B0D)),
  ('Ungu ke biru', Color(0xFF7B2FBF), Color(0xFF1F4EDE)),
  ('Oranye ke merah', Color(0xFFFF7A29), Color(0xFFD42A2A)),
];

class WidgetSettingsPage extends StatefulWidget {
  const WidgetSettingsPage({super.key});
  @override State<WidgetSettingsPage> createState() => _WS();
}

class _WS extends State<WidgetSettingsPage> {
  String theme = 'minimal';
  bool autoCover = true;
  String titleTxt = 'stay tune';
  String subTxt = 'plastic love';
  String font = 'pacifico';
  bool iconHide = false;
  String bgMode = 'solid';
  Color bgColor = const Color(0xFFF7F7F8);
  Color gradA = const Color(0xFF21A366);
  Color gradB = const Color(0xFF0B0B0D);
  String? thumb, icon;
  final strips = List<String?>.filled(4, null);
  bool awEnabled = true;
  double awMax = 4;
  bool notifOn = true;
  bool notifAllowed = false;
  final picker = ImagePicker();

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    Future<String?> g(String k, [String? d]) async => (await widgetPref(k)) ?? d;
    final th = await g('mw_theme', 'minimal');
    final ac = await g('mw_auto_cover', '1');
    final tt = await g('mw_title_txt', 'stay tune');
    final st = await g('mw_sub_txt', 'plastic love');
    final fo = await g('mw_font', 'pacifico');
    final ih = await g('mw_icon_hide', '0');
    final bm = await g('mw_bg_mode', 'solid');
    final bc = await g('mw_bg_color', 'FFF7F7F8');
    final ga = await g('mw_grad_a', 'FF21A366');
    final gb = await g('mw_grad_b', 'FF0B0B0D');
    final thImg = await g('mw_thumb');
    final icImg = await g('mw_icon_path');
    final s0 = await g('mw_strip0');
    final s1 = await g('mw_strip1');
    final s2 = await g('mw_strip2');
    final s3 = await g('mw_strip3');
    final awe = await g('aw_enabled', '1');
    final awm = await g('aw_max', '4');
    final ne = await g('notif_enabled', '1');
    if (!mounted) return;
    setState(() {
      theme = th!;
      autoCover = (ac == '1');
      titleTxt = tt!;
      subTxt = st!;
      font = fo!;
      iconHide = (ih == '1');
      bgMode = bm!;
      bgColor = Color(int.parse(bc!, radix: 16));
      gradA = Color(int.parse(ga!, radix: 16));
      gradB = Color(int.parse(gb!, radix: 16));
      thumb = thImg;
      icon = icImg;
      strips[0] = s0; strips[1] = s1; strips[2] = s2; strips[3] = s3;
      awEnabled = (awe == '1');
      awMax = double.tryParse(awm ?? '4') ?? 4;
      notifOn = (ne == '1');
    });
    notifAllowed = await AnimeNotify.hasPermission();
    if (mounted) setState(() {});
  }

  Future<void> _save(String key, Object? v) async {
    await setWidgetPref(key, v);
    if (key.startsWith('mw_')) await refreshMusicWidget();
    if (key.startsWith('aw_')) await refreshAnimeWidget();
  }

  Future<void> _pick(String key, {int? strip}) async {
    try {
      final x = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      final path = await persistPickedImage(x?.path);
      if (path == null) return;
      await setWidgetPref(key, path);
      if (key.startsWith('mw_')) await refreshMusicWidget();
      if (key.startsWith('aw_')) await refreshAnimeWidget();
      setState(() {
        if (strip != null) strips[strip] = path;
        else if (key == 'mw_thumb') thumb = path;
        else if (key == 'mw_icon_path') icon = path;
      });
    } catch (_) {}
  }

  Future<void> _clear(String key) async {
    await setWidgetPref(key, null);
    if (key.startsWith('mw_')) await refreshMusicWidget();
    if (key.startsWith('aw_')) await refreshAnimeWidget();
    setState(() {
      if (key == 'mw_thumb') thumb = null;
      if (key == 'mw_icon_path') icon = null;
    });
  }

  /// Dialog warna modern: color wheel HSV + preset + HEX + live preview.
  Future<Color> _pickColor(String title, Color init) async {
    final res = await showDialog<Color>(context: context, builder: (d) {
      Color col = init;
      final ctrl = TextEditingController(text: init.value.toRadixString(16).toUpperCase().padLeft(8, '0'));
      return StatefulBuilder(builder: (d, ss) => AlertDialog(
        backgroundColor: EvelynColors.of(d).bg, title: Text(title),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          ColorPicker(
            pickerColor: col,
            onColorChanged: (c) { ss(() { col = c; ctrl.text = c.value.toRadixString(16).toUpperCase().padLeft(8, '0'); }); },
            enableAlpha: true, pickerAreaHeightPercent: 0.7,
            displayThumbColor: true, portraitOnly: true,
            pickerAreaBorderRadius: BorderRadius.circular(16)),
          const SizedBox(height: 10),
          // live preview: lingkaran warna terpilih di atas strip gradient saat ini
          Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(
              color: col, shape: BoxShape.circle,
              border: Border.all(color: Colors.white38, width: 2))),
            const SizedBox(width: 10),
            Expanded(child: Container(height: 18, decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              gradient: LinearGradient(colors: [gradA, gradB])))),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (final c in [const Color(0xFFF7F7F8), const Color(0xFF17171A), const Color(0xFF21A366),
              const Color(0xFF7B2FBF), const Color(0xFFFF7A29), const Color(0xFF1F4EDE), const Color(0xFFD42A2A)])
              GestureDetector(onTap: () { ss(() { col = c; ctrl.text = c.value.toRadixString(16).toUpperCase().padLeft(8, '0'); }); },
                child: Container(width: 34, height: 34, decoration: BoxDecoration(color: c, shape: BoxShape.circle,
                  border: Border.all(color: Colors.white30)))),
          ]),
          const SizedBox(height: 10),
          TextField(controller: ctrl, decoration: const InputDecoration(
            labelText: 'HEX (opsional — RRGGBB / AARRGGBB)', hintText: 'FF17171A'),
            onChanged: (v) {
              final s = v.trim().replaceAll('#', '');
              final val = int.tryParse(s.length == 6 ? 'FF$s' : s, radix: 16);
              if (val != null) ss(() => col = Color(val));
            }),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(d, col), child: const Text('OK')),
        ]));
      });
    return res ?? init;
  }

  /// Pilih warna awal & akhir gradient dalam SATU dialog (side-by-side mode)
  /// dengan live preview gradient gabungan.
  Future<void> _pickGradient() async {
    final res = await showDialog<(Color, Color)>(context: context, builder: (d) {
      Color a = gradA, b = gradB;
      int active = 0; // 0 = awal, 1 = akhir
      final ctrl = TextEditingController(text: a.value.toRadixString(16).toUpperCase().padLeft(8, '0'));
      return StatefulBuilder(builder: (d, ss) => AlertDialog(
        backgroundColor: EvelynColors.of(d).bg,
        title: const Text('Warna gradient'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          // live preview gradient gabungan
          Container(height: 34, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            gradient: LinearGradient(colors: [a, b]))),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: GestureDetector(onTap: () { ss(() { active = 0; ctrl.text = a.value.toRadixString(16).toUpperCase().padLeft(8, '0'); }); },
              child: Container(height: 44, decoration: BoxDecoration(
                color: a, borderRadius: BorderRadius.circular(14),
                border: Border.all(color: active == 0 ? EvelynColors.of(d).fg : Colors.white24, width: 2))),
              )),
            const SizedBox(width: 8),
            Expanded(child: GestureDetector(onTap: () { ss(() { active = 1; ctrl.text = b.value.toRadixString(16).toUpperCase().padLeft(8, '0'); }); },
              child: Container(height: 44, decoration: BoxDecoration(
                color: b, borderRadius: BorderRadius.circular(14),
                border: Border.all(color: active == 1 ? EvelynColors.of(d).fg : Colors.white24, width: 2))),
              )),
          ]),
          const SizedBox(height: 6),
          Text(active == 0 ? 'Pilih warna AWAL' : 'Pilih warna AKHIR',
            style: TextStyle(fontSize: 12, color: EvelynColors.of(d).sub)),
          const SizedBox(height: 6),
          ColorPicker(
            pickerColor: active == 0 ? a : b,
            onColorChanged: (c) { ss(() {
              if (active == 0) { a = c; } else { b = c; }
              ctrl.text = c.value.toRadixString(16).toUpperCase().padLeft(8, '0');
            }); },
            enableAlpha: true, pickerAreaHeightPercent: 0.6,
            displayThumbColor: true, portraitOnly: true,
            pickerAreaBorderRadius: BorderRadius.circular(16)),
          const SizedBox(height: 10),
          TextField(controller: ctrl, decoration: const InputDecoration(
            labelText: 'HEX (opsional)', hintText: 'FF17171A'),
            onChanged: (v) {
              final s = v.trim().replaceAll('#', '');
              final val = int.tryParse(s.length == 6 ? 'FF$s' : s, radix: 16);
              if (val != null) ss(() { if (active == 0) a = Color(val); else b = Color(val); });
            }),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(d, (a, b)), child: const Text('Simpan')),
        ]));
      });
    if (res == null) return;
    setState(() { gradA = res.$1; gradB = res.$2; });
    await _save('mw_grad_a', res.$1.value.toRadixString(16));
    await _save('mw_grad_b', res.$2.value.toRadixString(16));
  }

  Widget _sec(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
    child: Text(t.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800,
      letterSpacing: 1.2, color: EvelynColors.of(context).sub)));

  Widget _imgBtn(String? path, VoidCallback pick, VoidCallback clear) => Row(children: [
    GestureDetector(onTap: pick, child: Container(width: 46, height: 46, clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EvelynColors.of(context).sub.withOpacity(0.4))),
      child: path != null && path.isNotEmpty
        ? Image.file(File(path), fit: BoxFit.cover)
        : Icon(PhosphorIconsRegular.imageSquare, size: 20, color: EvelynColors.of(context).sub))),
    const SizedBox(width: 10),
    Text('Pilih gambar', style: TextStyle(fontSize: 13, color: EvelynColors.of(context).fg)),
    const Spacer(),
    if (path != null && path.isNotEmpty)
      IconButton(icon: const Icon(PhosphorIconsRegular.x, size: 18), onPressed: clear),
  ]);

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Row(children: [
          IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.pop(c)),
          const SizedBox(width: 4),
          Text('Widget & Notifikasi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: k.fg)),
        ]),
        // ---- Live preview ----
        _sec('Live preview'),
        Glass(radius: 20, pad: const EdgeInsets.all(10),
          child: preview()),
        // ---- Widget musik ----
        _sec('Widget Musik'),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'minimal', label: Text('Minimal')),
            ButtonSegment(value: 'aesthetic', label: Text('Aesthetic')),
          ],
          selected: {theme},
          onSelectionChanged: (s) { setState(() => theme = s.first); _save('mw_theme', s.first); }),
        if (theme == 'minimal') ...[
          const SizedBox(height: 8),
          SwitchListTile(value: autoCover, onChanged: (v) { setState(() => autoCover = v); _save('mw_auto_cover', v ? 1 : 0); },
            contentPadding: EdgeInsets.zero,
            title: Text('Album art otomatis dari lagu', style: TextStyle(fontSize: 14, color: k.fg)),
            subtitle: Text('Matikan kalau mau pakai gambar sendiri', style: TextStyle(fontSize: 12, color: k.sub))),
          if (!autoCover) _imgBtn(null, () => _pick('mw_cover_override'), () => _clear('mw_cover_override')),
        ] else ...[
          const SizedBox(height: 8),
          Text('Slot gambar (thumbnail + 4 strip dekoratif)', style: TextStyle(fontSize: 13, color: k.sub)),
          const SizedBox(height: 6),
          _imgBtn(thumb, () => _pick('mw_thumb'), () => _clear('mw_thumb')),
          const SizedBox(height: 8),
          for (var i = 0; i < 4; i++) Padding(padding: const EdgeInsets.only(bottom: 6),
            child: _imgBtn(strips[i], () => _pick('mw_strip$i'), () => _clear('mw_strip$i'))),
          const SizedBox(height: 10),
          TextField(controller: TextEditingController(text: titleTxt),
            decoration: const InputDecoration(labelText: 'Judul utama', border: OutlineInputBorder()),
            onChanged: (v) { titleTxt = v; _save('mw_title_txt', v); }),
          const SizedBox(height: 8),
          TextField(controller: TextEditingController(text: subTxt),
            decoration: const InputDecoration(labelText: 'Judul sub', border: OutlineInputBorder()),
            onChanged: (v) { subTxt = v; _save('mw_sub_txt', v); }),
          const SizedBox(height: 10),
          Text('Font judul', style: TextStyle(fontSize: 13, color: k.sub)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final f in _fonts) ChoiceChip(label: Text(_fontLabel[f]!,
              style: TextStyle(fontFamily: _fontFamily[f])),
              selected: font == f,
              onSelected: (_) { setState(() => font = f); _save('mw_font', f); }),
          ]),
          const SizedBox(height: 10),
          SwitchListTile(value: iconHide, onChanged: (v) { setState(() => iconHide = v); _save('mw_icon_hide', v ? 1 : 0); },
            contentPadding: EdgeInsets.zero,
            title: Text('Sembunyikan ikon branding', style: TextStyle(fontSize: 14, color: k.fg))),
          if (!iconHide) _imgBtn(icon, () => _pick('mw_icon_path'), () => _clear('mw_icon_path')),
          const SizedBox(height: 10),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'solid', label: Text('Solid')),
              ButtonSegment(value: 'gradient', label: Text('Gradient'))],
            selected: {bgMode},
            onSelectionChanged: (s) { setState(() => bgMode = s.first); _save('mw_bg_mode', s.first); }),
          const SizedBox(height: 8),
          if (bgMode == 'solid')
            ListTile(contentPadding: EdgeInsets.zero, onTap: () async {
              final col = await _pickColor('Warna background', bgColor);
              setState(() => bgColor = col); _save('mw_bg_color', col.value.toRadixString(16));
            },
              title: Text('Warna background', style: TextStyle(fontSize: 14, color: k.fg)),
              trailing: Container(width: 30, height: 30,
                decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white24)))),
          if (bgMode == 'gradient') ...[
            ListTile(contentPadding: EdgeInsets.zero, onTap: _pickGradient,
              title: Text('Warna gradient (awal & akhir)', style: TextStyle(fontSize: 14, color: k.fg)),
              subtitle: Text('Pilih lewat color wheel dalam satu dialog', style: TextStyle(fontSize: 12, color: k.sub)),
              trailing: Container(width: 56, height: 30,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(15),
                  gradient: LinearGradient(colors: [gradA, gradB]),
                  border: Border.all(color: Colors.white24)))),
            Wrap(spacing: 8, children: [
              for (final p in _gradPresets) ActionChip(
                label: Text(p.$1, style: const TextStyle(fontSize: 12)),
                onPressed: () { setState(() { gradA = p.$2; gradB = p.$3; });
                  _save('mw_grad_a', p.$2.value.toRadixString(16));
                  _save('mw_grad_b', p.$3.value.toRadixString(16)); }),
            ]),
          ],
        ],
        // ---- Widget anime ----
        _sec('Widget Anime (Lanjut Nonton)'),
        SwitchListTile(value: awEnabled, onChanged: (v) { setState(() => awEnabled = v); _save('aw_enabled', v ? 1 : 0); },
          contentPadding: EdgeInsets.zero,
          title: Text('Widget lanjut nonton aktif', style: TextStyle(fontSize: 14, color: k.fg))),
        ListTile(contentPadding: EdgeInsets.zero,
          title: Text('Maks item di widget besar: ${awMax.round()}', style: TextStyle(fontSize: 14, color: k.fg)),
          subtitle: Slider(value: awMax, min: 2, max: 4, divisions: 2,
            onChanged: (v) { setState(() => awMax = v); _save('aw_max', '${v.round()}'); })),
        // ---- Notifikasi ----
        _sec('Notifikasi Episode Baru'),
        if (!notifAllowed) ListTile(contentPadding: EdgeInsets.zero,
          title: Text('Izin notifikasi belum aktif', style: TextStyle(fontSize: 14, color: k.fg)),
          subtitle: Text('Diperlukan untuk Android 13+ (POST_NOTIFICATIONS)', style: TextStyle(fontSize: 12, color: k.sub)),
          trailing: FilledButton(onPressed: () async {
            final ok = await AnimeNotify.requestPermission();
            setState(() => notifAllowed = ok);
          }, child: const Text('Aktifkan'))),
        SwitchListTile(value: notifOn, onChanged: (v) { setState(() => notifOn = v); _save('notif_enabled', v ? 1 : 0); },
          contentPadding: EdgeInsets.zero,
          title: Text('Notifikasi episode baru', style: TextStyle(fontSize: 14, color: k.fg)),
          subtitle: Text('Untuk anime di riwayat tontonan kamu', style: TextStyle(fontSize: 12, color: k.sub))),
        const SizedBox(height: 8),
        Text('Perubahan langsung ter-apply ke widget yang sudah terpasang. Kalau widget belum muncul, tambahkan dulu dari launcher lalu kembali ke sini.',
          style: TextStyle(fontSize: 12, color: k.sub)),
      ]),
      ),
      ]));
  }

  // Live preview mengikuti tema aktif
  Widget preview() {
    if (theme == 'minimal') {
      return Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(
        color: bgColor.withOpacity(0.9), borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 52, height: 52, decoration: BoxDecoration(
              color: Colors.black12, borderRadius: BorderRadius.circular(14),
              image: thumb != null && thumb!.isNotEmpty ? DecorationImage(
                image: FileImage(File(thumb!)), fit: BoxFit.cover) : null),
              child: (thumb == null || thumb!.isEmpty) ? Icon(PhosphorIconsRegular.musicNotes,
                color: Colors.black38) : null),
            const Spacer(),
            Icon(PhosphorIconsRegular.waveform, size: 22, color: Colors.black45),
          ]),
          const SizedBox(height: 10),
          Container(height: 10, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5), color: Colors.black12),
            child: Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(
              widthFactor: .45, child: Container(decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5), color: const Color(0xFF17171A)))))),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(PhosphorIconsFill.rewind, size: 24, color: const Color(0xFF17171A)),
            const SizedBox(width: 14),
            Icon(PhosphorIconsFill.play, size: 28, color: const Color(0xFF17171A)),
            const SizedBox(width: 14),
            Icon(PhosphorIconsFill.fastForward, size: 24, color: const Color(0xFF17171A)),
          ]),
          const SizedBox(height: 6),
          Text(titleTxt.isEmpty ? 'Judul lagu' : titleTxt,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF17171A),
              fontFamily: _fontFamily[font])),
          Text(subTxt, style: TextStyle(fontSize: 11, color: Colors.black54)),
        ]));
    }
    final bg = bgMode == 'gradient'
      ? LinearGradient(colors: [gradA, gradB])
      : null;
    return Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(
      gradient: bg, color: bg == null ? bgColor : null, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(
            color: Colors.white24, borderRadius: BorderRadius.circular(12),
            image: thumb != null && thumb!.isNotEmpty ? DecorationImage(
              image: FileImage(File(thumb!)), fit: BoxFit.cover) : null)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titleTxt, style: TextStyle(fontSize: 20, fontStyle: FontStyle.italic,
              color: Colors.white, fontFamily: _fontFamily[font])),
            Text(subTxt, style: TextStyle(fontSize: 12, color: Colors.white70)),
          ])),
          if (!iconHide) Container(width: 34, height: 34, decoration: BoxDecoration(
            color: Colors.white24, shape: BoxShape.circle,
            image: icon != null && icon!.isNotEmpty ? DecorationImage(
              image: FileImage(File(icon!)), fit: BoxFit.cover) : null)),
        ]),
        const SizedBox(height: 8),
        Text('$titleTxt — sedang diputar', style: TextStyle(fontSize: 11, color: Colors.white70)),
        const SizedBox(height: 8),
        Row(children: [
          for (var i = 0; i < 4; i++) Expanded(child: Container(height: 46, margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12),
              image: strips[i] != null && strips[i]!.isNotEmpty ? DecorationImage(
                image: FileImage(File(strips[i]!)), fit: BoxFit.cover) : null))),
        ]),
      ]));
  }
}

