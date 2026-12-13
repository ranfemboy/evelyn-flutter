import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'shared_page.dart';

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

  static void open(String raw) {
    final code = codeOf(raw);
    if (code == null) return;
    void go() {
      final n = nav.currentState;
      if (n == null) { WidgetsBinding.instance.addPostFrameCallback((_) => go()); return; }
      n.push(fade(SharedPlaylist(code)));
    }
    go();
  }

  static Future<void> init() async {
    ch.setMethodCallHandler((c) async {
      if (c.method == 'link') open('${c.arguments}');
    });
    try {
      final v = await ch.invokeMethod<String>('initial');
      if (v != null) open(v);
    } catch (_) {}
  }
}
