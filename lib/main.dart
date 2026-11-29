import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'playlists.dart';
import 'player_page.dart';

const apiUrl = 'https://api.ran.my.id';
const bg = Color(0xFF0B0F14), accent = Color(0xFF3DDC97), sub = Color(0xFF8A96A3);
const store = FlutterSecureStorage();
String token = '';

Map<String, String> get hdr => {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
Future<dynamic> getJ(String p) async {
  final r = await http.get(Uri.parse(apiUrl + p), headers: hdr);
  if (r.statusCode == 401) throw '401';
  return jsonDecode(r.body);
}
Future<void> postJ(String p, Map b) async {
  try { await http.post(Uri.parse(apiUrl + p), headers: hdr, body: jsonEncode(b)); } catch (_) {}
}

final player = AudioPlayer();
final queue = ValueNotifier<List<Map>>([]);
final now = ValueNotifier<Map?>(null);

Future<void> playSong(Map s) async {
  now.value = s;
  await player.setAudioSource(AudioSource.uri(
    Uri.parse('$apiUrl/music/stream/${s['id']}?token=$token'),
    tag: MediaItem(id: '${s['id']}', title: '${s['title'] ?? ''}', artist: s['artist']?.toString(),
        artUri: s['thumbnail'] != null ? Uri.parse(s['thumbnail']) : null)));
  player.play();
  postJ('/history/play', s);
}
void nextSong() {
  if (queue.value.isEmpty) return;
  final q = [...queue.value];
  final s = q.removeAt(0);
  queue.value = q;
  playSong(s);
}
void addNext(Map s) => queue.value = [s, ...queue.value];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
      androidNotificationChannelId: 'id.my.ran.evelyn.audio',
      androidNotificationChannelName: 'EVELYN', androidNotificationOngoing: true);
  token = await store.read(key: 'tok') ?? '';
  player.processingStateStream.listen((s) { if (s == ProcessingState.completed) nextSong(); });
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(primary: accent)),
    home: const Gate()));
}

String fmt(dynamic d) {
  if (d is! num || d <= 0) return '';
  return '${d ~/ 60}:${(d % 60).toInt().toString().padLeft(2, '0')}';
}

class Glass extends StatelessWidget {
  final Widget child; final EdgeInsets pad; final double blur;
  const Glass({super.key, required this.child, this.pad = const EdgeInsets.all(12), this.blur = 20});
  @override
  Widget build(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      child: Container(padding: pad, decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        border: Border.all(color: Colors.white.withOpacity(0.10), width: 0.5),
        borderRadius: BorderRadius.circular(16)), child: child)));
}

