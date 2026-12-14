// Tahap 2: Chat global — satu ruang publik, semua pengguna login.
// Real-time via socket.io (event global_msg) + polling fallback.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'emoji.dart' show EmojiParser, EmojiText, showEmojiPicker, emojiStr, rememberSticker;
import 'stickers.dart' show pickSticker, StickerView;
import 'owner_badge.dart' show ownerNameRow;
import 'main.dart' show myUid;
import 'chat_reply.dart' show SwipeReply, ReplyBar, QuoteBlock, TimePill, ReplyStyle, emojiOnlyCount, replyPreviewOf;
import 'main.dart' show apiUrl, token, getJ, Glass, Backdrop, myUid;
import 'playlists.dart' show coverBox;
import 'theme.dart';
import 'socket.dart';
import 'report_dialog.dart';
import 'user_profile_page.dart' show openProfileSheet;
import 'package:phosphor_flutter/phosphor_flutter.dart';

String _hm(dynamic v) {
  final t = DateTime.tryParse('$v')?.toLocal();
  if (t == null) return '';
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class GlobalChatPage extends StatefulWidget {
  const GlobalChatPage({super.key});
  @override State<GlobalChatPage> createState() => _GlobalChatPageState();
}

class _GlobalChatPageState extends State<GlobalChatPage> {
  List items = [];
  bool loaded = false, err = false, sending = false;
  int page = 0;
  bool more = false;
  Map? replyTo;
  final Map<String, GlobalKey> keys = {};
  String hl = '';
  final ctrl = TextEditingController();
  final scroll = ScrollController();
  Timer? pollT;
  StreamSubscription? sub;

  Map<String, String> get hdr => {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};

  @override void initState() { super.initState(); _load(); _listen(); }
  @override void dispose() { pollT?.cancel(); sub?.cancel(); ctrl.dispose(); scroll.dispose(); super.dispose(); }

  void _listen() {
    LiveSocket.I.ensure();
    sub = LiveSocket.I.global.stream.listen((m) {
      if (!mounted) return;
      final id = '${m['id']}';
      if (items.any((x) => '${x['id']}' == id)) return;
      // Pesan kita sendiri sudah tampil sebagai bubble pending tmp —
      // jangan tambah duplikat sebelum respons POST menghapus tmp.
      if (items.any((x) => x['pending'] == true &&
          '${x['body']}' == '${m['body'] ?? ''}' && '${x['type'] ?? 'text'}' == '${m['type'] ?? 'text'}')) return;
      setState(() { items = [...items, m]; });
      _toBottom();
    });
    pollT = Timer.periodic(const Duration(seconds: 6), (_) => _load(silent: true));
  }

  Future<void> _load({bool silent = false, bool older = false}) async {
    try {
      final x = await getJ('/chat/global/messages?page=$page');
      if (!mounted) return;
      final list = x is List ? x : [];
      setState(() {
        if (older) {
          final olds = list.where((m) => !items.any((y) => '${y['id']}' == '${m['id']}')).toList();
          items = [...olds, ...items];
        } else if (!silent || items.isEmpty) {
          items = list;
        } else {
          // poll silent: buang pending tmp yang sudah tersimpan di server
          final mine = list.where((e) => e['mine'] == true).toList();
          items = items.where((e) => !(e['pending'] == true &&
              mine.any((y) => '${y['body']}' == '${e['body']}' && '${y['type'] ?? 'text'}' == '${e['type'] ?? 'text'}'))).toList();
        }
        more = list.length >= 50;
        loaded = true; err = false;
      });
      if (!older) _toBottom();
    } catch (_) {
      if (!mounted || (silent && loaded)) return;
      setState(() { err = true; loaded = true; });
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
    });
  }

  Future<void> _pickSticker() async {
    final id = await pickSticker(context);
    if (id == null || !mounted || sending) return;
    setState(() { sending = true; replyTo = null; });
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/global/messages'), headers: hdr,
        body: jsonEncode({'sticker': id}));
      if (!mounted) return;
      if (r.statusCode == 200) {
        final m = jsonDecode(r.body);
        if (!items.any((x) => '${x['id']}' == '${m['id']}')) {
          setState(() { items = [...items, m]; });
          _toBottom();
        }
      } else { _snack('Gagal mengirim stiker'); }
    } catch (_) { if (mounted) _snack('Gagal mengirim stiker'); }
    if (mounted) setState(() => sending = false);
  }

  Future<void> _send() async {
    final body = ctrl.text.trim();
    if (body.isEmpty || sending) return;
    final rep = replyTo;
    Map<String, dynamic>? prev;
    String? replyId;
    if (rep != null) {
      replyId = '${rep['id']}';
      // Kutip PESAN YANG DITEKAN (bukan reply_preview induknya kalau pesan
      // itu sendiri juga sebuah balasan).
      prev = replyPreviewOf(Map<String, dynamic>.from(rep)
        ..['sender_name'] = rep['mine'] == true ? 'Kamu'
          : '${(rep['user'] is Map ? (rep['user'] as Map)['display_name'] : '') ?? rep['display_name'] ?? ''}');
    }
    setState(() { sending = true; replyTo = null; });
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/global/messages'), headers: hdr,
        body: jsonEncode({'body': body, if (replyId != null) 'reply_to_id': replyId}));
      if (!mounted) return;
      if (r.statusCode == 200) {
        ctrl.clear();
        final m = jsonDecode(r.body);
        items.removeWhere((x) => x['pending'] == true &&
            '${x['body']}' == '${m['body'] ?? ''}' && '${x['type'] ?? 'text'}' == '${m['type'] ?? 'text'}');
        if (!items.any((x) => '${x['id']}' == '${m['id']}')) {
          setState(() { items = [...items, m]; });
          _toBottom();
        }
      } else {
        _snack(r.statusCode == 429 ? 'Terlalu cepat, pelan-pelan' : 'Gagal mengirim');
      }
    } catch (_) { if (mounted) _snack('Gagal mengirim'); }
    if (mounted) setState(() => sending = false);
  }

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Row(children: [
          IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.of(c).pop()),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Chat Global', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Text(LiveSocket.I.connected ? 'Real-time' : 'Terhubung...', style: TextStyle(color: k.sub, fontSize: 11)),
          ])),
          const SizedBox(width: 6),
        ]),
        Expanded(child: !loaded
          ? const Center(child: CircularProgressIndicator())
          : err && items.isEmpty
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(PhosphorIconsRegular.cloudSlash, size: 40, color: k.sub),
                const SizedBox(height: 10), Text('Gagal memuat', style: TextStyle(color: k.sub)),
                TextButton(onPressed: _load, child: const Text('Coba lagi'))]))
            : items.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(PhosphorIconsRegular.globe, size: 44, color: k.sub),
                  const SizedBox(height: 10),
                  Text('Belum ada pesan. Mulai ngobrol!', style: TextStyle(color: k.sub)),
                ]))
              : NotificationListener<ScrollNotification>(onNotification: (n) {
                  if (n.metrics.pixels < 60 && more && !sending && page < 5) {
                    page++; _load(older: true);
                  }
                  return false;
                }, child: ListView.builder(controller: scroll, padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
                  itemCount: items.length,
                  itemBuilder: (_, i) => _bubble(Map.from(items[i]), k)))),
        // Bar balas
        if (replyTo != null)
          ReplyBar(preview: replyPreviewOf(replyTo!),
            onClose: () => setState(() => replyTo = null)),
        // Kolom ketik
        Container(margin: const EdgeInsets.fromLTRB(12, 6, 12, 12), padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(18), border: Border.all(color: k.fg.withOpacity(0.2))),
          child: Row(children: [
            Expanded(child: TextField(controller: ctrl, minLines: 1, maxLines: 4,
              textInputAction: TextInputAction.send, onSubmitted: (_) => _send(),
              style: TextStyle(color: k.fg, fontSize: 14.5),
              decoration: InputDecoration(hintText: 'Tulis pesan...', hintStyle: TextStyle(color: k.sub),
                border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12)))),
            IconButton(icon: const Icon(PhosphorIconsRegular.sticker, color: Colors.white54),
              onPressed: _pickSticker),
            IconButton(icon: const Icon(PhosphorIconsRegular.smiley, color: Colors.white54),
              onPressed: () async {
                final code = await showEmojiPicker(context, (_) {});
                if (code == null || !context.mounted) return;
                final cur = ctrl.text;
                final pos = ctrl.selection.isValid && ctrl.selection.start >= 0 ? ctrl.selection.start : cur.length;
                final t = emojiStr(code);
                ctrl.value = TextEditingValue(
                  text: cur.replaceRange(pos.clamp(0, cur.length), pos.clamp(0, cur.length), t),
                  selection: TextSelection.collapsed(offset: pos + t.length));
              }),
            IconButton(icon: sending
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(PhosphorIconsRegular.paperPlaneRight, color: k.fg), onPressed: _send),
          ])),
      ])),
    ]));
  }

