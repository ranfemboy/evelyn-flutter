import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart';
import 'l10n.dart';

class _L {
  final Duration t;
  final String s;
  _L(this.t, this.s);
}

List<_L> parseLrc(String raw) {
  final re = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\]');
  final out = <_L>[];
  for (final line in raw.split('\n')) {
    final ms = re.allMatches(line).toList();
    if (ms.isEmpty) continue;
    final text = line.substring(ms.last.end).trim();
    for (final m in ms) {
      final sec = double.parse(m.group(2)!);
      final total = int.parse(m.group(1)!) * 60000 + (sec * 1000).round();
      out.add(_L(Duration(milliseconds: total), text));
    }
  }
  out.sort((a, b) => a.t.compareTo(b.t));
  return out;
}

class LyricsPage extends StatefulWidget {
  const LyricsPage({super.key});
  @override
  State<LyricsPage> createState() => _LP();
}

class _LP extends State<LyricsPage> {
  bool loading = true;
  List<_L> lines = [];
  String? plain;
  int cur = -1;
  String? sid;
  List<GlobalKey> keys = [];
  StreamSubscription<Duration>? sub;

  @override
  void initState() {
    super.initState();
    now.addListener(_onSong);
    _load();
    sub = player.positionStream.listen(_onPos);
  }

  @override
  void dispose() {
    now.removeListener(_onSong);
    sub?.cancel();
    super.dispose();
  }

  void _onSong() {
    final s = now.value;
    final id = s == null ? null : '${s['id']}';
    if (id == sid || !mounted) return;
    setState(() { loading = true; lines = []; keys = []; plain = null; cur = -1; });
    _load();
  }

  void _onPos(Duration p) {
    if (lines.isEmpty || !mounted) return;
    var idx = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].t <= p) { idx = i; } else { break; }
    }
    if (idx == cur) return;
    setState(() => cur = idx);
    if (idx < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || idx >= keys.length) return;
      final ctx = keys[idx].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.5,
          duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
      }
    });
  }

  Future<void> _load() async {
    final s = now.value;
    final id = s == null ? null : '${s['id']}';
    sid = id;
    if (s == null) {
      if (mounted) setState(() => loading = false);
      return;
    }
    try {
      final qp = <String, String>{
        'title': '${s['title'] ?? ''}',
        'artist': '${s['artist'] ?? ''}',
        'id': '${s['id']}',
      };
      if (s['duration'] != null) qp['duration'] = '${s['duration']}';
      final x = await getJ('/music/lyrics?${Uri(queryParameters: qp).query}');
      if (!mounted || sid != id) return;
      if (x is Map) {
        final syn = x['synced'];
        final l = (syn is String && syn.isNotEmpty) ? parseLrc(syn) : <_L>[];
        setState(() {
          lines = l;
          keys = List.generate(l.length, (_) => GlobalKey());
          if (l.isEmpty && x['plain'] is String) plain = x['plain'] as String;
        });
      }
    } catch (_) {}
    if (mounted && sid == id) setState(() => loading = false);
  }

  Widget _body() {
    if (loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    if (lines.isNotEmpty) {
      return LayoutBuilder(builder: (_, bc) {
        final pad = bc.maxHeight * 0.45;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, pad, 24, pad),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < lines.length; i++)
              Padding(
                key: keys[i],
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.25,
                    color: i == cur ? Colors.white : Colors.white38),
                  child: Text(lines[i].s.isEmpty ? '...' : lines[i].s))),
          ]));
      });
    }
    if (plain != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
        child: Text(plain!, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, height: 1.6, color: Colors.white70)));
    }
    return const Center(child: Text('Lirik tidak ditemukan', style: TextStyle(color: Colors.white70)));
  }

  @override
  Widget build(BuildContext c) {
    final s = now.value;
    return Scaffold(backgroundColor: Colors.black, body: SafeArea(child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 8),
        child: Row(children: [
          IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32, color: Colors.white),
            onPressed: () => Navigator.pop(c)),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s?['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
            Text('${s?['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Colors.white60)),
          ])),
        ])),
      Expanded(child: _body()),
    ])));
  }
}
