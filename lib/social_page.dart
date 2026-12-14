import 'dart:async';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'user_profile_page.dart' show openProfileSheet;
import 'main.dart';
import 'playlists.dart';
import 'theme.dart';
import 'chat_page.dart';
import 'report_dialog.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

Widget avatarBox(dynamic url, double r) {
  final u = url?.toString() ?? '';
  return CircleAvatar(radius: r, backgroundColor: Colors.white12,
    backgroundImage: u.isNotEmpty ? NetworkImage(u) : null,
    child: u.isEmpty ? Icon(PhosphorIconsRegular.user, size: r) : null);
}

Widget followBtn(bool on, VoidCallback onTap) => on
  ? OutlinedButton(onPressed: onTap,
      style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
      child: const Text('Mengikuti'))
  : Builder(builder: (c) => FilledButton(onPressed: onTap,
      style: FilledButton.styleFrom(backgroundColor: EvelynColors.of(c).fg,
        foregroundColor: EvelynColors.of(c).bg, shape: const StadiumBorder()),
      child: const Text('Ikuti')));

class SocialPage extends StatefulWidget {
  const SocialPage({super.key});
  @override
  State<SocialPage> createState() => _SocialPageState();
}

class _SocialPageState extends State<SocialPage> {
  final _q = TextEditingController();
  Timer? _t;
  List _res = [];
  bool _busy = false, _err = false;

  @override
  void dispose() { _t?.cancel(); _q.dispose(); super.dispose(); }

  void _onChange(String v) {
    _t?.cancel();
    final q = v.trim();
    if (q.length < 2) { setState(() { _res = []; _busy = false; _err = false; }); return; }
    _t = Timer(const Duration(milliseconds: 400), () => _search(q));
  }

  Future<void> _search(String q) async {
    setState(() { _busy = true; _err = false; });
    try {
      final x = await getJ('/users/search?q=${Uri.encodeQueryComponent(q)}');
      if (!mounted || q != _q.text.trim()) return;
      setState(() { _res = x is List ? x : []; _busy = false; });
    } catch (_) {
      if (mounted) setState(() { _busy = false; _err = true; });
    }
  }

  void _toggle(int i) {
    final u = Map<String, dynamic>.from(_res[i] as Map);
    final on = u['following'] == true;
    postJ(on ? '/unfollow/${u['id']}' : '/follow/${u['id']}', {});
    u['following'] = !on;
    setState(() => _res[i] = u);
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final short = _q.text.trim().length < 2;
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Align(alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => openPage(c, 'Pesan', const ChatListPage()),
          icon: const Icon(PhosphorIconsRegular.chatCircle), label: const Text('Pesan')))),
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: TextField(
        controller: _q, onChanged: _onChange, textInputAction: TextInputAction.search,
        decoration: InputDecoration(hintText: 'Cari pengguna',
          prefixIcon: const Icon(PhosphorIconsRegular.magnifyingGlass), filled: true, fillColor: k.glassA,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none)))),
      if (_busy) const LinearProgressIndicator(minHeight: 2),
      Expanded(child: _res.isEmpty
        ? Center(child: Text(_err ? 'Gagal memuat' : short ? 'Ketik minimal 2 huruf' : _busy ? '' : 'Tidak ditemukan',
            style: TextStyle(color: k.sub)))
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: _res.length,
            itemBuilder: (_, i) {
              final u = _res[i] as Map;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: avatarBox(u['avatar_url'], 24),
                title: Text('${u['display_name'] ?? u['username']}', maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('@${u['username']}${u['moots'] == true ? '  ·  Moots' : ''}', style: TextStyle(color: k.sub)),
                trailing: followBtn(u['following'] == true, () => _toggle(i)),
                onTap: () => openProfileSheet(c, '${u['id']}'));
            })),
    ]);
  }
}

