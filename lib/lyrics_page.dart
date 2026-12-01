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
  List<GlobalKey> keys = [];
  StreamSubscription<Duration>? sub;

  @override
  void initState() {
    super.initState();
    _load();
    sub = player.positionStream.listen(_onPos);
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  void _onPos(Duration p) {
    if (lines.isEmpty) return;
    var idx = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].t <= p) idx = i; else break;
    }
    if (idx == cur) return;
    setState(() => cur = idx);
    if (idx < 0 || idx >= keys.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = keys[idx].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.4,
          duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
      }
    });
  }

  Future<void> _load() async {
    final s = now.value;
    if (s == null) {
      setState(() => loading = false);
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
      if (x is Map && mounted) {
        final syn = x['synced'];
        setState(() {
          if (syn is String && syn.isNotEmpty) {
            lines = parseLrc(syn);
            keys = List.generate(lines.length, (_) => GlobalKey());
          }
          if (lines.isEmpty && x['plain'] is String) plain = x['plain'] as String;
        });
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext c) {
    final s = now.value;
    Widget body;
    if (loading) {
      body = const Center(child: CircularProgressIndicator(color: Colors.white));
    } else if (lines.isNotEmpty) {
      body = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 120, 24, 220),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < lines.length; i++)
            Padding(
              key: keys[i],
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 250),
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.25,
                  color: i == cur ? Colors.white : Colors.white38),
                child: Text(lines[i].s.isEmpty ? '...' : lines[i].s))),
        ]));
    } else if (plain != null) {
      body = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 90, 24, 120),
        child: Text(plain!, style: const TextStyle(fontSize: 20, height: 1.5, color: Colors.white70)));
    } else {
      body = const Center(child: Text('Lirik tidak ditemukan', style: TextStyle(color: Colors.white70)));
    }
    return Scaffold(backgroundColor: Colors.black, body: Stack(children: [
      Positioned.fill(child: body),
      SafeArea(child: Container(
        color: Colors.black.withOpacity(0.7),
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 8),
        child: Row(children: [
          IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32, color: Colors.white),
            onPressed: () => Navigator.pop(c)),
          Expanded(child: Text('${s?['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white))),
        ]))),
    ]));
  }
}
