import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'main.dart';
import 'playlists.dart';
import 'theme.dart';
import 'l10n.dart';

String mmss(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

class FullPlayer extends StatelessWidget {
  const FullPlayer({super.key});
  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final side = MediaQuery.of(c).size.width - 64;
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: Row(children: [
          IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32), onPressed: () => Navigator.pop(c)),
          Expanded(child: Text(c.t('now_playing').toUpperCase(), textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, letterSpacing: 2.5, fontWeight: FontWeight.w700, color: k.sub))),
          const SizedBox(width: 48),
        ])),
        Expanded(child: ValueListenableBuilder<Map?>(valueListenable: now, builder: (_, s, __) {
          if (s == null) return Center(child: Text(c.t('no_song'), style: TextStyle(color: k.sub)));
          return ListView(padding: const EdgeInsets.symmetric(horizontal: 32), children: [
            const SizedBox(height: 16),
            Center(child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(28),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 18))]),
              child: Hero(tag: 'cover', child: coverBox(s['thumbnail'], side, radius: 28)))),
            const SizedBox(height: 32),
            Text('${s['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: k.sub, fontSize: 15))),
              ValueListenableBuilder<Set<String>>(
                valueListenable: likedIds,
                builder: (_, ids, __) {
                  final on = ids.contains('${s['id']}');
                  return IconButton(
                    icon: Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      size: 28, color: on ? EvelynTheme.accent : k.sub),
                    onPressed: () => toggleLike(Map.from(s)));
                }),
            ]),
            const SizedBox(height: 20),
            const SeekBar(),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              ValueListenableBuilder<bool>(valueListenable: shuffleOn, builder: (_, on, __) => IconButton(
                iconSize: 26, icon: Icon(Icons.shuffle_rounded, color: on ? EvelynTheme.accent : k.sub),
                onPressed: () => setShuffle(!on))),
              IconButton(iconSize: 38, icon: const Icon(Icons.skip_previous_rounded),
                onPressed: () => player.seek(Duration.zero)),
              StreamBuilder<bool>(stream: player.playingStream, builder: (_, sn) => GestureDetector(
                onTap: () => sn.data == true ? player.pause() : player.play(),
                child: Container(width: 68, height: 68,
                  decoration: const BoxDecoration(color: EvelynTheme.accent, shape: BoxShape.circle),
                  child: Icon(sn.data == true ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 40, color: EvelynTheme.onAccent)))),
              ValueListenableBuilder<List<Map>>(valueListenable: queue, builder: (_, q, __) => IconButton(
                iconSize: 38, icon: const Icon(Icons.skip_next_rounded),
                onPressed: nextSong)),
              ValueListenableBuilder<Rep>(valueListenable: repeatMode, builder: (_, m, __) => IconButton(
                iconSize: 26,
                icon: Icon(m == Rep.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                  color: m == Rep.off ? k.sub : EvelynTheme.accent),
                onPressed: cycleRepeat)),
            ]),
            ValueListenableBuilder<List<Map>>(valueListenable: queue, builder: (_, q, __) => Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 16),
              child: Center(child: Text(
                q.isEmpty ? c.t('queue_empty') : c.t('next_up').replaceAll('{n}', '${q.first['title']}'),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: k.sub))))),
          ]);
        })),
      ])),
    ]));
  }
}

class SeekBar extends StatefulWidget { const SeekBar({super.key}); @override State<SeekBar> createState() => _SB(); }
class _SB extends State<SeekBar> {
  double? drag;
  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return StreamBuilder<Duration?>(stream: player.durationStream, builder: (_, ds) {
      final total = ds.data ?? Duration.zero;
      return StreamBuilder<Duration>(stream: player.positionStream, builder: (_, ps) {
        final pos = ps.data ?? Duration.zero;
        final max = total.inMilliseconds.toDouble();
        final val = (drag ?? pos.inMilliseconds.toDouble()).clamp(0.0, max > 0 ? max : 1.0);
        return Column(children: [
          SliderTheme(data: SliderTheme.of(c).copyWith(trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12)),
            child: Slider(
            activeColor: EvelynTheme.accent, inactiveColor: k.fg.withOpacity(0.15),
            min: 0, max: max > 0 ? max : 1.0, value: val,
            onChanged: max > 0 ? (v) => setState(() => drag = v) : null,
            onChangeEnd: (v) { player.seek(Duration(milliseconds: v.toInt())); setState(() => drag = null); })),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(mmss(Duration(milliseconds: val.toInt())), style: TextStyle(color: k.sub, fontSize: 12)),
              Text(mmss(total), style: TextStyle(color: k.sub, fontSize: 12)),
            ])),
        ]);
      });
    });
  }
}
