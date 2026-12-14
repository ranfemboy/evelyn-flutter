// Profil pengguna gaya Discord mobile (Tugas 1): modal bottom sheet ~92%,
// banner + avatar overlap + 3 tab (Main / Playlist / Activity).
// Dipertahankan: bendera laporan + bottom sheet laporan, tombol Pesan,
// TANPA email/nomor HP, baris hanya tampil jika datanya ada.
// Semua ukuran/label di profile_style.dart.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart' show apiUrl, token, hdr, getJ, openPage, playContext;
import 'profile_style.dart';
import 'owner_badge.dart' show ownerNameRow;
import 'emoji.dart' show EmojiText;
import 'chat_page.dart' show ChatPage;
import 'report_dialog.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Buka profil sebagai modal bottom sheet gaya Discord.
Future<void> openProfileSheet(BuildContext c, String userId) {
  return showModalBottomSheet(
    context: c,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    builder: (_) => UserProfilePage(userId: userId),
  );
}

class UserProfilePage extends StatefulWidget {
  final String userId;
  const UserProfilePage({super.key, required this.userId});
  @override State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  Map? u;
  bool loading = true, err = false, reported = false;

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
      final r = await http.post(Uri.parse('$apiUrl/chat/with/${widget.userId}'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'}, body: '{}');
      dynamic m;
      try { m = jsonDecode(r.body); } catch (_) { m = null; }
      if (r.statusCode == 200 && m is Map && m['id'] != null && mounted) {
        Navigator.of(context).pop();
        openPage(context, '${u?['display_name'] ?? u?['username'] ?? ''}',
          ChatPage(cid: '${m['id']}', user: Map.from(u ?? {})));
      } else if (mounted) {
        _snack('Hanya bisa chat dengan Moots (saling follow)');
      }
    } catch (_) { if (mounted) _snack('Gagal membuka percakapan'); }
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
    final isSelf = u?['self'] == true;
    // Perbaikan: sheet TIDAK memotong isi (avatar boleh keluar batas stack);
    // sudut atas dibulatkan lewat ClipRRect khusus banner.
    return DraggableScrollableSheet(
      initialChildSize: ProfileStyle.sheetFactor,
      maxChildSize: ProfileStyle.sheetFactor,
      minChildSize: 0.5,
      builder: (_, sc) => Container(
        decoration: const BoxDecoration(
          color: ProfileStyle.sheetBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(ProfileStyle.sheetRadius))),
        child: DefaultTabController(length: ProfileStyle.tabs.length, child: Column(children: [
          Expanded(child: loading
            ? const Center(child: SizedBox(width: 26, height: 26,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
            : err
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(PhosphorIconsRegular.cloudSlash, size: 40, color: Colors.white38),
                  const SizedBox(height: 10),
                  const Text('Gagal memuat profil', style: TextStyle(color: Colors.white70)),
                  TextButton(onPressed: _load, child: const Text('Coba lagi')),
                ]))
              : NestedScrollView(
                  controller: sc,
                  headerSliverBuilder: (_, __) => [_header(isSelf)],
                  body: Column(children: [
                    TabBar(
                      indicatorColor: Colors.white,
                      indicatorSize: TabBarIndicatorSize.label,
                      indicatorWeight: ProfileStyle.tabUnderlineH,
                      labelColor: Colors.white,
                      labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                      unselectedLabelColor: Colors.white38,
                      dividerColor: Colors.white.withOpacity(0.08),
                      tabs: [for (final t in ProfileStyle.tabs) Tab(text: t)]),
                    Expanded(child: TabBarView(children: [
                      _MainTab(u: u),
                      _PlaylistTab(u: u),
                      _ActivityTab(u: u),
                    ])),
                  ])),
            ),
        ]))),
    );
  }

  Widget _header(bool isSelf) => SliverToBoxAdapter(child: Column(children: [
    Stack(clipBehavior: Clip.none, children: [
      // Banner (lebar penuh, 120dp, sudut atas rounded ikut sheet, BoxFit.cover)
      ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(ProfileStyle.sheetRadius)),
        child: Container(height: ProfileStyle.bannerH, width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.transparent,
            image: '${u?['banner_url'] ?? ''}'.isNotEmpty
              ? DecorationImage(image: NetworkImage('${u?['banner_url']}'), fit: BoxFit.cover)
              : null,
            gradient: '${u?['banner_url'] ?? ''}'.isNotEmpty
              ? null
              : const LinearGradient(colors: ProfileStyle.bannerFallback,
                  begin: Alignment.topLeft, end: Alignment.bottomRight))),
      ),
      // Handle putih kecil di tengah atas, menimpa banner
      Positioned(top: 6, left: (MediaQuery.of(context).size.width - ProfileStyle.handleW) / 2,
        child: Container(width: ProfileStyle.handleW, height: ProfileStyle.handleH,
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.9),
            borderRadius: BorderRadius.circular(99)))),
      // Bendera laporan: kotak rounded 36dp, latar hitam 54% (terlihat di banner gelap/terang)
      if (!isSelf)
        Positioned(top: ProfileStyle.flagMargin, right: ProfileStyle.flagMargin,
          child: _flagBtn()),
      // Avatar 72dp + ring 4dp (total 80dp), separuh di atas banner, rata kiri
      Positioned(top: ProfileStyle.bannerH - ProfileStyle.avatarTotal / 2,
        left: ProfileStyle.avatarLeft, child: _avatar()),
    ]),
    _identityBlock,
  ]));

  Widget _flagBtn() => GestureDetector(
    onTap: reported ? null : _report,
    child: Container(width: ProfileStyle.flagBtn, height: ProfileStyle.flagBtn,
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.54),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.18), width: 1)),
      child: Icon(reported ? PhosphorIconsFill.flag : PhosphorIconsRegular.flag,
        size: 19, color: reported ? Colors.white38 : Colors.white)),
  );

  Widget _avatar() {
    final name = '${u?['display_name'] ?? u?['username'] ?? ''}';
    return Stack(clipBehavior: Clip.none, children: [
      Container(padding: const EdgeInsets.all(ProfileStyle.avatarRing),
        decoration: const BoxDecoration(color: ProfileStyle.sheetBg, shape: BoxShape.circle),
        child: CircleAvatar(radius: ProfileStyle.avatarR,
          backgroundColor: Colors.white.withOpacity(0.1),
          backgroundImage: '${u?['avatar_url'] ?? ''}'.isNotEmpty ? NetworkImage('${u?['avatar_url']}') : null,
          child: '${u?['avatar_url'] ?? ''}'.isEmpty
            ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))
            : null)),
      // Titik status 16dp + ring 3dp (jika datanya ada)
      if (u?['now'] != null)
        Positioned(right: 0, bottom: 0, child: Container(width: 16, height: 16,
          decoration: BoxDecoration(color: Colors.white,
            shape: BoxShape.circle, border: Border.all(color: ProfileStyle.sheetBg, width: 3)))),
    ]);
  }

  // ==== identitas + tombol aksi ====
  Widget get _identityBlock => Padding(
    padding: const EdgeInsets.fromLTRB(ProfileStyle.avatarLeft, 8, 16, 0),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ownerNameRow(u?['is_owner'] == true, '${u?['display_name'] ?? u?['username'] ?? ''}',
        const TextStyle(color: Colors.white,
          fontSize: ProfileStyle.nameSize, fontWeight: FontWeight.w800),
        badgeSize: ProfileStyle.nameSize * 0.8),
      Text('@${u?['username'] ?? ''}',
        style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: ProfileStyle.usernameSize)),
      // "Playing music: ..." — tampil di semua tab
      if (u?['now'] != null)
        Padding(padding: const EdgeInsets.only(top: 4), child: Row(children: [
          const Icon(PhosphorIconsRegular.waveform, size: 14, color: Colors.white70),
          const SizedBox(width: 4),
          Expanded(child: Text(
            'Playing music: ${u?['now']['title'] ?? ''} - ${u?['now']['artist'] ?? ''}',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 13))),
        ])),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, height: ProfileStyle.actionH, child: _bigBtn(
        u?['self'] == true ? PhosphorIconsRegular.pencil : PhosphorIconsRegular.chatCircle,
        u?['self'] == true ? 'Edit profil' : 'Pesan',
        u?['self'] == true ? null : _openChat)),
      const SizedBox(height: 4),
    ]));

  // Tombol lebar penuh terisi (tanpa garis tepi)
  Widget _bigBtn(IconData i, String label, VoidCallback? f) => GestureDetector(
    onTap: f,
    child: Container(height: ProfileStyle.actionH,
      decoration: BoxDecoration(color: ProfileStyle.actionBg,
        borderRadius: BorderRadius.circular(12)),
      alignment: Alignment.center,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 18, color: f == null ? Colors.white38 : Colors.white),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: f == null ? Colors.white38 : Colors.white,
          fontWeight: FontWeight.w600)),
      ])));
}

