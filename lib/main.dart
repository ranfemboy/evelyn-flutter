import 'dart:io' show File, Platform;
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:window_manager/window_manager.dart';
import 'package:media_kit/media_kit.dart';
import 'package:video_player_media_kit/video_player_media_kit.dart';
import 'qr_login_desktop.dart';
import 'desktop_player_bar.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'playlists.dart';
import 'player_page.dart';
import 'profile.dart';
import 'island.dart';
import 'chat_page.dart';
import 'settings.dart';
import 'theme.dart';
import 'announce.dart';
import 'l10n.dart';
import 'deeplink.dart';
import 'home_widgets.dart';
import 'social_page.dart';
import 'streak.dart';
import 'anime_pages.dart';
import 'discord_rpc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

const apiUrl = 'https://api.evelynn.biz.id';
const webClientId = '566999742869-ua2ik829kklo293mfvu123t8h4j7kliv.apps.googleusercontent.com';
const bg = Color(0xFF121212), accent = EvelynTheme.accent, sub = Color(0xFF9A9A9A);
const store = FlutterSecureStorage();
String token = '';

Map<String, String> get hdr => {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
Future<dynamic> getJ(String p) async {
  final sw = Stopwatch()..start();
  try {
    final r = await http.get(Uri.parse(apiUrl + p), headers: hdr).timeout(const Duration(seconds: 20));
    if (kDebugMode) debugPrint('[API] GET $p -> ${r.statusCode} (${sw.elapsedMilliseconds}ms)');
    if (r.statusCode == 401) throw '401';
    if (r.statusCode >= 400) throw 'API ${r.statusCode}: $p';
    return jsonDecode(r.body);
  } catch (e) {
    if (kDebugMode) debugPrint('[API] GET $p GAGAL: $e');
    rethrow;
  }
}
Future<void> postJ(String p, Map b) async {
  try {
    final r = await http.post(Uri.parse(apiUrl + p), headers: hdr, body: jsonEncode(b)).timeout(const Duration(seconds: 20));
    if (kDebugMode) debugPrint('[API] POST $p -> ${r.statusCode}');
  } catch (e) { if (kDebugMode) debugPrint('[API] POST $p GAGAL: $e'); }
}

final likedIds = ValueNotifier<Set<String>>({});

// Mode app: 'music' (default) atau 'anime' — disimpan lokal, dipakai saat dibuka lagi.
final appMode = ValueNotifier<String>('music');
Future<void> switchMode(String m) async {
  appMode.value = m;
  try { await store.write(key: 'mode', value: m); } catch (_) {}
}
Future<void> loadLiked() async {
  try {
    final x = await getJ('/liked/ids');
    if (x is Map && x['ids'] is List) likedIds.value = {for (final e in x['ids']) '$e'};
  } catch (_) {}
}
Future<void> toggleLike(Map s) async {
  final id = '${s['id']}';
  final was = likedIds.value.contains(id);
  likedIds.value = was ? ({...likedIds.value}..remove(id)) : {...likedIds.value, id};
  try {
    final r = was
      ? await http.delete(Uri.parse('$apiUrl/liked/$id'), headers: hdr)
      : await http.post(Uri.parse('$apiUrl/liked'), headers: hdr, body: jsonEncode(s));
    if (r.statusCode != 200) throw 'x';
  } catch (_) {
    likedIds.value = was ? {...likedIds.value, id} : ({...likedIds.value}..remove(id));
  }
}

final player = AudioPlayer();
final queue = ValueNotifier<List<Map>>([]);
final now = ValueNotifier<Map?>(null);

enum Rep { off, all, one }
final shuffleOn = ValueNotifier<bool>(false);
final repeatMode = ValueNotifier<Rep>(Rep.off);
List<Map> ctxList = [];
int _fails = 0;

List<Map> _shuf(List<Map> l) { final r = [...l]; r.shuffle(math.Random()); return r; }

Future<void> playSong(Map s) { _pushHist(); ctxList = [s]; return _play(s); }

bool _pauseTracked = false;
/// Saat pause -> hapus status now-playing (hilang dari profil seketinha).
void _trackPause() {
  if (_pauseTracked) return;
  _pauseTracked = true;
  player.playingStream.listen((playing) {
    final cur = now.value;
    if (playing && cur != null) {
      postJ('/me/now', cur);
      DiscordRpc.instance.updateMusic(
          title: '${cur['title'] ?? ''}',
          artist: cur['artist']?.toString(),
          playing: true);
    } else if (!playing) {
      postJ('/me/now', {});
      DiscordRpc.instance.clear();
    }
  });
}

Future<void> _play(Map s) async {
  now.value = s;
  try {
    await player.setAudioSource(AudioSource.uri(
      Uri.parse('$apiUrl/music/stream/${s['id']}?token=$token'),
      tag: MediaItem(id: '${s['id']}', title: '${s['title'] ?? ''}', artist: s['artist']?.toString(),
          artUri: s['thumbnail'] != null ? Uri.parse(s['thumbnail']) : null)));
    _fails = 0;
    player.play();
    postJ('/history/play', s);
    postJ('/me/now', s);
    _trackPause();
  } catch (_) {
    if (++_fails < 3) { nextSong(); } else { _fails = 0; }
  }
}

void playContext(List<Map> songs, {int start = 0}) {
  if (songs.isEmpty) return;
  ctxList = [...songs];
  _fails = 0;
  final i = start.clamp(0, songs.length - 1).toInt();
  final first = songs[i];
  if (shuffleOn.value) {
    final rest = [...songs]..removeAt(i);
    queue.value = _shuf(rest);
  } else {
    queue.value = songs.sublist(i + 1);
  }
  _pushHist();
  _play(first);
}

void nextSong() {
  if (queue.value.isEmpty) {
    if (repeatMode.value == Rep.all && ctxList.isNotEmpty) {
      final l = shuffleOn.value ? _shuf(ctxList) : [...ctxList];
      final s = l.removeAt(0);
      queue.value = l;
      _pushHist();
      _play(s);
    } else { _vibe(); }
    return;
  }
  final q = [...queue.value];
  final s = q.removeAt(0);
  queue.value = q;
  _pushHist();
  _play(s);
}

bool _vibing = false;
Future<void> _vibe() async {
  final c = now.value;
  if (c == null || _vibing) return;
  _vibing = true;
  try {
    final q = Uri.encodeComponent('${c['title'] ?? ''} ${c['artist'] ?? ''}');
    final x = await getJ('/music/related/${c['id']}?q=$q');
    if (x is List && x.isNotEmpty) {
      final seen = {...history.map((e) => '${e['id']}'), '${c['id']}'};
      final l = <Map>[for (final e in x) if (e is Map && e['title'] != null && !seen.contains('${e['id']}')) Map.from(e)];
      if (l.isNotEmpty) {
        final first = l.removeAt(0);
        queue.value = l;
        _pushHist();
        _play(first);
      }
    }
  } catch (_) {}
  _vibing = false;
}

void setShuffle(bool v) {
  shuffleOn.value = v;
  if (v) {
    queue.value = _shuf(queue.value);
  } else if (ctxList.isNotEmpty && now.value != null) {
    final i = ctxList.indexWhere((e) => '${e['id']}' == '${now.value!['id']}');
    if (i >= 0) queue.value = ctxList.sublist(i + 1);
  }
}

void cycleRepeat() {
  final n = repeatMode.value == Rep.off ? Rep.all : repeatMode.value == Rep.all ? Rep.one : Rep.off;
  repeatMode.value = n;
  player.setLoopMode(n == Rep.one ? LoopMode.one : LoopMode.off);
}

final history = <Map>[];

void _pushHist() {
  final c = now.value;
  if (c == null) return;
  if (history.isNotEmpty && '${history.last['id']}' == '${c['id']}') return;
  history.add(c);
  if (history.length > 50) history.removeAt(0);
}

void prevSong() {
  if (player.position.inSeconds > 3 || history.isEmpty) { player.seek(Duration.zero); return; }
  final p = history.removeLast();
  final c = now.value;
  if (c != null) queue.value = [c, ...queue.value];
  _play(p);
}

void addNext(Map s) {
  queue.value = [s, ...queue.value];
  final i = now.value == null ? -1 : ctxList.indexWhere((e) => '${e['id']}' == '${now.value!['id']}');
  ctxList = i >= 0 ? [...ctxList.sublist(0, i + 1), s, ...ctxList.sublist(i + 1)] : [...ctxList, s];
}

Route fade(Widget w) => PageRouteBuilder(
  pageBuilder: (_, __, ___) => w,
  transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
  transitionDuration: const Duration(milliseconds: 220));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) {
    VideoPlayerMediaKit.ensureInitialized(windows: true);
    await windowManager.ensureInitialized();
    const opts = WindowOptions(size: Size(1280, 800), minimumSize: Size(980, 640),
      center: true, title: 'EVELYN', titleBarStyle: TitleBarStyle.normal);
    await windowManager.waitUntilReadyToShow(opts, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }
  await JustAudioBackground.init(
      androidNotificationChannelId: 'id.my.ran.evelyn.audio',
      androidNotificationChannelName: 'EVELYN', androidNotificationOngoing: true);
  token = await store.read(key: 'tok') ?? '';
  DiscordRpc.instance
      .updateAppId(await store.read(key: 'discord_rpc_id'));
  player.processingStateStream.listen((s) { if (s == ProcessingState.completed) nextSong(); });
  Island.init();
  StreakTracker.i.start();
  await ThemeCtl.load();
  await ThemePrefs.load();
  await Lang.load();
  DeepLink.init();
  runApp(AnimatedBuilder(animation: Listenable.merge([ThemeCtl.mode, Lang.code]),
    builder: (_, __) => MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: DeepLink.nav,
      locale: Lang.code.value == null ? null : Locale(Lang.code.value!),
      supportedLocales: Lang.supported, localizationsDelegates: Lang.delegates,
      theme: EvelynTheme.light, darkTheme: EvelynTheme.dark, themeMode: ThemeCtl.mode.value,
      home: const Gate())));
  // widget & notifikasi di-init SETELAH app berjalan — jangan ganggu launch
  if (Platform.isAndroid) {
    initHomeWidgets().catchError((_) {});
  }
}

