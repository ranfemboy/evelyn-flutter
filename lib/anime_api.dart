// Klien anime & manga via backend EVELYN (api.evelynn.biz.id/anime, /manga).
// Semua sumber di-resolve di server; app hanya panggil API sendiri.
import 'main.dart';

Future<dynamic> _j(String p) => getJ(p);

// ---------- Anime ----------

Future<List> animeLatest(int page) async {
  final x = await _j('/anime/latest?page=$page');
  return (x is Map && x['items'] is List) ? x['items'] : [];
}

Future<List> animePopular(int page) async {
  final x = await _j('/anime/popular?page=$page');
  return (x is Map && x['items'] is List) ? x['items'] : [];
}

Future<List> animeSearch(String q) async {
  if (q.trim().isEmpty) return [];
  final x = await _j('/anime/search?q=${Uri.encodeComponent(q.trim())}');
  return (x is Map && x['items'] is List) ? x['items'] : [];
}

Future<(Map, List)> animeDetail(String slug) async {
  final x = await _j('/anime/detail/$slug');
  final a = (x is Map ? x['anime'] : null) as Map? ?? {};
  final eps = (x is Map && x['episodes'] is List) ? (x['episodes'] as List) : [];
  return (a, eps);
}

Future<List> animeStream(String slug, String epSlug) async {
  final x = await _j('/anime/stream/$slug/$epSlug');
  final srcs = (x is Map && x['sources'] is List) ? (x['sources'] as List) : [];
  return [
    for (final s in srcs.whereType<Map>())
      if ('${s['url'] ?? ''}'.isNotEmpty)
        {'url': '${s['url']}'.startsWith('http') ? '${s['url']}' : '$apiUrl${s['url']}&t=$token', 'quality': '${s['quality'] ?? 'Auto'}'}
  ];
}

// ---------- Manga ----------

Future<List> mangaLatest(int page, {String tipe = 'manhwa', String orderby = 'modified'}) async {
  final x = await _j('/manga/latest?page=$page&tipe=$tipe&orderby=$orderby');
  return (x is Map && x['items'] is List) ? x['items'] : [];
}

Future<List> mangaSearch(String q) async {
  if (q.trim().isEmpty) return [];
  final x = await _j('/manga/search?q=${Uri.encodeComponent(q.trim())}');
  return (x is Map && x['items'] is List) ? x['items'] : [];
}

Future<(Map, List)> mangaDetail(String slug) async {
  final x = await _j('/manga/detail/$slug');
  final c = (x is Map ? x['comic'] : null) as Map? ?? {};
  final chaps = (x is Map && x['chapters'] is List) ? (x['chapters'] as List) : [];
  return (c, chaps);
}

Future<List> mangaPages(String slug, String ch) async {
  final x = await _j('/manga/chapter/$slug/$ch');
  return (x is Map && x['images'] is List) ? (x['images'] as List) : [];
}
