// Layar mode Anime/Manga (Tahap 1). UI mengikuti gaya kartu musik:
// carousel SongCard-like (thumbnail + judul), Glass, hitam-putih.
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'main.dart' show Glass, Backdrop, switchMode, token;
import 'theme.dart';
import 'playlists.dart' show coverBox;
import 'anime_api.dart';

TextStyle _subtle(BuildContext c) => TextStyle(color: EvelynColors.of(c).sub, fontSize: 13);

Widget animeCard(Map a, BuildContext c, {VoidCallback? onTap}) => GestureDetector(
  onTap: onTap,
  child: SizedBox(width: 150, child: Glass(radius: 18, pad: const EdgeInsets.all(8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      coverBox(a['cover'], 134),
      const SizedBox(height: 8),
      Text('${a['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      Text([a['type'], a['year']].where((s) => '$s'.isNotEmpty).join(' • '),
        maxLines: 1, overflow: TextOverflow.ellipsis,
        style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 12)),
    ]))));

Widget mangaCard(Map m, BuildContext c, {VoidCallback? onTap}) => GestureDetector(
  onTap: onTap,
  child: SizedBox(width: 150, child: Glass(radius: 18, pad: const EdgeInsets.all(8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      coverBox(m['cover'], 134),
      const SizedBox(height: 8),
      Text('${m['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      if (m['latestChapter'] != null)
        Text('Ch. ${m['latestChapter']}', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 12)),
    ]))));

Widget carousel(String t, List items, Widget Function(Map) card) => Column(
  crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
    SizedBox(height: 214, child: ListView.separated(scrollDirection: Axis.horizontal,
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, i) => card(Map.from(items[i])))),
  ]);

class AnimeHomePage extends StatefulWidget {
  const AnimeHomePage({super.key});
  @override State<AnimeHomePage> createState() => _AnimeHomePageState();
}

class _AnimeHomePageState extends State<AnimeHomePage> {
  List latest = [], manhwa = [];
  bool loaded = false;

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { final x = await animeLatest(1); if (mounted) setState(() => latest = x); } catch (_) {}
    try { final x = await mangaLatest(1); if (mounted) setState(() => manhwa = x); } catch (_) {}
    if (mounted) setState(() => loaded = true);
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
        Icon(Icons.chevron_right_rounded, color: k.sub),
      ]))));
  }

  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 150), children: [
    Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Mode Anime', style: TextStyle(fontSize: 13, color: EvelynColors.of(c).sub)),
        const Text('EVELYN', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ])),
      IconButton(icon: const Icon(Icons.music_note_rounded), tooltip: 'Kembali ke Musik',
        onPressed: () => switchMode('music')),
    ])),
    bigCard(Icons.play_circle_outline_rounded, 'Streaming Anime', 'Lihat semua anime',
      () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const AnimeListPage()))),
    bigCard(Icons.menu_book_rounded, 'Baca Manga', 'Lihat semua manga',
      () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const MangaListPage()))),
    if (!loaded) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
    if (latest.isNotEmpty) carousel('Anime Terbaru', latest, (a) => animeCard(a, c,
      onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => AnimeDetailPage(slug: '${a['slug']}'))))),
    if (manhwa.isNotEmpty) carousel('Manga Update', manhwa.take(12).toList(), (m) => mangaCard(m, c,
      onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => MangaDetailPage(slug: '${m['slug']}'))))),
    const SizedBox(height: 16),
  ]);
}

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
    final k = EvelynColors.of(c);
    final w = (MediaQuery.of(c).size.width - 32 - 10) / 2;
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(8, 4, 16, 8), child: Row(children: [
          IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(c).pop()),
          Expanded(child: TextField(controller: ctrl,
            decoration: InputDecoration(hintText: 'Cari anime...', isDense: true,
              prefixIcon: const Icon(Icons.search_rounded), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              contentPadding: const EdgeInsets.symmetric(vertical: 10)),
            onSubmitted: (s) { q = s.trim(); page = 1; _load(); })),
        ])),
        Expanded(child: err
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded), const SizedBox(height: 8),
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
  final String slug;
  const AnimeDetailPage({super.key, required this.slug});
  @override State<AnimeDetailPage> createState() => _AnimeDetailPageState();
}

class _AnimeDetailPageState extends State<AnimeDetailPage> {
  Map? a; List eps = []; bool loading = true, err = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { loading = true; err = false; });
    try {
      final (it, e) = await animeDetail(widget.slug);
      if (!mounted) return;
      setState(() { a = it; eps = e; loading = false; });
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
            IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(c).pop()),
            Expanded(child: Text('${a?['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ]),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              coverBox(a?['cover'], 110), const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if ('${a?['status']}' != '') Text('${a?['status']}'.toUpperCase(),
                  style: TextStyle(color: k.sub, fontSize: 11, fontWeight: FontWeight.w700)),
                if ('${a?['year']}' != '') Padding(padding: const EdgeInsets.only(top: 2), child: Text('${a?['year']}', style: _subtle(c))),
                if ('${a?['synopsis']}' != '') Padding(padding: const EdgeInsets.only(top: 6),
                  child: Text('${a?['synopsis']}', style: TextStyle(color: k.sub, fontSize: 12, height: 1.4),
                    maxLines: 6, overflow: TextOverflow.ellipsis)),
              ])),
            ]),
            const SizedBox(height: 16),
            Text('EPISODE (${eps.length})', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: k.sub)),
            const SizedBox(height: 8),
            for (final e in eps) Padding(padding: const EdgeInsets.only(bottom: 8), child: GestureDetector(
              onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => WatchPage(anime: a!, ep: Map.from(e)))),
              child: Glass(radius: 10, pad: const EdgeInsets.all(10), child: Row(children: [
                Expanded(child: Text('${e['title'] ?? 'Episode ${e['number'] ?? ''}'}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: k.fg), maxLines: 1, overflow: TextOverflow.ellipsis)),
                const Icon(Icons.play_arrow_rounded),
              ])))),
          ])),
        ])),
    ]));
  }
}