String fmt(dynamic d) {
  if (d is! num || d <= 0) return '';
  return '${d ~/ 60}:${(d % 60).toInt().toString().padLeft(2, '0')}';
}

class Glass extends StatelessWidget {
  final Widget child; final EdgeInsets pad; final double blur, radius;
  const Glass({super.key, required this.child, this.pad = const EdgeInsets.all(12), this.blur = 25, this.radius = 18});
  @override
  Widget build(BuildContext c) => AnimatedBuilder(
    animation: Listenable.merge([ThemePrefs.glassClear, ThemePrefs.glassBlur]),
    builder: (ctx, _) {
      final col = EvelynColors.of(ctx);
      final m = 1.4 * (1 - ThemePrefs.glassClear.value);
      final raw = ThemePrefs.glassBlur.value * (blur / 25) * EvelynTheme.blurScale;
      final sg = raw < 0.1 ? 0.1 : raw;
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: sg, sigmaY: sg),
          child: Container(padding: pad, decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [for (final g in [col.glassA, col.glassB]) g.withOpacity((g.opacity * m).clamp(0.0, 1.0).toDouble())]),
            border: Border.all(color: col.glassBorder, width: 0.6),
            borderRadius: BorderRadius.circular(radius)), child: child)));
    });
}

class Backdrop extends StatelessWidget {
  const Backdrop({super.key});
  @override
  Widget build(BuildContext c) => AnimatedBuilder(animation: Listenable.merge([ThemePrefs.bgPath, ThemePrefs.template, ThemePrefs.dim]), builder: (_, __) => ValueListenableBuilder<Map?>(valueListenable: now, builder: (_, s, __) {
    final bgp = ThemePrefs.bgPath.value;
    final dim = ThemePrefs.dim.value;
    final tp = ThemePrefs.tpl;
    final dark = Theme.of(c).brightness == Brightness.dark;
    final url = bgp != null ? null : s?['thumbnail'];
    return Stack(fit: StackFit.expand, children: [
      Container(color: EvelynColors.of(c).bg),
      if (bgp == null && dark) Container(decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tp[1], tp[2]]))),
      if (bgp != null) Image.file(File(bgp), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      AnimatedSwitcher(duration: const Duration(milliseconds: 700),
        child: url != null
          ? Opacity(key: ValueKey(url), opacity: 0.5, child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
              child: ColorFiltered(
                colorFilter: const ColorFilter.matrix([
                  0.2126, 0.7152, 0.0722, 0, 0,
                  0.2126, 0.7152, 0.0722, 0, 0,
                  0.2126, 0.7152, 0.0722, 0, 0,
                  0, 0, 0, 1, 0]),
                child: Image.network(url, fit: BoxFit.cover, width: double.infinity, height: double.infinity))))
          : Container(key: const ValueKey('none'), decoration: BoxDecoration(gradient: RadialGradient(
              center: const Alignment(-0.6, -0.8), radius: 1.1,
              colors: [Colors.white.withOpacity(0.16), Colors.transparent])))),
      Container(decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [EvelynColors.of(c).bg.withOpacity(bgp != null ? dim * 0.8 : 0.4), EvelynColors.of(c).bg.withOpacity(bgp != null ? (dim + 0.3).clamp(0.0, 0.97).toDouble() : 0.93)]))),
    ]);
  }));
}

