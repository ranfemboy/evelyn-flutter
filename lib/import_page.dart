import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'main.dart';
import 'playlists.dart';

class ImportPage extends StatefulWidget {
  const ImportPage({super.key});
  @override State<ImportPage> createState() => _IP();
}
class _IP extends State<ImportPage> {
  final ctl = TextEditingController();
  String? err, name, state;
  int total = 0, done = 0, cached = 0;
  bool busy = false;
  Timer? t;

  @override void dispose() { t?.cancel(); super.dispose(); }

  Future<void> start() async {
    final url = ctl.text.trim();
    if (url.isEmpty) return;
    setState(() { busy = true; err = null; name = null; state = 'matching'; done = 0; cached = 0; });
    try {
      final r = await http.post(Uri.parse('$apiUrl/import'), headers: hdr, body: jsonEncode({'url': url}));
      final j = jsonDecode(r.body);
      if (r.statusCode != 200) {
        setState(() { busy = false; err = '${j['error'] ?? 'Gagal'}'; });
        return;
      }
      setState(() { name = j['name']; total = j['total']; });
      t = Timer.periodic(const Duration(seconds: 3), (_) => poll(j['id']));
    } catch (_) { setState(() { busy = false; err = 'Tidak bisa terhubung'; }); }
  }

  Future<void> poll(String id) async {
    try {
      final j = await getJ('/import/$id');
      if (!mounted) return;
      setState(() { done = j['done']; cached = j['cached']; state = j['state']; total = j['total']; });
      if (j['state'] == 'done') { t?.cancel(); setState(() => busy = false); }
    } catch (_) {
      t?.cancel();
      if (mounted) setState(() { busy = false; state = 'done'; });
    }
  }

  String get label => switch (state) {
    'matching' => 'Mencocokkan lagu $done/$total',
    'caching' => 'Mengunduh lagu $cached/$total',
    'done' => 'Selesai. Playlist "$name" siap diputar.',
    _ => '',
  };
  double get pct => state == 'caching' ? cached / (total == 0 ? 1 : total)
      : state == 'done' ? 1 : done / (total == 0 ? 1 : total);

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(backgroundColor: bg, title: const Text('Impor playlist')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Tempel link playlist YouTube Music atau Spotify (publik).',
        style: TextStyle(color: sub)),
      const SizedBox(height: 16),
      Glass(radius: 16, pad: const EdgeInsets.symmetric(horizontal: 14),
        child: TextField(controller: ctl, enabled: !busy,
          decoration: const InputDecoration(border: InputBorder.none, hintText: 'https://...'))),
      const SizedBox(height: 14),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 16)),
        onPressed: busy ? null : start, child: const Text('Impor')),
      if (err != null) Padding(padding: const EdgeInsets.only(top: 14),
        child: Text(err!, style: const TextStyle(color: Colors.redAccent))),
      if (state != null) Padding(padding: const EdgeInsets.only(top: 24), child: Glass(
        radius: 18, pad: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: pct, color: Colors.white, backgroundColor: Colors.white12),
            const SizedBox(height: 10),
            Text(label, style: const TextStyle(color: sub)),
          ]))),
    ]));
}
