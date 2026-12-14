// Tahap 2: Chat global — satu ruang publik, semua pengguna login.
// Real-time via socket.io (event global_msg) + polling fallback.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'emoji.dart' show EmojiText, showEmojiPicker, emojiStr;
import 'main.dart' show apiUrl, token, getJ, Glass, Backdrop, myUid;
import 'playlists.dart' show coverBox;
import 'theme.dart';
import 'socket.dart';
import 'report_dialog.dart';
import 'user_profile_page.dart' show openProfileSheet;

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

  Future<void> _send() async {
    final body = ctrl.text.trim();
    if (body.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      final r = await http.post(Uri.parse('$apiUrl/chat/global/messages'), headers: hdr,
        body: jsonEncode({'body': body}));
      if (!mounted) return;
      if (r.statusCode == 200) {
        ctrl.clear();
        final m = jsonDecode(r.body);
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
          IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(c).pop()),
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
                Icon(Icons.cloud_off_rounded, size: 40, color: k.sub),
                const SizedBox(height: 10), Text('Gagal memuat', style: TextStyle(color: k.sub)),
                TextButton(onPressed: _load, child: const Text('Coba lagi'))]))
            : items.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.public_rounded, size: 44, color: k.sub),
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
            IconButton(icon: const Icon(Icons.emoji_emotions_outlined, color: Colors.white54),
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
              : Icon(Icons.send_rounded, color: k.fg), onPressed: _send),
          ])),
      ])),
    ]));
  }

  Widget _bubble(Map m, k) {
    final u = (m['user'] ?? {}) as Map;
    // 'mine' ditentukan di klien dari auth uid, bukan flag server (echo realtime mine:false).
    final mine = '${u['id']}' == myUid;
    final deleted = m['deleted'] == true;
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end, children: [
      if (!mine) ...[
        GestureDetector(onTap: () => _openProfile(u), child: coverBox(u['avatar_url'], 30, radius: 99)),
        const SizedBox(width: 8),
      ],
      Flexible(child: GestureDetector(
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
          decoration: BoxDecoration(color: mine ? k.fg.withOpacity(0.22) : Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16), border: Border.all(color: k.fg.withOpacity(0.12))),
          child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
            if (!mine) GestureDetector(onTap: () => _openProfile(u),
              child: Text('${u['display_name'] ?? u['username'] ?? '?'} • ${_hm(m['created_at'])}',
                style: TextStyle(color: k.sub, fontSize: 11, fontWeight: FontWeight.w700))),
            const SizedBox(height: 2),
            EmojiText(deleted ? 'Pesan dihapus' : '${m['body'] ?? ''}',
              style: TextStyle(color: deleted ? k.sub : k.fg, fontSize: 14.5, height: 1.3,
                fontStyle: deleted ? FontStyle.italic : FontStyle.normal)),
            if (mine) Text(_hm(m['created_at']), style: TextStyle(color: k.sub, fontSize: 10)),
          ])))),
    ]));
  }

  void _openProfile(Map u) {
    if ('${u['id']}'.isEmpty) return;
    openProfileSheet(context, '${u['id']}');
  }

}

