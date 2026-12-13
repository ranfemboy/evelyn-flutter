import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

@immutable
class EvelynColors extends ThemeExtension<EvelynColors> {
  final Color bg, fg, sub, glassA, glassB, glassBorder;
  const EvelynColors({required this.bg, required this.fg, required this.sub,
    required this.glassA, required this.glassB, required this.glassBorder});

  static const night = EvelynColors(
    bg: Color(0xFF121212), fg: Colors.white, sub: Color(0xFF9A9A9A),
    glassA: Color(0x24FFFFFF), glassB: Color(0x0AFFFFFF), glassBorder: Color(0x2EFFFFFF));
  static const day = EvelynColors(
    bg: Color(0xFFF4F4F2), fg: Color(0xFF0A0A0A), sub: Color(0xFF6B6B6B),
    glassA: Color(0x14000000), glassB: Color(0x06000000), glassBorder: Color(0x24000000));

  static EvelynColors of(BuildContext c) => Theme.of(c).extension<EvelynColors>() ?? night;

  @override
  EvelynColors copyWith({Color? bg, Color? fg, Color? sub, Color? glassA, Color? glassB, Color? glassBorder}) =>
    EvelynColors(bg: bg ?? this.bg, fg: fg ?? this.fg, sub: sub ?? this.sub,
      glassA: glassA ?? this.glassA, glassB: glassB ?? this.glassB,
      glassBorder: glassBorder ?? this.glassBorder);

  @override
  EvelynColors lerp(ThemeExtension<EvelynColors>? o, double t) {
    if (o is! EvelynColors) return this;
    return EvelynColors(
      bg: Color.lerp(bg, o.bg, t)!, fg: Color.lerp(fg, o.fg, t)!, sub: Color.lerp(sub, o.sub, t)!,
      glassA: Color.lerp(glassA, o.glassA, t)!, glassB: Color.lerp(glassB, o.glassB, t)!,
      glassBorder: Color.lerp(glassBorder, o.glassBorder, t)!);
  }
}

class EvelynTheme {
  // Aksen utama EVELYN (pengganti hijau Spotify)
  static const Color accent = Color(0xFFFFFFFF);
  static const Color onAccent = Color(0xFF000000);
  // Radius konsisten
  static const double rCard = 14, rPill = 999, rSheet = 22;
  // Kurva animasi ala iOS
  static const Curve ios = Curves.easeOutCubic;
  static const Curve spring = Curves.elasticOut;
  static const Duration fast = Duration(milliseconds: 220);
  // Saklar aksen nav: false = putih (hitam putih), true = aksen FFA481
  static const bool navTint = false;
  static Color navActive(Color fg) => ThemePrefs.accentOn.value ? ThemePrefs.accent.value : fg;
  // Token bersama
  static const double sp1 = 4, sp2 = 8, sp3 = 12, sp4 = 16, sp5 = 24;
  static const double rNav = 34, rMini = 26, rCover = 12;
  // Satu material kaca untuk nav, mini player, kartu, sheet
  static BoxDecoration glassDeco(EvelynColors col, double radius) => BoxDecoration(
    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [col.fg.withOpacity((0.16 * 1.4 * (1 - ThemePrefs.glassClear.value)).clamp(0.0, 1.0).toDouble()), col.fg.withOpacity((0.06 * 1.4 * (1 - ThemePrefs.glassClear.value)).clamp(0.0, 1.0).toDouble())]),
    border: Border.all(color: col.fg.withOpacity(0.16), width: 0.7),
    borderRadius: BorderRadius.circular(radius));

  // Kalau terasa patah-patah di HP, turunkan ke 0.6 atau 0.4 (1.0 = blur penuh).
  static const double blurScale = 1.0;

  static final ThemeData dark = ThemeData.dark(useMaterial3: true).copyWith(
    scaffoldBackgroundColor: EvelynColors.night.bg,
    colorScheme: const ColorScheme.dark(primary: Color(0xFFFFFFFF), onPrimary: Color(0xFF000000)),
    extensions: const [EvelynColors.night]);

  static final ThemeData light = ThemeData.light(useMaterial3: true).copyWith(
    scaffoldBackgroundColor: EvelynColors.day.bg,
    colorScheme: const ColorScheme.light(primary: Color(0xFF0A0A0A), onPrimary: Colors.white),
    extensions: const [EvelynColors.day]);
}

class ThemeCtl {
  static const _s = FlutterSecureStorage();
  static final mode = ValueNotifier<ThemeMode>(ThemeMode.dark);

