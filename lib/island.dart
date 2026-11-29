import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'main.dart';

class _Obs with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.paused || st == AppLifecycleState.hidden) {
      Island.bg = true;
      Island.sync();
    } else if (st == AppLifecycleState.resumed) {
      Island.bg = false;
      Island.hide();
    }
  }
}

class Island {
  static const ch = MethodChannel('evelyn/island');
  static bool bg = false;

  static void init() {
    WidgetsBinding.instance.addObserver(_Obs());
    ch.setMethodCallHandler((c) async {
      if (c.method != 'cmd') return;
      final a = '${c.arguments}';
      if (a == 'toggle') { player.playing ? player.pause() : player.play(); }
      if (a == 'next') { nextSong(); }
      if (a == 'prev') { player.seek(Duration.zero); }
    });
    now.addListener(sync);
    player.playingStream.listen((_) => sync());
    player.durationStream.listen((_) => sync());
    player.positionDiscontinuityStream.listen((_) => sync());
  }

  static Future<void> sync() async {
    final s = now.value;
    if (!bg || s == null) return;
    try {
      await ch.invokeMethod('show', {
        'title': '${s['title'] ?? ''}', 'artist': '${s['artist'] ?? ''}',
        'thumb': s['thumbnail'], 'playing': player.playing,
        'pos': player.position.inMilliseconds,
        'dur': player.duration?.inMilliseconds ?? 0,
      });
    } catch (_) {}
  }

  static Future<void> hide() async {
    try { await ch.invokeMethod('hide'); } catch (_) {}
  }

  static Future<bool> has() async {
    try { return (await ch.invokeMethod('has')) == true; } catch (_) { return false; }
  }

  static Future<void> ask() async {
    try { await ch.invokeMethod('ask'); } catch (_) {}
  }
}
