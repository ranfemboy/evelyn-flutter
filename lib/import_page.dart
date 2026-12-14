import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart';
import 'playlists.dart';
import 'theme.dart';
import 'l10n.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class ImportPage extends StatefulWidget {
  const ImportPage({super.key});
  @override State<ImportPage> createState() => _IP();
}
class _IP extends State<ImportPage> {
  final ctl = TextEditingController();
  String? err, name, state, pid;
  int total = 0, done = 0, cached = 0, missing = 0, fails = 0;
  bool busy = false, showMiss = false, loadingMiss = false, opened = false;
  List<Map> missList = [];
  Timer? t;

  @override void dispose() { t?.cancel(); ctl.dispose(); super.dispose(); }

  int _n(dynamic v) => v is num ? v.toInt() : 0;

  void toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(m, style: TextStyle(color: EvelynColors.of(context).bg, fontWeight: FontWeight.w700)),
    backgroundColor: EvelynColors.of(context).fg, behavior: SnackBarBehavior.floating,
    shape: const StadiumBorder(), duration: const Duration(seconds: 2)));

  void openPl() {
    final id = pid;
    if (id == null || !mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => PlaylistDetail({'id': id, 'name': name ?? ''})));
  }

  Future<void> start() async {
    final url = ctl.text.trim();
    if (url.isEmpty) return;
    t?.cancel();
    setState(() { busy = true; err = null; name = null; state = 'matching'; pid = null; opened = false;
      done = 0; cached = 0; missing = 0; fails = 0; showMiss = false; missList = []; });
    try {
      final r = await http.post(Uri.parse('$apiUrl/import'), headers: hdr, body: jsonEncode({'url': url}));
      final j = jsonDecode(r.body);
      if (!mounted) return;
      if (r.statusCode != 200) {
        setState(() { busy = false; state = null; err = '${j['error'] ?? context.t('imp_fail')}'; });
        return;
      }
      setState(() { name = '${j['name']}'; total = _n(j['total']); pid = '${j['id']}'; });
      t = Timer.periodic(const Duration(seconds: 3), (_) => poll());
    } catch (_) {
      if (mounted) setState(() { busy = false; state = null; err = context.t('imp_noconn'); });
    }
  }

  Future<void> poll() async {
    final id = pid;
    if (id == null) return;
    try {
      final j = await getJ('/import/$id');
      if (!mounted) return;
      if (j is! Map || j['state'] == null) throw 'bad';
      fails = 0;
      final st = '${j['state']}';
      setState(() { done = _n(j['done']); cached = _n(j['cached']); total = _n(j['total']);
        missing = _n(j['missing']); state = st; });
      if (st == 'done' || st == 'interrupted') {
        t?.cancel();
        setState(() => busy = false);
        if (st == 'done' && !opened) {
          opened = true;
          toast(context.t('imp_ok').replaceAll('{n}', name ?? ''));
          if (missing == 0) Future.delayed(const Duration(milliseconds: 900), openPl);
        }
      }
    } catch (_) {
      if (!mounted) return;
      if (++fails >= 3) { t?.cancel(); setState(() { busy = false; err = context.t('imp_noconn'); }); }
    }
  }

  Future<void> toggleMiss() async {
    if (showMiss) { setState(() => showMiss = false); return; }
    setState(() => showMiss = true);
    if (missList.isNotEmpty || pid == null) return;
    setState(() => loadingMiss = true);
    try {
      final j = await getJ('/import/$pid/missing');
      if (j is Map && j['missing'] is List && mounted) {
        setState(() => missList = [for (final m in j['missing']) Map.from(m)]);
      }
    } catch (_) {}
    if (mounted) setState(() => loadingMiss = false);
  }

  String label(BuildContext c) {
    String f(String k, int d) => c.t(k).replaceAll('{d}', '$d').replaceAll('{t}', '$total')
      .replaceAll('{n}', name ?? '');
    return switch (state) {
      'matching' => f('imp_matching', done),
      'caching' => f('imp_caching', cached),
      'done' => f('imp_done', done),
      'interrupted' => f(done >= total ? 'imp_int_full' : 'imp_int_part', done),
      _ => '',
    };
  }

  double get pct {
    final tt = total == 0 ? 1 : total;
    if (state == 'caching') return cached / tt;
    if (state == 'done') return 1;
    return done / tt;
  }

  String reason(BuildContext c, String? r) => switch (r) {
    'tidak ditemukan' => c.t('imp_r_nf'),
    'gagal disimpan' => c.t('imp_r_save'),
    'error saat mencari' => c.t('imp_r_err'),
    _ => r ?? '',
  };

  Widget statusIcon(EvelynColors k) {
    if (state == 'done') {
      return Icon(PhosphorIconsRegular.checkCircle, key: const ValueKey('ok'), color: k.fg, size: 22);
    }
    if (state == 'interrupted') {
      return Icon(PhosphorIconsRegular.info, key: const ValueKey('int'), color: k.sub, size: 22);
    }
    return SizedBox(key: const ValueKey('run'), width: 20, height: 20,
      child: CircularProgressIndicator(strokeWidth: 2.2, color: k.fg));
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final ended = state == 'done' || state == 'interrupted';
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
          Row(children: [
            IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.pop(c)),
          ]),
          Text(c.t('imp_title'), style: serif(34, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(c.t('imp_hint'), style: TextStyle(color: k.sub, height: 1.4)),
          const SizedBox(height: 18),
          Glass(radius: EvelynTheme.rCard, pad: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(controller: ctl, enabled: !busy, keyboardType: TextInputType.url,
              decoration: const InputDecoration(border: InputBorder.none, hintText: 'https://...'))),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: EvelynColors.of(c).fg,
              foregroundColor: EvelynColors.of(c).bg,
              disabledBackgroundColor: EvelynColors.of(c).fg.withOpacity(0.35),
              disabledForegroundColor: EvelynColors.of(c).bg.withOpacity(0.6),
              padding: const EdgeInsets.symmetric(vertical: 16), shape: const StadiumBorder()),
            onPressed: busy ? null : start,
            child: Text(c.t('imp_btn'), style: const TextStyle(fontWeight: FontWeight.w800)))),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 14),
            child: Text(err!, style: const TextStyle(color: Colors.redAccent))),
          if (state != null) Padding(padding: const EdgeInsets.only(top: 24), child: Glass(
            radius: EvelynTheme.rCard, pad: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(name ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                  const SizedBox(width: 10),
                  AnimatedSwitcher(duration: EvelynTheme.fast, switchInCurve: EvelynTheme.ios,
                    child: statusIcon(k)),
                ]),
                const SizedBox(height: 14),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: pct.clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 600), curve: EvelynTheme.ios,
                  builder: (_, v, __) => ClipRRect(borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: v, minHeight: 4,
                      color: k.fg, backgroundColor: k.fg.withOpacity(0.12)))),
                const SizedBox(height: 12),
                Text(label(c), style: TextStyle(color: k.sub, height: 1.4)),
              ]))),
          if (ended && pid != null) Padding(padding: const EdgeInsets.only(top: 12),
            child: SizedBox(width: double.infinity, child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: k.fg, shape: const StadiumBorder(),
                side: BorderSide(color: k.glassBorder), padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: openPl, child: Text(c.t('imp_open'))))),
          if (ended && missing > 0) Padding(padding: const EdgeInsets.only(top: 12), child: Glass(
            radius: EvelynTheme.rCard, pad: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(PhosphorIconsRegular.magnifyingGlass, color: k.sub), const SizedBox(width: 12),
                  Expanded(child: Text(c.t('imp_missing').replaceAll('{n}', '$missing'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                  TextButton(onPressed: toggleMiss, child: Text(c.t(showMiss ? 'imp_hide' : 'imp_show'))),
                ]),
                if (showMiss) ...[
                  if (loadingMiss) const Padding(padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                  if (!loadingMiss && missList.isEmpty) Padding(padding: const EdgeInsets.only(top: 8),
                    child: Text(c.t('imp_nolist'), style: TextStyle(color: k.sub))),
                  for (final m in missList) Padding(padding: const EdgeInsets.only(top: 10), child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m['title']}', maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      Text([if ('${m['artist'] ?? ''}'.isNotEmpty) '${m['artist']}',
                        reason(c, m['reason']?.toString())].join(' · '),
                        style: TextStyle(color: k.sub, fontSize: 12)),
                    ])),
                ],
              ]))),
        ])),
        const MiniPlayer(),
      ])),
    ]));
  }
}
