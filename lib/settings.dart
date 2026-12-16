import 'package:flutter/material.dart';
import 'main.dart';
import 'profile.dart';
import 'island.dart';
import 'theme.dart';
import 'l10n.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'dart:io' show Platform;
import 'qr_scan_page.dart';
import 'widget_settings.dart';
import 'discord_rpc.dart';

class SettingsPage extends StatefulWidget {
  final VoidCallback onLogout;
  const SettingsPage({super.key, required this.onLogout});
  @override State<SettingsPage> createState() => _ST();
}

class _ST extends State<SettingsPage> {
  Map? u;
  bool islandOn = Island.enabled;
  bool? showAct;
  @override void initState() { super.initState(); load(); loadPriv(); }
  Future<void> load() async {
    try { final x = await getJ('/me'); if (mounted) setState(() => u = x); } catch (_) {}
  }

  Future<void> loadPriv() async {
    try { final x = await getJ('/me'); if (mounted && x is Map) setState(() => showAct = x['show_activity'] != false); } catch (_) {}
  }
  Future<void> togglePriv(bool v) async {
    setState(() => showAct = v);
    try { await postJ('/me/privacy', {'show_activity': v}); } catch (_) {}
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
          IconButton(icon: const Icon(PhosphorIconsRegular.arrowLeft), onPressed: () => Navigator.of(x).pop()),
          Text(x.t('profile'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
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
    child: Text(t.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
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
            child: avatar == null ? const Icon(PhosphorIconsRegular.user, color: Colors.white) : null),
          const SizedBox(width: 14),
          Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${u?['display_name'] ?? '...'}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: serif(22, w: FontWeight.w800, color: Colors.white)),
            Text('@${u?['username'] ?? ''}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ])),
          const Icon(PhosphorIconsRegular.caretRight, color: Colors.white70),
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

  Widget seg(BuildContext c, List<(String, bool, VoidCallback)> o) {
    final k = EvelynColors.of(c);
    return Padding(padding: const EdgeInsets.all(10), child: Row(children: [
      for (final e in o) Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: e.$3,
        child: AnimatedContainer(duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 12), alignment: Alignment.center,
          decoration: BoxDecoration(
            color: e.$2 ? k.fg.withOpacity(0.16) : Colors.transparent,
            border: Border.all(color: e.$2 ? k.fg.withOpacity(0.22) : Colors.transparent, width: 0.6),
            borderRadius: BorderRadius.circular(16)),
          child: Text(e.$1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
            color: e.$2 ? k.fg : k.sub))))),
    ]));
  }

  Widget themeRow(BuildContext c) => ValueListenableBuilder<ThemeMode>(valueListenable: ThemeCtl.mode,
    builder: (_, m, __) => seg(c, [
      (c.t('theme_dark'), m == ThemeMode.dark, () => ThemeCtl.set(ThemeMode.dark)),
      (c.t('theme_light'), m == ThemeMode.light, () => ThemeCtl.set(ThemeMode.light)),
      (c.t('follow_system'), m == ThemeMode.system, () => ThemeCtl.set(ThemeMode.system)),
    ]));

  Widget langRow(BuildContext c) => ValueListenableBuilder<String?>(valueListenable: Lang.code,
    builder: (_, v, __) => seg(c, [
      ('Indonesia', v == 'id', () => Lang.set('id')),
      ('English', v == 'en', () => Lang.set('en')),
      (c.t('follow_system'), v == null, () => Lang.set(null)),
    ]));

  Future<void> pickBg() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (x == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final dst = '${dir.path}/bg_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(x.path).copy(dst);
      final old = ThemePrefs.bgPath.value;
      await ThemePrefs.setBg(dst);
      if (old != null) { try { await File(old).delete(); } catch (_) {} }
    } catch (_) {}
  }

  Future<void> clearBg() async {
    final old = ThemePrefs.bgPath.value;
    await ThemePrefs.setBg(null);
    if (old != null) { try { await File(old).delete(); } catch (_) {} }
  }

  Widget themeBox(BuildContext c) {
    final k = EvelynColors.of(c);
    final lbl = TextStyle(color: k.sub, fontSize: 12, fontWeight: FontWeight.w700);
    Widget chip(String t, VoidCallback f, {bool on = false}) => GestureDetector(
      onTap: f,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: k.fg.withOpacity(on ? 0.22 : 0.08), borderRadius: BorderRadius.circular(18)),
        child: Text(t, style: TextStyle(color: k.fg, fontSize: 13))));
    return AnimatedBuilder(
      animation: Listenable.merge([ThemePrefs.bgPath, ThemePrefs.dim, ThemePrefs.glassClear, ThemePrefs.glassBlur]),
      builder: (_, __) => Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(c.t('glass_clear'), style: lbl),
        Slider(value: ThemePrefs.glassClear.value, min: 0.0, max: 1.0,
          activeColor: k.fg, inactiveColor: k.fg.withOpacity(0.2),
          onChanged: (v) => ThemePrefs.setGlassClear(v)),
        Text(c.t('glass_blur'), style: lbl),
        Slider(value: ThemePrefs.glassBlur.value, min: 0.0, max: 40.0,
          activeColor: k.fg, inactiveColor: k.fg.withOpacity(0.2),
          onChanged: (v) => ThemePrefs.setGlassBlur(v)),
        const SizedBox(height: 8),
        Text('Latar', style: lbl),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          chip('Pilih dari galeri', pickBg),
          if (ThemePrefs.bgPath.value != null) chip('Hapus latar', clearBg),
        ]),
        if (ThemePrefs.bgPath.value != null) ...[
          const SizedBox(height: 8),
          Text('Gelap lapisan', style: lbl),
          Slider(value: ThemePrefs.dim.value, min: 0.2, max: 0.9,
            activeColor: k.fg, inactiveColor: k.fg.withOpacity(0.2),
            onChanged: (v) => ThemePrefs.setDim(v)),
        ],
      ])));
  }

  @override
  Widget build(BuildContext c) {
    final sub = EvelynColors.of(c).sub;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 150), children: [
      h1(c.t('settings')),
      profileCard(c),
      section(c, 'Mode'),
      group(c, [
        row(c, appMode.value == 'anime' ? PhosphorIconsRegular.musicNotes : PhosphorIconsRegular.playCircle,
          appMode.value == 'anime' ? 'Kembali ke Musik' : 'Masuk ke Anime',
          onTap: () => switchMode(appMode.value == 'anime' ? 'music' : 'anime'),
          trailing: Icon(PhosphorIconsRegular.caretRight, color: sub)),
      ]),
      section(c, c.t('s_appearance')),
      group(c, [themeRow(c)]),
      section(c, 'Tema'),
      group(c, [themeBox(c)]),
      section(c, c.t('s_language')),
      group(c, [langRow(c)]),
      section(c, 'Privasi'),
      group(c, [
        row(c, PhosphorIconsRegular.eye, 'Tampilkan aktivitas di profil',
          trailing: Switch(value: showAct != false, onChanged: (v) => togglePriv(v))),
      ]),
      section(c, c.t('s_player')),
      group(c, [
        row(c, PhosphorIconsRegular.waveform, c.t('island'), onTap: toggleIsland,
          trailing: Switch(value: islandOn, onChanged: (_) => toggleIsland())),
      ]),
      if (Platform.isAndroid) ...[
        section(c, 'Widget & Notifikasi'),
        group(c, [
          row(c, PhosphorIconsRegular.appWindow, 'Widget Home Screen',
            onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const WidgetSettingsPage())),
            trailing: Icon(PhosphorIconsRegular.caretRight, color: sub)),
        ]),
        section(c, 'QR Login'),
        group(c, [
          row(c, PhosphorIconsRegular.qrCode, 'Scan QR Login (Windows)', onTap: () async {
            final r = await Navigator.of(c).push(MaterialPageRoute(builder: (_) => const QrScanPage()));
            if (r is String && r.isNotEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r), behavior: SnackBarBehavior.floating));
            }
          }),
        ]),
      ],
      if (Platform.isWindows) ...[
        section(c, 'Discord Rich Presence'),
        group(c, [
          row(c, PhosphorIconsRegular.discordLogo, 'Application ID Discord',
            onTap: () async {
              final ctrl = TextEditingController(text: await store.read(key: 'discord_rpc_id') ?? '');
              final ok = await showDialog<bool>(context: c, builder: (d) => AlertDialog(
                title: const Text('Discord Application ID'),
                content: TextField(controller: ctrl,
                  decoration: const InputDecoration(hintText: 'ID dari discord.com/developers/applications')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
                  FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Simpan')),
                ]));
              if (ok == true) {
                await store.write(key: 'discord_rpc_id', value: ctrl.text.trim());
                await DiscordRpc.instance.updateAppId(ctrl.text.trim());
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('RPC diubah — mainkan musik/anime untuk melihat status di Discord'),
                    behavior: SnackBarBehavior.floating));
                }
              }
            },
            trailing: Icon(PhosphorIconsRegular.caretRight, color: sub)),
        ]),
      ],
      section(c, c.t('s_permissions')),
      group(c, [
        row(c, PhosphorIconsRegular.screencast, c.t('overlay'), onTap: () => Island.ask(),
          trailing: Icon(PhosphorIconsRegular.caretRight, color: sub)),
      ]),
      section(c, c.t('s_about')),
      group(c, [
        row(c, PhosphorIconsRegular.info, c.t('version'), trailing: Text('0.1.0', style: TextStyle(color: sub))),
        row(c, PhosphorIconsRegular.shieldCheck, c.t('privacy'), onTap: () => launchUrl(Uri.parse('https://evelynn.biz.id/privacy'), mode: LaunchMode.externalApplication),
          trailing: Icon(PhosphorIconsRegular.caretRight, color: sub)),
        row(c, PhosphorIconsRegular.fileText, c.t('terms'), onTap: () => launchUrl(Uri.parse('https://evelynn.biz.id/terms'), mode: LaunchMode.externalApplication),
          trailing: Icon(PhosphorIconsRegular.caretRight, color: sub)),
      ]),
      section(c, c.t('s_session')),
      group(c, [
        row(c, PhosphorIconsRegular.signOut, c.t('logout'), onTap: widget.onLogout, color: Colors.redAccent),
      ]),
      const SizedBox(height: 16),
    ]);
  }
}
