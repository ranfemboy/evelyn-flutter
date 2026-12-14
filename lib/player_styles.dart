import 'package:flutter/material.dart';
import 'main.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

const kStyleNames = ['Klasik', 'Piringan', 'Equalizer'];
const _kStyleIcons = [
  PhosphorIconsRegular.rows, PhosphorIconsRegular.vinylRecord,
  PhosphorIconsRegular.equalizer,
];

final playerStyle = ValueNotifier<int>(0);
bool _styleLoaded = false;

Future<void> loadPlayerStyle() async {
  if (_styleLoaded) return;
  _styleLoaded = true;
  try {
    final v = await store.read(key: 'player_style');
    final n = int.tryParse(v ?? '');
    if (n != null && n >= 0 && n < kStyleNames.length) playerStyle.value = n;
  } catch (_) {}
}

Future<void> savePlayerStyle(int i) async {
  playerStyle.value = i;
  try { await store.write(key: 'player_style', value: '$i'); } catch (_) {}
}

class StylePill extends StatefulWidget {
  const StylePill({super.key});
  @override
  State<StylePill> createState() => _SP();
}

class _SP extends State<StylePill> {
  @override
  void initState() {
    super.initState();
    loadPlayerStyle();
  }

  @override
  Widget build(BuildContext c) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => showStyleSheet(c),
    onVerticalDragEnd: (d) {
      if ((d.primaryVelocity ?? 0) < -150) showStyleSheet(c);
    },
    child: Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Container(
        height: 56,
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(28)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(width: 36, height: 4,
            decoration: BoxDecoration(color: Colors.white54,
              borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 6),
          ValueListenableBuilder<int>(
            valueListenable: playerStyle,
            builder: (_, v, __) => Text(kStyleNames[v],
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                letterSpacing: 1.5, color: Colors.white70))),
        ]))));
}

Future<void> showStyleSheet(BuildContext c) => showModalBottomSheet(
  context: c,
  backgroundColor: Colors.transparent,
  isScrollControlled: true,
  builder: (_) => const _StyleSheet());

class _StyleSheet extends StatefulWidget {
  const _StyleSheet();
  @override
  State<_StyleSheet> createState() => _SS();
}

class _SS extends State<_StyleSheet> {
  late final PageController pc =
      PageController(viewportFraction: 0.62, initialPage: playerStyle.value);
  int sel = playerStyle.value;

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  Widget _card(int i) {
    final on = i == sel;
    return GestureDetector(
      onTap: () => pc.animateToPage(i,
        duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero : const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: EdgeInsets.symmetric(horizontal: 8, vertical: on ? 8 : 28),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF3A3A3A), Color(0xFF0A0A0A)]),
          border: Border.all(color: Colors.white.withOpacity(on ? 0.7 : 0.15),
            width: on ? 1.5 : 1)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(_kStyleIcons[i], size: 64, color: Colors.white),
          const SizedBox(height: 14),
          Text(kStyleNames[i], style: const TextStyle(fontSize: 18,
            fontWeight: FontWeight.w800, color: Colors.white)),
        ])));
  }

  @override
  Widget build(BuildContext c) {
    return Container(
      height: MediaQuery.of(c).size.height * 0.6,
      decoration: const BoxDecoration(color: Color(0xFF111111),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: SafeArea(child: Column(children: [
        const SizedBox(height: 12),
        Container(width: 40, height: 4,
          decoration: BoxDecoration(color: Colors.white24,
            borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        const Text('Gaya', style: TextStyle(fontSize: 20,
          fontWeight: FontWeight.w800, color: Colors.white)),
        const SizedBox(height: 4),
        Text(kStyleNames[sel], style: const TextStyle(fontSize: 13, color: Colors.white60)),
        Expanded(child: PageView.builder(
          controller: pc,
          itemCount: kStyleNames.length,
          onPageChanged: (i) => setState(() => sel = i),
          itemBuilder: (_, i) => _card(i))),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < kStyleNames.length; i++)
            Container(width: 7, height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(shape: BoxShape.circle,
                color: i == sel ? Colors.white : Colors.white24)),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: GestureDetector(
            onTap: () { savePlayerStyle(sel); Navigator.pop(c); },
            child: Container(
              height: 52, alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white,
                borderRadius: BorderRadius.circular(26)),
              child: const Text('Set', style: TextStyle(fontSize: 16,
                fontWeight: FontWeight.w800, color: Colors.black))))),
      ])));
  }
}
