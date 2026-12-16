// Notifikasi update episode baru untuk anime di riwayat tontonan.
// Android 13+: minta POST_NOTIFICATIONS via permission_handler; ditolak -> app jalan normal.
// Polling hanya anime yang ada di riwayat (maks 5 terakhir), bukan seluruh database.
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'main.dart' show store;
import 'anime_api.dart';
import 'deeplink.dart';

class AnimeNotify {
  static final _plugin = FlutterLocalNotificationsPlugin();
  // ignore: unused_field
  static bool _ready = false;

  static Future<void> init() async {
    try {
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: _onTap);
      _ready = true;
    } catch (e) {
      if (kDebugMode) debugPrint('notif init gagal: $e');
      return;
    }
    Timer.periodic(const Duration(minutes: 30), (_) => poll());
    poll();
  }

  static Future<bool> hasPermission() async => await Permission.notification.isGranted;

  /// Minta izin POST_NOTIFICATIONS (Android 13+). Return true kalau granted.
  static Future<bool> requestPermission() async {
    try {
      final s = await Permission.notification.request();
      return s.isGranted;
    } catch (_) { return false; }
  }

  static Future<bool> enabled() async =>
      (await store.read(key: 'wsp_notif_enabled') ?? '1') == '1';

  static void _onTap(NotificationResponse r) {
    final p = r.payload ?? '';
    if (p.startsWith('evelyn://')) DeepLink.open(p);
  }

  /// Cek episode baru. Return jumlah notifikasi yang dikirim (untuk testing).
  static Future<int> poll({bool forceNotify = false}) async {
    if (!_ready || !(await enabled())) return 0;
    if (!forceNotify && !(await hasPermission())) return 0;
    int sent = 0;
    try {
      final h = await loadHistSafe();
      final seenRaw = await store.read(key: 'notif_seen');
      final seen = seenRaw == null ? <String, dynamic>{} : jsonDecode(seenRaw) as Map;
      final slugs = <String>{};
      for (final e in h) { if (e is Map) slugs.add('${e['slug']}'); }
      for (final slug in slugs.take(5)) {
        try {
          final (_, eps) = await animeDetail(slug);
          if (eps.isEmpty) continue;
          final last = eps.last as Map;
          final lastKey = '${last['slug'] ?? last['number']}';
          if (seen[slug] == lastKey) continue;
          if (!forceNotify) {
            // hanya notifikasi kalau memang ada episode BARU setelah install/poll sebelumnya
            if (!seen.containsKey(slug)) {
              seen[slug] = lastKey;
              continue; // first-time baseline: jangan spam episode lama
            }
          }
          final animeTitle = h.firstWhere((e) => e is Map && '${e['slug']}' == slug,
            orElse: () => <dynamic, dynamic>{})['title'] ?? slug;
          final body = 'E${last['number'] ?? ''}${'${last['title'] ?? ''}'.isNotEmpty ? ' — ${last['title']}' : ''}';
          await _plugin.show(
            slug.hashCode & 0x7fffffff,
            'Episode baru: $animeTitle',
            body,
            const NotificationDetails(android: AndroidNotificationDetails(
              'anime_update', 'Update Anime',
              channelDescription: 'Notifikasi episode baru anime yang kamu tonton',
              importance: Importance.high, priority: Priority.high,
              colorized: true, color: Color(0xFF17171A))),
            payload: 'evelyn://anime/$slug?ep=${Uri.encodeComponent('$lastKey')}',
          );
          sent++;
          seen[slug] = lastKey;
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 300));
      }
      await store.write(key: 'notif_seen', value: jsonEncode(seen));
    } catch (e) {
      if (kDebugMode) debugPrint('notif poll gagal: $e');
    }
    return sent;
  }
}

Future<List> loadHistSafe() async {
  try {
    final s = await store.read(key: 'anime_watch_hist');
    return s == null ? [] : jsonDecode(s) as List;
  } catch (_) { return []; }
}
