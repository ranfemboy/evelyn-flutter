import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'main.dart';
import 'playlists.dart';
import 'social_page.dart' show avatarBox;
import 'theme.dart';
import 'stickers.dart';
import 'emoji.dart' show EmojiParser, EmojiText, showEmojiPicker, emojiStr, rememberSticker;
import 'chat_reply.dart' show SwipeReply, ReplyBar, QuoteBlock, TimePill, ReplyStyle, emojiOnlyCount, replyPreviewOf;
import 'global_chat.dart' show GlobalChatPage;
import 'user_profile_page.dart' show openProfileSheet;
import 'socket.dart' show botUserId;
import 'user_profile_page.dart';
import 'socket.dart' show botUserId;
import 'report_dialog.dart';
import 'socket.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

String _hm(dynamic v) {
  final t = DateTime.tryParse('$v')?.toLocal();
  if (t == null) return '';
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

String _nm(Map u) => '${u['display_name'] ?? u['username'] ?? ''}';

class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key});
  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  List items = [];
  bool loaded = false, err = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 8), (_) => _load(silent: true));
    LiveSocket.I.ensure();
    LiveSocket.I.dm.stream.listen((m) { if (mounted) _load(silent: true); });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _globalEntry(BuildContext c) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Glass(radius: 16, child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: CircleAvatar(backgroundColor: EvelynColors.of(c).fg.withOpacity(0.15),
          child: Icon(PhosphorIconsRegular.globe, color: EvelynColors.of(c).fg, size: 22)),
        title: const Text('Chat Global', style: TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('Satu ruang publik untuk semua pengguna', style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 12.5)),
        trailing: Icon(PhosphorIconsRegular.caretRight, color: EvelynColors.of(c).sub),
        onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const GlobalChatPage())),
      )));

  Future<void> _load({bool silent = false}) async {
    try {
      final x = await getJ('/chat/conversations');
      if (!mounted) return;
      setState(() { items = x is List ? x : []; loaded = true; err = false; });
    } catch (_) {
      if (!mounted || (silent && loaded)) return;
      setState(() { err = true; loaded = true; });
    }
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    if (!loaded) return const Center(child: CircularProgressIndicator());
    if (err && items.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Gagal memuat', style: TextStyle(color: k.sub)),
          TextButton(onPressed: () { setState(() => loaded = false); _load(); }, child: const Text('Coba lagi')),
        ]),
      );
    }
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Belum ada percakapan. Buka profil teman yang saling follow denganmu, lalu tekan Kirim pesan.',
              textAlign: TextAlign.center, style: TextStyle(color: k.sub)),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
        itemCount: items.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) return _globalEntry(c) as Widget;
          final i2 = i - 1;
          final it = items[i2] as Map;
          final u = it['user'] is Map ? it['user'] as Map : <String, dynamic>{};
          final last = it['last'] is Map ? it['last'] as Map : <String, dynamic>{};
          final unread = it['unread'] is num ? (it['unread'] as num).toInt() : 0;
          final prefix = last['mine'] == true ? 'Kamu: ' : '';
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: avatarBox(u['avatar_url'], 24),
            title: Text(_nm(u), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('$prefix${last['deleted'] == true ? 'Pesan dihapus' : last['type'] == 'image' ? 'Foto' : (last['type'] == 'sticker' ? 'Stiker' : (last['body'] ?? ''))}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: unread > 0 ? k.fg : k.sub)),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(_hm(last['created_at']), style: TextStyle(color: k.sub, fontSize: 11)),
              if (unread > 0)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: k.fg, borderRadius: BorderRadius.circular(10)),
                  child: Text('$unread', style: TextStyle(color: k.bg, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
            ]),
            onTap: () => openPage(c, _nm(u), ChatPage(cid: '${it['id']}', user: Map.from(u))),
          );
        },
      ),
    );
  }
}

class ChatPage extends StatefulWidget {
  final String cid;
  final Map user;
  const ChatPage({super.key, required this.cid, required this.user});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _txt = TextEditingController();
  final _scroll = ScrollController();
  List<Map> msgs = [];
  bool loaded = false, err = false;
  Timer? _t;
  String _sig = '';
  bool blockedByMe = false;
  bool receipts = true;
  String? wp;
  Map? _replyTo; // pesan yang dibalas
  final Map<String, GlobalKey> _keys = {};
  String _hl = ''; // id pesan yang sedang disorot

