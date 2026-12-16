// Layar mode Anime/Manga (Tahap 1). UI mengikuti gaya kartu musik:
// carousel SongCard-like (thumbnail + judul), Glass, hitam-putih.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'evelyn_loader.dart';
import 'anime_comments.dart' show AnimeCommentsSection;
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'main.dart' show Glass, Backdrop, switchMode, token, store;
import 'theme.dart';
import 'playlists.dart' show coverBox;
import 'anime_api.dart';
import 'discord_rpc.dart';
import 'watch_history.dart' show saveWatchHist, watchHistForHome, removeWatchHist, loadWatchHist;
import 'home_widgets.dart' show AnimeWidgetSync;
import 'package:phosphor_flutter/phosphor_flutter.dart';

String fmtDur(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  final h = d.inHours;
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Poster rasio 2:3 dengan loading & error fallback.
Widget posterBox(String? url, double width, {double radius = 12}) => ClipRRect(
  borderRadius: BorderRadius.circular(radius),
  child: url != null && '$url'.isNotEmpty
    ? Image.network('$url', width: width, height: width * 1.5, fit: BoxFit.cover,
        loadingBuilder: (_, child, p) => p == null ? child : Container(width: width, height: width * 1.5,
          color: Colors.white.withOpacity(0.06), child: const Center(child: CircularProgressIndicator(strokeWidth: 2))),
        errorBuilder: (_, __, ___) => Container(width: width, height: width * 1.5, color: Colors.white.withOpacity(0.06),
          child: Icon(PhosphorIconsRegular.video, color: Colors.white24, size: width / 3)))
    : Container(width: width, height: width * 1.5, color: Colors.white.withOpacity(0.06),
        child: Icon(PhosphorIconsRegular.video, color: Colors.white24, size: width / 3)));

/// Badge standar EVELYN (ala bstation): chip kecil uppercase di atas thumbnail.
Widget uiBadge(String text, {EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 7, vertical: 3)}) =>
  Container(padding: pad, decoration: BoxDecoration(
    color: Colors.black.withOpacity(0.72), borderRadius: BorderRadius.circular(4)),
    child: Text(text.toUpperCase(), style: const TextStyle(
      color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.4)));

TextStyle _subtle(BuildContext c) => TextStyle(color: EvelynColors.of(c).sub, fontSize: 13);

Widget animeCard(Map a, BuildContext c, {VoidCallback? onTap}) => _Hover(
  child: GestureDetector(
    onTap: onTap,
    child: SizedBox(width: 134, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Stack(children: [
        posterBox(a['cover'], 134, radius: 8),
        if ('${a['type']}' != '' || '${a['year']}' != '')
          Positioned(left: 6, top: 6, child: uiBadge('${a['type']}')),
      ]),
      const SizedBox(height: 8),
      Text('${a['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      Text([a['year'], a['status']].where((s) => '$s'.isNotEmpty).join(' • '),
        maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 12)),
    ]))));

class _Hover extends StatefulWidget {
  final Widget child;
  const _Hover({required this.child});
  @override State<_Hover> createState() => _HoverState();
}
class _HoverState extends State<_Hover> {
  bool hover = false;
  @override
  Widget build(BuildContext c) => MouseRegion(cursor: SystemMouseCursors.click,
    onEnter: (_) => setState(() => hover = true),
    onExit: (_) => setState(() => hover = false),
    child: AnimatedScale(scale: hover ? 1.03 : 1.0, duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut, child: AnimatedOpacity(opacity: hover ? 1.0 : 0.94,
        duration: const Duration(milliseconds: 160), child: widget.child)));
}

Widget mangaCard(Map m, BuildContext c, {VoidCallback? onTap}) => GestureDetector(
  onTap: onTap,
  child: SizedBox(width: 134, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Stack(children: [
      posterBox(m['cover'], 134, radius: 8),
      if (m['latestChapter'] != null)
        Positioned(left: 6, top: 6, child: uiBadge('Ch. ${m['latestChapter']}')),
    ]),
    const SizedBox(height: 8),
    Text('${m['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
    Text([m['type'], m['status']].where((s) => '$s'.isNotEmpty).join(' • '),
      maxLines: 1, overflow: TextOverflow.ellipsis,
      style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 12)),
  ])));

Widget carousel(String t, List items, Widget Function(Map) card) => Column(
  crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
    SizedBox(height: 262, child: ListView.separated(scrollDirection: Axis.horizontal,
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, i) => card(Map.from(items[i])))),
  ]);

class AnimeHomePage extends StatefulWidget {
  const AnimeHomePage({super.key});
  @override State<AnimeHomePage> createState() => _AnimeHomePageState();
}