// ==================== TAB MAIN ====================
class _MainTab extends StatelessWidget {
  final Map? u;
  const _MainTab({required this.u});
  @override
  Widget build(BuildContext c) {
    final bio = '${u?['bio'] ?? ''}';
    final isSelf = u?['self'] == true;
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (bio.trim().isNotEmpty) ...[
        _sectionTitle('Bio'),
        EmojiText(bio, style: const TextStyle(color: Colors.white, height: 1.4)),
        const SizedBox(height: 18),
      ],
      if (!isSelf) _MutualSection(u: u),
    ]);
  }
  Widget _sectionTitle(String s) => Padding(padding: const EdgeInsets.only(bottom: 6),
    child: Text(s.toUpperCase(), style: TextStyle(color: Colors.white.withOpacity(0.45),
      fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)));
}

class _MutualSection extends StatefulWidget {
  final Map? u;
  const _MutualSection({required this.u});
  @override State<_MutualSection> createState() => _MutualSectionState();
}

class _MutualSectionState extends State<_MutualSection> {
  Map? d; bool load = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final x = await getJ('/users/${widget.u?['id']}/mutual');
      if (mounted) setState(() { if (x is Map) d = x; load = false; });
    } catch (_) { if (mounted) setState(() => load = false); }
  }
  @override
  Widget build(BuildContext c) {
    if (load) return Padding(padding: const EdgeInsets.only(top: 4),
      child: Container(height: 44, decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04), borderRadius: BorderRadius.circular(10))));
    final users = (d?['users'] ?? []) as List;
    if (users.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${d?['total'] ?? 0} Mutual Friends',
        style: TextStyle(color: Colors.white.withOpacity(0.45),
          fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
      const SizedBox(height: 6),
      for (final m in users)
        ListTile(contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(radius: ProfileStyle.mutualAvatarR,
            backgroundColor: Colors.white.withOpacity(0.1),
            backgroundImage: '${m['avatar_url'] ?? ''}'.isNotEmpty
              ? NetworkImage('${m['avatar_url']}') : null,
            child: '${m['avatar_url'] ?? ''}'.isEmpty
              ? Text('${m['display_name'] ?? ''}'.isNotEmpty
                  ? '${m['display_name']}'[0].toUpperCase() : '?',
                  style: const TextStyle(color: Colors.white)) : null),
          title: Text('${m['display_name'] ?? ''}', maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          subtitle: Text('@${m['username'] ?? ''}',
            style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 12)),
          onTap: () => openProfileSheet(c, '${m['id']}')),
    ]);
  }
}

