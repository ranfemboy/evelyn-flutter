import 'package:flutter/material.dart';
import 'main.dart';
import 'profile.dart';
import 'island.dart';
import 'theme.dart';

class SettingsPage extends StatelessWidget {
  final VoidCallback onLogout;
  const SettingsPage({super.key, required this.onLogout});

  Widget tile(BuildContext c, IconData i, String t, VoidCallback f, {String? trailing}) =>
    GestureDetector(behavior: HitTestBehavior.opaque, onTap: f,
      child: Padding(padding: const EdgeInsets.only(bottom: 10),
        child: Glass(radius: 16, pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(children: [
            Icon(i, size: 22), const SizedBox(width: 14),
            Expanded(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600))),
            if (trailing != null) Text(trailing, style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 13)),
          ]))));

  Widget section(BuildContext c, String t) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
      letterSpacing: 1.5, color: EvelynColors.of(c).sub)));

  @override
  Widget build(BuildContext c) => ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
    h1('Settings'),
    section(c, 'AKUN'),
    tile(c, Icons.person_rounded, 'Profil', () => openPage(c, 'Profil', ProfilePage(onLogout: () {
      Navigator.of(c).popUntil((r) => r.isFirst);
      onLogout();
    }))),
    section(c, 'TAMPILAN'),
    ValueListenableBuilder<ThemeMode>(valueListenable: ThemeCtl.mode,
      builder: (_, m, __) => tile(c, Icons.contrast_rounded, 'Tema', ThemeCtl.cycle, trailing: ThemeCtl.label(m))),
    section(c, 'IZIN'),
    tile(c, Icons.picture_in_picture_alt_rounded, 'Bar melayang', () => Island.ask()),
    section(c, 'SESI'),
    tile(c, Icons.logout_rounded, 'Keluar', onLogout),
    const SizedBox(height: 12),
  ]);
}