class _AnimeHomePageState extends State<AnimeHomePage> {
  List latest = [], popular = [], manhwa = [], hist = [];
  bool loaded = false;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => loaded = false);
    final h = await watchHistForHome();
    if (mounted) setState(() => hist = h);
    try { final x = await animeLatest(1); if (mounted) setState(() => latest = x); } catch (_) {}
    try { final x = await animePopular(1); if (mounted) setState(() => popular = x); } catch (_) {}
    try { final x = await mangaLatest(1); if (mounted) setState(() => manhwa = x); } catch (_) {}
    if (mounted) setState(() => loaded = true);
  }

  // Hero: riwayat terakhir (Continue Watching) atau featured dari Popular.
  Widget heroCard(Map h, {bool fromHist = true}) {
    final k = EvelynColors.of(context);
    final pos = (h['posMs'] ?? 0) as int, dur = (h['durMs'] ?? 0) as int;
    final p = dur > 0 ? (pos / dur).clamp(0.0, 1.0) : 0.0;
    return Glass(radius: 20, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.all(12), child: posterBox(h['cover'], 96)),
      Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(fromHist ? 'CONTINUE WATCHING' : 'FEATURED',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: k.sub)),
          const SizedBox(height: 6),
          Text('${h['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, height: 1.15)),
          const SizedBox(height: 2),
          Text(fromHist ? 'Episode ${h['epNumber'] ?? ''}' : '${h['type'] ?? ''}${'${h['year'] ?? ''}'.isNotEmpty ? ' • ${h['year']}' : ''}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: k.sub, fontSize: 12.5)),
          if (fromHist) ...[
            const Spacer(),
            ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(
              value: p, minHeight: 4, backgroundColor: Colors.white.withOpacity(0.15),
              valueColor: AlwaysStoppedAnimation(k.fg))),
            const SizedBox(height: 6),
            Text('${fmtDur(Duration(milliseconds: pos))} / ${fmtDur(Duration(milliseconds: dur))}',
              style: TextStyle(color: k.sub, fontSize: 11)),
          ],
          const Spacer(),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: k.fg, foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            onPressed: () => fromHist ? _resume(h) :
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnimeDetailPage(slug: '${h['slug']}'))),
            icon: const Icon(PhosphorIconsFill.play, size: 20),
            label: Text(fromHist ? 'Lanjut Tonton' : 'Tonton Sekarang')),
        ]))),
    ]));
  }

  Widget bigCard(IconData i, String t, String s, VoidCallback f) {
    final k = EvelynColors.of(context);
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: GestureDetector(
      onTap: f, child: Glass(radius: 20, child: Row(children: [
        Icon(i, size: 30, color: k.fg), const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: k.fg)),
          const SizedBox(height: 2), Text(s, style: _subtle(context)),
        ])),
        Icon(PhosphorIconsRegular.caretRight, color: k.sub),
      ]))));
  }

  // Kartu Continue Watching: poster, judul, episode, posisi, progress bar, resume, hapus.
  Widget histCard(Map h) {
    final k = EvelynColors.of(context);
    final pos = (h['posMs'] ?? 0) as int, dur = (h['durMs'] ?? 0) as int;
    final p = dur > 0 ? (pos / dur).clamp(0.0, 1.0) : 0.0;
    return GestureDetector(
      onTap: () => _resume(h),
      child: SizedBox(width: 200, child: Glass(radius: 18, pad: const EdgeInsets.all(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            coverBox(h['cover'], 92),
            Positioned.fill(child: Align(alignment: Alignment.bottomLeft, child: Padding(
              padding: const EdgeInsets.all(6),
              child: Container(width: 34, height: 34, decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.55), shape: BoxShape.circle),
                child: Icon(PhosphorIconsFill.play, color: k.fg, size: 26))))),
            Positioned(right: 0, top: 0, child: GestureDetector(
              onTap: () async { await removeWatchHist('${h['slug']}', '${h['epSlug']}'); _load(); },
              child: Container(width: 26, height: 26, decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.55), shape: BoxShape.circle),
                child: const Icon(PhosphorIconsRegular.x, color: Colors.white, size: 16)))),
          ]),
          const SizedBox(height: 8),
          Text('${h['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Text('Episode ${h['epNumber'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: k.sub, fontSize: 12)),
          const SizedBox(height: 6),
          ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(
            value: p, minHeight: 4, backgroundColor: Colors.white.withOpacity(0.15),
            valueColor: AlwaysStoppedAnimation(k.fg))),
          const SizedBox(height: 4),
          Text('${fmtDur(Duration(milliseconds: pos))} / ${fmtDur(Duration(milliseconds: dur))}',
            style: TextStyle(color: k.sub, fontSize: 11)),
        ]))));
  }

  Future<void> _resume(Map h) async {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnimeDetailPage(slug: '${h['slug']}', openEpSlug: '${h['epSlug']}', startPos: (h['posMs'] ?? 0) as int)));
  }

  @override
  Widget build(BuildContext c) => RefreshIndicator(onRefresh: _load, child: ListView(
    physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 150), children: [
    Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Mode Anime', style: TextStyle(fontSize: 13, color: EvelynColors.of(c).sub)),
        const Text('EVELYN', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ])),
      IconButton(icon: const Icon(PhosphorIconsRegular.musicNotes), tooltip: 'Kembali ke Musik',
        onPressed: () => switchMode('music')),
      IconButton(icon: const Icon(PhosphorIconsRegular.magnifyingGlass), tooltip: 'Cari',
        onPressed: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const ExplorePage()))),
    ])),
    // Hero: riwayat terakhir, fallback featured dari Popular
    if (hist.isNotEmpty)
      GestureDetector(onTap: () => _resume(Map.from(hist[0])), child: SizedBox(height: 196, child: heroCard(Map.from(hist[0]))))
    else if (popular.isNotEmpty)
      SizedBox(height: 196, child: heroCard(Map.from(popular.first), fromHist: false)),
    if (hist.length > 1) _section(c, 'Continue Watching', hist.skip(1).map((h) => histCard(Map.from(h))).toList()),
    if (loaded && latest.isEmpty && popular.isEmpty && manhwa.isEmpty && hist.isEmpty)
      Padding(padding: const EdgeInsets.only(top: 48), child: Center(child: Column(children: [
        Icon(PhosphorIconsRegular.cloudSlash, size: 44, color: EvelynColors.of(c).sub),
        const SizedBox(height: 12),
        Text('Gagal memuat konten', style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 14)),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: _load, icon: const Icon(PhosphorIconsRegular.arrowsClockwise), label: const Text('Coba lagi')),
      ]))),
    if (loaded && latest.isEmpty && popular.isEmpty && manhwa.isEmpty && hist.isNotEmpty)
      Padding(padding: const EdgeInsets.only(top: 32), child: Center(child: Text('Konten belum tersedia',
        style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 13)))),
    if (!loaded) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
    if (latest.isNotEmpty) carousel('Anime Terbaru', latest, (a) => animeCard(a, c,
      onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => AnimeDetailPage(slug: '${a['slug']}'))))),
    if (popular.isNotEmpty) carousel('Popular Anime', popular, (a) => animeCard(a, c,
      onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => AnimeDetailPage(slug: '${a['slug']}'))))),
    if (manhwa.isNotEmpty) carousel('Manga Update', manhwa.take(12).toList(), (m) => mangaCard(m, c,
      onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => MangaDetailPage(slug: '${m['slug']}'))))),
    const SizedBox(height: 16),
  ]));
}

Widget _section(BuildContext c, String t, List<Widget> cards) => Column(
  crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
    SizedBox(height: 266, child: ListView.separated(scrollDirection: Axis.horizontal,
      itemCount: cards.length,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, i) => cards[i])),
  ]);

// ---------- Anime ----------

class AnimeListPage extends StatefulWidget {
  const AnimeListPage({super.key});
  @override State<AnimeListPage> createState() => _AnimeListPageState();
}

class _AnimeListPageState extends State<AnimeListPage> {
  List items = [];
  bool loading = true, err = false;
  int page = 1;
  String q = '';
  final ctrl = TextEditingController();

  @override void initState() { super.initState(); _load(); }
  Future<void> _load({bool next = false}) async {
    if (loading && next) return;
    setState(() { loading = true; err = false; });
    try {
      final l = q.isNotEmpty ? await animeSearch(q) : await animeLatest(page);
      if (!mounted) return;
      setState(() {
        items = next ? [...items, ...l.where((x) => !items.any((y) => '${y['slug']}' == '${x['slug']}'))] : l;
        loading = false;
      });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }

  Widget rowCard(Map a) {
    final k = EvelynColors.of(context);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnimeDetailPage(slug: '${a['slug']}'))),
      child: Glass(radius: 10, pad: const EdgeInsets.all(6), child: Row(children: [
        coverBox(a['cover'], 56), const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${a['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: k.fg)),
          if ('${a['type']}' != '' || '${a['year']}' != '')
            Text([a['type'], a['year']].where((s) => '$s'.isNotEmpty).join(' • '), style: TextStyle(color: k.sub, fontSize: 12)),
        ])),
      ])));
  }

  @override
  Widget build(BuildContext c) {
    final w = (MediaQuery.of(c).size.width - 32 - 10) / 2;
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(8, 4, 16, 8), child: Row(children: [
          IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.of(c).pop()),
          Expanded(child: TextField(controller: ctrl,
            decoration: InputDecoration(hintText: 'Cari anime...', isDense: true,
              prefixIcon: const Icon(PhosphorIconsRegular.magnifyingGlass), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              contentPadding: const EdgeInsets.symmetric(vertical: 10)),
            onSubmitted: (s) { q = s.trim(); page = 1; _load(); })),
        ])),
        Expanded(child: err
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(PhosphorIconsRegular.cloudSlash), const SizedBox(height: 8),
              Text('Gagal memuat', style: _subtle(c)),
              TextButton(onPressed: _load, child: const Text('Coba lagi'))]))
          : NotificationListener<ScrollNotification>(onNotification: (n) {
              if (n.metrics.pixels > n.metrics.maxScrollExtent - 400 && !loading && q.isEmpty) { page++; _load(next: true); }
              return false;
            }, child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 400, childAspectRatio: 2.6, mainAxisSpacing: 10, crossAxisSpacing: 10),
              itemCount: items.length + (loading ? 2 : 0),
              itemBuilder: (_, i) {
                if (i >= items.length) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                return SizedBox(width: w, child: rowCard(items[i]));
              }))),
      ])),
    ]));
  }
}

class AnimeDetailPage extends StatefulWidget {
  final String slug; final String openEpSlug; final int startPos;
  const AnimeDetailPage({super.key, required this.slug, this.openEpSlug = '', this.startPos = 0});
  @override State<AnimeDetailPage> createState() => _AnimeDetailPageState();
}

