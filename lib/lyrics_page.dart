import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';
import 'main.dart';
import 'l10n.dart';
import 'playlists.dart';
import 'lyric_card.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class _L {
  final Duration t;
  final String s;
  _L(this.t, this.s);
}

List<_L> parseLrc(String raw) {
  final re = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\]');
  final out = <_L>[];
  for (final line in raw.split('\n')) {
    final ms = re.allMatches(line).toList();
    if (ms.isEmpty) continue;
    final text = line.substring(ms.last.end).trim();
    for (final m in ms) {
      final sec = double.parse(m.group(2)!);
      final total = int.parse(m.group(1)!) * 60000 + (sec * 1000).round();
      out.add(_L(Duration(milliseconds: total), text));
    }
  }
  out.sort((a, b) => a.t.compareTo(b.t));
  return out;
}

class LyricsPage extends StatefulWidget {
  const LyricsPage({super.key});
  @override
  State<LyricsPage> createState() => _LP();
}

class _LP extends State<LyricsPage> {
  bool loading = true;
  List<_L> lines = [];
  String? plain;
  int cur = -1;
  String? sid;
  String? _url;
  bool _first = true;
  Color _bg = const Color(0xFF1A1A1A);
  List<GlobalKey> keys = [];
  StreamSubscription<Duration>? sub;

  Duration _d(int ms) => MediaQuery.of(context).disableAnimations
      ? Duration.zero : Duration(milliseconds: ms);

  @override
  void initState() {
    super.initState();
    now.addListener(_onSong);
    _load();
    sub = player.positionStream.listen(_onPos);
  }

  @override
  void dispose() {
    now.removeListener(_onSong);
    sub?.cancel();
    super.dispose();
  }

  Future<void> _tint(String? url) async {
    if (url == null || url == _url) return;
    _url = url;
    try {
      final pg = await PaletteGenerator.fromImageProvider(NetworkImage(url),
        size: const Size(96, 96), maximumColorCount: 8);
      final base = pg.darkMutedColor?.color ?? pg.dominantColor?.color;
      if (base == null || !mounted || _url != url) return;
      final h = HSLColor.fromColor(base);
      setState(() => _bg = h
        .withLightness(h.lightness.clamp(0.12, 0.30).toDouble())
        .withSaturation(h.saturation.clamp(0.0, 0.7).toDouble())
        .toColor());
    } catch (_) {}
  }

  void _onSong() {
    final s = now.value;
    final id = s == null ? null : '${s['id']}';
    if (id == sid || !mounted) return;
    setState(() { loading = true; lines = []; keys = []; plain = null; cur = -1; _first = true; });
    _load();
  }

