import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart';
import 'theme.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

String _jakartaDay([DateTime? t]) {
  final d = (t ?? DateTime.now()).toUtc().add(const Duration(hours: 7));
  final m = d.month.toString().padLeft(2, '0');
  final dd = d.day.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-$m-$dd';
}

int _n(dynamic v) => v is num ? v.toInt() : 0;

class StreakTracker with WidgetsBindingObserver {
  static final StreakTracker i = StreakTracker._();
  StreakTracker._();

  static const _kLocal = 'streak_local';
  static const _kPend = 'streak_pending';

  bool _started = false;
  bool _sending = false;
  Duration? _lastPos;
  double _acc = 0;
  int _sinceSave = 0;
  int pending = 0;
  Map<String, int> local = {};
  final ValueNotifier<int> todaySeconds = ValueNotifier<int>(0);

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      final raw = await store.read(key: _kLocal);
      if (raw != null) {
        final m = jsonDecode(raw) as Map;
        local = m.map((k, v) => MapEntry('$k', _n(v)));
      }
      pending = int.tryParse(await store.read(key: _kPend) ?? '') ?? 0;
    } catch (_) {}
    todaySeconds.value = local[_jakartaDay()] ?? 0;
    WidgetsBinding.instance.addObserver(this);
    player.positionStream.listen(_onPos);
    player.playingStream.listen((p) {
      _lastPos = null;
      if (!p) flush();
    });
    if (pending > 0) flush();
  }

  void _onPos(Duration p) {
    final last = _lastPos;
    _lastPos = p;
    if (!player.playing || last == null) return;
    final d = (p - last).inMilliseconds / 1000.0;
    if (d <= 0 || d > 1.5) return;
    _acc += d;
    while (_acc >= 1) {
      _acc -= 1;
      _addSecond();
    }
  }

  void _addSecond() {
    final day = _jakartaDay();
    local[day] = (local[day] ?? 0) + 1;
    pending++;
    todaySeconds.value = local[_jakartaDay()] ?? 0;
    _sinceSave++;
    if (_sinceSave >= 15) {
      _sinceSave = 0;
      _save();
    }
    if (pending >= 100) flush();
  }

  Future<void> _save() async {
    try {
      if (local.length > 70) {
        final keys = local.keys.toList()..sort();
        for (final k in keys.take(local.length - 70)) {
          local.remove(k);
        }
      }
      await store.write(key: _kLocal, value: jsonEncode(local));
      await store.write(key: _kPend, value: '$pending');
    } catch (_) {}
  }

  Future<void> flush() async {
    if (_sending || pending <= 0) return;
    _sending = true;
    final n = pending > 110 ? 110 : pending;
    try {
      final r = await http.post(Uri.parse('$apiUrl/streak/ping'),
          headers: hdr, body: jsonEncode({'seconds': n}));
      if (r.statusCode == 200) pending -= n;
    } catch (_) {}
    _sending = false;
    await _save();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _save();
      flush();
    }
  }
}

const _bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli',
  'Agustus', 'September', 'Oktober', 'November', 'Desember'];
const _hari = ['S', 'S', 'R', 'K', 'J', 'S', 'M'];
const _miles = [3, 7, 14, 30];
const _orange = Color(0xFFFF7A1A);

class StreakPage extends StatefulWidget {
  const StreakPage({super.key});
  @override
  State<StreakPage> createState() => _StreakPageState();
}

class _StreakPageState extends State<StreakPage> with SingleTickerProviderStateMixin {
  late final AnimationController ac =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  Map? d;
  bool loading = true;
  bool err = false;

