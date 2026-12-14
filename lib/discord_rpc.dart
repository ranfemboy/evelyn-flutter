import 'dart:async';
import 'dart:io';

import 'package:discord_rich_presence/discord_rich_presence.dart';

/// Discord Rich Presence untuk EVELYN (Windows).
///
/// - Hanya aktif di Windows dan bila Discord desktop berjalan.
/// - Application ID diisi di Pengaturan (Application ID dari Discord
///   Developer Portal). Kosong = RPC mati.
/// - Presence hanya tampil saat ada aktivitas nyata (musik/anime diputar).
class DiscordRpc {
  DiscordRpc._();
  static final DiscordRpc instance = DiscordRpc._();

  Transport? _transport;
  String? _appId;
  bool _connecting = false;
  Timer? _retry;
  DateTime? _activityStart;
  Timer? _keepalive;

  /// Ganti application id. String kosong/null = matikan RPC.
  Future<void> updateAppId(String? appId) async {
    final String? next = (appId == null || appId.trim().isEmpty) ? null : appId.trim();
    if (next == _appId) return;
    _appId = next;
    _retry?.cancel();
    await _teardown();
    if (next != null) await _connect();
  }

  bool get active => _transport != null;

  Future<void> _teardown() async {
    final Transport? t = _transport;
    _transport = null;
    _keepalive?.cancel();
    _keepalive = null;
    try {
      await t?.close();
    } catch (_) {}
  }

  Future<void> _connect() async {
    if (!Platform.isWindows || _appId == null || _connecting || _transport != null) {
      return;
    }
    _connecting = true;
    try {
      final Client c = Client(clientId: _appId!);
      final Transport t = Transport.create(c);
      await t.connect();
      t.events.stream.listen((Event e) {
        if (e.type == 'close') {
          _teardown();
        }
      });
      _transport = t;
      // Discord baru jalan setelah app dibuka — kirim ulang aktivitas terakhir.
      final Activity? last = _lastAct;
      if (last != null) {
        _sendRaw(t, last);
      }
    } catch (_) {
      // Discord belum berjalan — coba lagi nanti, tanpa crash.
      _retry?.cancel();
      _retry = Timer(const Duration(seconds: 20), _connect);
    } finally {
      _connecting = false;
    }
  }

  void _sendRaw(Transport t, Activity? activity) {
    t.send(<String, Object?>{
      'cmd': DiscordCommands.setActivity.name,
      'args': <String, Object?>{
        'pid': pid,
        'activity': activity?.toJson(),
      },
      'evt': null,
      'nonce': DateTime.now().microsecondsSinceEpoch.toString(),
    });
  }

  Future<void> _send(Activity? activity) async {
    _lastAct = activity;
    await _connect();
    final Transport? t = _transport;
    if (t == null) return;
    try {
      _sendRaw(t, activity);
    } catch (_) {
      // Koneksi mati — reset supaya update berikutnya reconnect.
      await _teardown();
    }
  }

  Activity? _lastAct;

  /// Status musik. Saat [playing] false, presence dihapus.
  Future<void> updateMusic({
    required String title,
    String? artist,
    required bool playing,
  }) async {
    if (!playing) {
      await clear();
      return;
    }
    _activityStart ??= DateTime.now();
    await _send(Activity(
      name: 'EVELYN',
      type: ActivityType.listening,
      details: title,
      state: (artist == null || artist.isEmpty) ? null : artist,
      timestamps: ActivityTimestamps(start: _activityStart),
      assets: const ActivityAssets(largeImage: 'evelyn', largeText: 'EVELYN'),
    ));
  }

  /// Status menonton anime. Saat [playing] false, presence dihapus.
  Future<void> updateAnime({
    required String title,
    String? episode,
    required bool playing,
  }) async {
    if (!playing) {
      await clear();
      return;
    }
    _activityStart ??= DateTime.now();
    await _send(Activity(
      name: 'EVELYN',
      type: ActivityType.watching,
      details: title,
      state: (episode == null || episode.isEmpty) ? null : 'Episode $episode',
      timestamps: ActivityTimestamps(start: _activityStart),
      assets: const ActivityAssets(largeImage: 'evelyn', largeText: 'EVELYN'),
    ));
  }

  /// Hapus presence (pause / tidak memutar apa pun).
  Future<void> clear() async {
    _activityStart = null;
    await _send(null);
  }
}