class Gate extends StatefulWidget { const Gate({super.key}); @override State<Gate> createState() => _G(); }
class _G extends State<Gate> {
  bool? ok; String? busy;
  @override void initState() { super.initState(); check(); store.read(key: 'mode').then((v) { if (v == 'anime') appMode.value = 'anime'; }); }
  Future<void> check() async {
    if (token.isEmpty) return setState(() => ok = false);
    try {
      final m = await getJ('/me');
      if (m is Map && m['id'] != null) { setState(() => ok = true); }
      else { setState(() => ok = false); }
    } catch (e) {
      // logout hanya kalau server bilang token tidak valid (401).
      // Offline / timeout / server mati: tetap login.
      setState(() => ok = e.toString() == '401' ? false : true);
    }
  }
  Future<void> login(String p) async {
    if (p == 'google') return loginGoogle();
    return loginWeb(p);
  }
  Future<void> loginGoogle() async {
    setState(() => busy = 'google');
    try {
      final gs = GoogleSignIn(serverClientId: webClientId, scopes: ['email']);
      await gs.signOut();
      final acc = await gs.signIn();
      if (acc == null) { if (mounted) setState(() => busy = null); return; }
      final idt = (await acc.authentication).idToken;
      if (idt == null) throw 'idToken kosong';
      final r = await http.post(Uri.parse('$apiUrl/auth/google/token'),
        headers: {'Content-Type': 'application/json'}, body: jsonEncode({'idToken': idt}));
      final t = jsonDecode(r.body)['token'];
      if (r.statusCode != 200 || t == null) throw 'server ${r.statusCode}';
      token = t; await store.write(key: 'tok', value: t);
      if (mounted) setState(() { ok = true; busy = null; });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Google native gagal: $e'), duration: const Duration(seconds: 6)));
      return loginWeb('google');
    }
  }
  Future<void> loginWeb(String p) async {
    setState(() => busy = p);
    try {
      final url = await FlutterWebAuth2.authenticate(
          url: '$apiUrl/auth/$p?r=${Uri.encodeComponent('evelyn://auth')}', callbackUrlScheme: 'evelyn');
      final t = Uri.parse(url).queryParameters['token'];
      if (t != null) { token = t; await store.write(key: 'tok', value: t); if (mounted) setState(() => ok = true); }
    } catch (_) {}
    if (mounted) setState(() => busy = null);
  }
  Widget provBtn(String p, Widget icon, String label) => SizedBox(width: double.infinity, child: GestureDetector(
    onTap: busy == null ? () => login(p) : null,
    child: Glass(radius: 18, pad: const EdgeInsets.symmetric(vertical: 17, horizontal: 18),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        busy == p
          ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: EvelynColors.of(context).fg))
          : icon,
        const SizedBox(width: 14),
        Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ]))));
  @override
  Widget build(BuildContext c) {
    if (ok == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (ok!) return Shell(onLogout: () async { token = ''; await store.delete(key: 'tok'); setState(() => ok = false); });
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Padding(padding: const EdgeInsets.all(24), child: Column(children: [
        const Spacer(flex: 3),
        Glass(radius: 32, pad: const EdgeInsets.all(14),
          child: Image.asset('assets/logo.png', width: 92, height: 92, fit: BoxFit.contain)),
        const SizedBox(height: 24),
        Text('EVELYN', style: serif(40, w: FontWeight.w800, ls: 6)),
        const SizedBox(height: 10),
        Text(c.t('login_tag'), textAlign: TextAlign.center,
          style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 15, height: 1.5)),
        const Spacer(flex: 4),
        provBtn('google', const GoogleMark(), c.t('login_google')),
        const SizedBox(height: 12),
        provBtn('github', const GithubMark(), c.t('login_github')),
        if (Platform.isWindows) ...[
          const SizedBox(height: 12),
          TextButton(onPressed: () async {
            final t = await Navigator.push(c, MaterialPageRoute(builder: (_) => const QrLoginPage()));
            if (t == true) setState(() => ok = true);
          }, child: Text('Login pakai QR', style: TextStyle(color: EvelynColors.of(c).sub))),
        ],
        const SizedBox(height: 18),
        Text(c.t('login_terms'),
          textAlign: TextAlign.center, style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 11)),
      ]))),
    ]));
  }
}

