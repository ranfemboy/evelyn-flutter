import 'package:flutter/material.dart';
import 'main.dart';
import 'profile.dart';
import 'island.dart';
import 'theme.dart';

class SettingsPage extends StatefulWidget {
  final VoidCallback onLogout;
  const SettingsPage({super.key, required this.onLogout});
  @override State<SettingsPage> createState() => _ST();
}

class _ST extends State<SettingsPage> {
  Map? u;
  bool islandOn = Island.enabled;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final x = await getJ('/me'); if (mounted) setState(() => u = x); } catch (_) {}
  }

  Future<void> toggleIsland() async {
    final v = !islandOn;
    setState(() => islandOn = v);
    await Island.setEnabled(v);
    if (v && !await Island.has()) await Island.ask();
  }

  void openProfile() {
    Navigator.of(context).push(MaterialPageRoute(builder: (x) => Scaffold(body: Stack(children: [
      const Positioned.fill(child: Backdrop()),
      SafeArea(child: Column(children: [
        Row(children: [
          IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(x).pop()),
          const Text('Profil', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ]),
        Expanded(child: ProfilePage(onLogout: () {
          Navigator.of(x).popUntil((r) => r.isFirst);
          widget.onLogout();
        })),
        const MiniPlayer(),
      ])),
    ])))).then((_) => load());
  }

  Widget section(BuildContext c, String t) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10, left: 4),
    child: Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
      letterSpacing: 1.5, color: EvelynColors.of(c).sub)));

  Widget profileCard(BuildContext c) {
    final k = EvelynColors.of(c);
    final banner = u?['banner_url'], avatar = u?['avatar_url'];
    return GestureDetector(onTap: openProfile, child: Container(
      height: 150,
      decoration: BoxDecoration(color: k.glassA, borderRadius: BorderRadius.circular(24),
        border: Border.all(color: k.glassBorder, width: 0.6),
        image: banner != null ? DecorationImage(image: NetworkImage(banner), fit: BoxFit.cover) : null),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withOpacity(0.75)])),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          CircleAvatar(radius: 30, backgroundColor: Colors.white24,
            backgroundImage: avatar != null ? NetworkImage(avatar) : null,
            child: avatar == null ? const Icon(Icons.person, color: Colors.white) : null),
          const SizedBox(width: 14),
          Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${u?['display_name'] ?? '...'}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
            Text('@${u?['username'] ?? ''}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ])),
          const Icon(Icons.chevron_right_rounded, color: Colors.white70),
        ]))));
  }

  Widget group(BuildContext c, List<Widget> rows) {
    final k = EvelynColors.of(c);
    final kids = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) kids.add(Divider(height: 1, thickness: 0.5, color: k.glassBorder));
      kids.add(rows[i]);
    }
    return Glass(radius: 20, pad: EdgeInsets.zero, child: Column(children: kids));
  }

  Widget row(BuildContext c, IconData i, String t, {VoidCallback? onTap, Widget? trailing, Color? color}) =>
    GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(children: [
          Icon(i, size: 22, color: color), const SizedBox(width: 14),
          Expanded(child: Text(t, style: TextStyle(fontWeight: FontWeight.w600, color: color))),
          if (trailing != null) trailing,
        ])));

  Widget themeRow(BuildContext c) {
    final k = EvelynColors.of(c);
    return ValueListenableBuilder<ThemeMode>(valueListenable: ThemeCtl.mode,
      builder: (_, m, __) => Padding(padding: const EdgeInsets.all(10),
        child: Row(children: [
          for (final o in const [ThemeMode.dark, ThemeMode.light, ThemeMode.system])
            Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => ThemeCtl.set(o),
              child: AnimatedContainer(duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: m == o ? k.fg.withOpacity(0.16) : Colors.transparent,
                  border: Border.all(color: m == o ? k.fg.withOpacity(0.22) : Colors.transparent, width: 0.6),
                  borderRadius: BorderRadius.circular(16)),
                child: Text(ThemeCtl.label(o), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                  color: m == o ? k.fg : k.sub))))),
        ])));
  }

  @override
  Widget build(BuildContext c) {
    final sub = EvelynColors.of(c).sub;
    return ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
      h1('Settings'),
      profileCard(c),
      section(c, 'TAMPILAN'),
      group(c, [themeRow(c)]),
      section(c, 'PEMUTAR'),
      group(c, [
        row(c, Icons.graphic_eq_rounded, 'Pil melayang', onTap: toggleIsland,
          trailing: Switch(value: islandOn, onChanged: (_) => toggleIsland())),
      ]),
      section(c, 'IZIN'),
      group(c, [
        row(c, Icons.picture_in_picture_alt_rounded, 'Bar melayang', onTap: () => Island.ask(),
          trailing: Icon(Icons.chevron_right_rounded, color: sub)),
      ]),
      section(c, 'TENTANG'),
      group(c, [
        row(c, Icons.info_outline_rounded, 'Versi', trailing: Text('0.1.0', style: TextStyle(color: sub))),
      ]),
      section(c, 'SESI'),
      group(c, [
        row(c, Icons.logout_rounded, 'Keluar', onTap: widget.onLogout, color: Colors.redAccent),
      ]),
      const SizedBox(height: 16),
    ]);
  }
}
