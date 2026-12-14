import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart' show apiUrl, token, myUid;
import 'owner_badge.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Konstanta UI komentar anime (semua angka/label di satu tempat).
class CommentStyle {
  static const double avatarR = 16;        // avatar 32dp
  static const double badgeSize = 14;      // badge owner
  static const double bannerH = 150;       // kartu dengan banner
  static const double bannerGradientStop = 0.45; // gradient mulai gelap
  static const EdgeInsets cardPad = EdgeInsets.fromLTRB(12, 10, 12, 10);
  static const double gap = 10;
  static const int maxBodyLen = 1000;
  static const String labelReply = 'Balasan';
  static const String labelAdd = 'Tulis komentar...';
  static const String labelSend = 'Kirim';
  static const String labelEmpty = 'Belum ada komentar';
  static const String labelLoadFail = 'Gagal memuat komentar';
}

/// Waktu relatif: "baru saja", "5 menit", "2 jam", "8 bulan".
String relTime(String iso) {
  final t = DateTime.tryParse(iso)?.toLocal();
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'baru saja';
  if (d.inMinutes < 60) return '${d.inMinutes} menit';
  if (d.inHours < 24) return '${d.inHours} jam';
  if (d.inDays < 30) return '${d.inDays} hari';
  if (d.inDays < 365) return '${(d.inDays / 30).floor()} bulan';
  return '${(d.inDays / 365).floor()} tahun';
}

Map<String, String> get _hdr => {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};

/// Section komentar: daftar + composer. Dipasang di bawah daftar episode
/// halaman Watch (satu scroll dengan player).
class AnimeCommentsSection extends StatefulWidget {
  final String slug;
  final String ep; // nomor episode; '' = komentar halaman anime
  final String heroImage; // key visual episode (thumbnail ?? cover) utk banner komentar
  const AnimeCommentsSection({super.key, required this.slug, this.ep = '', this.heroImage = ''});
  @override State<AnimeCommentsSection> createState() => _AnimeCommentsSectionState();
}

class _AnimeCommentsSectionState extends State<AnimeCommentsSection> {
  List items = [];
  bool loading = true, err = false, sending = false;
  final ctrl = TextEditingController();
  Map? replyTo; // komentar yang sedang dibalas