class _AnimeDetailPageState extends State<AnimeDetailPage> {
  Map? a; List eps = []; bool loading = true, err = false, open = false, asc = true;
  Set<String> watched = {};
  int get _openEpIdx => eps.indexWhere((e) => '${e['slug'] ?? e['number']}' == widget.openEpSlug);

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { loading = true; err = false; });
    try {
      final (it, e) = await animeDetail(widget.slug);
      final h = await loadWatchHist();
      final w = <String>{
        for (final x in h) if (x is Map && '${x['slug']}' == widget.slug) '${x['epSlug']}'
      };
      if (!mounted) return;
      setState(() { a = it; eps = e; watched = w; loading = false; });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }

  List get _eps => asc ? eps : eps.reversed.toList();

  void _openWatch(int idx) {
    final e = _eps[idx];
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => WatchPage(
      anime: a!, eps: eps, index: eps.indexOf(e),
      startPos: '${e['slug'] ?? e['number']}' == widget.openEpSlug && eps.indexOf(e) == _openEpIdx ? widget.startPos : 0)));
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final epsShown = _eps;
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: loading
        ? const Center(child: CircularProgressIndicator())
        : err ? Center(child: TextButton(onPressed: _load, child: const Text('Gagal memuat — coba lagi')))
        : ListView(padding: EdgeInsets.zero, children: [
            // ---- Header sinematik ----
            Stack(children: [
              if ('${a?['cover'] ?? ''}' != '')
                SizedBox(height: 280, width: double.infinity, child: Image.network('${a?['cover']}',
                  fit: BoxFit.cover,
                  loadingBuilder: (_, child, p) => p == null ? child : Container(height: 280, color: Colors.white.withOpacity(0.06)),
                  errorBuilder: (_, __, ___) => Container(height: 280, color: Colors.white.withOpacity(0.06)))),
              Positioned.fill(child: Container(height: 280, decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Colors.black.withOpacity(0.45), Colors.transparent, Colors.black.withOpacity(0.9)])))),
              Positioned(left: 0, top: 0, right: 0, child: Row(children: [
                IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.of(c).pop()),
                const Spacer(),
              ])),
              Positioned(left: 16, right: 16, bottom: 14, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if ('${a?['status']}' != '')
                  uiBadge('${a?['status']}', pad: const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                const SizedBox(height: 8),
                Text('${a?['title'] ?? ''}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.15)),
                const SizedBox(height: 4),
                Text([if ('${a?['year']}' != '') '${a?['year']}', if (eps.isNotEmpty) '${eps.length} episode']
                  .join(' • '), style: TextStyle(color: Colors.white70, fontSize: 13)),
              ])),
            ]),
            // ---- Tombol aksi ----
            Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: Row(children: [
              Expanded(child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: k.fg, foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                onPressed: eps.isEmpty ? null : () => _openWatch(0),
                icon: const Icon(PhosphorIconsFill.play), label: const Text('Tonton', style: TextStyle(fontWeight: FontWeight.w800)))),
              const SizedBox(width: 10),
              _iconAction(c, PhosphorIconsRegular.arrowsClockwise, 'Muat ulang', _load),
            ])),
            // ---- Synopsis (expand/collapse) ----
            if ('${a?['synopsis'] ?? ''}' != '')
              Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('SINOPSIS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: k.sub)),
                const SizedBox(height: 6),
                GestureDetector(onTap: () => setState(() => open = !open), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${a?['synopsis']}', maxLines: open ? null : 3, overflow: open ? null : TextOverflow.ellipsis,
                    style: TextStyle(color: k.sub, fontSize: 13, height: 1.45)),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(open ? 'Sembunyikan' : 'Selengkapnya', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: k.fg.withOpacity(0.8))),
                    Icon(open ? PhosphorIconsRegular.caretUp : PhosphorIconsRegular.caretDown, size: 18, color: k.fg.withOpacity(0.8)),
                  ]),
                ])),
              ])),
            // ---- Episodes ----
            Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), child: Row(children: [
              Expanded(child: Text('EPISODE${eps.isEmpty ? '' : ' (${eps.length})'}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: k.sub))),
              if (eps.length > 1) _iconAction(c, asc ? PhosphorIconsRegular.arrowDown : PhosphorIconsRegular.arrowUp,
                asc ? 'Urut: 1 dulu' : 'Urut: terakhir dulu', () => setState(() => asc = !asc)),
            ])),
            const SizedBox(height: 8),
            if (eps.isEmpty)
              Padding(padding: const EdgeInsets.all(16), child: Text('Belum ada episode.', style: _subtle(c)))
            else
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  for (var i = 0; i < epsShown.length; i++) Padding(padding: const EdgeInsets.only(bottom: 8),
                    child: GestureDetector(
                      onTap: () => _openWatch(i),
                      child: Glass(radius: 12, pad: const EdgeInsets.all(8), child: Row(children: [
                        Stack(children: [
                          ClipRRect(borderRadius: BorderRadius.circular(8),
                            child: Image.network('${epsShown[i]['thumbnail'] ?? a?['cover']}', width: 74, height: 46, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(width: 74, height: 46, color: Colors.white.withOpacity(0.08),
                                child: const Icon(PhosphorIconsRegular.video, size: 20, color: Colors.white24)))),
                          if (watched.contains('${epsShown[i]['slug'] ?? epsShown[i]['number']}'))
                            Positioned.fill(child: Container(width: 74, height: 46,
                              color: Colors.black.withOpacity(0.55),
                              child: const Icon(PhosphorIconsRegular.check, color: Colors.white, size: 20))),
                        ]),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Episode ${epsShown[i]['number'] ?? i + 1}',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: k.fg)),
                          if ('${epsShown[i]['title'] ?? ''}' != '' &&
                              '${epsShown[i]['title']}' != 'Episode ${epsShown[i]['number'] ?? ''}' &&
                              '${epsShown[i]['title']}' != '${a?['title']} Episode ${epsShown[i]['number'] ?? ''}')
                            Padding(padding: const EdgeInsets.only(top: 2), child: Text('${epsShown[i]['title']}',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: k.sub, fontSize: 12))),
                        ])),
                        Icon(PhosphorIconsFill.play, color: k.sub),
                      ])))),
                ])),
            const SizedBox(height: 24),
          ])),
    ]));
  }

  Widget _iconAction(BuildContext c, IconData i, String tip, VoidCallback f) => IconButton(
    icon: Icon(i, size: 22), tooltip: tip, onPressed: f,
    style: IconButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.08), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));
}

class WatchPage extends StatefulWidget {
  final Map anime; final List eps; final int index; final int startPos;
  const WatchPage({super.key, required this.anime, required this.eps, required this.index, this.startPos = 0});
  @override State<WatchPage> createState() => _WatchPageState();
}

class _WatchPageState extends State<WatchPage> {
  VideoPlayerController? vc;
  List srcs = [];
  int srcIdx = 0;
  bool loading = true, showCtrl = false, fs = false, synopsisOpen = false;
  int curIdx = 0;
  String _err = '';
  Timer? hideT;
  List marks = [];
  int lastSaveMs = 0;
  int startPosMs = 0;

  Map get ep => widget.eps[curIdx];

  @override void initState() { super.initState(); curIdx = widget.index; startPosMs = widget.startPos; _load(); }
  @override void didUpdateWidget(WatchPage old) { super.didUpdateWidget(old); if (old.index != widget.index) { curIdx = widget.index; _load(); } }

  String get bmKey => 'bm_anime_${widget.anime['slug']}_${ep['slug'] ?? ep['number']}';

