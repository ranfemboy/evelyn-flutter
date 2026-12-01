import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart';

class LyricLine extends StatefulWidget {
  const LyricLine({super.key});
  @override
  State<LyricLine> createState() => _LyricLineS();
}

class _LyricLineS extends State<LyricLine> {
  List<Duration> ts = [];
  List<String> tx = [];
  String? sid;
  int cur = -1;
  StreamSubscription<Duration>? sub;

  @override
  void initState() {
    super.initState();
    now.addListener(_song);
    _load();
    sub = player.positionStream.listen(_pos);
  }

  @override
  void dispose() {
    now.removeListener(_song);
    sub?.cancel();
    super.dispose();
  }

  void _song() {
    final s = now.value;
    final id = s == null ? null : '${s['id']}';
    if (id == sid || !mounted) return;
    setState(() { ts = []; tx = []; cur = -1; });
    _load();
  }

  void _pos(Duration p) {
    if (ts.isEmpty || !mounted) return;
    var idx = -1;
    for (var i = 0; i < ts.length; i++) {
      if (ts[i] <= p) { idx = i; } else { break; }
    }
    if (idx != cur) setState(() => cur = idx);
  }

  Future<void> _load() async {
    final s = now.value;
    final id = s == null ? null : '${s['id']}';
    sid = id;
    if (s == null) return;
    try {
      final qp = <String, String>{
        'title': '${s['title'] ?? ''}',
        'artist': '${s['artist'] ?? ''}',
        'id': '${s['id']}',
      };
      if (s['duration'] != null) qp['duration'] = '${s['duration']}';
      final x = await getJ('/music/lyrics?${Uri(queryParameters: qp).query}');
      if (!mounted || sid != id) return;
      if (x is Map && x['synced'] is String) {
        final re = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\]');
        final rows = <MapEntry<Duration, String>>[];
        for (final line in (x['synced'] as String).split('\n')) {
          final ms = re.allMatches(line).toList();
          if (ms.isEmpty) continue;
          final text = line.substring(ms.last.end).trim();
          for (final m in ms) {
            final sec = double.parse(m.group(2)!);
            final total = int.parse(m.group(1)!) * 60000 + (sec * 1000).round();
            rows.add(MapEntry(Duration(milliseconds: total), text));
          }
        }
        rows.sort((a, b) => a.key.compareTo(b.key));
        setState(() {
          ts = [for (final r in rows) r.key];
          tx = [for (final r in rows) r.value];
        });
        _pos(player.position);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext c) {
    final line = (cur >= 0 && cur < tx.length) ? tx[cur] : '';
    final dur = MediaQuery.of(c).disableAnimations
        ? Duration.zero : const Duration(milliseconds: 250);
    return SizedBox(
      height: 44,
      child: AnimatedSwitcher(
        duration: dur,
        child: line.isEmpty
          ? const SizedBox.shrink(key: ValueKey('kosong'))
          : Align(
              key: ValueKey(cur),
              alignment: Alignment.centerLeft,
              child: Text(line, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600,
                  height: 1.25, color: Colors.white70)))));
  }
}