// ==================== TAB PLAYLIST ====================
class _PlaylistTab extends StatefulWidget {
  final Map? u;
  const _PlaylistTab({required this.u});
  @override State<_PlaylistTab> createState() => _PlaylistTabState();
}

class _PlaylistTabState extends State<_PlaylistTab> {
  late Future<List> _f;
  @override void initState() { super.initState(); _f = _load(); }
  Future<List> _load() async {
    try { final x = await getJ('/users/${widget.u?['id']}/playlists'); return x is List ? x : []; }
    catch (_) { return []; }
  }
  @override
  Widget build(BuildContext c) => FutureBuilder<List>(
    future: _f,
    builder: (_, sn) {
      if (sn.connectionState != ConnectionState.done) return _skeleton(c);
      final l = sn.data ?? [];
      if (l.isEmpty) return const Center(child: Text('Belum ada playlist yang dipublikasikan',
        style: TextStyle(color: Colors.white38)));
      // lebar kolom dihitung dari lebar layar (bukan aspect ratio tebakan)
      final colW = (MediaQuery.of(c).size.width
        - ProfileStyle.plPaddingH * 2 - ProfileStyle.plGap) / ProfileStyle.plColumns;
      final delegate = SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: ProfileStyle.plColumns,
        mainAxisExtent: colW + ProfileStyle.plTextH,
        mainAxisSpacing: ProfileStyle.plGap, crossAxisSpacing: ProfileStyle.plGap);
      return GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: ProfileStyle.plPaddingH, vertical: 12),
        gridDelegate: delegate, itemCount: l.length,
        itemBuilder: (_, i) => _PlCard(uid: '${widget.u?['id']}', p: Map<String, dynamic>.from(l[i])));
    });
  Widget _skeleton(BuildContext c) {
    final colW = (MediaQuery.of(c).size.width
      - ProfileStyle.plPaddingH * 2 - ProfileStyle.plGap) / ProfileStyle.plColumns;
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: ProfileStyle.plPaddingH, vertical: 12),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: ProfileStyle.plColumns,
        mainAxisExtent: colW + ProfileStyle.plTextH,
        mainAxisSpacing: ProfileStyle.plGap, crossAxisSpacing: ProfileStyle.plGap),
      itemCount: 4,
      itemBuilder: (_, __) => Container(decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(ProfileStyle.plRadius))));
  }
}