Widget _bubble(Map m, k) {
    // Pengecekan milik sendiri via UID login (field 'mine' dari server tidak
  // selalu benar: respons POST & event socket mengirim mine=false).
  final mine = '${(m['user'] is Map ? (m['user'] as Map)['id'] : null) ?? m['user_id'] ?? ''}'.toLowerCase() == myUid.toLowerCase()
      || m['mine'] == true;
    final deleted = m['deleted'] == true;
    final u = m['user'] is Map ? Map.from(m['user']) : <String, dynamic>{};
    final preview = m['reply_preview'] is Map && (m['reply_preview'] as Map).isNotEmpty
        ? Map<String, dynamic>.from(m['reply_preview']) : null;
    // Bubble stiker: gambar besar tanpa kotak, posisi & avatar ikut aturan bubble
    if (!deleted && preview == null && '${m['type'] ?? 'text'}' == 'sticker') {
      final Widget body0 = Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min, children: [
          if (!mine) GestureDetector(onTap: () => _openProfile(u),
            child: ownerNameRow(u['is_owner'] == true, '${u['display_name'] ?? u['username'] ?? '?'}',
              TextStyle(color: k.sub, fontSize: 12, fontWeight: FontWeight.w700))),
          StickerView('${m['body'] ?? ''}', ReplyStyle.stickerBig),
          TimePill(time: _hm(m['created_at']), mine: mine),
        ]);
      return _wrapBubble(m, mine, hl == true, body0, k, u);
    }
    int? emo;
    if (!deleted && preview == null) emo = emojiOnlyCount('${m['body'] ?? ''}');

    Widget body;
    if (emo != null) {
      final size = emo == 1 ? ReplyStyle.bigEmoji1 : ReplyStyle.bigEmojiN;
      body = Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min, children: [
          if (!mine) GestureDetector(onTap: () => _openProfile(u),
            child: ownerNameRow(u['is_owner'] == true, '${u['display_name'] ?? u['username'] ?? '?'}',
              TextStyle(color: k.sub, fontSize: 12, fontWeight: FontWeight.w700))),
          emo == 1
            ? EmojiText('${m['body'] ?? ''}', emojiSize: size)
            : Row(mainAxisSize: MainAxisSize.min, children: [
                for (final part in EmojiParser.partsOf('${m['body'] ?? ''}'))
                  if (part.$1 == 'e')
                    Padding(padding: const EdgeInsets.symmetric(horizontal: ReplyStyle.bigEmojiGap / 2),
                      child: EmojiText(part.$2, emojiSize: size)),
              ]),
          TimePill(time: _hm(m['created_at']), mine: mine),
        ]);
    } else {
      body = Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
        decoration: BoxDecoration(color: mine ? k.fg.withOpacity(0.22) : Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16), border: Border.all(color: k.fg.withOpacity(0.12))),
        child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, children: [
            if (!mine) GestureDetector(onTap: () => _openProfile(u),
              child: Text('${u['display_name'] ?? u['username'] ?? '?'} • ${_hm(m['created_at'])}',
                style: TextStyle(color: k.sub, fontSize: 11, fontWeight: FontWeight.w700))),
            if (preview != null)
              QuoteBlock(preview: preview, fg: k.fg,
                onTap: () => _jumpTo('${m['reply_to_id'] ?? ''}')),
            const SizedBox(height: 2),
            EmojiText(deleted ? 'Pesan dihapus' : '${m['body'] ?? ''}',
              style: TextStyle(color: deleted ? k.sub : k.fg, fontSize: 14.5, height: 1.3,
                fontStyle: deleted ? FontStyle.italic : FontStyle.normal)),
            if (mine) Text(_hm(m['created_at']), style: TextStyle(color: k.sub, fontSize: 10)),
          ]));
    }

    return _wrapBubble(m, mine, hl == true, body, k, u);
  }

  /// Pembungkus bubble bersama: Align + avatar grup + swipe reply.
  /// Dipakai semua tipe pesan (teks, emoji besar, stiker).
  Widget _wrapBubble(Map m, bool mine, bool hl, Widget body, k, Map u) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        // Foto profil kecil di sebelah bubble (gaya grup WA/TG): kiri utk pesan orang lain.
        if (!mine) Padding(padding: const EdgeInsets.only(right: 6),
          child: CircleAvatar(radius: 14, backgroundColor: Colors.white.withOpacity(0.1),
            backgroundImage: '${u['avatar_url'] ?? ''}'.isNotEmpty ? NetworkImage('${u['avatar_url']}') : null,
            child: '${u['avatar_url'] ?? ''}'.isEmpty
              ? Text('${u['display_name'] ?? u['username'] ?? '?'}'.isNotEmpty
                  ? '${u['display_name'] ?? u['username'] ?? '?'}'[0].toUpperCase() : '?',
                  style: const TextStyle(color: Colors.white, fontSize: 11)) : null)),
        Flexible(
      child: KeyedSubtree(
        key: keys.putIfAbsent('${m['id']}', () => GlobalKey()),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          decoration: BoxDecoration(color: hl ? Colors.white.withOpacity(0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(16)),
          child: SwipeReply(onReply: () {
            setState(() => replyTo = Map.from(m)
              ..['mine'] = mine
              ..['sender_name'] = mine ? 'Kamu' : '${u['display_name'] ?? u['username'] ?? '?'}');
          }, child: body)),
      ),
      ),
    ]));

  }

  void _jumpTo(String id) {
    if (id.isEmpty) return;
    final key = keys[id];
    if (key == null || key.currentContext == null) {
      _snack('Pesan asli tidak ditemukan');
      return;
    }
    Scrollable.ensureVisible(key.currentContext!, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    setState(() => hl = id);
    Future.delayed(const Duration(milliseconds: 1100), () { if (mounted) setState(() => hl = ''); });
  }

  void _openProfile(Map u) {
    if ('${u['id']}'.isEmpty) return;
    openProfileSheet(context, '${u['id']}');
  }

}