  @override
  void initState() {
    super.initState();
    StreakTracker.i.start();
    StreakTracker.i.todaySeconds.addListener(_r);
    load();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      ac.stop();
    } else if (!ac.isAnimating) {
      ac.repeat();
    }
  }

  @override
  void dispose() {
    StreakTracker.i.todaySeconds.removeListener(_r);
    ac.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; err = false; });
    try {
      await StreakTracker.i.flush();
      final x = await getJ('/streak');
      if (mounted) setState(() { d = Map.from(x as Map); loading = false; });
    } catch (_) {
      if (mounted) setState(() { loading = false; err = true; });
    }
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    final m = d;
    final g0 = m == null ? 600 : _n(m['goal']);
    final g = g0 <= 0 ? 600 : g0;
    final tsLocal = StreakTracker.i.todaySeconds.value;
    final tsServer = m == null ? 0 : _n(m['today_seconds']);
    final ts = tsLocal > tsServer ? tsLocal : tsServer;
    final localDone = ts >= g;
    final bump = (localDone && tsServer < g) ? 1 : 0;
    final cur = (m == null ? 0 : _n(m['current'])) + bump;
    final l0 = m == null ? 0 : _n(m['longest']);
    final longest = l0 > cur ? l0 : cur;
    final total = (m == null ? 0 : _n(m['total_days'])) + bump;
    final active = m != null && m['active'] == true;
    final sec = (ts % 60).toString().padLeft(2, '0');

    Widget body;
    if (loading && m == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = RefreshIndicator(
        onRefresh: load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          if (err)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: k.sub.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(child: Text('Gagal memuat data streak.', style: TextStyle(color: k.fg))),
                TextButton(onPressed: load, child: const Text('Coba lagi')),
              ]),
            ),
          Center(
            child: SizedBox(
              width: 120,
              height: 150,
              child: AnimatedBuilder(
                animation: ac,
                builder: (_, __) =>
                    CustomPaint(painter: _FlamePainter(ac.value, localDone)),
              ),
            ),
          ),
          Center(
            child: Text('$cur',
                style: TextStyle(fontSize: 64, fontWeight: FontWeight.w800, color: k.fg)),
          ),
          Center(child: Text('hari berturut-turut', style: TextStyle(color: k.sub, fontSize: 14))),
          const SizedBox(height: 12),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: active ? _orange.withOpacity(0.2) : k.sub.withOpacity(0.14),
              ),
              child: Text(active ? 'Streak aktif' : 'Belum aktif',
                  style: TextStyle(
                      color: active ? _orange : k.sub,
                      fontWeight: FontWeight.w700,
                      fontSize: 12)),
            ),
          ),
          if (_miles.contains(cur) && localDone) ...[
            const SizedBox(height: 16),
            AnimatedBuilder(
              animation: ac,
              builder: (_, __) {
                final glow = 8 + 14 * math.sin(ac.value * 2 * math.pi).abs();
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _orange.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _orange.withOpacity(0.6)),
                    boxShadow: [BoxShadow(color: _orange.withOpacity(0.35), blurRadius: glow)],
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(PhosphorIconsRegular.crown, color: _orange),
                    const SizedBox(width: 8),
                    Text('Milestone $cur hari tercapai',
                        style: TextStyle(color: k.fg, fontWeight: FontWeight.w700)),
                  ]),
                );
              },
            ),
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: k.sub.withOpacity(0.1), borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Hari ini', style: TextStyle(color: k.fg, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${ts ~/ 60}:$sec / ${g ~/ 60}:00',
                    style: TextStyle(color: k.sub, fontSize: 12)),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (ts / g).clamp(0.0, 1.0).toDouble(),
                  minHeight: 8,
                  color: _orange,
                  backgroundColor: k.sub.withOpacity(0.2),
                ),
              ),
              const SizedBox(height: 8),
              Text(localDone ? 'Target hari ini selesai' : 'Dengarkan 10 menit untuk menyalakan api',
                  style: TextStyle(color: k.sub, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final n in _miles)
              Column(children: [
                Icon(longest >= n ? PhosphorIconsRegular.checkCircle : PhosphorIconsRegular.circle,
                    color: longest >= n ? _orange : k.sub, size: 22),
                const SizedBox(height: 4),
                Text('$n hari', style: TextStyle(color: k.sub, fontSize: 11)),
              ]),
          ]),
          const SizedBox(height: 20),
          _calendar(k, m, g, localDone),
          const SizedBox(height: 16),
          Row(children: [
            _stat(k, 'Terpanjang', '$longest hari'),
            const SizedBox(width: 12),
            _stat(k, 'Total hari', '$total'),
          ]),
        ]),
      );
    }
    return Scaffold(
      backgroundColor: k.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: k.fg,
        title: const Text('Streak'),
      ),
      body: body,
    );
  }

  Widget _stat(dynamic k, String label, String val) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: k.sub.withOpacity(0.1), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: k.sub, fontSize: 12)),
          const SizedBox(height: 4),
          Text(val, style: TextStyle(color: k.fg, fontSize: 20, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }

  Widget _calendar(dynamic k, Map? m, int g, bool localDone) {
    final t = DateTime.tryParse('${m == null ? '' : m['today']}') ?? DateTime.now();
    final hist = <String, int>{};
    if (m != null && m['history'] is List) {
      for (final r in (m['history'] as List)) {
        if (r is Map) hist['${r['day']}'] = _n(r['seconds']);
      }
    }
    final first = DateTime(t.year, t.month, 1);
    final days = DateTime(t.year, t.month + 1, 0).day;
    final lead = first.weekday - 1;
    final cells = <Widget>[
      for (int i = 0; i < lead; i++) const SizedBox.shrink(),
      for (int day = 1; day <= days; day++) _cell(k, t, hist, g, localDone, day),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: k.sub.withOpacity(0.1), borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Text('${_bulan[t.month - 1]} ${t.year}',
            style: TextStyle(color: k.fg, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(children: [
          for (final h in _hari)
            Expanded(
              child: Center(child: Text(h, style: TextStyle(color: k.sub, fontSize: 11))),
            ),
        ]),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: cells,
        ),
      ]),
    );
  }

  Widget _cell(dynamic k, DateTime t, Map<String, int> hist, int g, bool localDone, int day) {
    final mm = t.month.toString().padLeft(2, '0');
    final ds = '${t.year.toString().padLeft(4, '0')}-$mm-${day.toString().padLeft(2, '0')}';
    final isToday = day == t.day;
    final done = (hist[ds] ?? 0) >= g || (isToday && localDone);
    final future = day > t.day;
    return Container(
      margin: const EdgeInsets.all(3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? _orange : Colors.transparent,
        border: isToday ? Border.all(color: _orange, width: 2) : null,
      ),
      child: Text('$day',
          style: TextStyle(
              fontSize: 12,
              fontWeight: done ? FontWeight.w700 : FontWeight.w400,
              color: done ? Colors.white : (future ? k.sub.withOpacity(0.4) : k.fg))),
    );
  }
}