  @override
  void initState() {
    super.initState();
    _fetch();
    _t = Timer.periodic(const Duration(seconds: 4), (_) => _fetch(silent: true));
    LiveSocket.I.ensure();
    LiveSocket.I.dm.stream.listen((m) {
      if (!mounted) return;
      if ('${m['thread_id']}' == widget.cid) _fetch(silent: true);
    });
    _loadState();
    _loadWp();
  }

  @override
  void dispose() {
    _t?.cancel();
    _txt.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      if (force || _scroll.offset < 120) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _fetch({bool silent = false}) async {
    try {
      final x = await getJ('/chat/${widget.cid}/messages');
      if (!mounted) return;
      final list = <Map>[if (x is List) for (final e in x) if (e is Map) Map.from(e)];
      final sig = list.map((m) => '${m['id']}${m['read']}${m['deleted']}').join(',');
      if (sig == _sig && loaded && !err) return;
      _sig = sig;
      final pend = msgs.where((m) => m['pending'] == true || m['failed'] == true).toList();
      final listMine = list.where((e) => e['mine'] == true).toList();
      pend.removeWhere((e) => e['pending'] == true &&
          listMine.any((y) => '${y['body']}' == '${e['body']}' && '${y['type'] ?? 'text'}' == '${e['type'] ?? 'text'}'));
      setState(() { msgs = [...list, ...pend]; loaded = true; err = false; });
      _toBottom();
    } catch (_) {
      if (!mounted || (silent && loaded)) return;
      setState(() { err = true; loaded = true; });
    }
  }

  void _fail(Map m) {
    if (!mounted) return;
    setState(() { m['pending'] = false; m['failed'] = true; });
  }

  bool _sending = false;

  Future<void> _send({Map? retry}) async {
    final text = retry != null ? '${retry['body']}' : _txt.text.trim();
    if (text.isEmpty || _sending) return;
    _sending = true;
    final rep = retry != null && '${retry['reply_to_id'] ?? ''}'.isNotEmpty
        ? {'id': '${retry['reply_to_id']}', 'reply_preview': retry['reply_preview']}
        : _replyTo;
    Map<String, dynamic>? prev;
    String? replyId;
    if (rep != null) {
      replyId = '${rep['id']}';
      final src = (rep['reply_preview'] is Map && (rep['reply_preview'] as Map).isNotEmpty)
          ? Map<String, dynamic>.from(rep['reply_preview'])
          : replyPreviewOf(Map<String, dynamic>.from(rep)
            ..['sender_name'] = rep['mine'] == true ? 'Kamu' : _nm(widget.user));
      prev = src;
    }
    if (retry != null) {
      setState(() => msgs.remove(retry));
    } else {
      _txt.clear();
      setState(() => _replyTo = null);
    }
    final tmp = 'tmp${DateTime.now().microsecondsSinceEpoch}';
    final local = <String, dynamic>{
      'id': tmp, 'mine': true, 'body': text, 'read': false, 'pending': true,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      if (replyId != null) 'reply_to_id': replyId,
      if (prev != null) 'reply_preview': prev,
    };
    setState(() => msgs.add(local));
    _toBottom(force: true);
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/${widget.cid}/messages'),
          headers: hdr, body: jsonEncode({'body': text, if (replyId != null) 'reply_to_id': replyId}));
      if (!mounted) return;
      if (r.statusCode == 200) {
        final m = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
        setState(() {
          msgs.removeWhere((e) => e['id'] == tmp ||
              (e['pending'] == true && '${e['body']}' == '${m['body']}'));
          if (!msgs.any((e) => e['id'] == m['id'])) msgs.add(m);
        });
        _sig = '';
      } else {
        _fail(local);
      }
      _sending = false;
    } catch (_) {
      _fail(local);
    }
  }

  Widget _img(Map m, {double? w}) {
    final b = m['bytes'];
    if (b is Uint8List) {
      return Image.memory(b, width: w, height: w, fit: w == null ? BoxFit.contain : BoxFit.cover);
    }
    return Image.network('$apiUrl/chat/media/${m['id']}',
        headers: {'Authorization': 'Bearer $token'},
        width: w, height: w, fit: w == null ? BoxFit.contain : BoxFit.cover,
        errorBuilder: (_, __, ___) => SizedBox(
            width: w ?? 200, height: w ?? 120,
            child: const Center(child: Icon(PhosphorIconsRegular.imageBroken))));
  }

  Widget _content(BuildContext c, Map m, Color fg) {
    if (m['deleted'] == true) return Text('Pesan dihapus', style: TextStyle(color: fg.withOpacity(0.6), fontStyle: FontStyle.italic));
    if (m['type'] == 'image') {
      return GestureDetector(
        onTap: m['failed'] == true
            ? null
            : () => showDialog(
                context: c,
                builder: (_) => Dialog(
                    backgroundColor: Colors.black,
                    insetPadding: EdgeInsets.zero,
                    child: InteractiveViewer(child: _img(m)))),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(width: 200, height: 200, child: _img(m, w: 200))),
      );
    }
    if (m['type'] == 'sticker') return StickerView('${m['body']}', 120);
    return EmojiText('${m['body'] ?? ''}', style: TextStyle(color: fg));
  }

  Future<void> _pickImage() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Gambar terlalu besar (maks 5 MB)')));
        }
        return;
      }
      final mime = x.path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
      await _sendImage(bytes: bytes, mime: mime);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal memilih gambar')));
      }
    }
  }

  bool _sendingImage = false;

  Future<void> _sendImage({Uint8List? bytes, String? mime, Map? retry}) async {
    final Uint8List b = bytes ?? (retry!['bytes'] as Uint8List);
    final String mt = mime ?? '${retry!['mime']}';
    if (retry != null) {
      setState(() => msgs.remove(retry));
    }
    final tmp = 'tmp${DateTime.now().microsecondsSinceEpoch}';
    final local = <String, dynamic>{
      'id': tmp, 'mine': true, 'type': 'image', 'bytes': b, 'mime': mt,
      'read': false, 'pending': true,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    };
    setState(() => msgs.add(local));
    _toBottom(force: true);
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/${widget.cid}/image'),
          headers: {'Authorization': 'Bearer $token', 'Content-Type': mt}, body: b);
      if (!mounted) return;
      if (r.statusCode == 200) {
        final m = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
        setState(() {
          msgs.removeWhere((e) => e['id'] == tmp ||
              (e['pending'] == true && '${e['body']}' == '${m['body']}'));
          if (!msgs.any((e) => e['id'] == m['id'])) msgs.add(m);
        });
        _sig = '';
      } else {
        _fail(local);
      }
    } catch (_) {
      _fail(local);
    }
  }

  Future<void> _pickSticker() async {
    final id = await pickSticker(context);
    if (id != null) await _sendSticker(id: id);
  }

  Future<void> _pickEmoji() async {
    final code = await showEmojiPicker(context, (_) {});
    if (code == null || !mounted) return;
    final txt = emojiStr(code);
    final sel = _txt.selection;
    final base = sel.isValid ? _txt.value.selection : const TextSelection.collapsed(offset: -1);
    final pos = base.start < 0 ? _txt.text.length : base.start;
    final newText = _txt.text.replaceRange(pos.clamp(0, _txt.text.length), pos.clamp(0, _txt.text.length), txt);
    _txt.value = TextEditingValue(text: newText,
      selection: TextSelection.collapsed(offset: pos + txt.length));
  }

  bool _sendingSticker = false;

  Future<void> _sendSticker({String? id, Map? retry}) async {
    final String sid = id ?? '${retry!['body']}';
    if (retry != null) {
      setState(() => msgs.remove(retry));
    }
    final tmp = 'tmp${DateTime.now().microsecondsSinceEpoch}';
    final local = <String, dynamic>{
      'id': tmp, 'mine': true, 'type': 'sticker', 'body': sid, 'read': false, 'pending': true,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    };
    setState(() => msgs.add(local));
    _toBottom(force: true);
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/${widget.cid}/sticker'),
          headers: hdr, body: jsonEncode({'sticker': sid}));
      if (!mounted) return;
      if (r.statusCode == 200) {
        rememberSticker(sid);
        final m = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
        setState(() {
          msgs.removeWhere((e) => e['id'] == tmp);
          if (!msgs.any((e) => e['id'] == m['id'])) msgs.add(m);
        });
        _sig = '';
      } else {
        _fail(local);
      }
    } catch (_) {
      _fail(local);
    }
  }

  static const _wpCols = <List<Color>>[
    [Color(0xFF1B1B3A), Color(0xFF693668)],
    [Color(0xFF0F2027), Color(0xFF2C5364)],
    [Color(0xFF42275A), Color(0xFF734B6D)],
    [Color(0xFF134E5E), Color(0xFF71B280)],
    [Color(0xFF232526), Color(0xFF414345)],
    [Color(0xFF5F2C82), Color(0xFF49A09D)],
  ];

  void _snack(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _loadState() async {
    try {
      final x = await getJ('/chat/${widget.cid}/state');
      if (!mounted || x is! Map) return;
      setState(() {
        blockedByMe = x['blocked_by_me'] == true;
        receipts = x['read_receipts'] != false;
      });
    } catch (_) {}
  }

  Future<void> _loadWp() async {
    try {
      final v = await store.read(key: 'dm_wp_${widget.cid}');
      if (mounted && v != null && v.isNotEmpty) setState(() => wp = v);
    } catch (_) {}
  }

  Future<void> _setWp(String? v) async {
    try {
      if (v == null) {
        await store.delete(key: 'dm_wp_${widget.cid}');
      } else {
        await store.write(key: 'dm_wp_${widget.cid}', value: v);
      }
    } catch (_) {}
    if (mounted) setState(() => wp = v);
  }

  Widget _wpLayer() {
    final v = wp;
    if (v == null) return const SizedBox.shrink();
    if (v.startsWith('p')) {
      final i = int.tryParse(v.substring(1)) ?? 0;
      final cs = _wpCols[i.clamp(0, _wpCols.length - 1).toInt()];
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cs),
        ),
      );
    }
    if (v.startsWith('file:')) {
      return Stack(fit: StackFit.expand, children: [
        Image.file(File(v.substring(5)), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        Container(color: Colors.black.withOpacity(0.28)),
      ]);
    }
    return const SizedBox.shrink();
  }

  Future<void> _wpFromGallery() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (x == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final dest = '${dir.path}/dm_wp_${widget.cid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(x.path).copy(dest);
      await _setWp('file:$dest');
    } catch (_) {
      _snack('Gagal memilih wallpaper');
    }
  }

  void _wpSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Wallpaper chat', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (int i = 0; i < _wpCols.length; i++)
                GestureDetector(
                  onTap: () {
                    Navigator.pop(ctx);
                    _setWp('p$i');
                  },
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _wpCols[i]),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(PhosphorIconsRegular.images),
              title: const Text('Dari galeri'),
              onTap: () {
                Navigator.pop(ctx);
                _wpFromGallery();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(PhosphorIconsRegular.imageBroken),
              title: const Text('Hapus wallpaper'),
              onTap: () {
                Navigator.pop(ctx);
                _setWp(null);
              },
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _menu(String v) async {
    if (v == 'rcpt') {
      final nv = !receipts;
      try {
        final r = await http.post(Uri.parse('$apiUrl/chat/settings'),
            headers: hdr, body: jsonEncode({'read_receipts': nv}));
        if (r.statusCode == 200) {
          if (mounted) setState(() { receipts = nv; _sig = ''; });
        } else {
          _snack('Gagal menyimpan');
        }
      } catch (_) {
        _snack('Gagal menyimpan');
      }
    } else if (v == 'block') {
      final on = !blockedByMe;
      if (on) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Blokir pengguna ini?'),
            content: const Text('Kalian tidak bisa saling berkirim pesan sampai blokir dibuka.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Blokir')),
            ],
          ),
        );
        if (ok != true) return;
      }
      final act = on ? 'block' : 'unblock';
      try {
        final r = await http.post(Uri.parse('$apiUrl/chat/$act/${widget.user['id']}'), headers: hdr, body: '{}');
        if (r.statusCode == 200) {
          if (mounted) setState(() => blockedByMe = on);
        } else {
          _snack('Gagal memproses');
        }
      } catch (_) {
        _snack('Gagal memproses');
      }
    } else if (v == 'report') {
      await _report(null);
    }
  }

  Future<void> _report(String? mid) async {
    await showReportDialog(context,
      auth: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      title: '${_nm(widget.user)}',
      userId: '${widget.user['id']}', space: 'private', threadId: widget.cid,
      messageId: (mid == null || mid.isEmpty) ? null : mid,
      onDone: (m) async => _snack(m));
  }

  Future<void> _reportOld(String? mid) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Alasan laporan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          for (final s in const ['Spam', 'Pelecehan atau ancaman', 'Konten tidak pantas', 'Lainnya'])
            ListTile(title: Text(s), onTap: () => Navigator.pop(ctx, s)),
        ]),
      ),
    );
    if (reason == null) return;
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/report'),
          headers: hdr,
          body: jsonEncode({'user_id': '${widget.user['id']}', 'thread_id': widget.cid, 'message_id': mid, 'reason': reason}));
      _snack(r.statusCode == 200 ? 'Laporan terkirim' : 'Gagal mengirim laporan');
    } catch (_) {
      _snack('Gagal mengirim laporan');
    }
  }

  Future<void> _delete(Map m) async {
    try {
      final r = await http.delete(Uri.parse('$apiUrl/chat/${widget.cid}/messages/${m['id']}'), headers: hdr);
      if (!mounted) return;
      if (r.statusCode == 200) {
        setState(() {
          m['deleted'] = true;
          m['body'] = null;
          m.remove('bytes');
        });
        _sig = '';
      } else {
        _snack('Gagal menghapus');
      }
    } catch (_) {
      _snack('Gagal menghapus');
    }
  }

  void _actions(BuildContext c, Map m) {
    if (m['deleted'] == true || m['pending'] == true || m['failed'] == true) return;
    final mine = m['mine'] == true;
    final isText = m['type'] == null || m['type'] == 'text';
    showModalBottomSheet(
      context: c,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(PhosphorIconsRegular.arrowUUpLeft),
            title: const Text('Balas'),
            onTap: () {
              Navigator.pop(ctx);
              setState(() => _replyTo = Map.from(m)
                ..['sender_name'] = m['mine'] == true ? 'Kamu' : _nm(widget.user));
            },
          ),
          if (isText)
            ListTile(
              leading: const Icon(PhosphorIconsRegular.copy),
              title: const Text('Salin'),
              onTap: () {
                Navigator.pop(ctx);
                Clipboard.setData(ClipboardData(text: '${m['body'] ?? ''}'));
                _snack('Pesan disalin');
              },
            ),
          if (mine)
            ListTile(
              leading: const Icon(PhosphorIconsRegular.trash),
              title: const Text('Hapus untuk semua'),
              onTap: () {
                Navigator.pop(ctx);
                _delete(m);
              },
            )
          else
            ListTile(
              leading: const Icon(PhosphorIconsRegular.flag),
              title: const Text('Laporkan pesan'),
              onTap: () {
                Navigator.pop(ctx);
                _report('${m['id']}');
              },
            ),
        ]),
      ),
    );
  }

  bool get _isBot => '${widget.user['id']}' == botUserId;

  Widget _header(BuildContext c, dynamic k) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        GestureDetector(onTap: () => openProfileSheet(c, '${widget.user['id']}'),
          child: Row(children: [
            avatarBox(widget.user['avatar_url'], 16),
            const SizedBox(width: 8),
            Flexible(child: Text(_nm(widget.user), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: k.fg, fontWeight: FontWeight.w700))),
          ])),
        const Spacer(),
        IconButton(tooltip: 'Wallpaper', onPressed: _wpSheet, icon: Icon(PhosphorIconsRegular.imageSquare, color: k.sub)),
        PopupMenuButton<String>(
          onSelected: _menu,
          itemBuilder: (_) => [
            PopupMenuItem(value: 'rcpt', child: Text(receipts ? 'Matikan status dibaca' : 'Aktifkan status dibaca')),
            PopupMenuItem(value: 'block', child: Text(blockedByMe ? 'Buka blokir' : 'Blokir')),
            const PopupMenuItem(value: 'report', child: Text('Laporkan')),
          ],
        ),
      ]),
    );
  }

  Widget _blockedBar(dynamic k) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(child: Text('Kamu memblokir pengguna ini', style: TextStyle(color: k.sub))),
          TextButton(onPressed: () => _menu('block'), child: const Text('Buka blokir')),
        ]),
      ),
    );
  }

