import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'main.dart';
import 'music_poster.dart';
import 'poster_pick.dart';
import 'import_page.dart';
import 'theme.dart';
import 'l10n.dart';
import 'playlist_poster.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

void snack(BuildContext c, String t) => ScaffoldMessenger.of(c)
    .showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 1)));

String jsonStr(String s) => '"${s.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';

Future<String?> askName(BuildContext c, String title, [String init = '']) {
  final ctl = TextEditingController(text: init);
  return showDialog<String>(context: c, builder: (d) => AlertDialog(
    title: Text(title),
    content: TextField(controller: ctl, autofocus: true, maxLength: 60),
    actions: [
      TextButton(onPressed: () => Navigator.pop(d), child: Text(c.t('cancel'))),
      TextButton(
        onPressed: () => Navigator.pop(d, ctl.text.trim().isEmpty ? null : ctl.text.trim()),
        child: Text(c.t('save'))),
    ]));
}

Widget _phBox(double size) => Container(width: size, height: size, color: const Color(0x26808080),
  child: Icon(PhosphorIconsRegular.musicNotes, color: sub, size: size > 60 ? 28 : 20));

Widget coverBox(String? url, double size, {double radius = 10}) => ClipRRect(
  borderRadius: BorderRadius.circular(radius),
  child: url != null
    ? Image.network(url, width: size, height: size, fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _phBox(size))
    : _phBox(size));

Widget mosaic(List<String> t, double size, {double radius = 10}) {
  if (t.isEmpty) return coverBox(null, size, radius: radius);
  final h = size / 2;
  Widget cell(String u) => Image.network(u, width: h, height: h, fit: BoxFit.cover,
    errorBuilder: (_, __, ___) => _phBox(h));
  final a = [for (var i = 0; i < 4; i++) t[i % t.length]];
  return ClipRRect(borderRadius: BorderRadius.circular(radius), child: SizedBox(width: size, height: size,
    child: Column(children: [
      Row(children: [cell(a[0]), cell(a[1])]),
      Row(children: [cell(a[2]), cell(a[3])]),
    ])));
}

final Map<String, List<String>> _thumbCache = {};

class PlaylistCover extends StatefulWidget {
  final Map p; final double size;
  const PlaylistCover(this.p, this.size, {super.key});
  @override State<PlaylistCover> createState() => _PC();
}
class _PC extends State<PlaylistCover> {
  List<String> th = [];
  String get id => '${widget.p['id']}';
  @override void initState() {
    super.initState();
    if (widget.p['cover'] != null) return;
    final c = _thumbCache[id];
    if (c != null) { th = c; return; }
    load();
  }
  Future<void> load() async {
    try {
      final x = await getJ('/playlists/$id');
      final l = <String>[for (final s in (x['songs'] ?? []) as List) if (s['thumbnail'] != null) '${s['thumbnail']}'];
      _thumbCache[id] = l.take(4).toList();
      if (mounted) setState(() => th = _thumbCache[id]!);
    } catch (_) {}
  }
  @override
  Widget build(BuildContext c) => widget.p['cover'] != null
    ? coverBox(widget.p['cover'], widget.size, radius: 14)
    : mosaic(th, widget.size, radius: 14);
}