  Future<void> _loadMarks() async {
    try { final s = await store.read(key: bmKey); if (mounted) setState(() => marks = s == null ? [] : (jsonDecode(s) as List)); } catch (_) { if (mounted) setState(() => marks = []); }
  }
  Future<void> _saveMarks() async { try { await store.write(key: bmKey, value: jsonEncode(marks)); } catch (_) {} }

  Future<void> _saveHist({int? posMs}) async {
    if (vc == null || !mounted) return;
    final v = vc!.value;
    final pos = posMs ?? v.position.inMilliseconds;
    if (v.duration.inMilliseconds <= 0) return;
    await saveWatchHist({
      'slug': '${widget.anime['slug']}', 'title': '${widget.anime['title'] ?? ''}',
      'cover': '${widget.anime['cover'] ?? ''}',
      'epSlug': '${ep['slug'] ?? ep['number']}', 'epNumber': ep['number'],
      'epTitle': '${ep['title'] ?? ''}',
      'posMs': pos, 'durMs': v.duration.inMilliseconds,
    });
    lastSaveMs = DateTime.now().millisecondsSinceEpoch;
    unawaited(AnimeWidgetSync.push());
  }

  Future<void> _load() async {
    setState(() { loading = true; _err = ''; });
    vc?.dispose(); vc = null;
    await _loadMarks();
    try {
      final s = await animeStream('${widget.anime['slug']}', '${ep['slug'] ?? ep['number']}');
      if (s.isEmpty) throw 'Tidak ada sumber video yang bisa diputar';
      srcs = s; srcIdx = 0;
      await _openSource();
    } catch (e) { if (mounted) setState(() { loading = false; _err = '$e'; }); }
  }

  Future<void> _openSource() async {
    Object? lastErr;
    for (var i = srcIdx; i < srcs.length; i++) {
      final v = VideoPlayerController.networkUrl(Uri.parse('${srcs[i]['url']}'),
        httpHeaders: {'Authorization': 'Bearer $token'});
      try {
        await v.initialize();
        if (!mounted) { await v.dispose(); return; }
        if (startPosMs > 0 && startPosMs < v.value.duration.inMilliseconds) {
          await v.seekTo(Duration(milliseconds: startPosMs));
        }
        startPosMs = 0;
        await v.play();
        v.addListener(_onV);
        setState(() { vc = v; srcIdx = i; loading = false; _err = ''; showCtrl = true; });
        _armHide();
        return;
      } catch (e) { lastErr = e; try { await v.dispose(); } catch (_) {} }
    }
    if (mounted) setState(() { loading = false; _err = '${lastErr ?? 'Tidak ada sumber yang bisa diputar'}'; });
  }

