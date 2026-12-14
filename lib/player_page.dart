import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:palette_generator/palette_generator.dart';
import 'lyrics_page.dart';
import 'lyrics_sync.dart';
import 'main.dart';
import 'playlists.dart';
import 'theme.dart';
import 'player_styles.dart';
import 'player_art.dart';
import 'player_eq.dart';
import 'music_card.dart';
import 'music_poster.dart';
import 'l10n.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

String mmss(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

class FullPlayer extends StatefulWidget {
  const FullPlayer({super.key});
  @override
  State<FullPlayer> createState() => _FP();
}

class _FP extends State<FullPlayer> {
  String? _url;
  Color _bg = const Color(0xFF1A1A1A);

  Future<void> _tint(String? url) async {
    if (url == null || url == _url) return;
    _url = url;
    try {
      final pg = await PaletteGenerator.fromImageProvider(NetworkImage(url),
        size: const Size(96, 96), maximumColorCount: 8);
      final base = pg.darkMutedColor?.color ?? pg.dominantColor?.color;
      if (base == null || !mounted || _url != url) return;
      final h = HSLColor.fromColor(base);
      setState(() => _bg = h
        .withLightness(h.lightness.clamp(0.12, 0.30).toDouble())
        .withSaturation(h.saturation.clamp(0.0, 0.7).toDouble())
        .toColor());
    } catch (_) {}
  }

  Widget _pill(IconData i, VoidCallback f, {bool on = false}) => GestureDetector(
    onTap: f,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(color: Colors.white.withOpacity(on ? 0.28 : 0.12), borderRadius: BorderRadius.circular(22)),
      child: Icon(i, size: 22, color: Colors.white)));

  @override
  Widget build(BuildContext c) {
    final side = (MediaQuery.of(c).size.width - 40).clamp(0.0, 380.0);
    return Scaffold(backgroundColor: Colors.black, body: Stack(children: [
      Positioned.fill(child: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [_bg, Colors.black])))),
      SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: Row(children: [
          IconButton(icon: const Icon(PhosphorIconsRegular.caretDown, size: 32, color: Colors.white), onPressed: () => Navigator.pop(c)),
          Expanded(child: Text(c.t('now_playing').toUpperCase(), textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, letterSpacing: 2.5, fontWeight: FontWeight.w700, color: Colors.white70))),
          const SizedBox(width: 48),
        ])),
        Expanded(child: ValueListenableBuilder<Map?>(valueListenable: now, builder: (_, s, __) {
          if (s == null) return Center(child: Text(c.t('no_song'), style: const TextStyle(color: Colors.white70)));
          final th = s['thumbnail'] == null ? null : '${s['thumbnail']}';
          WidgetsBinding.instance.addPostFrameCallback((_) => _tint(th));
          return ValueListenableBuilder<int>(valueListenable: playerStyle, builder: (_, sv, __) => sv == 2 ? EqLayout(s: s) : ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
            StyleArt(s: s, side: side),
            const SizedBox(height: 28),
            Text('${s['title']}', maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 4),
            Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, color: Colors.white70)),
            const SizedBox(height: 8),
            const LyricLine(),
            const SizedBox(height: 10),
            Row(children: [
              ValueListenableBuilder<Set<String>>(valueListenable: likedIds, builder: (_, ids, __) {
                final on = ids.contains('${s['id']}');
                return _pill(on ? PhosphorIconsFill.heart : PhosphorIconsRegular.heart, () => toggleLike(Map.from(s)), on: on);
              }),
              const SizedBox(width: 10),
              _pill(PhosphorIconsRegular.queue, () => openPage(c, c.t('queue'), const QueuePage())),
              const SizedBox(width: 10),
              _pill(PhosphorIconsRegular.microphoneStage, () => Navigator.push(c, MaterialPageRoute(builder: (_) => const LyricsPage()))),
              const SizedBox(width: 10),
              _pill(PhosphorIconsRegular.share, () => Navigator.push(c, MaterialPageRoute(builder: (_) => MusicCardPage(s: s)))),
              
              const SizedBox(width: 10),
              _pill(PhosphorIconsRegular.dotsThree, () => songSheet(c, Map.from(s))),
            ]),
            const SizedBox(height: 18),
            const SeekBar(),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              ValueListenableBuilder<bool>(valueListenable: shuffleOn, builder: (_, on, __) => IconButton(
                iconSize: 26, icon: Icon(PhosphorIconsRegular.shuffle, color: on ? Colors.white : Colors.white70),
                onPressed: () => setShuffle(!on))),
              IconButton(iconSize: 40, icon: const Icon(PhosphorIconsFill.skipBack, color: Colors.white),
                onPressed: prevSong),
              StreamBuilder<bool>(stream: player.playingStream, builder: (_, sn) => GestureDetector(
                onTap: () => sn.data == true ? player.pause() : player.play(),
                child: Container(width: 72, height: 72,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Icon(sn.data == true ? PhosphorIconsFill.pause : PhosphorIconsFill.play,
                    size: 42, color: Colors.black)))),
              IconButton(iconSize: 40, icon: const Icon(PhosphorIconsFill.skipForward, color: Colors.white),
                onPressed: nextSong),
              ValueListenableBuilder<Rep>(valueListenable: repeatMode, builder: (_, m, __) => IconButton(
                iconSize: 26,
                icon: Icon(m == Rep.one ? PhosphorIconsRegular.repeatOnce : PhosphorIconsRegular.repeat,
                  color: m == Rep.off ? Colors.white70 : Colors.white),
                onPressed: cycleRepeat)),
            ]),
            ValueListenableBuilder<List<Map>>(valueListenable: queue, builder: (_, q, __) => Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 16),
              child: Center(child: Text(
                q.isEmpty ? c.t('queue_empty') : c.t('next_up').replaceAll('{n}', '${q.first['title']}'),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70))))),
            const StylePill(),
          ]));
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
            activeColor: Colors.white, inactiveColor: Colors.white24,
            min: 0, max: max > 0 ? max : 1.0, value: val,
            onChanged: max > 0 ? (v) => setState(() => drag = v) : null,
            onChangeEnd: (v) { player.seek(Duration(milliseconds: v.toInt())); setState(() => drag = null); })),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(mmss(Duration(milliseconds: val.toInt())), style: const TextStyle(color: Colors.white70, fontSize: 12)),
              Text(total == Duration.zero ? '-:--' : mmss(total), style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ])),
        ]);
      });
    });
  }
}