class Keep extends StatefulWidget { final Widget child; const Keep(this.child, {super.key}); @override State<Keep> createState() => _K(); }
class _K extends State<Keep> with AutomaticKeepAliveClientMixin {
  @override bool get wantKeepAlive => true;
  @override Widget build(BuildContext c) { super.build(c); return widget.child; }
}

class Shell extends StatefulWidget { final VoidCallback onLogout; const Shell({super.key, required this.onLogout}); @override State<Shell> createState() => _S(); }
class _S extends State<Shell> {
  final pc = PageController();
  int tab = 0;
  bool compact = false;
  bool onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollUpdateNotification) {
      final d = n.scrollDelta ?? 0;
      if (d > 4 && !compact && n.metrics.pixels > 40) setState(() => compact = true);
      else if (d < -4 && compact) setState(() => compact = false);
    }
    if (n.metrics.pixels <= 0 && compact) setState(() => compact = false);
    return false;
  }
  void go(int i) {
    setState(() => tab = i);
    pc.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }
  @override
  void initState() {
    super.initState();
    loadLiked();
  }
  @override
  Widget build(BuildContext c) {
    final wide = MediaQuery.of(c).size.width >= 960;
    return CallbackShortcuts(bindings: {
      const SingleActivator(LogicalKeyboardKey.f11): () async {
        final fs = await windowManager.isFullScreen();
        await windowManager.setFullScreen(!fs);
      },
    }, child: Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      if (wide)
        // ===== Desktop: SATU PageView di kanan sidebar (tanpa duplikat di belakang) =====
        Positioned.fill(child: SafeArea(bottom: false, child: AnimatedBuilder(animation: appMode, builder: (_, __) => NotificationListener<ScrollNotification>(onNotification: onScroll, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _DesktopSidebar(index: tab, onChange: go),
          Expanded(child: Column(children: [
            Expanded(child: PageView(controller: pc, physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (i) => setState(() => tab = i), children: [
              ...appMode.value == 'anime'
                ? [const Keep(AnimeHomePage()), const Keep(MangaListPage()), const Keep(ChatListPage()), Keep(SettingsPage(onLogout: widget.onLogout))]
                : [const Keep(HomePage()), const Keep(PlaylistsPage()), const Keep(ChatListPage()), Keep(SettingsPage(onLogout: widget.onLogout))],
            ])),
            DesktopPlayerBar(),
          ])),
        ]))))),
      if (!wide) ...[
        Positioned.fill(child: SafeArea(bottom: false, child: AnimatedBuilder(animation: appMode, builder: (_, __) => NotificationListener<ScrollNotification>(onNotification: onScroll, child: PageView(controller: pc, onPageChanged: (i) => setState(() => tab = i), children: [
          ...appMode.value == 'anime'
            ? [const Keep(AnimeHomePage()), const Keep(MangaListPage()), const Keep(ChatListPage()), Keep(SettingsPage(onLogout: widget.onLogout))]
            : [const Keep(HomePage()), const Keep(PlaylistsPage()), const Keep(ChatListPage()), Keep(SettingsPage(onLogout: widget.onLogout))],
        ]))))),
        Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedBuilder(animation: Listenable.merge([ThemePrefs.accentOn, ThemePrefs.accent]), builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            MiniPlayer(),
            GlassNav(index: tab, onChange: go, compact: compact),
          ])),
        ]))),
      ],
    ])));
  }
}

/// Sidebar desktop: collapsible (ikon saja <-> ikon+label), hover state,
/// item = menu navigasi yang benar-benar ada (tanpa halaman dummy).
class _DesktopSidebar extends StatefulWidget {
  final int index; final ValueChanged<int> onChange;
  const _DesktopSidebar({required this.index, required this.onChange});
  @override State<_DesktopSidebar> createState() => _DesktopSidebarState();
}
class _DesktopSidebarState extends State<_DesktopSidebar> {
  bool expanded = true;
  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final items = appMode.value == 'anime' ? GlassNav.animeItems : GlassNav.musicItems;
    final w = expanded ? 210.0 : 72.0;
    return MouseRegion(cursor: SystemMouseCursors.basic, child: AnimatedContainer(
      duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic,
      width: w, padding: EdgeInsets.symmetric(vertical: 12, horizontal: expanded ? 12 : 10),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.92),
        border: Border(right: BorderSide(color: k.fg.withOpacity(0.08)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header: logo + tombol collapse
        Row(children: [
          Image.asset('assets/logo.png', width: 30, height: 30, fit: BoxFit.contain),
          if (expanded) ...[
            const SizedBox(width: 10),
            Expanded(child: Text('EVELYN', style: serif(15, w: FontWeight.w800, ls: 3))),
          ],
          IconButton(icon: Icon(expanded ? PhosphorIconsRegular.caretLeft : PhosphorIconsRegular.caretRight,
            size: 16, color: k.sub), onPressed: () => setState(() => expanded = !expanded)),
        ]),
        const SizedBox(height: 10),
        for (var i = 0; i < items.length; i++) _item(items[i], i, k),
        const Spacer(),
        // Ganti mode Anime/Music (mengikuti appMode yang sudah ada)
        InkWell(onTap: () => appMode.value = appMode.value == 'anime' ? 'music' : 'anime',
          borderRadius: BorderRadius.circular(10),
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(color: k.fg.withOpacity(0.06), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Icon(appMode.value == 'anime' ? PhosphorIconsRegular.musicNotes : PhosphorIconsRegular.playCircle,
                size: 20, color: k.sub),
              if (expanded) ...[
                const SizedBox(width: 10),
                Expanded(child: Text(appMode.value == 'anime' ? 'Ke Music' : 'Ke Anime',
                  style: TextStyle(color: k.sub, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ]))),
      ])));
  }