  void _onV() {
    if (mounted && vc != null) {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - lastSaveMs > 5000) _saveHist();
      // Discord RPC: update saat status play/pause atau episode berubah.
      final bool pl = vc!.value.isPlaying;
      final String key =
          '${widget.anime['slug']}|${ep['number']}|$pl';
      if (key != _rpcKey) {
        _rpcKey = key;
        if (pl) {
          DiscordRpc.instance.updateAnime(
              title: '${widget.anime['title'] ?? 'Anime'}',
              episode: '${ep['number'] ?? ''}',
              playing: true);
        } else {
          DiscordRpc.instance.clear();
        }
      }
      setState(() {});
    }
  }

  String _rpcKey = '';
  void _armHide() { hideT?.cancel(); hideT = Timer(const Duration(seconds: 3), () { if (mounted) setState(() => showCtrl = false); }); }
  void _toggleCtrl() { setState(() => showCtrl = !showCtrl); if (showCtrl) _armHide(); else hideT?.cancel(); }
  void _tapVideo() { if (showCtrl) { hideT?.cancel(); setState(() => showCtrl = false); } else _toggleCtrl(); }

  Future<void> _goEp(int i) async {
    if (i < 0 || i >= widget.eps.length) return;
    // Kalau lagi fullscreen, balik dulu ke portrait supaya layout normal nggak kepecah.
    if (fs) {
      setState(() => fs = false);
      await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    await _saveHist();
    setState(() { curIdx = i; startPosMs = 0; });
    await _load();
  }
  bool get hasPrev => curIdx > 0;
  bool get hasNext => curIdx < widget.eps.length - 1;

  Future<void> _toggleFs() async {
    setState(() => fs = !fs);
    if (fs) {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _armHide();
  }

  Future<void> _addMark() async {
    if (vc == null) return;
    final p = vc!.value.position;
    setState(() => marks = [...marks, {'t': p.inMilliseconds, 'label': _fmt(p)}]);
    await _saveMarks();
    if (mounted) { setState(() => showCtrl = true); _armHide(); }
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override void dispose() {
    DiscordRpc.instance.clear();
    hideT?.cancel();
    _saveHist();
    vc?.removeListener(_onV);
    vc?.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  // ---------- Kontrol player ----------

  Widget _ctrlBtn(IconData i, String tip, VoidCallback? f, {double size = 30, Color color = Colors.white}) =>
    IconButton(icon: Icon(i, size: size, color: color), tooltip: tip, onPressed: f);

  // Kotak player 16:9: loading / error / video. Halaman di sekitarnya tetap interaktif.
  Widget _playerBox() {
    if (loading && vc == null) {
      return AspectRatio(aspectRatio: 16 / 9, child: Container(color: Colors.black,
        child: Center(child: const EvelynLoader(label: 'Memuat video...'))));
    }
    if (_err.isNotEmpty && vc == null) {
      return AspectRatio(aspectRatio: 16 / 9, child: Container(color: Colors.black,
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(PhosphorIconsRegular.warningCircle, color: Colors.white54),
          const SizedBox(height: 8),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(_err, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 12))),
          TextButton(onPressed: _load, child: const Text('Coba lagi', style: TextStyle(color: Colors.white))),
        ]))));
    }
    return _playerArea();
  }

  Widget _playerArea({bool full = false}) {
    final v = vc!;
    final val = v.value;
    final stack = Stack(children: [
      // Video di-fit di dalam kotak 16:9 hitam — rasio asli dipertahankan, tanpa crop/stretch.
      Container(color: Colors.black, child: Center(child: AspectRatio(
        aspectRatio: val.aspectRatio == 0 ? 16 / 9 : val.aspectRatio, child: VideoPlayer(v)))),
      if (val.isBuffering) const Center(child: EvelynLoader(size: 44)),
      Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _tapVideo,
        onDoubleTapDown: (d) {
          final w = MediaQuery.of(context).size.width;
          if (d.localPosition.dx < w * 0.35) _seek(-10);
          else if (d.localPosition.dx > w * 0.65) _seek(10);
        })),
      Positioned.fill(child: AnimatedOpacity(opacity: showCtrl ? 1 : 0, duration: const Duration(milliseconds: 200),
        child: IgnorePointer(ignoring: !showCtrl, child: Container(decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Colors.black54, Colors.transparent, Colors.transparent, Colors.black87])),
          child: Column(children: [
            // bar atas
            Row(children: [
              _ctrlBtn(fs ? PhosphorIconsRegular.cornersOut : PhosphorIconsRegular.arrowLeft, 'Kembali', () async {
                if (fs) await _toggleFs();
                if (mounted) Navigator.of(context).pop();
              }),
              Expanded(child: Text('${ep['title'] ?? 'Episode ${ep['number'] ?? ''}'}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                maxLines: 1, overflow: TextOverflow.ellipsis)),
              _ctrlBtn(PhosphorIconsRegular.bookmarkSimple, 'Bookmark posisi ini', _addMark),
              _ctrlBtn(fs ? PhosphorIconsRegular.cornersOut : PhosphorIconsRegular.cornersIn, 'Fullscreen',
                _toggleFs, size: 28),
            ]),
            const Spacer(),
            // tengah: skip & play
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _ctrlBtn(PhosphorIconsRegular.arrowClockwise, '-10 detik', () => _seek(-10), size: 36),
              const SizedBox(width: 26),
              _ctrlBtn(val.isPlaying ? PhosphorIconsRegular.pauseCircle : PhosphorIconsRegular.playCircle, 'Play/Pause',
                () { val.isPlaying ? v.pause() : v.play(); _armHide(); }, size: 62),
              const SizedBox(width: 26),
              _ctrlBtn(PhosphorIconsRegular.arrowClockwise, '+10 detik', () => _seek(10), size: 36),
            ]),
            const Spacer(),
            // progress bar + waktu
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
              Text(_fmt(val.position), style: const TextStyle(color: Colors.white, fontSize: 12)),
              Expanded(child: SliderTheme(data: SliderThemeData(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12)),
                child: Slider(value: val.position.inMilliseconds.clamp(0, val.duration.inMilliseconds == 0 ? 1 : val.duration.inMilliseconds).toDouble(),
                  max: (val.duration.inMilliseconds == 0 ? 1 : val.duration.inMilliseconds).toDouble(),
                  activeColor: Colors.white, inactiveColor: Colors.white24,
                  onChanged: (x) { v.seekTo(Duration(milliseconds: x.toInt())); _armHide(); }))),
              Text(_fmt(val.duration), style: const TextStyle(color: Colors.white, fontSize: 12)),
            ])),
            // bar bawah
            Row(children: [
              _ctrlBtn(val.volume == 0 ? PhosphorIconsRegular.speakerSlash : PhosphorIconsRegular.speakerHigh, 'Mute/Volume',
                () { v.setVolume(val.volume == 0 ? 1.0 : 0.0); _armHide(); }, size: 24),
              TextButton(onPressed: () { _pickSpeed(); _armHide(); }, child: Text(
                '${val.playbackSpeed}x', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
              TextButton(onPressed: () { _pickQuality(); _armHide(); }, child: Text(
                '${srcs.isNotEmpty ? srcs[srcIdx]['quality'] : 'Auto'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
              const Spacer(),
              _ctrlBtn(PhosphorIconsFill.skipForward, 'Episode berikutnya', hasNext ? () => _goEp(curIdx + 1) : null, size: 24),
            ]),
          ]))))),
    ]);
    // Fullscreen: video nempa seluruh layar (kayak YouTube), bukan kotak 16:9.
    return full
      ? SafeArea(child: stack)
      : AspectRatio(aspectRatio: 16 / 9, child: stack);
  }
  void _seek(int sec) {
    if (vc == null) return;
    final target = vc!.value.position + Duration(seconds: sec);
    vc!.seekTo(target < Duration.zero ? Duration.zero : target);
    _armHide();
  }

  Future<void> _pickSpeed() async {
    const opts = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final cur = vc?.value.playbackSpeed ?? 1.0;
    final pick = await showModalBottomSheet<double>(context: context, backgroundColor: const Color(0xFF1A1A1A),
      builder: (_) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(14), child: Text('Kecepatan putar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        for (final o in opts) ListTile(
          leading: Icon(o == cur ? PhosphorIconsRegular.check : PhosphorIconsRegular.circle, color: o == cur ? Colors.white : Colors.white24, size: 20),
          title: Text('${o}x', style: const TextStyle(color: Colors.white)),
          onTap: () => Navigator.pop(context, o)),
      ])));
    if (pick != null && vc != null) await vc!.setPlaybackSpeed(pick);
  }

  Future<void> _pickQuality() async {
    final pick = await showModalBottomSheet<int>(context: context, backgroundColor: const Color(0xFF1A1A1A),
      builder: (_) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(14), child: Text('Kualitas', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        for (var i = 0; i < srcs.length; i++) ListTile(
          leading: Icon(i == srcIdx ? PhosphorIconsRegular.check : PhosphorIconsRegular.circle, color: i == srcIdx ? Colors.white : Colors.white24, size: 20),
          title: Text('${srcs[i]['quality']}', style: const TextStyle(color: Colors.white)),
          onTap: () => Navigator.pop(context, i)),
      ])));
    if (pick != null && pick != srcIdx && vc != null) {
      final pos = vc!.value.position;
      final wasPlaying = vc!.value.isPlaying;
      vc!.removeListener(_onV); await vc!.dispose(); vc = null;
      setState(() { srcIdx = pick; loading = true; });
      await _openSource();
      await vc?.seekTo(pos);
      if (wasPlaying) vc?.play();
    }
  }

  // ---------- Layout halaman ----------


  Widget _highlights() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 8), child: Text('HIGHLIGHTS',
      style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5))),
    SizedBox(height: 44, child: ListView.separated(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: marks.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (BuildContext _, int i) {
        final m = Map.from(marks[i]);
        return GestureDetector(
          onTap: () { vc?.seekTo(Duration(milliseconds: (m['t'] ?? 0) as int)); _armHide(); },
          onLongPress: () { setState(() => marks.removeAt(i)); _saveMarks(); },
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(99)),
            child: Row(children: [
              const Icon(PhosphorIconsFill.bookmarkSimple, color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Text('${m['label'] ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ])));
      },
    )),
    Padding(padding: const EdgeInsets.only(left: 16, top: 4), child: Text('Tahan untuk hapus bookmark',
      style: TextStyle(color: Colors.white38, fontSize: 11))),
  ]);

  Widget _epChip(Map e, int i) {
    final cur = i == curIdx;
    return GestureDetector(onTap: cur ? null : () => _goEp(i), child: Container(width: 130, margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(color: cur ? Colors.white.withOpacity(0.18) : Colors.white.withOpacity(0.06),
        border: Border.all(color: cur ? Colors.white70 : Colors.white12, width: cur ? 1.2 : 0.6),
        borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: SizedBox(width: 130, height: 72, child: Image.network('${e['thumbnail'] ?? widget.anime['cover'] ?? ''}',
              fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Colors.white10, child: const Icon(PhosphorIconsRegular.video, color: Colors.white24))))),
          if (cur) Positioned(right: 6, top: 6, child: Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
            child: const Text('Aktif', style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.w800)))),
        ]),
        Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('EP ${e['number'] ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          if ('${e['title'] ?? ''}'.isNotEmpty) Text('${e['title']}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: cur ? Colors.white : Colors.white60, fontSize: 11)),
        ])),
      ])));
  }

  // Tombol aksi: bagikan (link watch), simpan bookmark episode, unduh (endpoint /download/info ada).
  Widget _actionRow(Color dark) {
    final watchUrl = 'https://evelynn.biz.id/watch/${widget.anime['slug']}?ep=${ep['slug'] ?? ep['number']}';
    return Row(children: [
      _actionBtn(PhosphorIconsRegular.share, 'Bagikan', () async {
        await Share.share('Tonton ${widget.anime['title'] ?? ''} EP ${ep['number'] ?? ''} di EVELYN\n$watchUrl');
      }),
      _actionBtn(PhosphorIconsRegular.bookmarkSimple, 'Simpan', _addMark),
      _actionBtn(PhosphorIconsRegular.downloadSimple, 'Unduh', () async {
        try {
          final r = await http.get(Uri.parse('\$apiUrl/download/info?slug=${widget.anime['slug']}&ep=${ep['slug'] ?? ep['number']}'),
            headers: {'Authorization': 'Bearer \$token'});
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.statusCode == 200
            ? 'Halaman unduhan dibuka di browser' : 'Unduhan tidak tersedia')));
          if (r.statusCode == 200) {
            // endpoint download berupa halaman web — buka via url_launcher bila ada, fallback share
            await Share.share('\$apiUrl/download?slug=${widget.anime['slug']}&ep=${ep['slug'] ?? ep['number']}');
          }
        } catch (_) {}
      }),
    ]);
  }

  Widget _actionBtn(IconData i, String label, VoidCallback f) => Expanded(child: InkWell(
    borderRadius: BorderRadius.circular(12), onTap: f,
    child: Container(margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.06), borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Icon(i, size: 20, color: Colors.white),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ]))));
  // Satu-satunya penentu ukuran player non-fullscreen: desktop (>=1024px) 75% lebar
  // konten rata tengah, tablet/mobile full width. Rasio 16:9 ditangani _playerBox.
  // Fullscreen tidak lewat sini (Scaffold terpisah di build).
  Widget _playerSection() => Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1400),
    child: LayoutBuilder(builder: (ctx, box) {
      final w = box.maxWidth;
      return SizedBox(width: w >= 1024 ? w * 0.75 : w, child: _playerBox());
    })));

  @override
  Widget build(BuildContext c) {
    final dark = const Color(0xFF121212);
    // Mode fullscreen: Scaffold terpisah, video nempa layar, scroll halaman hilang total.
    if (fs && vc != null && !loading) {
      return PopScope(canPop: false, onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _toggleFs();
      }, child: Scaffold(backgroundColor: Colors.black, resizeToAvoidBottomInset: false,
        body: Center(child: SizedBox.expand(child: _playerArea(full: true)))));
    }
    // Loading/gagal hanya di kotak player (Tugas 1); judul, episode & back tetap tampil.
    return Scaffold(backgroundColor: dark, body: SafeArea(child: RefreshIndicator(onRefresh: _load, child: ListView(children: [
      // Transisi ganti episode: player fade/slide (murni visual)
      AnimatedSwitcher(duration: const Duration(milliseconds: 280),
        transitionBuilder: (child, anim) => FadeTransition(opacity: anim,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(anim),
            child: child)),
        child: KeyedSubtree(key: ValueKey('${widget.anime['slug']}_${ep['slug'] ?? ep['number']}'),
          child: _playerSection())),
      // judul + info episode (gaya YouTube)
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${widget.anime['title'] ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800, height: 1.2)),
        const SizedBox(height: 4),
        GestureDetector(onTap: () => setState(() => synopsisOpen = !synopsisOpen), child: Text(
          [if ('${ep['title'] ?? ''}'.isNotEmpty && '${ep['title']}' != 'Episode ${ep['number']}') '${ep['title']}',
            'Episode ${ep['number'] ?? ''}',
            if ('${widget.anime['year']}' != '') '${widget.anime['year']}',
            if ('${widget.anime['status']}' != '') '${widget.anime['status']}']
          .join(' • '), style: const TextStyle(color: Colors.white54, fontSize: 13))),
        if ('${widget.anime['synopsis'] ?? ''}'.isNotEmpty) ...[
          AnimatedSize(duration: const Duration(milliseconds: 200), alignment: Alignment.topCenter,
            child: Padding(padding: const EdgeInsets.only(top: 8), child: Text(
              '${widget.anime['synopsis']}', maxLines: synopsisOpen ? null : 2,
              overflow: synopsisOpen ? null : TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white38, fontSize: 12.5, height: 1.4)))),
          GestureDetector(onTap: () => setState(() => synopsisOpen = !synopsisOpen),
            child: Padding(padding: const EdgeInsets.only(top: 2, bottom: 8), child: Text(
              synopsisOpen ? 'Sembunyikan' : 'Selengkapnya',
              style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w700)))),
        ] else const SizedBox(height: 10),
        const SizedBox(height: 2),
        _actionRow(dark),
        const SizedBox(height: 10),
        Row(children: [
          OutlinedButton.icon(onPressed: hasPrev ? () => _goEp(curIdx - 1) : null,
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: hasPrev ? Colors.white24 : Colors.white10)),
            icon: const Icon(PhosphorIconsFill.skipBack, size: 20), label: const Text('Sebelumnya', style: TextStyle(fontSize: 12.5))),
          const SizedBox(width: 10),
          OutlinedButton.icon(onPressed: hasNext ? () => _goEp(curIdx + 1) : null,
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: hasNext ? Colors.white24 : Colors.white10)),
            icon: const Icon(PhosphorIconsFill.skipForward, size: 20), label: const Text('Berikutnya', style: TextStyle(fontSize: 12.5))),
        ]),
      ])),
      if (marks.isNotEmpty) _highlights(),
      // Episodes
      Padding(padding: const EdgeInsets.fromLTRB(16, 18, 0, 4), child: Text('EPISODES (${widget.eps.length})',
        style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5))),
      SizedBox(height: 140, child: ListView.builder(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: widget.eps.length, itemBuilder: (_, i) => _epChip(widget.eps[i], i))),
      const SizedBox(height: 8),
      // Kolom komentar episode (gaya YouTube: di bawah daftar episode)
      AnimeCommentsSection(slug: '${widget.anime['slug']}', ep: '${ep['number'] ?? ''}'),
      const SizedBox(height: 24),
    ]))));
  }
}


