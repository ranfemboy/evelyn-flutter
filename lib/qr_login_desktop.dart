// QR Login (sisi Windows): minta sesi, tampil QR, poll status sampai approved.
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'main.dart' show apiUrl, store, token, Glass;
import 'theme.dart' show EvelynColors, serif;

Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
  final r = await http.post(Uri.parse(apiUrl + path), headers: {'Content-Type': 'application/json'}, body: jsonEncode(body));
  return jsonDecode(r.body) as Map<String, dynamic>;
}

class QrLoginPage extends StatefulWidget {
  const QrLoginPage({super.key});
  @override State<QrLoginPage> createState() => _QrLoginPageState();
}

class _QrLoginPageState extends State<QrLoginPage> {
  String? qrToken;
  String status = 'Membuat sesi...';
  Timer? poll;

  @override
  void initState() { super.initState(); create(); }

  @override
  void dispose() { poll?.cancel(); super.dispose(); }

  Future<void> create() async {
    setState(() => status = 'Membuat sesi...');
    try {
      final r = await _post('/qr/login/create', {'device_name': 'Windows PC'});
      if (!mounted) return;
      if (r['ok'] == true) {
        setState(() { qrToken = r['token'] as String; status = 'Menunggu scan dari EVELYN Android...'; });
        poll?.cancel();
        poll = Timer.periodic(const Duration(seconds: 2), (_) => check());
      } else {
        setState(() => status = 'Gagal membuat sesi: ${r['error']}');
      }
    } catch (e) { if (mounted) setState(() => status = 'Gagal: $e'); }
  }

  Future<void> check() async {
    if (qrToken == null) return;
    try {
      final r = jsonDecode((await http.get(Uri.parse('$apiUrl/qr/login/status?token=$qrToken'))).body) as Map<String, dynamic>;
      if (!mounted) return;
      if (r['status'] == 'scanned') setState(() => status = 'QR discan — tunggu konfirmasi di HP...');
      if (r['status'] == 'approved') {
        poll?.cancel();
        setState(() => status = 'Login berhasil!');
        token = r['access_token'] as String;
        await store.write(key: 'tok', value: token);
        if (mounted) Navigator.of(context).pop(true);
      } else if (r['status'] == 'expired' || r['status'] == 'cancelled') {
        poll?.cancel();
        setState(() => status = 'QR kedaluwarsa / dibatalkan.');
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext c) {
    final k = EvelynColors.of(c);
    return Scaffold(backgroundColor: k.bg,
      body: Center(child: Glass(radius: 28, pad: const EdgeInsets.all(28), child: SizedBox(width: 340, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Login pakai QR', style: serif(18, w: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Buka EVELYN Android → Settings → Scan QR Login',
          textAlign: TextAlign.center, style: TextStyle(color: k.sub, fontSize: 12.5)),
        const SizedBox(height: 18),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: qrToken == null
            ? const SizedBox(width: 180, height: 180, child: Center(child: CircularProgressIndicator()))
            : QrImageView(data: qrToken!, size: 180, backgroundColor: Colors.white)),
        const SizedBox(height: 16),
        Text(status, textAlign: TextAlign.center, style: TextStyle(color: k.sub, fontSize: 13)),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(onPressed: create, child: const Text('Refresh QR')),
          const SizedBox(width: 8),
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Batal')),
        ]),
      ])))));
  }
}
