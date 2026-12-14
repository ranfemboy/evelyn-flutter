import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart';
import 'playlists.dart';
import 'theme.dart';
import 'l10n.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class SharedPlaylist extends StatefulWidget {
  final String code;
  const SharedPlaylist(this.code, {super.key});
  @override State<SharedPlaylist> createState() => _SP();
}

class _SP extends State<SharedPlaylist> {
  Map? d;
  bool missing = false;
  @override void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final r = await http.get(Uri.parse('$apiUrl/shared/${widget.code}'));
      if (r.statusCode != 200) { if (mounted) setState(() => missing = true); return; }
      final x = jsonDecode(r.body);
      if (mounted) setState(() => d = x);
    } catch (_) { if (mounted) setState(() => missing = true); }
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final songs = (d?['songs'] ?? []) as List;
    final thumbs = [for (final s in songs) if (s['thumbnail'] != null) '${s['thumbnail']}'].take(4).toList();
    final side = MediaQuery.of(c).size.width * 0.58;
    final cover = d?['cover'];
    final owner = '${d?['owner'] ?? 'EVELYN'}';
    final by = c.t('by_owner').replaceAll('{n}', owner);
    final cnt = c.t('songs_n').replaceAll('{n}', '${songs.length}');
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          Row(children: [
            IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.pop(c)),
          ]),
          if (d == null) Padding(padding: const EdgeInsets.symmetric(vertical: 80),
            child: Center(child: missing
              ? Text(c.t('pl_missing'), style: TextStyle(color: k.sub))
              : const CircularProgressIndicator()))
          else ...[
            const SizedBox(height: 4),
            Center(child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 30, offset: Offset(0, 14))]),
              child: cover == null ? mosaic(thumbs, side, radius: 18) : coverBox(cover, side, radius: 18))),
            const SizedBox(height: 24),
            Text('${d!['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: serif(32, w: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('$by · $cnt', style: TextStyle(color: k.sub, fontSize: 13)),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: k.fg, foregroundColor: k.bg,
                padding: const EdgeInsets.symmetric(vertical: 14), shape: const StadiumBorder()),
              onPressed: songs.isEmpty ? null : () {
                final l = songs.map((e) => Map.from(e)).toList();
                queue.value = l.skip(1).toList();
                playSong(l.first);
              },
              icon: const Icon(PhosphorIconsFill.play), label: Text(c.t('play_all'))),
            const SizedBox(height: 10),
            for (final s in songs) SongTile(Map.from(s)),
            const SizedBox(height: 12),
          ],
        ])),
        const MiniPlayer(),
      ])),
    ]));
  }
}
