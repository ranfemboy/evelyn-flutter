import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'main.dart';
import 'import_page.dart';

void snack(BuildContext c, String t) => ScaffoldMessenger.of(c)
    .showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 1)));

String jsonStr(String s) => '"${s.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';

Future<String?> askName(BuildContext c, String title, [String init = '']) {
  final ctl = TextEditingController(text: init);
  return showDialog<String>(context: c, builder: (d) => AlertDialog(
    title: Text(title),
    content: TextField(controller: ctl, autofocus: true, maxLength: 60),
    actions: [
      TextButton(onPressed: () => Navigator.pop(d), child: const Text('Batal')),
      TextButton(
        onPressed: () => Navigator.pop(d, ctl.text.trim().isEmpty ? null : ctl.text.trim()),
        child: const Text('Simpan')),
    ]));
}

Widget coverBox(String? url, double size) => ClipRRect(
  borderRadius: BorderRadius.circular(10),
  child: url != null
    ? Image.network(url, width: size, height: size, fit: BoxFit.cover)
    : Container(width: size, height: size, color: Colors.white10,
        child: const Icon(Icons.library_music, color: sub)));

Future<void> songSheet(BuildContext c, Map s) async {
  List pls = [];
  try { final x = await getJ('/playlists'); if (x is List) pls = x; } catch (_) {}
  if (!c.mounted) return;
  showModalBottomSheet(context: c, backgroundColor: const Color(0xEE111111),
    builder: (d) => SafeArea(child: ListView(shrinkWrap: true, children: [
      ListTile(leading: const Icon(Icons.queue_music, color: accent),
        title: const Text('Putar berikutnya'),
        onTap: () { addNext(s); Navigator.pop(d); snack(c, 'Masuk antrean'); }),
      ListTile(leading: const Icon(Icons.add, color: accent),
        title: const Text('Playlist baru'),
        onTap: () async {
          Navigator.pop(d);
          final n = await askName(c, 'Playlist baru');
          if (n == null) return;
          try {
            final r = await http.post(Uri.parse('$apiUrl/playlists'), headers: hdr,
              body: '{"name":${jsonStr(n)}}');
            final id = RegExp(r'"id":"([^"]+)"').firstMatch(r.body)?.group(1);
            if (id != null) await postJ('/playlists/$id/songs', s);
            if (c.mounted) snack(c, 'Ditambahkan ke $n');
          } catch (_) {}
        }),
      const Divider(height: 1),
      for (final p in pls) ListTile(
        leading: coverBox(p['cover'], 40), title: Text('${p['name']}'),
        onTap: () async {
          Navigator.pop(d);
          await postJ('/playlists/${p['id']}/songs', s);
          if (c.mounted) snack(c, 'Ditambahkan ke ${p['name']}');
        }),
    ])));
}

class SongTile extends StatelessWidget {
  final Map s; final VoidCallback? onRemove;
  const SongTile(this.s, {super.key, this.onRemove});
  @override
  Widget build(BuildContext c) {
    final tile = ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () => playSong(s),
      onLongPress: () => songSheet(c, s),
      leading: coverBox(s['thumbnail'], 52),
      title: Text('${s['title']}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: sub)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(fmt(s['duration']), style: const TextStyle(color: sub, fontSize: 12)),
        IconButton(
          icon: Icon(onRemove != null ? Icons.close : Icons.more_vert, color: accent),
          onPressed: onRemove ?? () => songSheet(c, s)),
      ]));
    if (onRemove != null) return tile;
    return Dismissible(
      key: ValueKey('sw-${s['id']}'),
      direction: DismissDirection.startToEnd,
      background: Container(color: accent.withOpacity(0.2),
        alignment: Alignment.centerLeft, padding: const EdgeInsets.only(left: 20),
        child: const Icon(Icons.queue_music, color: accent)),
      confirmDismiss: (_) async { addNext(s); snack(c, 'Masuk antrean'); return false; },
      child: tile);
  }
}

