// QR Login (sisi Android): scan QR dari EVELYN Windows, konfirmasi, approve.
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'main.dart' show apiUrl, hdr;
import 'theme.dart' show EvelynColors;

class QrScanPage extends StatefulWidget {
  const QrScanPage({super.key});
  @override State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  bool busy = false;
  String? err;
  MobileScannerController? ctl;

  @override
  void dispose() { ctl?.dispose(); super.dispose(); }

  Future<void> onDetect(BarcodeCapture cap) async {
    if (busy) return;
    final raw = cap.barcodes.isNotEmpty ? cap.barcodes.first.rawValue : null;
    if (raw == null || raw.length < 16) return;
    busy = true;
    ctl?.stop();
    try {
      // 1) tandai scanned — server balikin nama device
      final r1 = await http.post(Uri.parse('$apiUrl/qr/login/scan'), headers: hdr, body: jsonEncode({'token': raw}));
      final b1 = jsonDecode(r1.body);
      if (b1['ok'] != true) { setState(() => err = b1['error'] ?? 'QR tidak valid / kedaluwarsa'); busy = false; return; }
      if (!mounted) return;
      // 2) dialog konfirmasi (izin eksplisit user)
      final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Confirm Login'),
        content: Text('"${b1['device_name']}" minta akses ke akun EVELYN-mu.\n\nIzinkan login di perangkat itu?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(_, false), child: const Text('Tolak')),
          FilledButton(onPressed: () => Navigator.pop(_, true), child: const Text('Confirm Login')),
        ]));
      if (ok != true) {
        await http.post(Uri.parse('$apiUrl/qr/login/cancel'), headers: hdr, body: jsonEncode({'token': raw}));
        if (mounted) Navigator.pop(context, 'dibatalkan');
        return;
      }
      // 3) approve
      final r2 = await http.post(Uri.parse('$apiUrl/qr/login/approve'), headers: hdr, body: jsonEncode({'token': raw}));
      final b2 = jsonDecode(r2.body);
      if (mounted) Navigator.pop(context, b2['ok'] == true ? 'Login di Windows berhasil!' : (b2['error'] ?? 'gagal'));
    } catch (e) {
      setState(() => err = 'Gagal: $e');
      busy = false;
    }
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return Scaffold(backgroundColor: k.bg, appBar: AppBar(
      backgroundColor: Colors.transparent, title: const Text('Scan QR Login')),
      body: Column(children: [
        Expanded(child: Stack(children: [
          MobileScanner(controller: ctl ??= MobileScannerController(), onDetect: onDetect),
          if (busy) const Center(child: CircularProgressIndicator()),
        ])),
        Padding(padding: const EdgeInsets.all(16), child: Text(
          err ?? 'Arahkan kamera ke QR yang tampil di EVELYN Windows.\nLogin butuh konfirmasimu — tidak otomatis.',
          textAlign: TextAlign.center, style: TextStyle(color: k.sub, fontSize: 13))),
      ]));
  }
}