Future<void> songSheet(BuildContext c, Map s) async {
  List pls = [];
  try { final x = await getJ('/playlists'); if (x is List) pls = x; } catch (_) {}
  if (!c.mounted) return;
  final k = EvelynColors.of(c);
  showModalBottomSheet(context: c, backgroundColor: k.bg.withOpacity((0.6 + 0.36 * (1 - ThemePrefs.glassClear.value)).clamp(0.0, 1.0).toDouble()),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (d) => SafeArea(child: ListView(shrinkWrap: true, children: [
      ListTile(leading: Icon(PhosphorIconsRegular.queue, color: k.fg),
        title: Text(c.t('play_next')),
        onTap: () { addNext(s); Navigator.pop(d); snack(c, c.t('queued')); }),
      ListTile(leading: Icon(PhosphorIconsRegular.plus, color: k.fg),
        title: Text(c.t('new_playlist')),
        onTap: () async {
          Navigator.pop(d);
          final n = await askName(c, c.t('new_playlist'));
          if (n == null) return;
          try {
            final r = await http.post(Uri.parse('$apiUrl/playlists'), headers: hdr,
              body: '{"name":${jsonStr(n)}}');
            final id = RegExp(r'"id":"([^"]+)"').firstMatch(r.body)?.group(1);
            if (id != null) await postJ('/playlists/$id/songs', s);
            if (c.mounted) snack(c, c.t('added_to').replaceAll('{n}', n));
          } catch (_) {}
        }),
      Divider(height: 1, color: k.glassBorder),
      for (final p in pls) ListTile(
        leading: coverBox(p['cover'], 40), title: Text('${p['name']}'),
        onTap: () async {
          Navigator.pop(d);
          await postJ('/playlists/${p['id']}/songs', s);
          if (c.mounted) snack(c, c.t('added_to').replaceAll('{n}', '${p['name']}'));
        }),
    ])));
}

class SongTile extends StatelessWidget {
  final Map s; final VoidCallback? onRemove, onPlay;
  const SongTile(this.s, {super.key, this.onRemove, this.onPlay});
  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final tile0 = ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onPlay ?? () => playSong(s),
      onLongPress: () => songSheet(c, s),
      leading: coverBox(s['thumbnail'], 52),
      title: Text('${s['title']}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(color: k.sub)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(fmt(s['duration']), style: TextStyle(color: k.sub, fontSize: 12)),
        if (onRemove == null) ValueListenableBuilder<Set<String>>(
          valueListenable: likedIds,
          builder: (_, ids, __) {
            final on = ids.contains('${s['id']}');
            return IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(on ? PhosphorIconsFill.heart : PhosphorIconsRegular.heart,
                size: 22, color: on ? k.fg : k.sub),
              onPressed: () => toggleLike(s));
          }),
        IconButton(
          icon: Icon(onRemove != null ? PhosphorIconsRegular.x : PhosphorIconsRegular.dotsThreeVertical, color: k.fg),
          onPressed: onRemove ?? () => songSheet(c, s)),
      ]));
    final tile = Padding(padding: const EdgeInsets.only(bottom: 8), child: Glass(radius: 16, blur: 14, pad: const EdgeInsets.symmetric(horizontal: 10), child: tile0));
    if (onRemove != null) return tile;
    return Dismissible(
      key: ValueKey('sw-${s['id']}'),
      direction: DismissDirection.startToEnd,
      background: Container(color: k.fg.withOpacity(0.2),
        alignment: Alignment.centerLeft, padding: const EdgeInsets.only(left: 20),
        child: Icon(PhosphorIconsRegular.queue, color: k.fg)),
      confirmDismiss: (_) async { addNext(s); snack(c, c.t('queued')); return false; },
      child: tile);
  }
}