// Kartu playlist: sampul persegi selebar kolom penuh.
// Cover: cover_url playlist -> thumbnail lagu pertama (lazy) -> placeholder ikon.
class _PlCard extends StatefulWidget {
  final String uid; final Map<String, dynamic> p;
  const _PlCard({required this.uid, required this.p});
  @override State<_PlCard> createState() => _PlCardState();
}

class _PlCardState extends State<_PlCard> {
  String thumb = '';
  bool tried = false;
  @override
  void initState() {
    super.initState();
    thumb = '${widget.p['cover'] ?? ''}';
    if (thumb.isEmpty) _firstThumb();
  }
  Future<void> _firstThumb() async {
    if (tried) return;
    tried = true;
    try {
      final x = await getJ('/users/$uid/playlists/${widget.p['id']}');
      final songs = x is Map ? (x['songs'] ?? []) as List : [];
      final t = songs.isNotEmpty ? '${songs.first['thumbnail'] ?? ''}' : '';
      if (t.isNotEmpty && mounted) setState(() => thumb = t);
    } catch (_) {}
  }
  String get uid => widget.uid;
  @override
  Widget build(BuildContext c) => GestureDetector(
    onTap: () => Navigator.of(c).push(MaterialPageRoute(
      builder: (_) => _PublicPlaylistPage(uid: uid, pl: widget.p))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: ClipRRect(
        borderRadius: BorderRadius.circular(ProfileStyle.plRadius),
        child: SizedBox.expand(child: thumb.isNotEmpty
          ? Image.network(thumb, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _placeholder())
          : _placeholder()))),
      const SizedBox(height: 6),
      // judul bisa berisi emoji -> render gaya Apple
      EmojiText('${widget.p['name'] ?? ''}',
        style: const TextStyle(color: Colors.white, fontSize: 15,
          fontWeight: FontWeight.w600)),
      Text('${widget.p['count'] ?? 0} lagu',
        style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 13)),
    ]));
  Widget _placeholder() => Container(color: ProfileStyle.darkGray,
    alignment: Alignment.center,
    child: const Icon(PhosphorIconsRegular.queue, color: Colors.white24, size: 40));
}

// Detail playlist publik read-only (daftar lagu, putar, putar acak)
class _PublicPlaylistPage extends StatefulWidget {
  final String uid; final Map pl;
  const _PublicPlaylistPage({required this.uid, required this.pl});
  @override State<_PublicPlaylistPage> createState() => _PublicPlaylistPageState();
}

class _PublicPlaylistPageState extends State<_PublicPlaylistPage> {
  List songs = []; bool load = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final x = await getJ('/users/${widget.uid}/playlists/${widget.pl['id']}');
      if (mounted) setState(() { songs = x is Map ? (x['songs'] ?? []) : []; load = false; });
    } catch (_) { if (mounted) setState(() => load = false); }
  }
  @override
  Widget build(BuildContext c) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white,
      title: Text('${widget.pl['name'] ?? ''}', style: const TextStyle(color: Colors.white))),
    body: load
      ? const Center(child: SizedBox(width: 26, height: 26,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
      : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          Row(children: [
            Expanded(child: ElevatedButton.icon(
              onPressed: songs.isEmpty ? null : () => playContext(songs.map((e) => Map<String, dynamic>.from(e)).toList()),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.white,
                foregroundColor: Colors.black),
              icon: const Icon(PhosphorIconsFill.play), label: const Text('Putar'))),
            const SizedBox(width: 10),
            Expanded(child: ElevatedButton.icon(
              onPressed: songs.isEmpty ? null : () { final l = songs.map((e) => Map<String, dynamic>.from(e)).toList()..shuffle(); playContext(l); },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.white12,
                foregroundColor: Colors.white),
              icon: const Icon(PhosphorIconsRegular.shuffle), label: const Text('Acak'))),
          ]),
          const SizedBox(height: 10),
          for (var i = 0; i < songs.length; i++)
            ListTile(leading: ClipRRect(borderRadius: BorderRadius.circular(8),
                child: '${songs[i]['thumbnail'] ?? ''}'.isNotEmpty
                  ? Image.network('${songs[i]['thumbnail']}', width: 44, height: 44,
                      fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 44, height: 44))
                  : const SizedBox(width: 44, height: 44)),
              title: Text('${songs[i]['title'] ?? ''}', maxLines: 1,
                overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
              subtitle: Text('${songs[i]['artist'] ?? ''}', maxLines: 1,
                overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white38)),
              trailing: Text('${i + 1}', style: const TextStyle(color: Colors.white24)),
              onTap: () => playContext(songs.map((e) => Map<String, dynamic>.from(e)).toList(), start: i)),
        ]));
}

