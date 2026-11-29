import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:just_audio/just_audio.dart';
import 'main.dart';

class _Obs with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    IslandHost.bg = st == AppLifecycleState.paused || st == AppLifecycleState.hidden;
    if (IslandHost.bg) { IslandHost.push(); } else { IslandHost.hide(); }
  }
}

class IslandHost {
  static bool bg = false, shown = false;
  static final _obs = _Obs();

  static void init() {
    WidgetsBinding.instance.addObserver(_obs);
    now.addListener(push);
    player.playingStream.listen((_) => push());
    FlutterOverlayWindow.overlayListener.listen((e) {
      if (e == 'toggle') { player.playing ? player.pause() : player.play(); }
      if (e == 'next') nextSong();
      if (e == 'prev') player.seek(Duration.zero);
    });
  }

  static Future<void> askPermission() async {
    if (!await FlutterOverlayWindow.isPermissionGranted()) {
      await FlutterOverlayWindow.requestPermission();
    }
  }

  static Future<void> hide() async {
    if (shown) { shown = false; try { await FlutterOverlayWindow.closeOverlay(); } catch (_) {} }
  }

  static Future<void> push() async {
    try {
      final s = now.value;
      if (!bg || s == null) return;
      if (!await FlutterOverlayWindow.isPermissionGranted()) return;
      if (!shown) {
        shown = true;
        await FlutterOverlayWindow.showOverlay(
          height: 84, width: WindowSize.matchParent,
          alignment: OverlayAlignment.topCenter, enableDrag: true,
          flag: OverlayFlag.defaultFlag, positionGravity: PositionGravity.none,
          overlayTitle: 'EVELYN', overlayContent: 'Memutar musik');
        await Future.delayed(const Duration(milliseconds: 500));
      }
      await FlutterOverlayWindow.shareData({
        'title': '${s['title'] ?? ''}', 'artist': '${s['artist'] ?? ''}',
        'thumb': s['thumbnail'], 'playing': player.playing,
      });
    } catch (_) {}
  }
}

class OverlayBar extends StatefulWidget {
  const OverlayBar({super.key});
  @override State<OverlayBar> createState() => _OB();
}
class _OB extends State<OverlayBar> {
  Map d = {};
  bool open = false;
  StreamSubscription? sub;
  @override void initState() {
    super.initState();
    sub = FlutterOverlayWindow.overlayListener.listen((e) {
      if (e is Map && mounted) setState(() => d = e);
    });
  }
  @override void dispose() { sub?.cancel(); super.dispose(); }

  Future<void> toggleOpen() async {
    setState(() => open = !open);
    await FlutterOverlayWindow.resizeOverlay(WindowSize.matchParent, open ? 150 : 84, true);
  }
  Widget btn(IconData i, String cmd, [double size = 30]) => IconButton(
    padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    icon: Icon(i, color: Colors.white, size: size),
    onPressed: () => FlutterOverlayWindow.shareData(cmd));

  @override
  Widget build(BuildContext c) {
    final thumb = d['thumb'];
    return Material(color: Colors.transparent, child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: const Color(0xF2000000),
          borderRadius: BorderRadius.circular(open ? 28 : 40),
          border: Border.all(color: Colors.white24, width: 0.6)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            GestureDetector(onTap: toggleOpen, child: ClipRRect(
              borderRadius: BorderRadius.circular(open ? 12 : 22),
              child: thumb != null
                ? Image.network(thumb, width: 44, height: 44, fit: BoxFit.cover)
                : Container(width: 44, height: 44, color: Colors.white12))),
            const SizedBox(width: 12),
            Expanded(child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${d['title'] ?? 'EVELYN'}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
              if (open) Text('${d['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ])),
            if (!open) ...[
              btn(d['playing'] == true ? Icons.pause_rounded : Icons.play_arrow_rounded, 'toggle'),
              btn(Icons.skip_next_rounded, 'next'),
            ],
          ]),
          if (open) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            btn(Icons.skip_previous_rounded, 'prev', 34),
            btn(d['playing'] == true ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, 'toggle', 46),
            btn(Icons.skip_next_rounded, 'next', 34),
          ]),
        ]))));
  }
}