  Widget _item((IconData, IconData, String) it, int i, k) {
    final active = widget.index == i;
    final ic = Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Icon(active ? it.$2 : it.$1, size: 22, color: active ? k.fg : k.sub));
    final row = Container(margin: const EdgeInsets.only(bottom: 4),
      padding: EdgeInsets.symmetric(horizontal: expanded ? 8 : 0),
      decoration: BoxDecoration(color: active ? k.fg.withOpacity(0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(10)),
      child: expanded
        ? Row(children: [
            ic,
            Expanded(child: Text(it.$3, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: active ? k.fg : k.sub, fontSize: 13.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500))),
          ])
        : Center(child: ic));
    return MouseRegion(cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() {}),
      child: Tooltip(message: it.$3, waitDuration: const Duration(milliseconds: 400),
        child: InkWell(borderRadius: BorderRadius.circular(10), onTap: () => widget.onChange(i),
          child: row)));
  }
}

const Curve _lead = Cubic(0.3, 1.35, 0.5, 1.0);

class GlassNav extends StatefulWidget {
  final int index; final ValueChanged<int> onChange; final bool compact;
  const GlassNav({super.key, required this.index, required this.onChange, this.compact = false});
  static const musicItems = [
    (PhosphorIconsRegular.house, PhosphorIconsRegular.house, 'Home'),
    (PhosphorIconsRegular.musicNotes, PhosphorIconsRegular.musicNotes, 'Playlist'),
    (PhosphorIconsRegular.chatCircle, PhosphorIconsRegular.chatCircle, 'Chat'),
    (PhosphorIconsRegular.gear, PhosphorIconsRegular.gear, 'Settings'),
  ];
  static const animeItems = [
    (PhosphorIconsRegular.playCircle, PhosphorIconsRegular.playCircle, 'Anime'),
    (PhosphorIconsRegular.bookOpen, PhosphorIconsRegular.bookOpen, 'Manga'),
    (PhosphorIconsRegular.chatCircle, PhosphorIconsRegular.chatCircle, 'Chat'),
    (PhosphorIconsRegular.gear, PhosphorIconsRegular.gear, 'Settings'),
  ];
  List get items => appMode.value == 'anime' ? animeItems : musicItems;
  @override State<GlassNav> createState() => _GN();
}
class _GN extends State<GlassNav> {
  double? dragX;
  bool press = false;
  int lastAt = -1;
  final _lis = Listenable.merge([ThemePrefs.glassClear, ThemePrefs.glassBlur]);
  void _rb() { if (mounted) setState(() {}); }
  @override
  void initState() { super.initState(); _lis.addListener(_rb); }
  @override
  void dispose() { _lis.removeListener(_rb); super.dispose(); }
  void pick(int i) {
    if (i == widget.index) return;
    HapticFeedback.selectionClick();
    widget.onChange(i);
  }
  @override
  Widget build(BuildContext c) {
    final col = EvelynColors.of(c);
    final fg = col.fg;
    final items = widget.items;
    final on = EvelynTheme.navActive(fg);
    final off = fg.withOpacity(0.6);
    final still = MediaQuery.of(c).disableAnimations;
    final maxW = MediaQuery.of(c).size.width - 44;
    final pillW = (maxW > 380 ? 380.0 : maxW) * (widget.compact ? 0.62 : 1.0);
    final h = widget.compact ? 56.0 : 68.0;
    final tint = (0.2 * (1 - ThemePrefs.glassClear.value)).clamp(0.0, 1.0).toDouble();
    final sg = ThemePrefs.glassBlur.value + 0.1;
    final big = press || dragX != null;
    final r = BorderRadius.circular(h / 2);
    return Center(child: AnimatedContainer(
      duration: still ? Duration.zero : const Duration(milliseconds: 420),
      curve: _lead,
      width: pillW, height: h,
      margin: const EdgeInsets.fromLTRB(0, 0, 0, 10),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: r,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 24, offset: const Offset(0, 10))]),
          child: ClipRRect(borderRadius: r,
            child: BackdropFilter(filter: ImageFilter.blur(sigmaX: sg, sigmaY: sg),
              child: Stack(children: [
                Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
                  borderRadius: r,
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                    stops: const [0.0, 0.55, 1.0],
                    colors: [
                      fg.withOpacity((tint + 0.05).clamp(0.0, 1.0).toDouble()),
                      fg.withOpacity(tint),
                      fg.withOpacity((tint - 0.02).clamp(0.0, 1.0).toDouble())]),
                  border: Border.all(color: fg.withOpacity(0.16), width: 0.7)))),
                Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(
                  borderRadius: r,
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                    stops: const [0.0, 0.28, 0.72, 1.0],
                    colors: [fg.withOpacity(0.2), fg.withOpacity(0.0), fg.withOpacity(0.0), fg.withOpacity(0.1)]))))),
                Positioned(top: 0, left: h / 2, right: h / 2, height: 1,
                  child: DecoratedBox(decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [fg.withOpacity(0.0), fg.withOpacity(0.55), fg.withOpacity(0.0)])))),
              ]))))),
        Padding(padding: const EdgeInsets.all(6), child: LayoutBuilder(builder: (_, cs) {
          final w = cs.maxWidth / items.length;
          int at(double x) => (x / w).floor().clamp(0, items.length - 1).toInt();
          final dragging = dragX != null;
          final shown = dragging ? at(dragX!) : widget.index;
          final bl = dragging
            ? (dragX! - w / 2).clamp(0.0, cs.maxWidth - w).toDouble()
            : widget.index * w;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => press = true),
            onTapCancel: () => setState(() => press = false),
            onTapUp: (d) { setState(() => press = false); pick(at(d.localPosition.dx)); },
            onHorizontalDragStart: (d) {
              lastAt = at(d.localPosition.dx);
              setState(() => dragX = d.localPosition.dx);
            },
            onHorizontalDragUpdate: (d) {
              final x = d.localPosition.dx.clamp(0.0, cs.maxWidth).toDouble();
              final k = at(x);
              if (k != lastAt) { lastAt = k; HapticFeedback.selectionClick(); }
              setState(() => dragX = x);
            },
            onHorizontalDragEnd: (_) {
              final k = at(dragX ?? 0);
              setState(() { dragX = null; press = false; });
              pick(k);
            },
            onHorizontalDragCancel: () => setState(() { dragX = null; press = false; }),
            onLongPressStart: (d) {
              lastAt = at(d.localPosition.dx);
              HapticFeedback.mediumImpact();
              setState(() => dragX = d.localPosition.dx);
            },
            onLongPressMoveUpdate: (d) {
              final x = d.localPosition.dx.clamp(0.0, cs.maxWidth).toDouble();
              final k = at(x);
              if (k != lastAt) { lastAt = k; HapticFeedback.selectionClick(); }
              setState(() => dragX = x);
            },
            onLongPressEnd: (_) {
              final k = at(dragX ?? 0);
              setState(() { dragX = null; press = false; });
              pick(k);
            },
            onLongPressCancel: () => setState(() { dragX = null; press = false; }),
            child: Stack(clipBehavior: Clip.none, children: [
              AnimatedPositioned(
                duration: (still || dragging) ? Duration.zero : const Duration(milliseconds: 420),
                curve: _lead,
                left: bl, top: 0, bottom: 0, width: w,
                child: IgnorePointer(child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: big ? 1.0 : 0.0),
                  duration: still ? Duration.zero : const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  builder: (_, t, child) => Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(1 + 0.16 * t, 1 + 0.22 * t, 1.0),
                    child: child),
                  child: ClipRRect(borderRadius: BorderRadius.circular(h / 2),
                    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                      child: DecoratedBox(decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(h / 2),
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                          colors: [fg.withOpacity(0.26), fg.withOpacity(0.08)]),
                        border: Border.all(color: fg.withOpacity(0.5), width: 1)))))))),
              Positioned.fill(child: Row(children: [
                for (var i = 0; i < items.length; i++) Expanded(child: Column(
                  mainAxisAlignment: MainAxisAlignment.center, children: [
                    AnimatedScale(scale: i == shown ? 1.1 : 1.0,
                      duration: const Duration(milliseconds: 280), curve: Curves.easeOutBack,
                      child: Icon(i == shown ? items[i].$2 : items[i].$1, size: 24,
                        color: i == shown ? on : off)),
                    if (!widget.compact) const SizedBox(height: 3),
                    if (!widget.compact) Text(_navLabel(c, items[i].$3), style: TextStyle(
                      fontSize: 11, fontWeight: i == shown ? FontWeight.w700 : FontWeight.w600,
                      color: i == shown ? on : off)),
                  ])),
              ])),
            ]));
        })),
      ])));
  }
}