class PlaylistsPage extends StatefulWidget {
  const PlaylistsPage({super.key});
  @override State<PlaylistsPage> createState() => _PP();
}
class _PP extends State<PlaylistsPage> {
  List items = [];
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final x = await getJ('/playlists'); if (x is List && mounted) setState(() => items = x); } catch (_) {}
  }
  Future<void> create() async {
    final n = await askName(context, 'Playlist baru');
    if (n == null) return;
    await postJ('/playlists', {'name': n});
    load();
  }
  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
    Padding(padding: const EdgeInsets.only(top: 12, bottom: 8), child: Row(children: [
      const Expanded(child: Text('Playlist', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
      IconButton(icon: const Icon(Icons.link_rounded, color: accent), onPressed: () async { await Navigator.push(c, MaterialPageRoute(builder: (_) => const ImportPage())); load(); }),
      IconButton(icon: const Icon(Icons.add, color: accent), onPressed: create),
    ])),
    if (items.isEmpty) const Text('Belum ada playlist.', style: TextStyle(color: sub)),
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.82,
      children: [for (final p in items) GestureDetector(
        onTap: () async {
          await Navigator.push(c, MaterialPageRoute(builder: (_) => PlaylistDetail(Map.from(p))));
          load();
        },
        child: Glass(radius: 20, pad: const EdgeInsets.all(10), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: LayoutBuilder(builder: (_, cs) => coverBox(p['cover'], cs.maxWidth))),
            const SizedBox(height: 8),
            Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('${p['count']} lagu', style: const TextStyle(color: sub, fontSize: 12)),
          ])))]),
  ]);
}

class PlaylistDetail extends StatefulWidget {
  final Map p;
  const PlaylistDetail(this.p, {super.key});
  @override State<PlaylistDetail> createState() => _PD();
}
class _PD extends State<PlaylistDetail> {
  late String name = '${widget.p['name']}';
  String? cover, code; List songs = [];
  String get id => '${widget.p['id']}';
  @override void initState() { super.initState(); cover = widget.p['cover']; code = widget.p['code']; load(); }
  Future<void> load() async {
    try {
      final x = await getJ('/playlists/$id');
      if (mounted) setState(() { songs = x['songs'] ?? []; cover = x['cover']; code = x['code']; name = x['name']; });
    } catch (_) {}
  }
  Future<void> pickCover() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1000, imageQuality: 85);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    final mime = x.path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
    try {
      final r = await http.put(Uri.parse('$apiUrl/playlists/$id/cover'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': mime}, body: bytes);
      if (r.statusCode == 200) { await load(); if (mounted) snack(context, 'Cover diganti'); }
      else if (mounted) snack(context, 'Gagal mengunggah');
    } catch (_) { if (mounted) snack(context, 'Gagal mengunggah'); }
  }
  Future<void> rename() async {
    final n = await askName(context, 'Ganti nama', name);
    if (n == null) return;
    await http.patch(Uri.parse('$apiUrl/playlists/$id'), headers: hdr, body: '{"name":${jsonStr(n)}}');
    load();
  }
  Future<void> remove() async {
    await http.delete(Uri.parse('$apiUrl/playlists/$id'), headers: hdr);
    if (mounted) Navigator.pop(context);
  }
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(backgroundColor: bg, title: Text(name), actions: [
      IconButton(icon: const Icon(Icons.ios_share), onPressed: () => Share.share('Dengarkan playlist "$name" di EVELYN\nhttps://evelyn.ran.my.id/$code')),
      PopupMenuButton<String>(
        onSelected: (v) => v == 'rename' ? rename() : remove(),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'rename', child: Text('Ganti nama')),
          PopupMenuItem(value: 'del', child: Text('Hapus playlist')),
        ]),
    ]),
    bottomNavigationBar: const SafeArea(child: MiniPlayer()),
    body: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
      const SizedBox(height: 8),
      Center(child: GestureDetector(onTap: pickCover, child: Stack(alignment: Alignment.bottomRight, children: [
        coverBox(cover, 180),
        Container(margin: const EdgeInsets.all(8), padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
          child: const Icon(Icons.photo_camera, size: 18, color: accent)),
      ]))),
      const SizedBox(height: 12),
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: bg),
        onPressed: songs.isEmpty ? null : () {
          final l = songs.map((e) => Map.from(e)).toList();
          queue.value = l.skip(1).toList();
          playSong(l.first);
        },
        icon: const Icon(Icons.play_arrow), label: const Text('Putar semua')),
      const SizedBox(height: 8),
      if (songs.isEmpty) const Padding(padding: EdgeInsets.all(16),
        child: Text('Kosong. Tekan lama atau ⋮ pada lagu untuk menambah.', style: TextStyle(color: sub))),
      for (final s in songs) SongTile(Map.from(s), onRemove: () async {
        await http.delete(Uri.parse('$apiUrl/playlists/$id/songs/${s['id']}'), headers: hdr);
        load();
      }),
    ]));
}
