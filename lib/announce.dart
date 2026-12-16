// Announcement banner: ambil update terbaru dari API (/announce/latest),
// tampil di atas home, bisa ditutup dengan X. Dismiss disimpan per-announcement id,
// jadi kalau ada update baru (commit baru), banner muncul lagi.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'main.dart' show getJ;
import 'theme.dart' show EvelynColors, EvelynTheme;

const store = FlutterSecureStorage();
const annKey = 'announce_dismissed';

Future<Map?> loadAnnouncement() async {
  try {
    final r = await getJ('/announce/latest');
    if (r is Map && r['ok'] == true && r['announcement'] != null) {
      final a = Map<String, dynamic>.from(r['announcement'] as Map);
      final dismissed = await store.read(key: annKey);
      if (dismissed == a['id']) return null; // sudah ditutup user
      return a;
    }
  } catch (_) {}
  return null;
}

Future<void> dismissAnnouncement(Map a) async {
  try { await store.write(key: annKey, value: '${a['id']}'); } catch (_) {}
}

class AnnouncementBanner extends StatefulWidget {
  const AnnouncementBanner({super.key});
  @override State<AnnouncementBanner> createState() => _AnnouncementBannerState();
}

class _AnnouncementBannerState extends State<AnnouncementBanner> {
  Map? _a;
  bool _gone = false;

  @override void initState() {
    super.initState();
    loadAnnouncement().then((a) { if (mounted) setState(() => _a = a); });
  }

  void _close() {
    final a = _a;
    setState(() => _gone = true);
    if (a != null) dismissAnnouncement(a);
  }

  @override Widget build(BuildContext c) {
    final a = _a;
    if (a == null || _gone) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: EvelynColors.of(c).fg.withOpacity(0.10),
        borderRadius: BorderRadius.circular(EvelynTheme.rCard),
        border: Border.all(color: EvelynColors.of(c).fg.withOpacity(0.25))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(PhosphorIconsRegular.bellRinging, size: 22, color: EvelynColors.of(c).fg),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${a['title'] ?? 'Update Baru!'}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text('${a['body'] ?? ''}',
            maxLines: 3, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: EvelynColors.of(c).sub, fontSize: 12, height: 1.35)),
        ])),
        IconButton(icon: Icon(PhosphorIconsRegular.x, size: 20, color: EvelynColors.of(c).sub),
          tooltip: 'Tutup', onPressed: _close),
      ]));
  }
}
