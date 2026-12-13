// Klien sumber data anime (Animekompi) & manga (Komiku) — port dari referensi NimStream.
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'anime_config.dart';

Map<String, String> _hdr(String ua) => {'User-Agent': ua, 'Accept': '*/*'};

Future<dynamic> _getJson(String url, String ua) async {
  final r = await http.get(Uri.parse(url), headers: _hdr(ua)).timeout(const Duration(seconds: 20));
  if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
  return jsonDecode(utf8.decode(r.bodyBytes));
}

Future<String> _getHtml(String url, String ua) async {
  final r = await http.get(Uri.parse(url), headers: _hdr(ua)).timeout(const Duration(seconds: 20));
  if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
  return utf8.decode(r.bodyBytes);
}


String stripHtml(String s) => s
    .replaceAll(RegExp(r'(?i)\s*<br\s*/?>\s*'), '\n')
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&#039;', "'")
    .replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&nbsp;', ' ')
    .replaceAll(RegExp(r'[ \t]+'), ' ').trim();

// ---------- Anime (Rajadonghua — API JSON, MP4 direct) ----------

class AnimeItem {
  final String slug, title, cover;
  final String synopsis, type, status, year;
  AnimeItem(this.slug, this.title, this.cover,
      {this.synopsis = '', this.type = '', this.status = '', this.year = ''});
}

class AnimeEpisode {
  final String uuid, title, number, thumbnail;
  AnimeEpisode(this.uuid, this.number, {this.title = '', this.thumbnail = ''});
}

class StreamSource {
  final String url, quality;
  StreamSource(this.url, this.quality);
}

String _rjdAbs(String p) => p.startsWith('http') ? p : '$animeBase$p';

List<AnimeItem> _parseAnimeList(List? arr) => (arr ?? [])
    .whereType<Map>()
    .map((a) => AnimeItem('${a['slug'] ?? ''}', '${a['title'] ?? ''}', _rjdAbs('${a['poster'] ?? ''}'),
        type: 'Donghua', status: '${a['status'] ?? ''}', year: '${a['release_year'] ?? a['year'] ?? ''}'))
    .where((a) => a.slug.isNotEmpty)
    .toList();

Future<List<AnimeItem>> animeBrowse(String sort, int page) async {
  final j = await _getJson('$animeBase/api/v1/donghua?limit=24&page=$page&type=donghua&sort=$sort', animeUa);
  return _parseAnimeList(j['data']);
}

Future<List<AnimeItem>> animeLatest(int page) => animeBrowse('latest', page);

Future<List<AnimeItem>> animeSearch(String q) async {
  if (q.trim().isEmpty) return [];
  final j = await _getJson('$animeBase/api/v1/search?q=${Uri.encodeComponent(q.trim())}&limit=24&type=donghua', animeUa);
  return _parseAnimeList(j['data']);
}

Future<(AnimeItem, List<AnimeEpisode>)> animeDetail(String slug) async {
  final j = await _getJson('$animeBase/api/v1/donghua/$slug', animeUa);
  final a = j['data'] as Map?;
  if (a == null) throw 'Detail kosong';
  final item = AnimeItem(slug, '${a['title'] ?? slug}', _rjdAbs('${a['poster'] ?? ''}'),
      synopsis: '${a['synopsis_id'] ?? a['synopsis'] ?? ''}', type: 'Donghua', status: '${a['status'] ?? ''}', year: '${a['release_year'] ?? ''}');
  final eps = <AnimeEpisode>[];
  final epj = await _getJson('$animeBase/api/v1/donghua/$slug/episodes?limit=50&page=1', animeUa);
  for (final e in (epj['data'] as List? ?? []).whereType<Map>()) {
    final n = '${e['episode_number'] ?? ''}'.replaceAll('.0', '');
    if (n.isEmpty) continue;
    eps.add(AnimeEpisode('${e['id'] ?? ''}', n, title: '${e['title'] ?? ''}'));
  }
  return (item, eps);
}

Future<List<StreamSource>> animeStream(String animeSlug, String episodeUuid) async {
  final j = await _getJson('$animeBase/api/v1/episode/$episodeUuid/stream', animeUa);
  final d = j['data'] as Map?;
  if (d == null) throw 'Stream kosong';
  final out = <StreamSource>[];
  for (final q in (d['qualities'] as List? ?? []).whereType<Map>()) {
    final u = _rjdAbs('${q['url'] ?? ''}');
    if (u.isEmpty) continue;
    out.add(StreamSource(u, '${q['label'] ?? ''}'));
  }
  final primary = _rjdAbs('${d['video_url'] ?? ''}');
  if (primary.isNotEmpty && !out.any((s) => s.url == primary)) out.add(StreamSource(primary, 'Auto'));
  return out;
}