class Gate extends StatefulWidget { const Gate({super.key}); @override State<Gate> createState() => _G(); }
class _G extends State<Gate> {
  bool? ok;
  @override void initState() { super.initState(); check(); }
  Future<void> check() async {
    if (token.isEmpty) return setState(() => ok = false);
    try { final m = await getJ('/me'); setState(() => ok = m['id'] != null); }
    catch (_) { setState(() => ok = false); }
  }
  Future<void> login(String p) async {
    try {
      final url = await FlutterWebAuth2.authenticate(
          url: '$apiUrl/auth/$p?r=${Uri.encodeComponent('evelyn://auth')}', callbackUrlScheme: 'evelyn');
      final t = Uri.parse(url).queryParameters['token'];
      if (t != null) { token = t; await store.write(key: 'tok', value: t); setState(() => ok = true); }
    } catch (_) {}
  }
  @override
  Widget build(BuildContext c) {
    if (ok == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (ok!) return Shell(onLogout: () async { token = ''; await store.delete(key: 'tok'); setState(() => ok = false); });
    return Scaffold(body: Padding(padding: const EdgeInsets.all(24), child: Column(
      mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('EVELYN', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('Musik, chat, dan game dalam satu aplikasi.', style: TextStyle(color: sub)),
        const SizedBox(height: 32),
        for (final p in ['github', 'google']) Padding(padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(onTap: () => login(p), child: Glass(pad: const EdgeInsets.all(16),
            child: Center(child: Text('Masuk dengan ${p == 'github' ? 'GitHub' : 'Google'}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)))))),
      ])));
  }
}

class Shell extends StatefulWidget { final VoidCallback onLogout; const Shell({super.key, required this.onLogout}); @override State<Shell> createState() => _S(); }
class _S extends State<Shell> {
  int tab = 0;
  @override
  Widget build(BuildContext c) {
    final pages = [const HomePage(), const SearchPage(), const QueuePage(), const PlaylistsPage()];
    return Scaffold(
      body: SafeArea(child: Column(children: [
        Expanded(child: pages[tab]),
        const MiniPlayer(),
      ])),
      bottomNavigationBar: NavigationBar(
        backgroundColor: bg, selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Cari'),
          NavigationDestination(icon: Icon(Icons.queue_music), label: 'Antrean'),
          NavigationDestination(icon: Icon(Icons.library_music_outlined), label: 'Playlist'),
        ]),
    );
  }
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState() => _H(); }
class _H extends State<HomePage> {
  List data = [], hist = [];
  @override void initState() {
    super.initState();
    getJ('/home').then((x) { if (x is List) setState(() => data = x); }).catchError((_) {});
    getJ('/history/play').then((x) { if (x is List) setState(() => hist = x); }).catchError((_) {});
  }
  Widget sec(String t, List songs) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.only(top: 16, bottom: 4), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
    for (final s in songs) SongTile(Map.from(s)),
  ]);
  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
    const Padding(padding: EdgeInsets.only(top: 12), child: Text('EVELYN', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800))),
    if (hist.isNotEmpty) sec('Terakhir diputar', hist.take(8).toList()),
    if (data.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
    for (final d in data) sec(d['title'], d['songs']),
  ]);
}

class SearchPage extends StatefulWidget { const SearchPage({super.key}); @override State<SearchPage> createState() => _SP(); }
class _SP extends State<SearchPage> {
  final ctl = TextEditingController();
  List songs = [], hist = []; bool busy = false;
  @override void initState() { super.initState(); loadHist(); }
  void loadHist() => getJ('/history/search').then((x) { if (x is List) setState(() => hist = x); }).catchError((_) {});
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
    const Padding(padding: EdgeInsets.only(top: 12, bottom: 12), child: Text('Cari', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
    Glass(pad: const EdgeInsets.symmetric(horizontal: 12), child: TextField(controller: ctl,
      decoration: const InputDecoration(border: InputBorder.none, hintText: 'Lagu, artis...'),
      textInputAction: TextInputAction.search, onSubmitted: go)),
    if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
    if (songs.isEmpty && !busy && hist.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final h in hist) ActionChip(label: Text('$h'), onPressed: () => go('$h'))])),
    for (final s in songs) SongTile(Map.from(s)),
  ]);
}

class QueuePage extends StatelessWidget {
  const QueuePage({super.key});
  @override
  Widget build(BuildContext c) => ValueListenableBuilder<List<Map>>(valueListenable: queue,
    builder: (_, q, __) => ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
      const Padding(padding: EdgeInsets.only(top: 12, bottom: 8), child: Text('Antrean', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
      if (q.isEmpty) const Text('Kosong. Geser lagu ke kanan untuk menambah.', style: TextStyle(color: sub)),
      for (var i = 0; i < q.length; i++) SongTile(q[i], onRemove: () { final n = [...q]..removeAt(i); queue.value = n; }),
    ]));
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext c) => ValueListenableBuilder<Map?>(valueListenable: now, builder: (_, s, __) {
    if (s == null) return const SizedBox.shrink();
    return GestureDetector(onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const FullPlayer())), child: Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 6), child: Glass(blur: 30, pad: const EdgeInsets.all(8), child: Row(children: [
      ClipRRect(borderRadius: BorderRadius.circular(8),
        child: s['thumbnail'] != null ? Image.network(s['thumbnail'], width: 44, height: 44, fit: BoxFit.cover) : const SizedBox(width: 44, height: 44)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${s['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text('${s['artist'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: sub, fontSize: 12)),
      ])),
      StreamBuilder<bool>(stream: player.playingStream, builder: (_, sn) => IconButton(
        icon: Icon(sn.data == true ? Icons.pause : Icons.play_arrow),
        onPressed: () => sn.data == true ? player.pause() : player.play())),
      IconButton(icon: const Icon(Icons.skip_next), onPressed: nextSong),
    ]))));
  });
}
