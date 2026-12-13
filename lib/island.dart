import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'main.dart';
import 'theme.dart';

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
  static bool enabled = true;

  static Future<void> load() async {
    try { enabled = (await store.read(key: 'island')) != 'off'; } catch (_) {}
  }

  static Future<void> setEnabled(bool v) async {
    enabled = v;
    try { await store.write(key: 'island', value: v ? 'on' : 'off'); } catch (_) {}
    if (!v) hide();
  }

  static void init() {
    WidgetsBinding.instance.addObserver(_Obs());
    load();
    ch.setMethodCallHandler((c) async {
      if (c.method != 'cmd') return;
      final a = '${c.arguments}';
      if (a == 'toggle') { player.playing ? player.pause() : player.play(); }
      if (a == 'next') { nextSong(); }
      if (a == 'prev') { prevSong(); }
    });
    now.addListener(sync);
    ThemePrefs.glassClear.addListener(pushGlass);
    ThemePrefs.glassBlur.addListener(pushGlass);
    player.playingStream.listen((_) => sync());
    player.durationStream.listen((_) => sync());
    player.positionDiscontinuityStream.listen((_) => sync());
  }

  static Future<void> sync() async {
    final s = now.value;
    if (!enabled || !bg || s == null) return;
    try {
      await ch.invokeMethod('show', {
        'title': '${s['title'] ?? ''}', 'artist': '${s['artist'] ?? ''}',
        'thumb': s['thumbnail'], 'playing': player.playing,
        'clear': ThemePrefs.glassClear.value, 'blur': ThemePrefs.glassBlur.value,
        'pos': player.position.inMilliseconds,
        'dur': player.duration?.inMilliseconds ?? 0,
      });
    } catch (_) {}
  }

  static Future<void> pushGlass() async {
    try { await ch.invokeMethod('glass', {'clear': ThemePrefs.glassClear.value, 'blur': ThemePrefs.glassBlur.value}); } catch (_) {}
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