// ---------- Explore (pencarian + kategori + filter + sort) ----------

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});
  @override State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final ctrl = TextEditingController();
  final focus = FocusNode();
  String tab = 'All';           // All | Anime | Manga
  String tipe = 'All';          // Manga | Manhwa | Manhua | All
  String sort = 'latest';       // latest | popular | az
  List animeRes = [], mangaRes = [];
  bool loading = false, searched = false, err = false;
  Timer? deb;

  @override void initState() { super.initState(); ctrl.addListener(_onType); }
  @override void dispose() { deb?.cancel(); ctrl.dispose(); focus.dispose(); super.dispose(); }

  void _onType() {
    deb?.cancel();
    deb = Timer(const Duration(milliseconds: 450), () {
      if (ctrl.text.trim().isEmpty) { setState(() { searched = false; animeRes = []; mangaRes = []; }); return; }
      _search();
    });
  }

  Future<void> _search() async {
    final q = ctrl.text.trim();
    if (q.isEmpty) return;
    setState(() { loading = true; err = false; });
    List an = [], mg = [];
    try {
      if (tab != 'Manga') an = await animeSearch(q);
      if (tab != 'Anime') mg = await mangaSearch(q);
      if (!mounted) return;
      setState(() { animeRes = _sorted(an, isAnime: true); mangaRes = _sorted(mg, isAnime: false); loading = false; searched = true; });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; searched = true; }); }
  }

  Future<void> _browse({bool next = false}) async {
    setState(() { loading = true; err = false; });
    try {
      List an = [], mg = [];
      if (sort == 'popular' && tab != 'Manga') { an = await animePopular(1); }
      else if (tab != 'Manga') { an = await animeLatest(1); }
      if (tab != 'Anime') {
        final t = tipe == 'All' ? 'manhwa' : tipe.toLowerCase();
        mg = await mangaLatest(1, tipe: t, orderby: sort == 'popular' ? 'popular' : 'modified');
      }
      if (!mounted) return;
      setState(() { animeRes = _sorted(an, isAnime: true); mangaRes = _sorted(mg, isAnime: false); loading = false; searched = false; });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }

  List _sorted(List l, {required bool isAnime}) {
    if (sort == 'az') {
      final c = [...l]..sort((a, b) => '${a['title'] ?? ''}'.toLowerCase().compareTo('${b['title'] ?? ''}'.toLowerCase()));
      return c;
    }
    return l;
  }

  Future<void> _random() async {
    setState(() { loading = true; err = false; });
    try {
      if (tab != 'Manga') {
        final l = await animeLatest(1);
        if (l.isNotEmpty && mounted) {
          final a = (l..shuffle()).first;
          setState(() { loading = false; });
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnimeDetailPage(slug: '${a['slug']}')));
          return;
        }
      }
      final l = await mangaLatest(1, tipe: tipe == 'All' ? 'manhwa' : tipe.toLowerCase());
      if (l.isNotEmpty && mounted) {
        final m = (l..shuffle()).first;
        setState(() { loading = false; });
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => MangaDetailPage(slug: '${m['slug']}')));
        return;
      }
      if (mounted) setState(() { loading = false; });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }

  Widget _chip(String label, bool on, VoidCallback f) {
    final k = EvelynColors.of(context);
    return GestureDetector(onTap: f, child: AnimatedContainer(duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(color: on ? k.fg : Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(99), border: Border.all(color: k.fg.withOpacity(on ? 1 : 0.25))),
      child: Text(label, style: TextStyle(color: on ? Colors.black : k.fg,
        fontSize: 12.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600))));
  }

  Widget _gridCard(Map x, bool isAnime, double tileW) {
    final k = EvelynColors.of(context);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) =>
        isAnime ? AnimeDetailPage(slug: '${x['slug']}') : MangaDetailPage(slug: '${x['slug']}'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          posterBox(x['cover'], tileW, radius: 10),
          if (isAnime && '${x['status']}' != '') Positioned(left: 6, top: 6, child: uiBadge('${x['status']}')),
          if (!isAnime && x['latestChapter'] != null) Positioned(left: 6, top: 6, child: uiBadge('Ch. ${x['latestChapter']}')),
        ]),
        const SizedBox(height: 8),
        Text('${x['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: k.fg, height: 1.25)),
        const SizedBox(height: 2),
        Text([
          if (isAnime && '${x['status']}' != '') '${x['status']}',
          if ('${x['type']}' != '') '${x['type']}',
          if ('${x['year']}' != '') '${x['year']}',
          if (!isAnime && x['latestChapter'] != null) 'Ch. ${x['latestChapter']}',
        ].join(' • '), maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: k.sub, fontSize: 11.5)),
      ]));
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final cross = (MediaQuery.of(c).size.width / 170).floor().clamp(3, 12);
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Row(children: [
          IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.of(c).pop()),
          const Text('Explore', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: AnimatedBuilder(
          animation: focus, builder: (_, __) => Container(decoration: BoxDecoration(
            color: Colors.white.withOpacity(focus.hasFocus ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.fg.withOpacity(focus.hasFocus ? 0.5 : 0.2))),
          child: TextField(controller: ctrl, focusNode: focus, onSubmitted: (_) => _search(),
            style: TextStyle(color: k.fg),
            decoration: InputDecoration(hintText: 'Search anime and manga', hintStyle: TextStyle(color: k.sub),
              prefixIcon: Icon(PhosphorIconsRegular.magnifyingGlass, color: k.sub),
              suffixIcon: ctrl.text.isEmpty ? null : IconButton(
                icon: Icon(PhosphorIconsRegular.x, color: k.sub),
                onPressed: () { ctrl.clear(); focus.unfocus(); setState(() { searched = false; animeRes = []; mangaRes = []; }); }),
              border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(vertical: 14)))))),
        SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final t in const ['All', 'Anime', 'Manga'])
              Padding(padding: const EdgeInsets.only(right: 8), child: _chip(t, tab == t, () { setState(() { tab = t; }); _browse(); })),
            const SizedBox(width: 4),
            Icon(PhosphorIconsRegular.caretRight, size: 18, color: k.sub),
            const SizedBox(width: 4),
            if (tab != 'Anime')
              for (final t in const ['Manga', 'Manhwa', 'Manhua', 'All'])
                Padding(padding: const EdgeInsets.only(right: 8), child: _chip(t, tipe == t, () { setState(() { tipe = t; }); _browse(); })),
            const SizedBox(width: 4),
            for (final so in const [('Terbaru', 'latest'), ('Populer', 'popular'), ('A-Z', 'az')])
              Padding(padding: const EdgeInsets.only(right: 8), child: _chip(so.$1, sort == so.$2, () { setState(() { sort = so.$2; }); _browse(); })),
            Padding(padding: const EdgeInsets.only(right: 8), child: _chip('Acak', false, _random)),
          ])),
        Expanded(child: loading
          ? const Center(child: CircularProgressIndicator())
          : err ? Center(child: TextButton(onPressed: _browse, child: const Text('Gagal memuat — coba lagi')))
          : (!searched && animeRes.isEmpty && mangaRes.isEmpty)
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(PhosphorIconsRegular.compass, size: 44, color: k.sub),
                const SizedBox(height: 10),
                Text('Cari atau pilih kategori untuk mulai', style: TextStyle(color: k.sub, fontSize: 13)),
              ]))
            : GridView.builder(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cross,
                  childAspectRatio: 0.58, crossAxisSpacing: 12, mainAxisSpacing: 12),
                itemCount: animeRes.length + mangaRes.length,
                itemBuilder: (_, i) {
                  final tileW = (MediaQuery.of(c).size.width - 32 - (cross - 1) * 12) / cross;
                  return i < animeRes.length
                    ? _gridCard(Map.from(animeRes[i]), true, tileW)
                    : _gridCard(Map.from(mangaRes[i - animeRes.length]), false, tileW);
                })),
      ])),
    ]));
  }
}

