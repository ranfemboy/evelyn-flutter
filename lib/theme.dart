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
  static const Color accent = Color(0xFFFFA481);
  static const Color onAccent = Color(0xFF1A0B05);
  // Radius konsisten
  static const double rCard = 14, rPill = 999, rSheet = 22;
  // Kurva animasi ala iOS
  static const Curve ios = Curves.easeOutCubic;
  static const Curve spring = Curves.elasticOut;
  static const Duration fast = Duration(milliseconds: 220);
  // Saklar aksen nav: false = putih (hitam putih), true = aksen FFA481
  static const bool navTint = false;
  static Color navActive(Color fg) => navTint ? accent : fg;
  // Token bersama
  static const double sp1 = 4, sp2 = 8, sp3 = 12, sp4 = 16, sp5 = 24;
  static const double rNav = 34, rMini = 26, rCover = 12;
  // Satu material kaca untuk nav, mini player, kartu, sheet
  static BoxDecoration glassDeco(EvelynColors col, double radius) => BoxDecoration(
    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [col.fg.withOpacity(0.16), col.fg.withOpacity(0.06)]),
    border: Border.all(color: col.fg.withOpacity(0.16), width: 0.7),
    borderRadius: BorderRadius.circular(radius));

  // Kalau terasa patah-patah di HP, turunkan ke 0.6 atau 0.4 (1.0 = blur penuh).
  static const double blurScale = 1.0;

  static final ThemeData dark = ThemeData.dark(useMaterial3: true).copyWith(
    scaffoldBackgroundColor: EvelynColors.night.bg,
    colorScheme: const ColorScheme.dark(primary: Color(0xFFFFA481), onPrimary: Color(0xFF1A0B05)),
    extensions: const [EvelynColors.night]);

  static final ThemeData light = ThemeData.light(useMaterial3: true).copyWith(
    scaffoldBackgroundColor: EvelynColors.day.bg,
    colorScheme: const ColorScheme.light(primary: Color(0xFFE8744A), onPrimary: Colors.white),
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

TextStyle serif(double size, {FontWeight w = FontWeight.w700, double? ls, Color? color}) =>
  TextStyle(fontSize: size, fontWeight: w, letterSpacing: ls, color: color, height: 1.15);
