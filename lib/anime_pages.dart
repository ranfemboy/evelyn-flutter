// Layar mode Anime/Manga (Tahap 1): pilih mode, daftar/terbaru, pencarian,
// detail + episode/chapter, pemutar video, pembaca halaman.
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'main.dart' show Glass, Backdrop, h1;
import 'theme.dart';
import 'anime_api.dart';

TextStyle _subtle(BuildContext c) => TextStyle(color: EvelynColors.of(c).sub, fontSize: 13);

// ---------- Beranda mode Anime ----------

class AnimeHomePage extends StatelessWidget {
  const AnimeHomePage({super.key});
  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    Widget card(IconData i, String t, String s, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(onTap: f, child: Glass(radius: 20, child: Row(children: [
        Icon(i, size: 30, color: k.fg), const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: k.fg)),
          const SizedBox(height: 2),
          Text(s, style: _subtle(c)),
        ])),
        Icon(Icons.chevron_right_rounded, color: k.sub),
      ]))));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 150), children: [
      h1('Anime & Manga'),
      card(Icons.play_circle_outline_rounded, 'Streaming Anime',
          'Tonton episode anime sub Indo', () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const AnimeListPage()))),
      card(Icons.menu_book_rounded, 'Baca Manga', 'Baca chapter komik bahasa Indonesia',
          () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const MangaListPage()))),
    ]);
  }
}

// ---------- Anime ----------

class AnimeListPage extends StatefulWidget {
  const AnimeListPage({super.key});
  @override State<AnimeListPage> createState() => _AnimeListPageState();
}

class _AnimeListPageState extends State<AnimeListPage> {
  List<AnimeItem> items = [];
  bool loading = true, err = false, searching = false;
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
      setState(() { items = next ? [...items, ...l.where((x) => !items.any((y) => y.slug == x.slug))] : l; loading = false; });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }

  void _doSearch(String s) { q = s.trim(); page = 1; _load(); }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Row(children: [
          IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(c).pop()),
          Expanded(child: TextField(controller: ctrl,
            decoration: InputDecoration(hintText: 'Cari anime...', isDense: true,
              prefixIcon: const Icon(Icons.search_rounded), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              contentPadding: const EdgeInsets.symmetric(vertical: 10)),
            onSubmitted: _doSearch)),
          if (searching || q.isNotEmpty)
            IconButton(icon: const Icon(Icons.close_rounded), onPressed: () { ctrl.clear(); q = ''; searching = false; _doSearch(''); }),
        ]),
        Expanded(child: err
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded), const SizedBox(height: 8),
              Text('Gagal memuat', style: _subtle(c)),
              TextButton(onPressed: _load, child: const Text('Coba lagi'))]))
          : NotificationListener<ScrollNotification>(onNotification: (n) {
              if (n.metrics.pixels > n.metrics.maxScrollExtent - 400 && !loading && q.isEmpty) { page++; _load(next: true); }
              return false;
            }, child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, childAspectRatio: 0.62, crossAxisSpacing: 12, mainAxisSpacing: 12),
              itemCount: items.length + (loading ? 2 : 0),
              itemBuilder: (_, i) {
                if (i >= items.length) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                final a = items[i];
                return GestureDetector(onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => AnimeDetailPage(slug: a.slug))), child: Glass(radius: 16, pad: EdgeInsets.zero, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: Image.network(a.cover, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_rounded)))),
                  Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: k.fg)),
                    if (a.type.isNotEmpty || a.year.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 2), child: Text([a.type, a.year].where((s) => s.isNotEmpty).join(' • '), style: _subtle(c))),
                  ])),
                ])));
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
  AnimeItem? a; List<AnimeEpisode> eps = []; bool loading = true, err = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { loading = true; err = false; });
    try {
      final (it, e) = await animeDetail(widget.slug);
      if (!mounted) return;
      setState(() { a = it; eps = e.reversed.toList(); loading = false; });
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
            Expanded(child: Text(a!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ]),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 110, height: 160,
                child: Image.network(a!.cover, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()))),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (a!.status.isNotEmpty) Text(a!.status.toUpperCase(), style: TextStyle(color: k.sub, fontSize: 11, fontWeight: FontWeight.w700)),
                if (a!.synopsis.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6),
                  child: Text(a!.synopsis, style: TextStyle(color: k.sub, fontSize: 12, height: 1.4), maxLines: 6, overflow: TextOverflow.ellipsis)),
              ])),
            ]),
            const SizedBox(height: 16),
            Text('EPISODE (${eps.length})', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: k.sub)),
            const SizedBox(height: 8),
            for (final e in eps) Padding(padding: const EdgeInsets.only(bottom: 8), child: GestureDetector(
              onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => WatchPage(anime: a!, ep: e))),
              child: Glass(radius: 14, child: Row(children: [
                Expanded(child: Text(e.title.isNotEmpty ? e.title : 'Episode ${e.number}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: k.fg), maxLines: 1, overflow: TextOverflow.ellipsis)),
                const Icon(Icons.play_arrow_rounded),
              ])))),
          ])),
        ])),
    ]));
  }
}

class WatchPage extends StatefulWidget {
  final AnimeItem anime; final AnimeEpisode ep;
  const WatchPage({super.key, required this.anime, required this.ep});
  @override State<WatchPage> createState() => _WatchPageState();
}

