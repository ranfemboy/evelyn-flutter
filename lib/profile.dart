import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'crop_page.dart';
import 'main.dart';
import 'playlists.dart';
import 'theme.dart';
import 'l10n.dart';

class ProfilePage extends StatefulWidget {
  final VoidCallback onLogout;
  const ProfilePage({super.key, required this.onLogout});
  @override State<ProfilePage> createState() => _PF();
}
class _PF extends State<ProfilePage> {
  Map? u;
  int plCount = 0, songCount = 0;
  bool up = false;

  @override void initState() { super.initState(); load(); }

  Future<void> load() async {
    try { final x = await getJ('/me'); if (mounted) setState(() => u = x); } catch (_) {}
    try {
      final x = await getJ('/playlists');
      if (x is List && mounted) {
        var n = 0;
        for (final p in x) { n += int.tryParse('${p['count']}') ?? 0; }
        setState(() { plCount = x.length; songCount = n; });
      }
    } catch (_) {}
  }

  Future<void> pick(String kind) async {
    if (up) return;
    final x = await ImagePicker().pickImage(source: ImageSource.gallery,
      maxWidth: kind == 'banner' ? 1600 : 800, imageQuality: 85);
    if (x == null) return;
    final raw = await x.readAsBytes();
    if (!mounted) return;
    String mime = 'image/png';
    List<int> bytes = const [];
    if (kind == 'banner' && x.path.toLowerCase().endsWith('.gif')) {
      // GIF: kirim file asli tanpa crop (backend menerima image/gif, maks 5MB via server)
      bytes = raw; mime = 'image/gif';
    } else {
      final b = await cropImage(context, raw, ratio: kind == 'banner' ? 3 : 1, outWidth: kind == 'banner' ? 1280 : 640, circle: kind != 'banner');
      if (b == null) return;
      bytes = b;
    }
    if (bytes.length > 5 * 1024 * 1024) { if (mounted) snack(context, 'Maksimal 5MB'); return; }
    if (mounted) setState(() => up = true);
    try {
      final r = await http.put(Uri.parse('$apiUrl/me/$kind'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': mime},
        body: bytes);
      if (r.statusCode == 200) { await load(); if (mounted) snack(context, context.t('p_saved')); }
      else if (mounted) snack(context, context.t('upload_fail'));
    } catch (_) { if (mounted) snack(context, context.t('upload_fail')); }
    if (mounted) setState(() => up = false);
  }

  Future<void> editBio() async {
    final ctrl = TextEditingController(text: '${u?['bio'] ?? ''}');
    final b = await showDialog<String>(context: context, builder: (c) => AlertDialog(
      backgroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withOpacity(0.15))),
      title: const Text('Bio', style: TextStyle(color: Colors.white)),
      content: TextField(controller: ctrl, maxLines: 5, maxLength: 500,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(hintText: 'Tulis bio...', hintStyle: TextStyle(color: Colors.white.withOpacity(0.35)))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(c, ctrl.text), child: const Text('Simpan')),
      ]));
    if (b == null) return;
    try {
      final r = await http.patch(Uri.parse('$apiUrl/me'), headers: hdr,
        body: jsonEncode({'bio': b}));
      if (r.statusCode == 200) { await load(); if (mounted) snack(context, context.t('p_saved')); }
      else if (mounted) snack(context, 'Gagal menyimpan bio');
    } catch (_) { if (mounted) snack(context, 'Gagal menyimpan bio'); }
  }

  Future<void> delBanner() async {
    try { await http.delete(Uri.parse('$apiUrl/me/banner'), headers: hdr); await load(); } catch (_) {}
  }

  Future<void> rename() async {
    final n = await askName(context, context.t('p_name'), '${u?['display_name'] ?? ''}');
    if (n == null) return;
    await http.patch(Uri.parse('$apiUrl/me'), headers: hdr, body: '{"display_name":${jsonStr(n)}}');
    load();
  }

  Widget badge(IconData i) => Builder(builder: (c) => Container(
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(color: EvelynColors.of(c).fg, shape: BoxShape.circle),
    child: Icon(i, size: 15, color: EvelynColors.of(c).bg)));

  Widget stat(EvelynColors k, String v, String label) => Expanded(child: Glass(
    radius: EvelynTheme.rCard, pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(v, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 2),
      Text(label, style: TextStyle(color: k.sub, fontSize: 12)),
    ])));

  Widget pillBtn(EvelynColors k, IconData i, String t, VoidCallback f) => Expanded(child: OutlinedButton.icon(
    style: OutlinedButton.styleFrom(foregroundColor: k.fg, shape: const StadiumBorder(),
      side: BorderSide(color: k.glassBorder), padding: const EdgeInsets.symmetric(vertical: 14)),
    onPressed: up ? null : f, icon: Icon(i, size: 18), label: Text(t)));

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final banner = u?['banner_url'], avatar = u?['avatar_url'];
    return ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
      if (up) Padding(padding: const EdgeInsets.only(bottom: 6),
        child: LinearProgressIndicator(minHeight: 3, color: k.fg,
          backgroundColor: k.fg.withOpacity(0.1)))
      else const SizedBox(height: 9),
      LayoutBuilder(builder: (_, cs) {
        final bh = cs.maxWidth / 3;
        return SizedBox(height: bh + 52, child: Stack(children: [
          Positioned(top: 0, left: 0, right: 0, height: bh, child: GestureDetector(
            onTap: () => pick('banner'),
            child: ClipRRect(borderRadius: BorderRadius.circular(EvelynTheme.rCard),
              child: Container(color: k.glassA,
                child: banner != null
                  ? Image.network('$banner', fit: BoxFit.cover, width: double.infinity, height: bh,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink())
                  : Center(child: Text(c.t('p_banner_hint'), style: TextStyle(color: k.sub))))))),
          Positioned(right: 10, top: 10, child: IgnorePointer(child: badge(Icons.photo_camera_rounded))),
          Positioned(left: 16, top: bh - 44, child: GestureDetector(
            onTap: () => pick('avatar'),
            child: Stack(children: [
              Container(padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: k.bg, shape: BoxShape.circle),
                child: CircleAvatar(radius: 44, backgroundColor: k.glassA,
                  backgroundImage: avatar != null ? NetworkImage('$avatar') : null,
                  child: avatar == null ? const Icon(Icons.person, size: 40) : null)),
              Positioned(right: 2, bottom: 2, child: badge(Icons.photo_camera_rounded)),
            ]))),
        ]));
      }),
      const SizedBox(height: 6),
      Text('${u?['display_name'] ?? '...'}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: serif(28, w: FontWeight.w800)),
      const SizedBox(height: 2),
      Text('@${u?['username'] ?? ''}  ·  ${u?['provider'] ?? ''}', style: TextStyle(color: k.sub)),
      const SizedBox(height: 20),
      Row(children: [
        stat(k, '$plCount', c.t('st_playlists')), const SizedBox(width: 10),
        stat(k, '$songCount', c.t('st_songs')),
      ]),
      const SizedBox(height: 20),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: EvelynColors.of(c).fg,
          foregroundColor: EvelynColors.of(c).bg, shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(vertical: 15)),
        onPressed: rename, icon: const Icon(Icons.edit_rounded, size: 18),
        label: Text(c.t('p_rename'), style: const TextStyle(fontWeight: FontWeight.w800)))),
      const SizedBox(height: 10),
      Row(children: [
        pillBtn(k, Icons.account_circle_rounded, c.t('p_photo_s'), () => pick('avatar')),
        const SizedBox(width: 10),
        pillBtn(k, Icons.image_rounded, c.t('p_banner_s'), () => pick('banner')),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: k.fg, shape: const StadiumBorder(),
            side: BorderSide(color: k.glassBorder), padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: editBio, icon: const Icon(Icons.notes_rounded, size: 18),
          label: const Text('Bio', style: TextStyle(fontWeight: FontWeight.w700)))),
        if (banner != null) ...[
          const SizedBox(width: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: k.fg, shape: const StadiumBorder(),
              side: BorderSide(color: k.glassBorder), padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: delBanner, icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Hapus banner')),
        ],
      ]),
      const SizedBox(height: 24),
    ]);
  }
}