  void _onPos(Duration p) {
    if (lines.isEmpty || !mounted) return;
    var idx = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].t <= p) { idx = i; } else { break; }
    }
    if (idx == cur) return;
    setState(() => cur = idx);
    if (idx < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || idx >= keys.length) return;
      final ctx = keys[idx].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.5,
          duration: _d(_first ? 0 : 380), curve: Curves.easeOutCubic);
        _first = false;
      }
    });
  }

  Future<void> _load() async {
    final s = now.value;
    final id = s == null ? null : '${s['id']}';
    sid = id;
    if (s == null) {
      if (mounted) setState(() => loading = false);
      return;
    }
    final th = s['thumbnail'];
    if (th is String) _tint(th);
    try {
      final qp = <String, String>{
        'title': '${s['title'] ?? ''}',
        'artist': '${s['artist'] ?? ''}',
        'id': '${s['id']}',
      };
      if (s['duration'] != null) qp['duration'] = '${s['duration']}';
      final x = await getJ('/music/lyrics?${Uri(queryParameters: qp).query}');
      if (!mounted || sid != id) return;
      if (x is Map) {
        final syn = x['synced'];
        final l = (syn is String && syn.isNotEmpty) ? parseLrc(syn) : <_L>[];
        setState(() {
          lines = l;
          keys = List.generate(l.length, (_) => GlobalKey());
          if (l.isEmpty && x['plain'] is String) plain = x['plain'] as String;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _onPos(player.position);
        });
      }
    } catch (_) {}
    if (mounted && sid == id) setState(() => loading = false);
  }

  double _alpha(int d) => d == 0 ? 1.0 : d == 1 ? 0.55 : d == 2 ? 0.40 : d == 3 ? 0.30 : d == 4 ? 0.24 : 0.16;

  Widget _line(int i) {
    final d = cur < 0 ? i + 1 : (i - cur).abs();
    final sigma = (d == 0 || d > 4) ? 0.0 : d * 1.5;
    final txt = AnimatedDefaultTextStyle(
      duration: _d(250),
      textAlign: TextAlign.left,
      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.25,
        color: Colors.white.withOpacity(_alpha(d))),
      child: Text(lines[i].s.isEmpty ? '...' : lines[i].s));
    return GestureDetector(
      key: keys[i],
      behavior: HitTestBehavior.opaque,
      onTap: () => player.seek(lines[i].t),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: sigma, end: sigma),
          duration: _d(250),
          child: txt,
          builder: (_, v, ch) => v < 0.05 ? ch! : ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: v, sigmaY: v, tileMode: TileMode.decal),
            child: ch))));
  }

  Widget _body(BuildContext c) {
    if (loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    if (lines.isNotEmpty) {
      return LayoutBuilder(builder: (_, bc) {
        final pad = bc.maxHeight * 0.4;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, pad, 24, pad),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < lines.length; i++) _line(i),
          ]));
      });
    }
    if (plain != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
        child: Text(plain!, textAlign: TextAlign.left,
          style: const TextStyle(fontSize: 20, height: 1.6, color: Colors.white70)));
    }
    return Center(child: Text(c.t('lyrics_empty'),
      style: const TextStyle(color: Colors.white70)));
  }

  Widget _circle(IconData i, VoidCallback f) => GestureDetector(
    onTap: f,
    child: Container(
      width: 44, height: 44,
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.14), shape: BoxShape.circle),
      child: Icon(i, size: 22, color: Colors.white)));

  Widget _header(BuildContext c, dynamic s) {
    final id = '${s?['id']}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(children: [
        coverBox(s?['thumbnail'], 56, radius: 12),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${s?['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
          Text('${s?['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: Colors.white60)),
        ])),
        ValueListenableBuilder<Set<String>>(
          valueListenable: likedIds,
          builder: (_, ids, __) => _circle(
            ids.contains(id) ? PhosphorIconsFill.star : PhosphorIconsRegular.star,
            () { if (s != null) toggleLike(Map.from(s as Map)); })),
        const SizedBox(width: 8),
        _circle(PhosphorIconsRegular.quotes,
          () { if (s != null) Navigator.push(c, MaterialPageRoute(builder: (_) => LyricCardPage(s: Map.from(s as Map)))); }),
        const SizedBox(width: 8),
        _circle(PhosphorIconsRegular.dotsThree,
          () { if (s != null) songSheet(c, Map.from(s as Map)); }),
      ]));
  }

  Widget _bar(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      _circle(PhosphorIconsRegular.x, () => Navigator.pop(c)),
      StreamBuilder<bool>(
        stream: player.playingStream,
        initialData: player.playing,
        builder: (_, sn) {
          final on = sn.data ?? false;
          return GestureDetector(
            onTap: () => on ? player.pause() : player.play(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.14),
                borderRadius: BorderRadius.circular(24)),
              child: Icon(on ? PhosphorIconsFill.pause : PhosphorIconsFill.play,
                size: 28, color: Colors.white)));
        }),
    ]));

  @override
  Widget build(BuildContext c) {
    final s = now.value;
    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedContainer(
        duration: _d(600),
        decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [_bg, Colors.black])),
        child: SafeArea(child: Column(children: [
          _header(c, s),
          Expanded(child: _body(c)),
          _bar(c),
        ]))));
  }
}