// ---------- Manga ----------

class MangaListPage extends StatefulWidget {
  const MangaListPage({super.key});
  @override State<MangaListPage> createState() => _MangaListPageState();
}

class _MangaListPageState extends State<MangaListPage> {
  List items = [];
  bool loading = true, err = false;
  int page = 1;
  String q = '', tipe = 'manhwa', sort = 'latest';
  final ctrl = TextEditingController();
  final focus = FocusNode();
  Timer? deb;

  @override void initState() { super.initState(); ctrl.addListener(_onType); _load(); }
  @override void dispose() { deb?.cancel(); ctrl.dispose(); focus.dispose(); super.dispose(); }

  void _onType() {
    deb?.cancel();
    deb = Timer(const Duration(milliseconds: 450), () { _reload(); });
  }

  void _reload() { setState(() { page = 1; }); _load(); }

  Future<void> _load({bool next = false}) async {
    if (loading && next) return;
    setState(() { loading = true; err = false; });
    try {
      final l = q.isNotEmpty
        ? await mangaSearch(q)
        : await mangaLatest(page, tipe: tipe, orderby: sort == 'popular' ? 'popular' : 'modified');
      if (!mounted) return;
      List l2 = l;
      if (sort == 'az') l2 = [...l]..sort((a, b) => '${a['title'] ?? ''}'.toLowerCase().compareTo('${b['title'] ?? ''}'.toLowerCase()));
      setState(() {
        items = next ? [...items, ...l2.where((x) => !items.any((y) => '${y['slug']}' == '${x['slug']}'))] : l2;
        loading = false;
      });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }

  // Card horizontal compact: cover proporsional kiri, info kanan.
  Widget rowCard(Map m) {
    final k = EvelynColors.of(context);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MangaDetailPage(slug: '${m['slug']}'))),
      child: Glass(radius: 14, pad: const EdgeInsets.all(10), child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network('${m['cover'] ?? ''}',
          width: 64, height: 88, fit: BoxFit.cover,
          loadingBuilder: (_, child, p) => p == null ? child : Container(width: 64, height: 88,
            color: Colors.white.withOpacity(0.06)),
          errorBuilder: (_, __, ___) => Container(width: 64, height: 88, color: Colors.white.withOpacity(0.06),
            child: const Icon(PhosphorIconsRegular.bookOpen, size: 22, color: Colors.white24)))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${m['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: k.fg, height: 1.2)),
          if (m['latestChapter'] != null)
            Padding(padding: const EdgeInsets.only(top: 4), child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(99)),
              child: Text('Ch. ${m['latestChapter']}', style: TextStyle(color: k.fg.withOpacity(0.85), fontSize: 11.5, fontWeight: FontWeight.w700)))),
          if ('${m['type'] ?? ''}' != '' || (m['genres'] is List && (m['genres'] as List).isNotEmpty))
            Padding(padding: const EdgeInsets.only(top: 4), child: Text([
              if ('${m['type'] ?? ''}' != '') '${m['type']}',
              if (m['genres'] is List && (m['genres'] as List).isNotEmpty) (m['genres'] as List).take(2).join(', '),
            ].join(' • '), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: k.sub, fontSize: 12))),
        ])),
        Icon(PhosphorIconsRegular.caretRight, color: k.sub, size: 22),
      ])));
  }

  Widget _chip(String label, bool on, VoidCallback f) {
    final k = EvelynColors.of(context);
    return GestureDetector(onTap: f, child: AnimatedContainer(duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      decoration: BoxDecoration(color: on ? k.fg : Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(99), border: Border.all(color: k.fg.withOpacity(on ? 1 : 0.25))),
      child: Text(label, style: TextStyle(color: on ? Colors.black : k.fg,
        fontSize: 12, fontWeight: on ? FontWeight.w800 : FontWeight.w600))));
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        // Header: back + search bar dengan clear + active state
        Padding(padding: const EdgeInsets.fromLTRB(8, 4, 16, 6), child: Row(children: [
          IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.of(c).pop()),
          Expanded(child: AnimatedBuilder(animation: focus, builder: (_, __) => Container(decoration: BoxDecoration(
            color: Colors.white.withOpacity(focus.hasFocus ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: k.fg.withOpacity(focus.hasFocus ? 0.5 : 0.2))),
            child: TextField(controller: ctrl, focusNode: focus, onSubmitted: (_) => _reload(),
              style: TextStyle(color: k.fg),
              decoration: InputDecoration(hintText: 'Cari manga...', hintStyle: TextStyle(color: k.sub, fontSize: 14),
                prefixIcon: Icon(PhosphorIconsRegular.magnifyingGlass, color: k.sub, size: 20),
                suffixIcon: ctrl.text.isEmpty ? null : IconButton(
                  icon: Icon(PhosphorIconsRegular.x, color: k.sub, size: 20),
                  onPressed: () { ctrl.clear(); focus.unfocus(); _reload(); }),
                border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 12)))))),
        ])),
        // Filter & sort chips (scroll horizontal)
        if (q.isEmpty) SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final t in const [('Manga', 'manga'), ('Manhwa', 'manhwa'), ('Manhua', 'manhua'), ('All', 'manhwa')])
              Padding(padding: const EdgeInsets.only(right: 8), child: _chip(t.$1, tipe == t.$2, () { setState(() => tipe = t.$2); _reload(); })),
            const SizedBox(width: 6),
            for (final so in const [('Terbaru', 'latest'), ('Populer', 'popular'), ('A-Z', 'az')])
              Padding(padding: const EdgeInsets.only(right: 8), child: _chip(so.$1, sort == so.$2, () { setState(() => sort = so.$2); _reload(); })),
          ])),
        Expanded(child: err
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(PhosphorIconsRegular.cloudSlash, size: 40, color: k.sub),
              const SizedBox(height: 10), Text('Gagal memuat', style: _subtle(c)),
              TextButton(onPressed: _load, child: const Text('Coba lagi'))]))
          : items.isEmpty && !loading && q.isNotEmpty
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(PhosphorIconsRegular.magnifyingGlass, size: 40, color: k.sub),
                const SizedBox(height: 10), Text('Tidak ada manga untuk "${ctrl.text}"', style: _subtle(c))]))
            : NotificationListener<ScrollNotification>(onNotification: (n) {
                if (n.metrics.pixels > n.metrics.maxScrollExtent - 400 && !loading && q.isEmpty) { page++; _load(next: true); }
                return false;
              }, child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 140),
                itemCount: items.length + (loading ? 2 : 0),
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i >= items.length) return const Center(child: Padding(padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(strokeWidth: 2)));
                  return rowCard(Map.from(items[i]));
                }))),
      ])),
    ]));
  }
}