class WatchPage extends StatefulWidget {
  final Map anime, ep;
  const WatchPage({super.key, required this.anime, required this.ep});
  @override State<WatchPage> createState() => _WatchPageState();
}

class _WatchPageState extends State<WatchPage> {
  VideoPlayerController? vc;
  bool loading = true; String err = '';
  @override void initState() { super.initState(); _start(); }
  Future<void> _start() async {
    try {
      final srcs = await animeStream('${widget.anime['slug']}', '${widget.ep['slug']}');
      if (srcs.isEmpty) throw 'Tidak ada sumber video yang bisa diputar';
      Object? lastErr;
      for (final s in srcs) {
        final v = VideoPlayerController.networkUrl(Uri.parse('${s['url']}'),
          httpHeaders: {'Authorization': 'Bearer $token'});
        try {
          await v.initialize();
          await v.play();
          if (!mounted) { await v.dispose(); return; }
          setState(() { vc = v; loading = false; });
          return;
        } catch (e) { lastErr = e; try { await v.dispose(); } catch (_) {} }
      }
      throw lastErr ?? 'Tidak ada sumber yang bisa diputar';
    } catch (e) { if (mounted) setState(() { loading = false; err = '$e'; }); }
  }
  @override void dispose() { vc?.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) {
    return Scaffold(backgroundColor: Colors.black, body: SafeArea(child: Column(children: [
      Row(children: [
        IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), onPressed: () => Navigator.of(c).pop()),
        Expanded(child: Text(widget.ep['title'] ?? 'Episode ${widget.ep['number'] ?? ''}',
          style: const TextStyle(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      Expanded(child: Center(child: loading
        ? const CircularProgressIndicator()
        : err.isNotEmpty
          ? Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.error_outline_rounded, color: Colors.white54), const SizedBox(height: 8),
              Text(err, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54)),
            ]))
          : AspectRatio(aspectRatio: vc!.value.aspectRatio, child: Stack(children: [
              VideoPlayer(vc!),
              Positioned.fill(child: GestureDetector(onTap: () => setState(() {
                vc!.value.isPlaying ? vc!.pause() : vc!.play();
              }))),
            ])))),
    ])));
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
  String q = '';
  final ctrl = TextEditingController();

  @override void initState() { super.initState(); _load(); }
  Future<void> _load({bool next = false}) async {
    if (loading && next) return;
    setState(() { loading = true; err = false; });
    try {
      final l = q.isNotEmpty ? await mangaSearch(q) : await mangaLatest(page);
      if (!mounted) return;
      setState(() {
        items = next ? [...items, ...l.where((x) => !items.any((y) => '${y['slug']}' == '${x['slug']}'))] : l;
        loading = false;
      });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }

  Widget rowCard(Map m) {
    final k = EvelynColors.of(context);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MangaDetailPage(slug: '${m['slug']}'))),
      child: Glass(radius: 10, pad: const EdgeInsets.all(6), child: Row(children: [
        coverBox(m['cover'], 56), const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${m['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: k.fg)),
          if (m['latestChapter'] != null)
            Text('Ch. ${m['latestChapter']}', style: TextStyle(color: k.sub, fontSize: 12)),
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
          IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(c).pop()),
          Expanded(child: TextField(controller: ctrl,
            decoration: InputDecoration(hintText: 'Cari manga...', isDense: true,
              prefixIcon: const Icon(Icons.search_rounded), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              contentPadding: const EdgeInsets.symmetric(vertical: 10)),
            onSubmitted: (s) { q = s.trim(); page = 1; _load(); })),
        ])),
        Expanded(child: err
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded), const SizedBox(height: 8),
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
            IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(c).pop()),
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
                const Icon(Icons.chevron_right_rounded),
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
        IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), onPressed: () => Navigator.of(c).pop()),
        Expanded(child: Text(widget.ch['title'] ?? '', style: const TextStyle(color: Colors.white),
          maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      Expanded(child: loading
        ? const Center(child: CircularProgressIndicator())
        : err.isNotEmpty
          ? Center(child: Text(err, style: const TextStyle(color: Colors.white54)))
          : ListView.builder(itemCount: pages.length,
              itemBuilder: (_, i) => Padding(padding: const EdgeInsets.symmetric(vertical: 2),
                child: Image.network('${pages[i]}', fit: BoxFit.fitWidth,
                  loadingBuilder: (_, ch, p) => p == null ? ch : const SizedBox(height: 300, child: Center(child: CircularProgressIndicator(strokeWidth: 2))))))),
    ])));
  }
}