class UserPage extends StatefulWidget {
  final String id;
  const UserPage({super.key, required this.id});
  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  Map? u;
  bool err = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final x = await getJ('/users/${widget.id}');
      if (!mounted) return;
      setState(() { if (x is Map) { u = x; } else { err = true; } });
    } catch (_) {
      if (mounted) setState(() => err = true);
    }
  }

  Future<void> _msg(BuildContext c) async {
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/with/${widget.id}'), headers: hdr, body: '{}');
      final j = jsonDecode(r.body);
      if (r.statusCode == 200 && j is Map && j['id'] != null) {
        if (!mounted) return;
        openPage(c, '${u?['display_name'] ?? u?['username'] ?? ''}', ChatPage(cid: '${j['id']}', user: Map.from(u ?? {})));
      } else if (mounted) {
        ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('Hanya bisa chat dengan Moots (saling follow)')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('Gagal membuka percakapan')));
    }
  }

  void _follow() {
    final m = Map<String, dynamic>.from(u!);
    final on = m['following'] == true;
    postJ(on ? '/unfollow/${widget.id}' : '/follow/${widget.id}', {});
    final f = m['followers'] is int ? m['followers'] as int : 0;
    m['following'] = !on;
    m['followers'] = on ? (f > 0 ? f - 1 : 0) : f + 1;
    setState(() => u = m);
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    if (err) return Center(child: Text('Gagal memuat', style: TextStyle(color: k.sub)));
    final d = u;
    if (d == null) return const Center(child: CircularProgressIndicator());
    final banner = d['banner_url']?.toString() ?? '';
    final nowM = d['now'] is Map ? d['now'] as Map : null;
    final pls = d['playlists'] is List ? d['playlists'] as List : const [];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(EvelynTheme.rCard),
        child: Container(height: 140, color: k.glassA,
          child: banner.isNotEmpty
            ? Image.network(banner, fit: BoxFit.cover, width: double.infinity, height: 140,
                errorBuilder: (_, __, ___) => const SizedBox.shrink())
            : null)),
      const SizedBox(height: 12),
      Row(children: [
        avatarBox(d['avatar_url'], 32),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${d['display_name'] ?? d['username']}', maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text('@${d['username']}', style: TextStyle(color: k.sub)),
        ])),
        if (d['self'] != true) followBtn(d['following'] == true, _follow),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        GestureDetector(
          onTap: () => openPage(c, 'Pengikut', FollowListPage(uid: widget.id, mode: 'followers')),
          child: Text('${d['followers'] ?? 0} pengikut', style: TextStyle(color: k.sub))),
        Text('  ·  ', style: TextStyle(color: k.sub)),
        GestureDetector(
          onTap: () => openPage(c, 'Mengikuti', FollowListPage(uid: widget.id, mode: 'following')),
          child: Text('${d['following_count'] ?? 0} mengikuti', style: TextStyle(color: k.sub))),
        if (d['moots'] == true) ...[
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: k.fg.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
            child: Text('Moots', style: TextStyle(color: k.fg, fontSize: 11, fontWeight: FontWeight.w700))),
        ],
      ]),
      if (nowM != null && nowM['title'] != null) ...[
        const SizedBox(height: 16),
        Glass(child: Row(children: [
          coverBox(nowM['thumbnail']?.toString(), 44),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Sedang diputar', style: TextStyle(color: k.sub, fontSize: 12)),
            Text('${nowM['title']}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${nowM['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: k.sub)),
          ])),
          if (nowM['id'] != null) IconButton(icon: const Icon(PhosphorIconsFill.play),
            onPressed: () => playContext([Map.from(nowM)])),
        ])),
      ],
      const SizedBox(height: 20),
      if (d['moots'] == true && d['self'] != true) Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: k.fg, foregroundColor: k.bg, shape: const StadiumBorder()),
          onPressed: () => _msg(c),
          icon: const Icon(PhosphorIconsRegular.chatCircle), label: const Text('Kirim pesan'))),
      if (d['self'] != true) Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextButton.icon(
          onPressed: () => showReportDialog(context,
            auth: hdr, title: '${d['display_name'] ?? d['username'] ?? ''}',
            userId: '${widget.id}', space: 'profile',
            onDone: (m) async => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)))),
          icon: Icon(PhosphorIconsRegular.flag, size: 18, color: k.sub),
          label: Text('Laporkan pengguna', style: TextStyle(color: k.sub, fontSize: 13)))),
      const Text('Playlist', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      if (pls.isEmpty) Padding(padding: const EdgeInsets.only(top: 12),
        child: Text('Belum ada playlist publik', style: TextStyle(color: k.sub))),
      for (final p in pls) ListTile(
        contentPadding: EdgeInsets.zero,
        leading: coverBox(p['cover']?.toString(), 52),
        title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${p['count'] ?? 0} lagu', style: TextStyle(color: k.sub)),
        onTap: () => openPage(c, '${p['name']}',
          PubPlaylist(uid: widget.id, pid: '${p['id']}'))),
    ]);
  }
}