/// UID pengguna login (dari payload JWT) — sumber kebenaran 'mine' di chat.
String get myUid {
  try {
    final p = token.split('.');
    if (p.length < 2) return '';
    final n = base64.normalize(p[1].replaceAll('-', '+').replaceAll('_', '/'));
    return '${(jsonDecode(utf8.decode(base64.decode(n))) as Map)['uid'] ?? ''}';
  } catch (_) { return ''; }
}

/// Label nav: pakai terjemahan kalau key-nya ada, kalau tidak tampilkan nama menu langsung.
/// Ini akar perbaikan label 'nav_anime'/'nav_manga' yang muncul mentah.
String _navLabel(BuildContext c, String label) {
  final t = c.t('nav_${label.toLowerCase()}');
  return t.startsWith('nav_') ? label : t;
}

Widget h1(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 12),
  child: Text(t, style: serif(32, w: FontWeight.w800)));

void openPage(BuildContext c, String title, Widget page) {
  Navigator.of(c).push(MaterialPageRoute(builder: (x) => Scaffold(body: Stack(children: [
    const Positioned.fill(child: Backdrop()),
    SafeArea(child: Column(children: [
      Row(children: [
        IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.of(x).pop()),
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      ]),
      Expanded(child: page),
      const MiniPlayer(),
    ])),
  ]))));
}