  static Future<void> load() async {
    try {
      final v = await _s.read(key: 'theme');
      mode.value = v == 'light' ? ThemeMode.light : v == 'system' ? ThemeMode.system : ThemeMode.dark;
    } catch (_) {}
  }

  static Future<void> set(ThemeMode n) async {
    mode.value = n;
    try { await _s.write(key: 'theme', value: n.name); } catch (_) {}
  }

  static Future<void> cycle() async {
    final n = mode.value == ThemeMode.dark ? ThemeMode.light
      : mode.value == ThemeMode.light ? ThemeMode.system : ThemeMode.dark;
    mode.value = n;
    try { await _s.write(key: 'theme', value: n.name); } catch (_) {}
  }

  static String label(ThemeMode m) =>
    m == ThemeMode.dark ? 'Malam' : m == ThemeMode.light ? 'Putih' : 'Ikuti sistem';
}

class ThemePrefs {
  static const _s = FlutterSecureStorage();
  static final accent = ValueNotifier<Color>(EvelynTheme.accent);
  static final accentOn = ValueNotifier<bool>(false);
  static final template = ValueNotifier<String>('mono');
  static final bgPath = ValueNotifier<String?>(null);
  static final dim = ValueNotifier<double>(0.55);
  static final glassClear = ValueNotifier<double>(0.7);
  static final glassBlur = ValueNotifier<double>(14.0);

  // [aksen, atas, bawah]
  static const Map<String, List<Color>> templates = {
    'mono': [Color(0xFFFFFFFF), Color(0xFF1C1C1C), Color(0xFF000000)],
  };
  static const Map<String, String> names = {
    'mono': 'Hitam putih', 'sunset': 'Senja', 'ocean': 'Laut', 'mint': 'Mint', 'violet': 'Ungu',
  };
  static const List<Color> swatches = [
    Color(0xFFFFFFFF),
  ];
  static List<Color> get tpl => templates[template.value] ?? templates['mono']!;

  static Future<void> _w(String k, String v) async {
    try { await _s.write(key: k, value: v); } catch (_) {}
  }

  static Future<void> load() async {
    try {
      final t = await _s.read(key: 'tp_tpl');
      if (t != null && templates.containsKey(t)) template.value = t;
      final a = await _s.read(key: 'tp_acc');
      accent.value = tpl[0];
      accentOn.value = false;
      final p = await _s.read(key: 'tp_bg');
      bgPath.value = (p == null || p.isEmpty) ? null : p;
      final gc = await _s.read(key: 'tp_clr');
      if (gc != null) glassClear.value = (double.tryParse(gc) ?? 0.7).clamp(0.0, 1.0).toDouble();
      final gb = await _s.read(key: 'tp_blr');
      if (gb != null) glassBlur.value = (double.tryParse(gb) ?? 14.0).clamp(0.0, 40.0).toDouble();
      final d = await _s.read(key: 'tp_dim');
      if (d != null) dim.value = (double.tryParse(d) ?? 0.55).clamp(0.2, 0.9).toDouble();
    } catch (_) {}
  }

  static Future<void> setTemplate(String id) async {
    if (!templates.containsKey(id)) return;
    template.value = id;
    accent.value = templates[id]![0];
    await _w('tp_tpl', id);
    await _w('tp_acc', accent.value.value.toString());
  }

  static Future<void> setAccent(Color c) async {
    accent.value = c;
    await _w('tp_acc', c.value.toString());
  }

  static Future<void> setAccentOn(bool v) async {
    accentOn.value = v;
    await _w('tp_on', v ? '1' : '0');
  }

  static Future<void> setBg(String? p) async {
    bgPath.value = p;
    await _w('tp_bg', p ?? '');
  }

  static Future<void> setGlassClear(double v) async {
    glassClear.value = v.clamp(0.0, 1.0).toDouble();
    await _w('tp_clr', glassClear.value.toString());
  }

  static Future<void> setGlassBlur(double v) async {
    glassBlur.value = v.clamp(0.0, 40.0).toDouble();
    await _w('tp_blr', glassBlur.value.toString());
  }

  static Future<void> setDim(double v) async {
    dim.value = v.clamp(0.2, 0.9).toDouble();
    await _w('tp_dim', dim.value.toString());
  }
}

TextStyle serif(double size, {FontWeight w = FontWeight.w700, double? ls, Color? color}) =>
  TextStyle(fontSize: size, fontWeight: w, letterSpacing: ls, color: color, height: 1.15);