// ---------- Manga (Komiku) ----------

class MangaItem {
  final String slug, title, cover, description, author, status;
  final List<String> tags;
  MangaItem(this.slug, this.title, this.cover,
      {this.description = '', this.author = '', this.status = '', this.tags = const []});
}

class MangaChapter {
  final String path, label;
  MangaChapter(this.path, this.label);
}

List<MangaItem> _parseKomikuList(String html) {
  final out = <MangaItem>[];
  final re = RegExp(r'<div class="bge">.*?<a href="([^"]+)".*?<img[^>]+src="([^"]+)".*?<h3>\s*(.*?)\s*</h3>', dotAll: true);
  for (final m in re.allMatches(html)) {
    final sm = RegExp(r'/manga/([^/]+)/?').firstMatch(m.group(1)!);
    if (sm == null) continue;
    final slug = sm.group(1)!;
    if (out.any((x) => x.slug == slug)) continue;
    out.add(MangaItem(slug, stripHtml(m.group(3)!.replaceAll(RegExp(r'\s+'), ' ')), m.group(2)!));
  }
  return out;
}

Future<List<MangaItem>> mangaBrowse(String order, int page) =>
    _getHtml(page <= 1 ? '$mangaApi/manga/?orderby=$order' : '$mangaApi/manga/page/$page/?orderby=$order', mangaUa)
        .then(_parseKomikuList);

Future<List<MangaItem>> mangaSearch(String q) async {
  if (q.trim().isEmpty) return [];
  return _getHtml('$mangaApi?post_type=manga&s=${Uri.encodeComponent(q.trim())}', mangaUa).then(_parseKomikuList);
}

String _infoRow(String html, String label) {
  final m = RegExp('<td>$label:</td><td[^>]*>(.*?)</td>', dotAll: true).firstMatch(html);
  return m == null ? '' : stripHtml(m.group(1)!);
}

Future<(MangaItem, List<MangaChapter>)> mangaDetail(String slug) async {
  final html = await _getHtml('$mangaSite/manga/$slug/', mangaUa);
  final title = _infoRow(html, 'Judul').isNotEmpty
      ? _infoRow(html, 'Judul')
      : (RegExp(r'''<meta property="og:title" content="(?:Komik )?([^"]+)"''').firstMatch(html)?.group(1) ?? slug);
  final item = MangaItem(slug, stripHtml(title.replaceAll(RegExp(r'\s+'), ' ')),
      RegExp(r'''<meta property="og:image" content="([^"]+)"''').firstMatch(html)?.group(1)?.split('?').first ?? '',
      description: RegExp(r'<p class="desc"[^>]*>(.*?)</p>', dotAll: true).firstMatch(html)?.group(1) != null
          ? stripHtml(RegExp(r'<p class="desc"[^>]*>(.*?)</p>', dotAll: true).firstMatch(html)!.group(1)!)
          : '',
      author: _infoRow(html, 'Author'),
      status: _infoRow(html, 'Status'),
      tags: RegExp(r'<li class="genre">.*?<span>(.*?)</span>', dotAll: true)
          .allMatches(html).map((m) => stripHtml(m.group(1)!.replaceAll(RegExp(r'\s+'), ' '))).toList());
  final chaps = <MangaChapter>[];
  final re = RegExp(r'<td class="judulseries">.*?<a href="(/[^"]+)"[^>]*>.*?<b>(.*?)</b>', dotAll: true);
  for (final m in re.allMatches(html)) {
    chaps.add(MangaChapter(m.group(1)!, stripHtml(m.group(2)!.replaceAll(RegExp(r'\s+'), ' '))));
  }
  return (item, chaps);
}

Future<List<String>> mangaPages(String chapterPath) async {
  final html = await _getHtml('$mangaSite$chapterPath', mangaUa);
  final start = html.indexOf('id="Baca_Komik"');
  return RegExp(r'''<img[^>]+src="(https://img\.[^"]+/upload[^"]+)"''')
      .allMatches(html, start < 0 ? 0 : start)
      .map((m) => m.group(1)!)
      .toSet()
      .toList();
}