class PlaylistsPage extends StatefulWidget {
  const PlaylistsPage({super.key});
  @override State<PlaylistsPage> createState() => _PP();
}
class _PP extends State<PlaylistsPage> {
  List items = [];
  bool showLiked = false;
  List liked = [];
  Future<void> loadLikedList() async {
    try {
      final x = await getJ('/liked');
      if (x is List && mounted) setState(() => liked = x);
    } catch (_) {}
  }
  Widget chip(BuildContext c, String label, bool on, VoidCallback f) {
    final k = EvelynColors.of(c);
    return Padding(padding: const EdgeInsets.only(right: 8), child: GestureDetector(
      behavior: HitTestBehavior.opaque, onTap: f,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: on ? k.fg : k.fg.withOpacity(0.08),
          borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: TextStyle(
          fontWeight: FontWeight.w600, fontSize: 14,
          color: on ? k.bg : k.fg)))));
  }
  @override void initState() { super.initState(); load(); loadLikedList(); }
  Future<void> load() async {
    try {
      final x = await getJ('/playlists');
      if (x is List && mounted) { _thumbCache.clear(); setState(() => items = x); }
    } catch (_) {}
  }
  Future<void> create() async {
    final n = await askName(context, context.t('new_playlist'));
    if (n == null) return;
    await postJ('/playlists', {'name': n});
    load();
  }
  Widget circleBtn(IconData i, VoidCallback f) => GestureDetector(behavior: HitTestBehavior.opaque, onTap: f,
    child: Padding(padding: const EdgeInsets.only(left: 10),
      child: Glass(radius: 22, pad: const EdgeInsets.all(11), child: Icon(i, size: 20))));
  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 150), children: [
      Padding(padding: const EdgeInsets.only(top: 18, bottom: 18), child: Row(
        crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.t('playlists'), style: serif(38, w: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(c.t('pl_count').replaceAll('{n}', '${items.length}'),
              style: TextStyle(color: k.sub, fontSize: 13)),
          ])),
          circleBtn(PhosphorIconsRegular.link, () async {
            await Navigator.push(c, MaterialPageRoute(builder: (_) => const ImportPage()));
            load();
          }),
          circleBtn(PhosphorIconsRegular.plus, create),
        ])),
      Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [
        chip(c, c.t('playlists'), !showLiked, () => setState(() => showLiked = false)),
        chip(c, c.t('liked'), showLiked, () { setState(() => showLiked = true); loadLikedList(); }),
      ])),
      if (!showLiked && items.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(c.t('no_playlists'), textAlign: TextAlign.center, style: TextStyle(color: k.sub, height: 1.5))),
      if (showLiked && liked.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(c.t('liked_empty'), textAlign: TextAlign.center, style: TextStyle(color: k.sub, height: 1.5))),
      if (showLiked) for (final s in liked) SongTile(Map.from(s),
        onPlay: () => playContext(liked.map((e) => Map.from(e)).toList(), start: liked.indexOf(s))),
      if (!showLiked) GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: (MediaQuery.of(c).size.width / 200).floor().clamp(2, 6), mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.74,
        children: [for (final p in items) GestureDetector(
          key: ValueKey('${p['id']}-${p['count']}-${p['cover']}'),
          onTap: () async {
            await Navigator.push(c, MaterialPageRoute(builder: (_) => PlaylistDetail(Map.from(p))));
            load();
          },
          child: Glass(radius: 22, pad: const EdgeInsets.all(10), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              AspectRatio(aspectRatio: 1,
                child: LayoutBuilder(builder: (_, cs) => PlaylistCover(Map.from(p), cs.maxWidth))),
              const SizedBox(height: 10),
              Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(c.t('songs_n').replaceAll('{n}', '${p['count']}'),
                style: TextStyle(color: k.sub, fontSize: 12)),
            ])))]),
      const SizedBox(height: 16),
    ]);
  }
}

class PlaylistDetail extends StatefulWidget {
  final Map p;
  const PlaylistDetail(this.p, {super.key});
  @override State<PlaylistDetail> createState() => _PD();
}
class _PD extends State<PlaylistDetail> {
  late String name = '${widget.p['name']}';
  bool pub = false;

