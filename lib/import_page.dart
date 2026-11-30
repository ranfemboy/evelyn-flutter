import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart';
import 'theme.dart';
import 'l10n.dart';

class ImportPage extends StatefulWidget {
  const ImportPage({super.key});
  @override State<ImportPage> createState() => _IP();
}
class _IP extends State<ImportPage> {
  final ctl = TextEditingController();
  String? err, name, state, pid;
  int total = 0, done = 0, cached = 0, missing = 0, fails = 0;
  bool busy = false, showMiss = false, loadingMiss = false;
  List<Map> missList = [];
  Timer? t;

  @override void dispose() { t?.cancel(); ctl.dispose(); super.dispose(); }

  int _n(dynamic v) => v is num ? v.toInt() : 0;

  Future<void> start() async {
    final url = ctl.text.trim();
    if (url.isEmpty) return;
    t?.cancel();
    setState(() { busy = true; err = null; name = null; state = 'matching'; pid = null;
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
      if (st == 'done' || st == 'interrupted') { t?.cancel(); setState(() => busy = false); }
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

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final ended = state == 'done' || state == 'interrupted';
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
          Row(children: [
            IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.pop(c)),
          ]),
          Text(c.t('imp_title'), style: serif(34, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(c.t('imp_hint'), style: TextStyle(color: k.sub, height: 1.4)),
          const SizedBox(height: 18),
          Glass(radius: 16, pad: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(controller: ctl, enabled: !busy, keyboardType: TextInputType.url,
              decoration: const InputDecoration(border: InputBorder.none, hintText: 'https://...'))),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: k.fg, foregroundColor: k.bg,
              padding: const EdgeInsets.symmetric(vertical: 16), shape: const StadiumBorder()),
            onPressed: busy ? null : start, child: Text(c.t('imp_btn'))),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 14),
            child: Text(err!, style: const TextStyle(color: Colors.redAccent))),
          if (state != null) Padding(padding: const EdgeInsets.only(top: 24), child: Glass(
            radius: 18, pad: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: pct, minHeight: 6, borderRadius: BorderRadius.circular(6),
                  color: k.fg, backgroundColor: k.fg.withOpacity(0.12)),
                const SizedBox(height: 12),
                Text(label(c), style: TextStyle(color: k.sub, height: 1.4)),
              ]))),
          if (ended && missing > 0) Padding(padding: const EdgeInsets.only(top: 12), child: Glass(
            radius: 18, pad: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.search_off_rounded, color: k.sub), const SizedBox(width: 12),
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