// ==================== TAB ACTIVITY ====================
class _ActivityTab extends StatefulWidget {
  final Map? u;
  const _ActivityTab({required this.u});
  @override State<_ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<_ActivityTab> {
  late Future<Map> _f;
  @override void initState() { super.initState(); _f = _load(); }
  Future<Map> _load() async {
    try {
      final x = await getJ('/users/${widget.u?['id']}/liked');
      return x is Map ? x : {'hidden': false, 'items': []};
    } catch (_) { return {'hidden': false, 'items': []}; }
  }
  @override
  Widget build(BuildContext c) {
    final np = widget.u?['now'];
    return FutureBuilder<Map>(
      future: _f,
      builder: (_, sn) {
        if (sn.connectionState != ConnectionState.done) {
          return ListView(padding: const EdgeInsets.all(16), children: [
            Container(height: 72, decoration: BoxDecoration(color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12))),
            const SizedBox(height: 18),
            for (var i = 0; i < 4; i++) Container(height: 52, margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(10))),
          ]);
        }
        final hidden = sn.data?['hidden'] == true;
        final items = (sn.data?['items'] ?? []) as List;
        if (hidden) return const Center(child: Text('Aktivitas disembunyikan',
          style: TextStyle(color: Colors.white38)));
        return ListView(padding: const EdgeInsets.all(16), children: [
          // (1) Playing music
          if (np != null) ...[
            Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.10))),
              child: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(8),
                  child: '${np['thumbnail'] ?? ''}'.isNotEmpty
                    ? Image.network('${np['thumbnail']}', width: ProfileStyle.npCover,
                        height: ProfileStyle.npCover, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox(width: ProfileStyle.npCover, height: ProfileStyle.npCover))
                    : const SizedBox(width: ProfileStyle.npCover, height: ProfileStyle.npCover)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Playing music', style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 11)),
                  Text('${np['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text('${np['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white38)),
                ])),
                const _Equalizer(),
              ])),
            const SizedBox(height: 18),
          ],
          // (2) Lagu paling disukai
          Text('Lagu paling disukai', style: TextStyle(color: Colors.white.withOpacity(0.45),
            fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
          const SizedBox(height: 6),
          if (items.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: Text('Belum ada lagu favorit', style: TextStyle(color: Colors.white38))))
          else
            for (var i = 0; i < items.length && i < ProfileStyle.likedMax; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text('${i + 1}', style: const TextStyle(color: Colors.white24, fontWeight: FontWeight.w700)),
                title: Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(8),
                    child: '${items[i]['thumbnail'] ?? ''}'.isNotEmpty
                      ? Image.network('${items[i]['thumbnail']}', width: ProfileStyle.likedCover,
                          height: ProfileStyle.likedCover, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox(width: ProfileStyle.likedCover, height: ProfileStyle.likedCover))
                      : const SizedBox(width: ProfileStyle.likedCover, height: ProfileStyle.likedCover)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${items[i]['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    Text('${items[i]['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  ])),
                ]),
                trailing: const Icon(PhosphorIconsFill.play, color: Colors.white38),
                onTap: () => playContext([Map<String, dynamic>.from(items[i])]),
              ),
        ]);
      });
  }
}

// Equalizer animasi kecil (3 bar)
class _Equalizer extends StatefulWidget {
  const _Equalizer();
  @override State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override void dispose() { _a.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => AnimatedBuilder(
    animation: _a,
    builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 3; i++)
        Container(margin: const EdgeInsets.symmetric(horizontal: 1.5),
          width: 3,
          height: 4 + 12 * (0.5 + 0.5 * _a.value * (i.isEven ? 1 : 0.6) * (i == 1 ? 1 : 0.8)).abs(),
          decoration: BoxDecoration(color: Colors.white70,
            borderRadius: BorderRadius.circular(2))),
    ]));
}
