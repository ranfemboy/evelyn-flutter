import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'main.dart';
import 'playlists.dart';
import 'island.dart';
import 'theme.dart';

class ProfilePage extends StatefulWidget {
  final VoidCallback onLogout;
  const ProfilePage({super.key, required this.onLogout});
  @override State<ProfilePage> createState() => _PF();
}
class _PF extends State<ProfilePage> {
  Map? u;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final x = await getJ('/me'); if (mounted) setState(() => u = x); } catch (_) {}
  }
  Future<void> pick(String kind) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery,
      maxWidth: kind == 'banner' ? 1600 : 800, imageQuality: 85);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    final p = x.path.toLowerCase();
    final mime = p.endsWith('.png') ? 'image/png' : p.endsWith('.webp') ? 'image/webp' : 'image/jpeg';
    try {
      final r = await http.put(Uri.parse('$apiUrl/me/$kind'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': mime}, body: bytes);
      if (r.statusCode == 200) { await load(); if (mounted) snack(context, 'Tersimpan'); }
      else if (mounted) snack(context, 'Gagal mengunggah');
    } catch (_) { if (mounted) snack(context, 'Gagal mengunggah'); }
  }
  Future<void> rename() async {
    final n = await askName(context, 'Nama tampilan', '${u?['display_name'] ?? ''}');
    if (n == null) return;
    await http.patch(Uri.parse('$apiUrl/me'), headers: hdr, body: '{"display_name":${jsonStr(n)}}');
    load();
  }
  Widget tile(IconData i, String t, VoidCallback f) => GestureDetector(onTap: f,
    child: Padding(padding: const EdgeInsets.only(bottom: 10),
      child: Glass(radius: 16, pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(children: [Icon(i, size: 22), const SizedBox(width: 14),
          Text(t, style: const TextStyle(fontWeight: FontWeight.w600))]))));
  @override
  Widget build(BuildContext c) {
    final banner = u?['banner_url'], avatar = u?['avatar_url'];
    return ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
      const SizedBox(height: 12),
      Stack(clipBehavior: Clip.none, children: [
        GestureDetector(onTap: () => pick('banner'), child: Container(
          height: 170, width: double.infinity,
          decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(22),
            image: banner != null ? DecorationImage(image: NetworkImage(banner), fit: BoxFit.cover) : null),
          child: banner == null ? const Center(child: Text('Ketuk untuk pasang banner', style: TextStyle(color: sub))) : null)),
        Positioned(left: 18, bottom: -46, child: GestureDetector(onTap: () => pick('avatar'), child: Container(
          padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: EvelynColors.of(c).bg, shape: BoxShape.circle),
          child: CircleAvatar(radius: 44, backgroundColor: Colors.white12,
            backgroundImage: avatar != null ? NetworkImage(avatar) : null,
            child: avatar == null ? const Icon(Icons.person, size: 40) : null)))),
      ]),
      const SizedBox(height: 58),
      Text('${u?['display_name'] ?? '...'}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
      Text('@${u?['username'] ?? ''}  ·  ${u?['provider'] ?? ''}', style: const TextStyle(color: sub)),
      const SizedBox(height: 22),
      tile(Icons.edit_rounded, 'Ganti nama tampilan', rename),
      tile(Icons.account_circle_rounded, 'Ganti foto profil', () => pick('avatar')),
      tile(Icons.image_rounded, 'Ganti banner', () => pick('banner')),
      tile(Icons.picture_in_picture_alt_rounded, 'Bar melayang (izin tampil di atas aplikasi)', () => Island.ask()),
      ValueListenableBuilder<ThemeMode>(valueListenable: ThemeCtl.mode,
        builder: (_, m, __) => tile(Icons.contrast_rounded, 'Tema: ${ThemeCtl.label(m)} (ketuk untuk ganti)', ThemeCtl.cycle)),
      tile(Icons.logout_rounded, 'Keluar', widget.onLogout),
    ]);
  }
}