  String? cover, code; List songs = [];
  String get id => '${widget.p['id']}';
  @override void initState() { super.initState();
    cover = widget.p['cover']; code = widget.p['code'];
    pub = widget.p['is_public'] == true || widget.p['pub'] == true; load(); }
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
      if (r.statusCode == 200) { await load(); if (mounted) snack(context, context.t('cover_changed')); }
      else if (mounted) snack(context, context.t('upload_fail'));
    } catch (_) { if (mounted) snack(context, context.t('upload_fail')); }
  }
  Future<void> togglePub(bool v) async {
    try {
      final r = await http.patch(Uri.parse('$apiUrl/playlists/$id/visibility'),
        headers: hdr, body: '{"is_public": $v}');
      if (r.statusCode == 200 && mounted) setState(() => pub = v);
      if (mounted) snack(context, v ? 'Playlist tampil di profil' : 'Playlist disembunyikan dari profil');
    } catch (_) { if (mounted) snack(context, 'Gagal mengubah'); }
  }

  Future<void> rename() async {
    final n = await askName(context, context.t('rename'), name);
    if (n == null) return;
    await http.patch(Uri.parse('$apiUrl/playlists/$id'), headers: hdr, body: '{"name":${jsonStr(n)}}');
    load();
  }
  Future<void> remove() async {
    await http.delete(Uri.parse('$apiUrl/playlists/$id'), headers: hdr);
    if (mounted) Navigator.pop(context);
  }
  void shareIt() => Share.share(context.t('share_text')
    .replaceAll('{n}', name).replaceAll('{u}', 'https://evelynn.biz.id/$code'));

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final thumbs = [for (final s in songs) if (s['thumbnail'] != null) '${s['thumbnail']}'].take(4).toList();
    final side = MediaQuery.of(c).size.width * 0.58;
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          Row(children: [
            IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.pop(c)),
            const Spacer(),
            IconButton(icon: const Icon(PhosphorIconsRegular.imageSquare), onPressed: songs.isEmpty ? null : () async {
              final ch = await pickPosterSongs(c, songs);
              if (ch == null || ch.isEmpty || !c.mounted) return;
              Navigator.push(c, MaterialPageRoute(builder: (_) => PosterPage(s: ch.first, songs: ch)));
            }),
            IconButton(icon: const Icon(PhosphorIconsRegular.share), onPressed: shareIt),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'rename') rename();
                else if (v == 'pub') togglePub(!pub);
                else if (v == 'del') remove();
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(c.t('rename'))),
                PopupMenuItem(value: 'pub', child: Row(children: [
                  Icon(pub ? PhosphorIconsRegular.eye : PhosphorIconsRegular.eyeSlash, size: 18,
                    color: Colors.white.withOpacity(0.8)),
                  const SizedBox(width: 10),
                  Text(pub ? 'Sembunyikan dari profil' : 'Tampilkan di profil'),
                ])),
                PopupMenuItem(value: 'del', child: Text(c.t('delete_pl'))),
              ]),
          ]),
          const SizedBox(height: 4),
          Center(child: GestureDetector(onTap: pickCover, child: Stack(alignment: Alignment.bottomRight, children: [
            Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 30, offset: Offset(0, 14))]),
              child: cover == null ? mosaic(thumbs, side, radius: 18) : coverBox(cover, side, radius: 18)),
            Container(margin: const EdgeInsets.all(8), padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(PhosphorIconsRegular.camera, size: 18, color: Colors.white)),
          ]))),
          const SizedBox(height: 24),
          Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: serif(32, w: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(c.t('songs_n').replaceAll('{n}', '${songs.length}'), style: TextStyle(color: k.sub, fontSize: 13)),
          const SizedBox(height: 16),
          Row(children: [
            ValueListenableBuilder<bool>(valueListenable: shuffleOn, builder: (_, on, __) => IconButton(
              iconSize: 28, icon: Icon(PhosphorIconsRegular.shuffle, color: on ? k.fg : k.sub),
              onPressed: () => setShuffle(!on))),
            const Spacer(),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: k.fg, foregroundColor: k.bg,
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14), shape: const StadiumBorder()),
              onPressed: songs.isEmpty ? null : () => playContext(songs.map((e) => Map.from(e)).toList()),
              icon: const Icon(PhosphorIconsFill.play), label: Text(c.t('play_all'))),
          ]),
          const SizedBox(height: 10),
          if (songs.isEmpty) Padding(padding: const EdgeInsets.all(16),
            child: Text(c.t('empty_pl'), style: TextStyle(color: k.sub))),
          for (final s in songs) SongTile(Map.from(s),
            onPlay: () => playContext(songs.map((e) => Map.from(e)).toList(), start: songs.indexOf(s)),
            onRemove: () async {
            await http.delete(Uri.parse('$apiUrl/playlists/$id/songs/${s['id']}'), headers: hdr);
            load();
          }),
          const SizedBox(height: 12),
        ])),
        const MiniPlayer(),
      ])),
    ]));
  }
}