class SongCard extends StatefulWidget {
  final Map s; const SongCard(this.s, {super.key});
  @override State<SongCard> createState() => _SongCardState();
}
class _SongCardState extends State<SongCard> {
  bool hover = false;
  @override
  Widget build(BuildContext c) {
    final s = widget.s;
    return MouseRegion(cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: () => playSong(s), onLongPress: () => songSheet(c, s),
        child: AnimatedContainer(duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          width: 150, decoration: BoxDecoration(
            color: hover ? Colors.white.withOpacity(0.06) : Colors.transparent,
            borderRadius: BorderRadius.circular(18)),
          child: Glass(radius: 18, pad: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Stack(children: [
                coverBox(s['thumbnail'], 134),
                // Tombol play muncul saat hover (desktop)
                Positioned(right: 6, bottom: 6, child: AnimatedScale(scale: hover ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 160), curve: Curves.easeOutBack,
                  child: GestureDetector(onTap: () => playSong(s),
                    child: Container(width: 36, height: 36,
                      decoration: BoxDecoration(color: EvelynTheme.navActive(Colors.white), shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 10)]),
                      child: const Icon(PhosphorIconsFill.play, size: 20, color: Colors.black))))),
              ]),
              const SizedBox(height: 8),
              Text('${s['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: sub, fontSize: 12)),
            ])))));

  }
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState() => _H(); }
class _H extends State<HomePage> {
  List data = [], hist = [];
  bool loaded = false;
  static const moods = [
    ('Santai', 'lagu santai'), ('Semangat', 'lagu semangat'), ('Fokus', 'musik fokus belajar'),
    ('Galau', 'lagu galau'), ('Pesta', 'party hits'), ('Tidur', 'musik tidur'),
    ('Indonesia', 'lagu indonesia terpopuler'), ('Pop', 'pop hits'),
    ('Hip hop', 'hip hop hits'), ('Rock', 'rock classics'), ('Lo-fi', 'lofi beats'),
  ];
  @override void initState() {
    super.initState();
    getJ('/home').then((x) { if (x is List && mounted) setState(() => data = x); }).catchError((_) {})
      .whenComplete(() { if (mounted) setState(() => loaded = true); });
    getJ('/history/play').then((x) { if (x is List && mounted) setState(() => hist = x); }).catchError((_) {});
  }
  Widget head(String t) => Padding(padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)));
  Widget carousel(String t, List songs) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    head(t),
    SizedBox(height: 214, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: songs.length,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, i) => SongCard(Map.from(songs[i])))),
  ]);
  Widget recent(List songs) {
    final w = (MediaQuery.of(context).size.width - 32 - 10) / 2;
    return Wrap(spacing: 10, runSpacing: 10, children: [for (final s in songs) SizedBox(width: w,
      child: GestureDetector(
        onTap: () => playSong(Map.from(s)), onLongPress: () => songSheet(context, Map.from(s)),
        child: Glass(radius: 10, pad: const EdgeInsets.all(6), child: Row(children: [
          coverBox(s['thumbnail'], 44), const SizedBox(width: 8),
          Expanded(child: Text('${s['title']}', maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
        ]))))]);
  }
  Widget chips(BuildContext c) {
    final col = EvelynColors.of(c);
    return SizedBox(height: 38, child: ListView.separated(scrollDirection: Axis.horizontal,
      itemCount: moods.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (_, i) => GestureDetector(
        onTap: () => openPage(c, moods[i].$1, SearchPage(initial: moods[i].$2)),
        child: Container(alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: col.fg.withOpacity(0.10),
            borderRadius: BorderRadius.circular(EvelynTheme.rPill)),
          child: Text(moods[i].$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))))));
  }
  Widget streakCard(BuildContext c) {
    final col = EvelynColors.of(c);
    return GestureDetector(
      onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const StreakPage())),
      child: Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: col.fg.withOpacity(0.08), borderRadius: BorderRadius.circular(EvelynTheme.rCard)),
        child: ValueListenableBuilder<int>(
          valueListenable: StreakTracker.i.todaySeconds,
          builder: (_, s, __) => Row(children: [
            const Icon(PhosphorIconsRegular.fire, color: Color(0xFFFF7A1A), size: 32),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Streak', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')} / 10:00 hari ini', style: TextStyle(color: col.sub, fontSize: 12)),
            ])),
            Icon(PhosphorIconsRegular.caretRight, color: col.sub),
          ])),
      ));
  }
  Widget emptyCard(BuildContext c) {
    final col = EvelynColors.of(c);
    return Container(margin: const EdgeInsets.only(top: 24), padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: col.fg.withOpacity(0.08), borderRadius: BorderRadius.circular(EvelynTheme.rCard)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Mulai dengarkan sesuatu', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Pilih suasana di atas atau cari lagu favoritmu.', style: TextStyle(color: col.sub)),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: () => openPage(c, c.t('search'), const SearchPage()),
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
            decoration: BoxDecoration(color: EvelynColors.of(c).fg, borderRadius: BorderRadius.circular(EvelynTheme.rPill)),
            child: Text('Cari lagu', style: TextStyle(color: EvelynColors.of(c).bg, fontWeight: FontWeight.w800)))),
      ]));
  }
  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 150), children: [
    Padding(padding: const EdgeInsets.only(top: 14, bottom: 14), child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(greet(c), style: TextStyle(fontSize: 13, color: EvelynColors.of(c).sub)),
        const Text('EVELYN', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ])),
      IconButton(icon: const Icon(PhosphorIconsRegular.magnifyingGlass), onPressed: () => openPage(c, c.t('search'), const SearchPage())),
      IconButton(icon: const Icon(PhosphorIconsRegular.users), onPressed: () => openPage(c, 'Teman', const SocialPage())),
      IconButton(icon: const Icon(PhosphorIconsRegular.queue), onPressed: () => openPage(c, c.t('queue'), const QueuePage())),
    ])),
    // Announcement update dari GitHub — bisa ditutup dengan X, muncul lagi tiap ada update baru.
    const AnnouncementBanner(),
    chips(c),
    streakCard(c),
    if (hist.isNotEmpty) ...[head(c.t('recent')), recent(hist.take(6).toList())],
    if (!loaded) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
    if (loaded && data.isEmpty && hist.isEmpty) emptyCard(c),
    for (final d in data) carousel(d['title'], d['songs']),
    const SizedBox(height: 16),
  ]);
}

