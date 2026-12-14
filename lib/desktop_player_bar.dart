// Desktop persistent bottom player ala Spotify (memakai playback state yang sama:
// player/now/queue/shuffleOn/repeatMode/likedIds di main.dart).
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'main.dart' show player, now, queue, shuffleOn, repeatMode, Rep, nextSong,
  prevSong, setShuffle, cycleRepeat, toggleLike, likedIds, fade;
import 'theme.dart' show ThemePrefs, EvelynColors, EvelynTheme;
import 'playlists.dart' show coverBox;
import 'player_page.dart' show FullPlayer;

class DesktopPlayerBar extends StatelessWidget {
  const DesktopPlayerBar({super.key});

  @override
  Widget build(BuildContext c) {
    final col = EvelynColors.of(c);
    return AnimatedBuilder(animation: Listenable.merge([now, ThemePrefs.glassClear, ThemePrefs.glassBlur]),
      builder: (ctx, _) {
        final s = now.value;
        if (s == null) return const SizedBox.shrink();
        final tint = EvelynTheme.navActive(col.fg);
        return ClipRRect(borderRadius: BorderRadius.circular(18),
          child: BackdropFilter(filter: ImageFilter.blur(sigmaX: ThemePrefs.glassBlur.value + 0.1, sigmaY: ThemePrefs.glassBlur.value + 0.1),
            child: Container(decoration: EvelynTheme.glassDeco(col, 18),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                // ===== KIRI: cover + judul + artis + favorite =====
                GestureDetector(onTap: () => Navigator.push(ctx, fade(const FullPlayer())),
                  child: Row(children: [
                    Hero(tag: 'cover', child: coverBox(s['thumbnail'], 52, radius: EvelynTheme.rCover)),
                    const SizedBox(width: 12),
                    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 220), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text('${s['title']}', maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: col.sub, fontSize: 12)),
                    ])),
                  ])),
                ValueListenableBuilder<Set<String>>(valueListenable: likedIds, builder: (_, li, __) {
                  final liked = li.contains('${s['id']}');
                  return IconButton(icon: Icon(liked ? PhosphorIconsFill.heart : PhosphorIconsRegular.heart,
                    size: 20, color: liked ? const Color(0xFFFF6FA5) : col.sub), onPressed: () => toggleLike(s));
                }),
                const Spacer(),
                // ===== TENGAH: shuffle prev play next repeat + progress =====
                SizedBox(width: 460, child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    ValueListenableBuilder<bool>(valueListenable: shuffleOn, builder: (_, v, __) =>
                      IconButton(icon: Icon(v ? PhosphorIconsFill.shuffle : PhosphorIconsRegular.shuffle,
                        size: 18, color: v ? tint : col.sub), onPressed: () => setShuffle(!v))),
                    IconButton(icon: const Icon(PhosphorIconsFill.skipBack, size: 24), onPressed: prevSong),
                    StreamBuilder<bool>(stream: player.playingStream, builder: (_, sn) => GestureDetector(
                      onTap: () => sn.data == true ? player.pause() : player.play(),
                      child: Container(width: 38, height: 38, decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                        child: Icon(sn.data == true ? PhosphorIconsFill.pause : PhosphorIconsFill.play, size: 22, color: col.bg)))),
                    IconButton(icon: const Icon(PhosphorIconsFill.skipForward, size: 24), onPressed: nextSong),
                    ValueListenableBuilder<Rep>(valueListenable: repeatMode, builder: (_, v, __) => IconButton(
                      icon: Icon(v == Rep.one ? PhosphorIconsFill.repeatOnce : PhosphorIconsRegular.repeat,
                        size: 18, color: v == Rep.off ? col.sub : tint), onPressed: cycleRepeat)),
                  ]),
                  StreamBuilder<Duration>(stream: player.positionStream, builder: (_, ps) =>
                    StreamBuilder<Duration?>(stream: player.durationStream, builder: (_, ds) {
                      final d = (ds.data ?? Duration.zero).inMilliseconds;
                      final v = d > 0 ? ((ps.data ?? Duration.zero).inMilliseconds / d).clamp(0.0, 1.0).toDouble() : 0.0;
                      return Row(children: [
                        Text(_fmt(ps.data ?? Duration.zero), style: TextStyle(color: col.sub, fontSize: 11)),
                        Expanded(child: SliderTheme(data: SliderTheme.of(c).copyWith(
                          trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 8)),
                          child: Slider(value: v, activeColor: tint, inactiveColor: col.fg.withOpacity(0.12),
                            onChanged: d > 0 ? (x) => player.seek(Duration(milliseconds: (x * d).round())) : null))),
                        Text(_fmt(Duration(milliseconds: d)), style: TextStyle(color: col.sub, fontSize: 11)),
                      ]);
                    })),
                ])),
                const Spacer(),
                // ===== KANAN: volume + fullscreen player =====
                IconButton(icon: Icon(PhosphorIconsRegular.speakerHigh, size: 18, color: col.sub),
                  onPressed: () => player.setVolume(player.volume > 0 ? 0 : 1)),
                SizedBox(width: 110, child: ValueListenableBuilder<double>(valueListenable: volN, builder: (_, v, __) =>
                  SliderTheme(data: SliderTheme.of(c).copyWith(trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 8)),
                    child: Slider(value: v, activeColor: col.fg.withOpacity(0.7), inactiveColor: col.fg.withOpacity(0.12),
                      onChanged: (x) { volN.value = x; player.setVolume(x); })))),
                IconButton(icon: Icon(PhosphorIconsRegular.cornersOut, size: 18, color: col.sub),
                  tooltip: 'Full Player',
                  onPressed: () => Navigator.push(ctx, fade(const FullPlayer()))),
              ]))));
      });
  }
}

final volN = ValueNotifier<double>(1.0);
String _fmt(Duration d) {
  final m = d.inMinutes, s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}