class _FlamePainter extends CustomPainter {
  final double t;
  final bool lit;
  _FlamePainter(this.t, this.lit);

  Path _path(Size s) {
    final w = s.width;
    final h = s.height;
    final sway = math.sin(t * 2 * math.pi) * w * 0.05;
    final tipX = w * 0.5 + sway;
    final tipY = h * 0.03 + math.sin(t * 4 * math.pi) * h * 0.02;
    final p = Path();
    p.moveTo(w * 0.5, h * 0.98);
    p.cubicTo(w * 0.05, h * 0.95, w * 0.05, h * 0.55, w * 0.34, h * 0.40);
    p.cubicTo(w * 0.38, h * 0.32, w * 0.42 + sway, h * 0.22, tipX, tipY);
    p.cubicTo(w * 0.58 + sway, h * 0.22, w * 0.62, h * 0.32, w * 0.66, h * 0.40);
    p.cubicTo(w * 0.95, h * 0.55, w * 0.95, h * 0.95, w * 0.5, h * 0.98);
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size s) {
    final outer = _path(s);
    final rect = Offset.zero & s;
    if (lit) {
      canvas.drawPath(
          outer,
          Paint()
            ..color = const Color(0xFFFF7A1A).withOpacity(0.45)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16));
    }
    canvas.drawPath(
        outer,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: lit
                ? const [Color(0xFFFFB02E), Color(0xFFFF4A1F)]
                : [const Color(0xFF8A8A93).withOpacity(0.55), const Color(0xFF5A5A63).withOpacity(0.55)],
          ).createShader(rect));
    canvas.save();
    canvas.translate(s.width * 0.5, s.height * 0.98);
    canvas.scale(0.55);
    canvas.translate(-s.width * 0.5, -s.height * 0.98);
    canvas.drawPath(
        _path(s),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: lit
                ? const [Color(0xFFFFF3B0), Color(0xFFFFC93C)]
                : [const Color(0xFFB0B0B8).withOpacity(0.45), const Color(0xFF8A8A93).withOpacity(0.45)],
          ).createShader(rect));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlamePainter old) => old.t != t || old.lit != lit;
}