class _WatchPageState extends State<WatchPage> {
  VideoPlayerController? vc;
  bool loading = true; String err = '';
  @override void initState() { super.initState(); _start(); }
  Future<void> _start() async {
    try {
      final srcs = await animeStream(widget.anime.slug, widget.ep.uuid);
      if (srcs.isEmpty) throw 'Tidak ada sumber video yang bisa diputar';
      final v = VideoPlayerController.networkUrl(Uri.parse(srcs.first.url));
      await v.initialize();
      await v.setVolume(1);
      await v.play();
      if (!mounted) { await v.dispose(); return; }
      setState(() { vc = v; loading = false; });
    } catch (e) { if (mounted) setState(() { loading = false; err = '$e'; }); }
  }
  @override void dispose() { vc?.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) {
    return Scaffold(backgroundColor: Colors.black, body: SafeArea(child: Column(children: [
      Row(children: [
        IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), onPressed: () => Navigator.of(c).pop()),
        Expanded(child: Text(widget.ep.title.isNotEmpty ? widget.ep.title : 'Episode ${widget.ep.number}',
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
  List<MangaItem> items = [];
  bool loading = true, err = false;
  int page = 1;
  String q = '';
  final ctrl = TextEditingController();

  @override void initState() { super.initState(); _load(); }
  Future<void> _load({bool next = false}) async {
    if (loading && next) return;
    setState(() { loading = true; err = false; });
    try {
      final l = q.isNotEmpty ? await mangaSearch(q) : await mangaBrowse('modified', page);
      if (!mounted) return;
      setState(() { items = next ? [...items, ...l.where((x) => !items.any((y) => y.slug == x.slug))] : l; loading = false; });
    } catch (_) { if (mounted) setState(() { loading = false; err = true; }); }
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Row(children: [
          IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(c).pop()),
          Expanded(child: TextField(controller: ctrl,
            decoration: InputDecoration(hintText: 'Cari manga...', isDense: true,
              prefixIcon: const Icon(Icons.search_rounded), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              contentPadding: const EdgeInsets.symmetric(vertical: 10)),
            onSubmitted: (s) { q = s.trim(); page = 1; _load(); })),
        ]),
        Expanded(child: err
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded), const SizedBox(height: 8),
              Text('Gagal memuat', style: _subtle(c)),
              TextButton(onPressed: _load, child: const Text('Coba lagi'))]))
          : NotificationListener<ScrollNotification>(onNotification: (n) {
              if (n.metrics.pixels > n.metrics.maxScrollExtent - 400 && !loading && q.isEmpty) { page++; _load(next: true); }
              return false;
            }, child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, childAspectRatio: 0.62, crossAxisSpacing: 12, mainAxisSpacing: 12),
              itemCount: items.length + (loading ? 2 : 0),
              itemBuilder: (_, i) {
                if (i >= items.length) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                final m = items[i];
                return GestureDetector(onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => MangaDetailPage(slug: m.slug))), child: Glass(radius: 16, pad: EdgeInsets.zero, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: Image.network(m.cover, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_rounded)))),
                  Padding(padding: const EdgeInsets.all(10), child: Text(m.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: k.fg))),
                ])));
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
  MangaItem? m; List<MangaChapter> chaps = []; bool loading = true, err = false;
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
            Expanded(child: Text(m!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ]),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 110, height: 160,
                child: Image.network(m!.cover, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()))),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (m!.status.isNotEmpty) Text(m!.status.toUpperCase(), style: TextStyle(color: k.sub, fontSize: 11, fontWeight: FontWeight.w700)),
                if (m!.author.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(m!.author, style: _subtle(c))),
                if (m!.description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6),
                  child: Text(m!.description, style: TextStyle(color: k.sub, fontSize: 12, height: 1.4), maxLines: 6, overflow: TextOverflow.ellipsis)),
              ])),
            ]),
            const SizedBox(height: 16),
            Text('CHAPTER (${chaps.length})', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: k.sub)),
            const SizedBox(height: 8),
            for (final ch in chaps.take(200)) Padding(padding: const EdgeInsets.only(bottom: 8), child: GestureDetector(
              onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ReaderPage(label: ch.label, path: ch.path))),
              child: Glass(radius: 14, child: Row(children: [
                Expanded(child: Text(ch.label, style: TextStyle(fontWeight: FontWeight.w600, color: k.fg),
                  maxLines: 1, overflow: TextOverflow.ellipsis)),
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
  final String label, path;
  const ReaderPage({super.key, required this.label, required this.path});
  @override State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  List<String> pages = []; bool loading = true; String err = '';
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final p = await mangaPages(widget.path);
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
        Expanded(child: Text(widget.label, style: const TextStyle(color: Colors.white),
          maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      Expanded(child: loading
        ? const Center(child: CircularProgressIndicator())
        : err.isNotEmpty
          ? Center(child: Text(err, style: const TextStyle(color: Colors.white54)))
          : ListView.builder(itemCount: pages.length,
              itemBuilder: (_, i) => Padding(padding: const EdgeInsets.symmetric(vertical: 2),
                child: Image.network(pages[i], fit: BoxFit.fitWidth,
                  loadingBuilder: (_, ch, p) => p == null ? ch : const SizedBox(height: 300, child: Center(child: CircularProgressIndicator(strokeWidth: 2))))))),
    ])));
  }
}
