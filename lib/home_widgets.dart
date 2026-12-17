// Bridge home screen widget Android (musik + anime) via home_widget plugin.
// Semua data nyata: state player asli & watch history. Tidak ada data dummy.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';
import 'main.dart' show player, now, store, nextSong, prevSong;
import 'watch_history.dart';
import 'anime_notify.dart';

const musicProvider = 'id.my.ran.evelyn.MusicWidgetProvider';
const animeProvider = 'id.my.ran.evelyn.AnimeWidgetProvider';

// ---- preferensi widget (persisten, dibaca provider Kotlin) ----
Future<void> setWidgetPref(String key, Object? v) async {
  await store.write(key: 'wsp_$key', value: '${v ?? ''}');
  await HomeWidget.saveWidgetData(key, v);
}

Future<String?> widgetPref(String key) async {
  // sumber: nilai terakhir di SharedPreferences widget (tetap ada walau app baru)
  final v = await HomeWidget.getWidgetData(key);
  return v?.toString();
}

Future<void> _update(String provider) async {
  try {
    await HomeWidget.updateWidget(qualifiedAndroidName: provider);
  } catch (_) {}
}

/// Dipanggil Settings: refresh langsung widget yang sudah terpasang.
Future<void> refreshMusicWidget() => _update(musicProvider);
Future<void> refreshAnimeWidget() => _update(animeProvider);

// ================= WIDGET MUSIK =================
class MusicWidgetSync {
  static int _lastPosKey = -1;

  static void init() {
    now.addListener(_pushFull);
    player.playingStream.listen((_) => _pushFull());
    // langsung push kondisi saat ini (mis. lagu terakhir sebelum app ditutup)
    _pushFull();
    Timer.periodic(const Duration(seconds: 2), (_) => _pushPos());
  }

  static Future<void> _pushFull() async {
    final s = now.value;
    await HomeWidget.saveWidgetData('mw_title', '${s?['title'] ?? ''}');
    await HomeWidget.saveWidgetData('mw_artist', '${s?['artist'] ?? ''}');
    await HomeWidget.saveWidgetData('mw_cover', '${s?['thumbnail'] ?? s?['cover'] ?? ''}');
    await HomeWidget.saveWidgetData('mw_playing', player.playing);
    await HomeWidget.saveWidgetData('mw_song', s == null ? '' : '${s['title']} — ${s['artist'] ?? 'EVELYN'}');
    final dur = player.duration?.inMilliseconds ?? 0;
    await HomeWidget.saveWidgetData('mw_dur', dur);
    await HomeWidget.saveWidgetData('mw_pos', player.position.inMilliseconds);
    await _update(musicProvider);
  }

  static Future<void> _pushPos() async {
    final s = now.value;
    if (s == null || !player.playing) return;
    final pos = player.position.inMilliseconds;
    final dur = player.duration?.inMilliseconds ?? 0;
    if (pos == _lastPosKey) return;
    _lastPosKey = pos;
    await HomeWidget.saveWidgetData('mw_pos', pos);
    if (dur > 0) await HomeWidget.saveWidgetData('mw_dur', dur);
    await _update(musicProvider);
  }

  /// Perintah dari tombol widget (diteruskan MainActivity ke isolate utama).
  static void handleCmd(String cmd) {
    switch (cmd) {
      case 'toggle':
        if (now.value == null) return;
        player.playing ? player.pause() : player.play();
      case 'next': nextSong();
      case 'prev': prevSong();
    }
  }
}

// ================= WIDGET ANIME =================
class AnimeWidgetSync {

  static void init() {
    Timer.periodic(const Duration(minutes: 1), (_) => push());
    push();
  }

  static Future<void> push() async {
    try {
      final enabled = await widgetPref('aw_enabled');
      if (enabled == '0') return;
      final h = await loadWatchHist();
      final items = <Map>[];
      for (final e in h) {
        if (e is! Map) continue;
        final dur = (e['durMs'] ?? 0) as int;
        final pos = (e['posMs'] ?? 0) as int;
        final leftMs = (dur - pos).clamp(0, 1 << 31).toInt();
        final left = dur <= 0 ? '' : leftMs <= 0 ? 'Selesai' : '${(leftMs / 60000).round()}m left';
        final prog = dur <= 0 ? 0 : ((pos / dur) * 1000).round();
        final epN = '${e['epNumber'] ?? ''}';
        final epT = '${e['epTitle'] ?? ''}';
        final line = 'S1 E$epN'
            '${epT.isNotEmpty && epT != 'Episode $epN' ? ' - $epT' : ''}';
        items.add({
          'slug': '${e['slug']}', 'title': '${e['title'] ?? ''}',
          'cover': '${e['thumbnail'] ?? e['cover'] ?? ''}',
          'ep': '${e['epSlug'] ?? ''}', 'left': left,
          'prog': '$prog', 'line': line, 'posMs': '$pos',
        });
        if (items.length >= 4) break;
      }
      await HomeWidget.saveWidgetData('aw_items', jsonEncode(items));
      await _update(animeProvider);
    } catch (e) {
      if (kDebugMode) debugPrint('anime widget push gagal: $e');
    }
  }
}

// ================= COPY IMAGE DARI PICKER =================
/// Simpan file hasil image picker ke direktori app (persisten), return path absolut.
Future<String?> persistPickedImage(String? pickedPath) async {
  if (pickedPath == null || pickedPath.isEmpty) return null;
  try {
    final dir = await getApplicationDocumentsDirectory();
    final wdir = Directory('${dir.path}/widget_imgs');
    if (!wdir.existsSync()) wdir.createSync(recursive: true);
    final src = File(pickedPath);
    final dst = File('${wdir.path}/img_${DateTime.now().millisecondsSinceEpoch}.png');
    await src.copy(dst.path);
    return dst.path;
  } catch (_) { return null; }
}

// ================= BOOTSTRAP =================
Future<void> initHomeWidgets() async {
  // restore prefs Dart -> SharedPreferences widget (idempotent, murah)
  try {
    final all = await store.readAll();
    for (final e in all.entries) {
      if (e.key.startsWith('wsp_')) {
        await HomeWidget.saveWidgetData(e.key.substring(4), e.value);
      }
    }
  } catch (_) {}
  MusicWidgetSync.init();
  AnimeWidgetSync.init();
  AnimeNotify.init();
}
