import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'main.dart';
import 'playlists.dart';

String mmss(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

class FullPlayer extends StatelessWidget {
  const FullPlayer({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      backgroundColor: bg,
      leading: IconButton(icon: const Icon(Icons.keyboard_arrow_down), onPressed: () => Navigator.pop(c)),
      title: const Text('Sedang diputar', style: TextStyle(fontSize: 15, color: sub))),
    body: ValueListenableBuilder<Map?>(valueListenable: now, builder: (_, s, __) {
      if (s == null) return const Center(child: Text('Belum ada lagu', style: TextStyle(color: sub)));
      return ListView(padding: const EdgeInsets.symmetric(horizontal: 24), children: [
        const SizedBox(height: 12),
        Center(child: coverBox(s['thumbnail'], MediaQuery.of(c).size.width - 48)),
        const SizedBox(height: 24),
        Text('${s['title']}', maxLines: 2, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('${s['artist'] ?? ''}', style: const TextStyle(color: sub, fontSize: 15)),
        const SizedBox(height: 16),
        const SeekBar(),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(iconSize: 36, icon: const Icon(Icons.replay_10),
            onPressed: () => player.seek((player.position - const Duration(seconds: 10)).isNegative
              ? Duration.zero : player.position - const Duration(seconds: 10))),
          const SizedBox(width: 8),
          StreamBuilder<bool>(stream: player.playingStream, builder: (_, sn) => Container(
            decoration: const BoxDecoration(color: accent, shape: BoxShape.circle),
            child: IconButton(iconSize: 44, color: bg,
              icon: Icon(sn.data == true ? Icons.pause : Icons.play_arrow),
              onPressed: () => sn.data == true ? player.pause() : player.play()))),
          const SizedBox(width: 8),
          ValueListenableBuilder<List<Map>>(valueListenable: queue, builder: (_, q, __) => IconButton(
            iconSize: 36, icon: const Icon(Icons.skip_next),
            onPressed: q.isEmpty ? null : nextSong)),
        ]),
        ValueListenableBuilder<List<Map>>(valueListenable: queue, builder: (_, q, __) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Center(child: Text(q.isEmpty ? 'Antrean kosong' : 'Berikutnya: ${q.first['title']}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: sub))))),
      ]);
    }));
}

class SeekBar extends StatefulWidget { const SeekBar({super.key}); @override State<SeekBar> createState() => _SB(); }
class _SB extends State<SeekBar> {
  double? drag;
  @override
  Widget build(BuildContext c) => StreamBuilder<Duration?>(stream: player.durationStream, builder: (_, ds) {
    final total = ds.data ?? Duration.zero;
    return StreamBuilder<Duration>(stream: player.positionStream, builder: (_, ps) {
      final pos = ps.data ?? Duration.zero;
      final max = total.inMilliseconds.toDouble();
      final val = (drag ?? pos.inMilliseconds.toDouble()).clamp(0.0, max > 0 ? max : 1.0);
      return Column(children: [
        Slider(
          activeColor: accent, inactiveColor: Colors.white12,
          min: 0, max: max > 0 ? max : 1.0, value: val,
          onChanged: max > 0 ? (v) => setState(() => drag = v) : null,
          onChangeEnd: (v) { player.seek(Duration(milliseconds: v.toInt())); setState(() => drag = null); }),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(mmss(Duration(milliseconds: val.toInt())), style: const TextStyle(color: sub, fontSize: 12)),
            Text(mmss(total), style: const TextStyle(color: sub, fontSize: 12)),
          ])),
      ]);
    });
  });
}
