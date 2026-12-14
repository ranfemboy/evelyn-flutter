// Profil pengguna gaya Telegram (Tugas 3): latar hitam, tombol bulat glass,
// avatar besar, aksi nyata saja (Pesan), kartu info (Bio/Username), tombol Laporkan
// (hanya di profil orang lain) -> bottom sheet laporan.
// Tidak menampilkan email atau nomor HP.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart' show apiUrl, token, getJ, Glass, Backdrop, openPage;
import 'theme.dart';
import 'chat_page.dart' show ChatPage;
import 'report_dialog.dart';

class UserProfilePage extends StatefulWidget {
  final String userId;
  const UserProfilePage({super.key, required this.userId});
  @override State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  Map? u;
  bool loading = true, err = false, reported = false;

  Map<String, String> get hdr => {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final x = await getJ('/users/${widget.userId}');
      if (!mounted) return;
      setState(() { if (x is Map) u = x; else err = true; loading = false; });
    } catch (_) { if (mounted) setState(() { err = true; loading = false; }); }
  }

  Future<void> _openChat() async {
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/with/${widget.userId}'), headers: hdr, body: '{}');
      dynamic m;
      try { m = jsonDecode(r.body); } catch (_) { m = null; }
      if (r.statusCode == 200 && m is Map && m['id'] != null && mounted) {
        openPage(context, '${u?['display_name'] ?? u?['username'] ?? ''}',
          ChatPage(cid: '${m['id']}', user: Map.from(u ?? {})));
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Hanya bisa chat dengan Moots (saling follow)')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal membuka percakapan')));
    }
  }

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _report() async {
    final name = '${u?['display_name'] ?? u?['username'] ?? ''}';
    await showReportDialog(context, auth: hdr, title: name,
      userId: widget.userId, space: 'profile',
      onDone: (m) async {
        _snack(m);
        if (m == 'Laporan terkirim') setState(() => reported = true);
      });
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final isSelf = u?['self'] == true;
    final name = '${u?['display_name'] ?? u?['username'] ?? ''}';
    final bio = '${u?['bio'] ?? ''}';
    final username = '${u?['username'] ?? ''}';
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: loading
        ? const Center(child: CircularProgressIndicator())
        : err
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.cloud_off_rounded, size: 40, color: k.sub),
              const SizedBox(height: 10),
              Text('Gagal memuat profil', style: TextStyle(color: k.sub)),
              TextButton(onPressed: _load, child: const Text('Coba lagi')),
            ]))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
              Row(children: [
                _roundBtn(c, Icons.arrow_back_rounded, () => Navigator.of(c).pop()),
                const Spacer(),
                if (!isSelf) _roundBtn(c, Icons.flag_outlined, reported ? null : _report,
                  tooltip: reported ? 'Sudah dilaporkan' : 'Laporkan'),
              ]),
              const SizedBox(height: 18),
              Center(child: CircleAvatar(radius: 44, backgroundColor: Colors.white.withOpacity(0.1),
                backgroundImage: '${u?['avatar_url'] ?? ''}'.isNotEmpty ? NetworkImage('${u?['avatar_url']}') : null,
                child: '${u?['avatar_url'] ?? ''}'.isEmpty
                  ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800))
                  : null)),
              const SizedBox(height: 12),
              Center(child: Text(name, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800))),
              Center(child: Text('@$username', style: TextStyle(color: k.sub, fontSize: 13))),
              const SizedBox(height: 20),
              // Aksi nyata saja: Pesan (chat privat; server menolak bila bukan moots)
              if (!isSelf) Row(children: [
                Expanded(child: _actionCard(c, Icons.chat_bubble_outline_rounded, 'Pesan', _openChat)),
              ]),
              const SizedBox(height: 16),
              // Kartu info: hanya baris yang datanya ada. Tanpa email/nomor HP.
              if (bio.isNotEmpty || username.isNotEmpty)
                Glass(radius: 14, child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
                  if (bio.isNotEmpty) _infoRow('Bio', bio),
                  if (bio.isNotEmpty && username.isNotEmpty) const SizedBox(height: 12),
                  if (username.isNotEmpty) _infoRow('Username', '@$username'),
                ]))),
            ])),
    ]));
  }

  Widget _roundBtn(BuildContext c, IconData i, VoidCallback? f, {String? tooltip}) => Tooltip(
    message: tooltip ?? '',
    child: IconButton(
      onPressed: f, icon: Icon(i, size: 20, color: Colors.white), tooltip: null,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withOpacity(0.10),
        fixedSize: const Size(40, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)))));

  Widget _actionCard(BuildContext c, IconData i, String label, VoidCallback f) => GestureDetector(
    onTap: f,
    child: Container(padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white.withOpacity(0.15))),
      child: Column(children: [
        Icon(i, size: 22, color: Colors.white),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ])));

  Widget _infoRow(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(value, style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.3)),
    const SizedBox(height: 2),
    Text(label, style: const TextStyle(color: Colors.white38, fontSize: 12)),
  ]);
}