class SearchPage extends StatefulWidget { final String? initial; const SearchPage({super.key, this.initial}); @override State<SearchPage> createState() => _SP(); }
class _SP extends State<SearchPage> {
  final ctl = TextEditingController();
  List songs = [], hist = [], extra = []; bool busy = false;
  @override void initState() { super.initState(); loadHist(); loadExtra(); if (widget.initial != null) WidgetsBinding.instance.addPostFrameCallback((_) => go(widget.initial!)); }
  void loadExtra() => getJ('/home').then((x) {
    if (x is List && mounted) setState(() => extra = [for (final e in x) if (e is Map && (e['title'] == 'Trending' || e['title'] == 'Rilis baru')) e]);
  }).catchError((_) {});
  Widget idle(BuildContext c) {
    final col = EvelynColors.of(c);
    Widget title(String t) => Padding(padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      title('Jelajahi suasana'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in _H.moods) GestureDetector(onTap: () => go(m.$2),
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(color: col.fg.withOpacity(0.10), borderRadius: BorderRadius.circular(EvelynTheme.rPill)),
            child: Text(m.$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)))),
      ]),
      for (final e in extra) ...[
        title('${e['title']}'),
        SizedBox(height: 214, child: ListView.separated(scrollDirection: Axis.horizontal,
          itemCount: (e['songs'] as List).length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) => SongCard(Map.from((e['songs'] as List)[i])))),
      ],
    ]);
  }
  void loadHist() => getJ('/history/search').then((x) { if (x is List && mounted) setState(() => hist = x); }).catchError((_) {});
  Future<void> go(String t) async {
    t = t.trim(); if (t.isEmpty) return;
    ctl.text = t; setState(() => busy = true);
    try {
      final r = await getJ('/music/search?q=${Uri.encodeComponent(t)}');
      setState(() => songs = r is List ? r : []);
      postJ('/history/search', {'q': t}).then((_) => loadHist());
    } catch (_) { setState(() => songs = []); }
    setState(() => busy = false);
  }
  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
    h1(c.t('search')),
    Glass(radius: 16, pad: const EdgeInsets.symmetric(horizontal: 14), child: TextField(controller: ctl,
      decoration: InputDecoration(border: InputBorder.none, icon: const Icon(PhosphorIconsRegular.magnifyingGlass, color: sub), hintText: c.t('search_hint')),
      textInputAction: TextInputAction.search, onSubmitted: go)),
    if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
    if (songs.isEmpty && !busy && hist.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final h in hist) GestureDetector(onTap: () => go('$h'),
          child: Glass(radius: 20, pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Text('$h')))])),
    if (songs.isEmpty && !busy) idle(c),
    for (final s in songs) SongTile(Map.from(s)),
  ]);
}

class QueuePage extends StatelessWidget {
  const QueuePage({super.key});
  @override
  Widget build(BuildContext c) => ValueListenableBuilder<List<Map>>(valueListenable: queue,
    builder: (_, q, __) => ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
      const SizedBox(height: 4),
      if (q.isEmpty) Text(c.t('queue_empty_hint'), style: const TextStyle(color: sub)),
      for (var i = 0; i < q.length; i++) SongTile(q[i], onRemove: () { final n = [...q]..removeAt(i); queue.value = n; }),
    ]));
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext c) => AnimatedBuilder(animation: Listenable.merge([now, ThemePrefs.glassClear, ThemePrefs.glassBlur]), builder: (ctx, _) {
    final s = now.value;
    if (s == null) return const SizedBox.shrink();
    final col = EvelynColors.of(ctx);
    final tint = EvelynTheme.navActive(col.fg);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      child: GestureDetector(
        onTap: () => Navigator.push(ctx, fade(const FullPlayer())),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: ThemePrefs.glassBlur.value + 0.1, sigmaY: ThemePrefs.glassBlur.value + 0.1),
            child: Container(
              decoration: EvelynTheme.glassDeco(col, EvelynTheme.rMini),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 6, 6),
                  child: Row(children: [
                    Hero(tag: 'cover', child: coverBox(s['thumbnail'], 42, radius: EvelynTheme.rCover)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${s['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: col.sub, fontSize: 12)),
                    ])),
                    StreamBuilder<bool>(stream: player.playingStream, builder: (_, sn) => GestureDetector(
                      onTap: () => sn.data == true ? player.pause() : player.play(),
                      child: Container(width: 38, height: 38,
                        decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                        child: Icon(sn.data == true ? PhosphorIconsFill.pause : PhosphorIconsFill.play,
                          size: 24, color: col.bg)))),
                    IconButton(icon: const Icon(PhosphorIconsFill.skipForward, size: 28), onPressed: nextSong),
                  ])),
                StreamBuilder<Duration>(stream: player.positionStream, builder: (_, ps) =>
                  StreamBuilder<Duration?>(stream: player.durationStream, builder: (_, ds) {
                    final d = (ds.data ?? Duration.zero).inMilliseconds;
                    final v = d > 0 ? ((ps.data ?? Duration.zero).inMilliseconds / d).clamp(0.0, 1.0).toDouble() : 0.0;
                    return LinearProgressIndicator(value: v, minHeight: 2,
                      color: tint, backgroundColor: col.fg.withOpacity(0.10));
                  })),
              ]))))));
  });
}

class GoogleMark extends StatelessWidget {
  const GoogleMark({super.key});
  @override
  Widget build(BuildContext c) => Image.asset('assets/google_g.png', width: 22, height: 22, fit: BoxFit.contain);
}

class GithubMark extends StatelessWidget {
  const GithubMark({super.key});
  @override
  Widget build(BuildContext c) => Image.asset('assets/github_mark.png', width: 24, height: 24,
    fit: BoxFit.contain, color: Colors.white, colorBlendMode: BlendMode.srcIn);
}
