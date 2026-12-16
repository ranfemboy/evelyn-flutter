import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'shared_page.dart';
import 'anime_pages.dart';
import 'home_widgets.dart';

class DeepLink {
  static const ch = MethodChannel('evelyn/link');
  static final nav = GlobalKey<NavigatorState>();

  static String? codeOf(String raw) {
    final u = Uri.tryParse(raw);
    if (u == null) return null;
    if (u.scheme == 'evelyn' && u.host != 'playlist') return null;
    final seg = u.pathSegments.where((e) => e.isNotEmpty).toList();
    if (seg.isEmpty) return null;
    return RegExp(r'^[a-f0-9]{8}$').hasMatch(seg.first) ? seg.first : null;
  }

  static void _go(void Function() nav2) {
    final n = nav.currentState;
    if (n == null) { WidgetsBinding.instance.addPostFrameCallback((_) { final n2 = nav.currentState; if (n2 != null) nav2(); }); return; }
    nav2();
  }

  static void open(String raw) {
    final u = Uri.tryParse(raw);
    if (u == null) return;
    // Widget anime / notifikasi: evelyn://anime/<slug>?ep=<epSlug>
    if (u.scheme == 'evelyn' && u.host == 'anime') {
      final slug = u.pathSegments.isNotEmpty ? u.pathSegments.first : '';
      if (slug.isEmpty) return;
      _go(() => nav.currentState!.push(fade(AnimeDetailPage(slug: slug,
        openEpSlug: u.queryParameters['ep'] ?? ''))));
      return;
    }
    final code = codeOf(raw);
    if (code == null) return;
    _go(() => nav.currentState!.push(fade(SharedPlaylist(code))));
  }

  /// Tombol widget musik: prev / play / next.
  static void widgetCmd(String cmd) {
    _go(() => MusicWidgetSync.handleCmd(cmd));
  }

  static Future<void> init() async {
    ch.setMethodCallHandler((c) async {
      if (c.method == 'link') open('${c.arguments}');
      if (c.method == 'widget') widgetCmd('${c.arguments}');
    });
    try {
      final v = await ch.invokeMethod<Map>('initial');
      final link = v?['link'] as String?;
      final cmd = v?['cmd'] as String?;
      if (link != null) open(link);
      if (cmd != null && cmd.isNotEmpty) widgetCmd(cmd);
    } catch (_) {}
  }
}