  @override void initState() { super.initState(); _load(); }
  @override void dispose() { ctrl.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; err = false; });
    try {
      final r = await http.get(
        Uri.parse('$apiUrl/anime/${Uri.encodeComponent(widget.slug)}/comments${widget.ep.isNotEmpty ? '?ep=${Uri.encodeComponent(widget.ep)}' : ''}'),
        headers: {'Authorization': 'Bearer $token'});
      if (!mounted) return;
      if (r.statusCode == 200) {
        setState(() { items = (jsonDecode(r.body) as List).toList(); loading = false; });
      } else { setState(() { err = true; loading = false; }); }
    } catch (_) { if (mounted) setState(() { err = true; loading = false; }); }
  }

  Future<void> _send() async {
    final body = ctrl.text.trim();
    if (body.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      final r = await http.post(
        Uri.parse('$apiUrl/anime/${Uri.encodeComponent(widget.slug)}/comments'),
        headers: _hdr,
        body: jsonEncode({'body': body, if (widget.ep.isNotEmpty) 'ep': widget.ep,
          if (replyTo != null) 'parent_id': replyTo!['id'],
          if (widget.heroImage.isNotEmpty) 'image_url': widget.heroImage}));
      if (!mounted) return;
      if (r.statusCode == 200) {
        final m = jsonDecode(r.body);
        setState(() { ctrl.clear(); replyTo = null;
          if (replyTo == null) items = [m, ...items]; else _load(); });
      }
    } catch (_) {}
    if (mounted) setState(() => sending = false);
  }

  Future<void> _like(Map c) async {
    try {
      final r = await http.post(Uri.parse('$apiUrl/comments/${c['id']}/like'), headers: _hdr);
      if (r.statusCode == 200 && mounted) {
        final x = jsonDecode(r.body);
        setState(() { c['liked_by_me'] = x['liked']; c['likes'] = x['likes']; });
      }
    } catch (_) {}
  }

  Future<void> _delete(Map c) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      backgroundColor: Colors.black,
      title: const Text('Hapus komentar?', style: TextStyle(color: Colors.white)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(_, false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(_, true), child: const Text('Hapus')),
      ]));
    if (ok != true) return;
    try {
      final r = await http.delete(Uri.parse('$apiUrl/comments/${c['id']}'), headers: _hdr);
      if (r.statusCode == 200 && mounted) _load();
    } catch (_) {}
  }

  Future<void> _report(Map c) async {
    final reason = await showDialog<String>(context: context, builder: (_) => SimpleDialog(
      backgroundColor: Colors.black, title: const Text('Lapor komentar', style: TextStyle(color: Colors.white)),
      children: [
        for (final rs in ['spam', 'pelecehan', 'konten tidak pantas', 'penipuan', 'lainnya'])
          SimpleDialogOption(onPressed: () => Navigator.pop(_, rs), child: Text(rs, style: const TextStyle(color: Colors.white70))),
      ]));
    if (reason == null) return;
    try {
      await http.post(Uri.parse('$apiUrl/comments/${c['id']}/report'),
        headers: _hdr, body: jsonEncode({'reason': reason}));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Laporan terkirim')));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text('KOMENTAR', style: TextStyle(color: Colors.white60, fontSize: 12,
          fontWeight: FontWeight.w700, letterSpacing: 1.5))),
      if (loading) const Padding(padding: EdgeInsets.all(24), child: Center(
        child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))),
      if (!loading && err) Padding(padding: const EdgeInsets.all(16),
        child: TextButton(onPressed: _load, child: const Text('Coba lagi'))),
      if (!loading && !err && items.isEmpty)
        const Padding(padding: EdgeInsets.all(16),
          child: Text(CommentStyle.labelEmpty, style: TextStyle(color: Colors.white38, fontSize: 13))),
      if (!loading && !err)
        for (final it in items) _card(it, isReply: false),
      if (replyTo != null) _replyBar(),
      _composer(),
      const SizedBox(height: 12),
    ]);
  }

  Widget _replyBar() => Container(margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: Colors.white.withOpacity(0.07), borderRadius: BorderRadius.circular(10)),
    child: Row(children: [
      Expanded(child: Text('Membalas ${replyTo?['user']?['display_name'] ?? ''}',
        style: const TextStyle(color: Colors.white70, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis)),
      GestureDetector(onTap: () => setState(() => replyTo = null),
        child: const Icon(PhosphorIconsRegular.x, size: 16, color: Colors.white54)),
    ]));

  Widget _composer() => Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Row(children: [
      Expanded(child: TextField(controller: ctrl, minLines: 1, maxLines: 4, maxLength: CommentStyle.maxBodyLen,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(hintText: CommentStyle.labelAdd, counterText: '',
          hintStyle: const TextStyle(color: Colors.white38),
          filled: true, fillColor: Colors.white.withOpacity(0.08),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none)))),
      const SizedBox(width: 8),
      IconButton(onPressed: sending ? null : _send,
        icon: sending
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : const Icon(PhosphorIconsRegular.paperPlaneRight, color: Colors.white)),
    ]));

  // ==== kartu komentar (banner & polos kompatibel berdampingan) ====
  Widget _card(Map c, {required bool isReply}) {
    final u = c['user'] is Map ? Map.from(c['user']) : <String, dynamic>{};
    final name = '${u['display_name'] ?? u['username'] ?? '?'}';
    final mine = '${u['id'] ?? ''}'.isNotEmpty && '${u['id']}' == myUid;
    // Banner = key visual yang sama dengan hero episode; semua kartu berbanner.
    final bannerUrl = '${c['image_url'] ?? ''}'.isNotEmpty ? '${c['image_url']}' : widget.heroImage;
    final hasBanner = bannerUrl.isNotEmpty && !isReply;
    return Container(
      margin: EdgeInsets.fromLTRB(isReply ? 42 : 16, 6, 16, 6),
      padding: CommentStyle.cardPad,
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: CommentStyle.avatarR,
            backgroundColor: Colors.white.withOpacity(0.1),
            backgroundImage: '${u['avatar_url'] ?? ''}'.isNotEmpty ? NetworkImage('${u['avatar_url']}') : null,
            child: '${u['avatar_url'] ?? ''}'.isEmpty
              ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?', style: const TextStyle(color: Colors.white, fontSize: 13))
              : null),
          const SizedBox(width: CommentStyle.gap),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ownerNameRow(u['is_owner'] == true, name,
              const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
              badgeSize: CommentStyle.badgeSize),
            Text(relTime('${c['created_at'] ?? ''}'),
              style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ])),
          // Menu titik tiga: hapus (milik sendiri) / lapor (orang lain)
          MenuAnchor(
            builder: (_, __, ___) => IconButton(onPressed: () => __.isOpen ? __.close() : __.open(),
              icon: const Icon(PhosphorIconsRegular.dotsThreeVertical, size: 18, color: Colors.white54)),
            style: MenuStyle(backgroundColor: const WidgetStatePropertyAll(Colors.black)),
            menuChildren: [
              if (mine)
                MenuItemButton(onPressed: () => _delete(c), child: const Text('Hapus', style: TextStyle(color: Colors.white)))
              else
                MenuItemButton(onPressed: () => _report(c), child: const Text('Lapor', style: TextStyle(color: Colors.white))),
            ]),
        ]),
        const SizedBox(height: 8),
        // Isi komentar; kartu banner: key visual (dari sistem) di belakang teks
        hasBanner
          ? Container(height: CommentStyle.bannerH, width: double.infinity,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
              image: DecorationImage(image: NetworkImage(bannerUrl), fit: BoxFit.cover)),
            alignment: Alignment.bottomLeft,
            child: Container(width: double.infinity,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black.withOpacity(0.75)],
                  stops: [0, CommentStyle.bannerGradientStop])),
              padding: const EdgeInsets.all(10),
              child: Text('${c['body']}', style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.3))))
          : Text('${c['body']}', style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.35)),
        const SizedBox(height: 6),
        Row(children: [
          _likeBtn(c),
          const SizedBox(width: 16),
          if (!isReply && (c['reply_count'] ?? 0) > 0) _repliesToggle(c),
        ]),
        // Thread balasan expand/collapse
        if (!isReply && c['_open'] == true)
          AnimatedSize(duration: const Duration(milliseconds: 220), curve: Curves.easeOut,
            alignment: Alignment.topCenter, child: Column(children: [
              for (final r in (c['replies'] as List? ?? [])) _card(Map.from(r), isReply: true),
            ])),
      ]),
    );
  }

  Widget _likeBtn(Map c) {
    final liked = c['liked_by_me'] == true;
    return InkWell(borderRadius: BorderRadius.circular(8), onTap: () => _like(c),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(liked ? PhosphorIconsFill.thumbsUp : PhosphorIconsRegular.thumbsUp,
            size: 16, color: liked ? Colors.white : Colors.white54),
          const SizedBox(width: 5),
          Text('${c['likes'] ?? 0}', style: TextStyle(color: liked ? Colors.white : Colors.white54, fontSize: 12)),
        ])));
  }

  Widget _repliesToggle(Map c) {
    final n = c['reply_count'] ?? 0;
    return InkWell(borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => c['_open'] = !(c['_open'] == true)),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(c['_open'] == true ? PhosphorIconsRegular.caretUp : PhosphorIconsRegular.caretDown, size: 16, color: Colors.white54),
          const SizedBox(width: 4),
          Text('$n ${CommentStyle.labelReply}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ])));
  }
}
