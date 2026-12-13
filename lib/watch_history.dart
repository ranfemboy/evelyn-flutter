// Riwayat tontonan anime — disimpan lokal via secure storage (pola 'store' yang sudah ada).
// Entri unik per anime+episode: duplikat di-update, bukan ditambah.
import 'dart:convert';
import 'main.dart' show store;

const String _histKey = 'anime_watch_hist';

Future<List> loadWatchHist() async {
  try {
    final s = await store.read(key: _histKey);
    if (s == null) return [];
    return jsonDecode(s) as List;
  } catch (_) { return []; }
}

Future<void> _saveHist(List h) async {
  try { await store.write(key: _histKey, value: jsonEncode(h)); } catch (_) {}
}

/// Simpan/update posisi tontonan. entry: slug, title, cover, epSlug, epNumber,
/// epTitle, posMs, durMs, ts (ms epoch).
Future<void> saveWatchHist(Map e) async {
  final h = await loadWatchHist();
  final slug = '${e['slug']}', epSlug = '${e['epSlug']}';
  final i = h.indexWhere((x) => x is Map && '${x['slug']}' == slug && '${x['epSlug']}' == epSlug);
  final now = DateTime.now().millisecondsSinceEpoch;
  if (i >= 0) {
    h[i] = {...e, 'ts': now};
  } else {
    h.insert(0, {...e, 'ts': now});
  }
  // maks 30 entri, terbaru di atas
  await _saveHist(h.take(30).toList());
}

Future<void> removeWatchHist(String slug, String epSlug) async {
  final h = await loadWatchHist();
  h.removeWhere((x) => x is Map && '${x['slug']}' == slug && '${x['epSlug']}' == epSlug);
  await _saveHist(h);
}

/// Entri terbaru per anime (untuk carousel Continue Watching).
Future<List> watchHistForHome() async {
  final h = await loadWatchHist();
  final seen = <String>{};
  final out = <Map>[];
  for (final x in h) {
    if (x is! Map) continue;
    final s = '${x['slug']}';
    if (seen.contains(s)) continue;
    seen.add(s);
    out.add(x);
  }
  return out;
}