class PubPlaylist extends StatefulWidget {
  final String uid, pid;
  const PubPlaylist({super.key, required this.uid, required this.pid});
  @override
  State<PubPlaylist> createState() => _PubPlaylistState();
}

class _PubPlaylistState extends State<PubPlaylist> {
  List<Map> songs = [];
  bool loaded = false, err = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final x = await getJ('/users/${widget.uid}/playlists/${widget.pid}');
      final raw = x is Map ? x['songs'] : null;
      if (!mounted) return;
      setState(() {
        songs = <Map>[if (raw is List) for (final e in raw) if (e is Map) Map.from(e)];
        loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() { err = true; loaded = true; });
    }
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    if (!loaded) return const Center(child: CircularProgressIndicator());
    if (err) return Center(child: Text('Gagal memuat', style: TextStyle(color: k.sub)));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: songs.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: k.fg,
                foregroundColor: k.bg, shape: const StadiumBorder()),
              onPressed: songs.isEmpty ? null : () => playContext(songs),
              icon: const Icon(PhosphorIconsFill.play), label: const Text('Putar')),
            const SizedBox(width: 12),
            Text('${songs.length} lagu', style: TextStyle(color: k.sub)),
          ]));
        }
        return SongTile(songs[i - 1], onPlay: () => playContext(songs, start: i - 1));
      });
  }
}

class FollowListPage extends StatefulWidget {
  final String uid, mode;
  const FollowListPage({super.key, required this.uid, required this.mode});
  @override
  State<FollowListPage> createState() => _FollowListPageState();
}

class _FollowListPageState extends State<FollowListPage> {
  List users = [];
  bool loaded = false, err = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final x = await getJ('/users/${widget.uid}/${widget.mode}');
      if (!mounted) return;
      setState(() { users = x is List ? x : []; loaded = true; err = false; });
    } catch (_) {
      if (mounted) setState(() { err = true; loaded = true; });
    }
  }

  void _toggle(int i) {
    final u = Map<String, dynamic>.from(users[i] as Map);
    final on = u['following'] == true;
    postJ(on ? '/unfollow/${u['id']}' : '/follow/${u['id']}', {});
    u['following'] = !on;
    setState(() => users[i] = u);
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    if (!loaded) return const Center(child: CircularProgressIndicator());
    if (err) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Gagal memuat', style: TextStyle(color: k.sub)),
          TextButton(onPressed: () { setState(() => loaded = false); _load(); }, child: const Text('Coba lagi')),
        ]),
      );
    }
    if (users.isEmpty) {
      return Center(child: Text(widget.mode == 'followers' ? 'Belum ada pengikut' : 'Belum mengikuti siapa pun',
          style: TextStyle(color: k.sub)));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: users.length,
      itemBuilder: (_, i) {
        final u = users[i] as Map;
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: avatarBox(u['avatar_url'], 24),
          title: Text('${u['display_name'] ?? u['username']}', maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('@${u['username']}${u['moots'] == true ? '  ·  Moots' : ''}',
              style: TextStyle(color: k.sub)),
          trailing: u['self'] == true ? null : followBtn(u['following'] == true, () => _toggle(i)),
          onTap: () => openProfileSheet(c, '${u['id']}'),
        );
      },
    );
  }
}