class MangaDetailPage extends StatefulWidget {
  final String slug;
  const MangaDetailPage({super.key, required this.slug});
  @override State<MangaDetailPage> createState() => _MangaDetailPageState();
}

class _MangaDetailPageState extends State<MangaDetailPage> {
  Map? m; List chaps = []; bool loading = true, err = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { loading = true; err = false; });
    try {
      final (it, ch) = await mangaDetail(widget.slug);
      if (!mounted) return;
      setState(() { m = it; chaps = ch.reversed.toList(); loading = false; });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }
  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: loading
        ? const Center(child: CircularProgressIndicator())
        : err ? Center(child: TextButton(onPressed: _load, child: const Text('Gagal memuat — coba lagi'))) : Column(children: [
          Row(children: [
            IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.of(c).pop()),
            Expanded(child: Text('${m?['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ]),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              coverBox(m?['cover'], 110), const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if ('${m?['author']}' != '') Text('${m?['author']}', style: _subtle(c)),
                if ('${m?['synopsis']}' != '') Padding(padding: const EdgeInsets.only(top: 6),
                  child: Text('${m?['synopsis']}', style: TextStyle(color: k.sub, fontSize: 12, height: 1.4),
                    maxLines: 6, overflow: TextOverflow.ellipsis)),
              ])),
            ]),
            const SizedBox(height: 16),
            Text('CHAPTER (${chaps.length})', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: k.sub)),
            const SizedBox(height: 8),
            for (final ch in chaps.take(200)) Padding(padding: const EdgeInsets.only(bottom: 8), child: GestureDetector(
              onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ReaderPage(slug: widget.slug, ch: Map.from(ch)))),
              child: Glass(radius: 10, pad: const EdgeInsets.all(10), child: Row(children: [
                Expanded(child: Text('${ch['title'] ?? 'Chapter ${ch['chapter'] ?? ''}'}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: k.fg), maxLines: 1, overflow: TextOverflow.ellipsis)),
                const Icon(PhosphorIconsRegular.caretRight),
              ])))),
            if (chaps.length > 200) Padding(padding: const EdgeInsets.only(top: 4),
              child: Text('Hanya 200 chapter terakhir yang ditampilkan.', style: _subtle(c))),
          ])),
        ])),
    ]));
  }
}

class ReaderPage extends StatefulWidget {
  final String slug; final Map ch;
  const ReaderPage({super.key, required this.slug, required this.ch});
  @override State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  List pages = []; bool loading = true; String err = '';
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final p = await mangaPages(widget.slug, '${widget.ch['chapter'] ?? ''}');
      if (!mounted) return;
      if (p.isEmpty) throw 'Halaman tidak ditemukan';
      setState(() { pages = p; loading = false; });
    } catch (e) { if (mounted) setState(() { loading = false; err = '$e'; }); }
  }
  @override
  Widget build(BuildContext c) {
    return Scaffold(backgroundColor: Colors.black, body: SafeArea(child: Column(children: [
      Row(children: [
        IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft, color: Colors.white), onPressed: () => Navigator.of(c).pop()),
        Expanded(child: Text(widget.ch['title'] ?? '', style: const TextStyle(color: Colors.white),
          maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      Expanded(child: loading
        ? const Center(child: CircularProgressIndicator())
        : err.isNotEmpty
          ? Center(child: Text(err, style: const TextStyle(color: Colors.white54)))
          : ListView.builder(itemCount: pages.length,
              itemBuilder: (_, i) => Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 2),
                  child: InteractiveViewer(maxScale: 4.0,
                    child: Image.network('${pages[i]}', fit: BoxFit.fitWidth,
                      loadingBuilder: (_, ch, p) => p == null ? ch : const SizedBox(height: 300, child: Center(child: CircularProgressIndicator(strokeWidth: 2)))))))))),
    ])));
  }
}