Widget _bubble(BuildContext c, dynamic k, Map m) {
    if (_isBot) return _botReportCard(c, k, m);
    final mine = m['mine'] == true;
    final failed = m['failed'] == true;
    final pending = m['pending'] == true;
    final maxW = MediaQuery.of(c).size.width * 0.74;
    final time = _hm(m['created_at']);
    final preview = m['reply_preview'] is Map && (m['reply_preview'] as Map).isNotEmpty
        ? Map<String, dynamic>.from(m['reply_preview']) : null;
    final hl = _hl == '${m['id']}';

    int? emo;
    if ((m['type'] == null || m['type'] == 'text') && m['deleted'] != true && preview == null) {
      emo = emojiOnlyCount('${m['body'] ?? ''}');
    }

    Widget body;
    if (m['type'] == 'sticker') {
      // stiker: tanpa bubble, 160dp, pill waktu
      body = Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min, children: [
          StickerView('${m['body']}', ReplyStyle.stickerBig),
          TimePill(time: time, mine: mine),
        ]);
    } else if (emo != null) {
      // emoji-saja: tanpa bubble, besar
      final size = emo == 1 ? ReplyStyle.bigEmoji1 : ReplyStyle.bigEmojiN;
      body = Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min, children: [
          emo == 1
            ? EmojiText('${m['body'] ?? ''}', emojiSize: size)
            : Row(mainAxisSize: MainAxisSize.min, children: [
                for (final part in EmojiParser.partsOf('${m['body'] ?? ''}'))
                  if (part.$1 == 'e')
                    Padding(padding: const EdgeInsets.symmetric(horizontal: ReplyStyle.bigEmojiGap / 2),
                      child: EmojiText(part.$2, emojiSize: size)),
              ]),
          TimePill(time: time, mine: mine),
        ]);
    } else {
      String status = '';
      if (mine) {
        if (failed) {
          status = 'Gagal, ketuk untuk kirim ulang';
        } else if (pending) {
          status = 'Mengirim...';
        } else {
          status = m['read'] == true ? 'Dibaca' : 'Terkirim';
        }
      }
      final Color fg = mine ? k.bg : k.fg;
      body = GestureDetector(
        onTap: failed ? () => (m['type'] == 'sticker' ? _sendSticker(retry: m) : (m['bytes'] != null ? _sendImage(retry: m) : _send(retry: m))) : null,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxW),
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: mine ? k.fg : (wp != null ? k.bg.withOpacity(0.85) : k.sub.withOpacity(0.16)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            if (preview != null)
              Align(alignment: Alignment.centerLeft, child: QuoteBlock(
                preview: preview, fg: mine ? k.bg : k.fg,
                onTap: () => _jumpTo('${m['reply_to_id'] ?? ''}'))),
            _content(c, m, fg),
            const SizedBox(height: 3),
            Text(mine ? '$time  ·  $status' : time,
                style: TextStyle(fontSize: 10, color: fg.withOpacity(0.7))),
          ]),
        ),
      );
    }

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: KeyedSubtree(
        key: _keys.putIfAbsent('${m['id']}', () => GlobalKey()),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          decoration: BoxDecoration(color: hl ? Colors.white.withOpacity(0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(16)),
          child: SwipeReply(onReply: () {
            setState(() => _replyTo = Map.from(m)
              ..['sender_name'] = m['mine'] == true ? 'Kamu' : _nm(widget.user));
          }, child: body)),
      ));
  }

  /// Ketuk kutipan: scroll ke pesan asli + sorot sekilas.
  void _jumpTo(String id) {
    if (id.isEmpty) return;
    final key = _keys[id];
    if (key == null || key.currentContext == null) {
      _snack('Pesan asli tidak ditemukan');
      return;
    }
    Scrollable.ensureVisible(key.currentContext!, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    setState(() => _hl = id);
    Future.delayed(const Duration(milliseconds: 1100), () { if (mounted) setState(() => _hl = ''); });
  }

  Widget _botReportCard(BuildContext c, dynamic k, Map m) {
    final body = '${m['body'] ?? ''}';
    String? line(String pre) {
      final i = body.indexOf(pre);
      if (i < 0) return null;
      final rest = body.substring(i + pre.length);
      return rest.split('\n').first.trim();
    }
    final pelapor = line('Pelapor: ');
    final dilaporkan = line('Dilaporkan: ');
    final alasan = line('Alasan: ');
    final catatan = line('Catatan: ');
    final ruang = body.startsWith('LAPORAN BARU (Global)') ? 'Global' : 'Private';
    return Container(margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white.withOpacity(0.14))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(PhosphorIconsFill.flag, size: 16, color: k.fg),
          const SizedBox(width: 6),
          Text('Laporan $ruang', style: TextStyle(color: k.fg, fontSize: 12.5, fontWeight: FontWeight.w800)),
          const Spacer(),
          Text(_hm(m['created_at']), style: TextStyle(color: k.sub, fontSize: 10)),
        ]),
        const SizedBox(height: 8),
        Text('Pelapor: ${pelapor ?? '-'}', style: TextStyle(color: k.fg, fontSize: 13)),
        GestureDetector(onTap: () => openProfileSheet(c, '${widget.user['id']}'),
          child: Text('Dilaporkan: ${dilaporkan ?? '-'}',
            style: TextStyle(color: k.fg, fontSize: 13, decoration: TextDecoration.underline))),
        if (alasan != null) Padding(padding: const EdgeInsets.only(top: 4),
          child: Text('Alasan: $alasan', style: TextStyle(color: k.sub, fontSize: 12.5))),
        if (catatan != null) Text('Catatan: $catatan', style: TextStyle(color: k.sub, fontSize: 12.5)),
        if ('${m['body']}'.contains('Pesan: ')) Padding(padding: const EdgeInsets.only(top: 6),
          child: Text('${m['body']}'.split('Pesan: ').last.split('\n').first,
            maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: k.sub, fontSize: 12.5, fontStyle: FontStyle.italic))),
      ]));
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    Widget body;
    if (!loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else if (err && msgs.isEmpty) {
      body = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_isBot ? 'Gagal memuat laporan.' : 'Gagal memuat. Pastikan kalian masih saling follow.', style: TextStyle(color: k.sub)),
          TextButton(onPressed: () { setState(() => loaded = false); _fetch(); }, child: const Text('Coba lagi')),
        ]),
      );
    } else if (msgs.isEmpty) {
      body = Center(child: Text('Belum ada pesan. Sapa dulu.', style: TextStyle(color: k.sub)));
    } else {
      final rev = msgs.reversed.toList();
      body = ListView.builder(
        controller: _scroll,
        reverse: true,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        itemCount: rev.length,
        itemBuilder: (_, i) => _bubble(c, k, rev[i]),
      );
    }
    return Column(children: [
      _header(c, k),
      Expanded(child: Stack(children: [Positioned.fill(child: _wpLayer()), Positioned.fill(child: body)])),
      if (_isBot) const SizedBox(height: 0) else if (blockedByMe) _blockedBar(k) else SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_replyTo != null && !_isBot)
            ReplyBar(preview: _replyTo!['reply_preview'] is Map && (_replyTo!['reply_preview'] as Map).isNotEmpty
                ? Map<String, dynamic>.from(_replyTo!['reply_preview'])
                : replyPreviewOf(Map<String, dynamic>.from(_replyTo!)),
              onClose: () => setState(() => _replyTo = null)),
          Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            IconButton(onPressed: _pickEmoji, icon: Icon(PhosphorIconsRegular.smiley, color: k.fg)),
            IconButton(onPressed: _pickSticker, icon: Icon(PhosphorIconsRegular.sticker, color: k.fg)),
            IconButton(onPressed: _pickImage, icon: Icon(PhosphorIconsRegular.image, color: k.fg)),
            Expanded(
              child: TextField(
                controller: _txt,
                minLines: 1,
                maxLines: 4,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Tulis pesan',
                  counterText: '',
                  filled: true,
                  fillColor: k.glassA,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(onPressed: _send, icon: Icon(PhosphorIconsRegular.paperPlaneRight, color: k.fg)),
          ]),
        ),
        ]),
      ),
    ]);
  }
}
