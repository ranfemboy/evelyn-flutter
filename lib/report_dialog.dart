// Dialog "Laporkan" bersama (pesan global/private & profil pengguna).
// Alasan harus cocok dengan whitelist server (global.js REASONS).
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart' show apiUrl;

const List<(String, String)> kReportReasons = [
  ('Spam', 'spam'),
  ('Pelecehan', 'pelecehan'),
  ('Konten tidak pantas', 'konten tidak pantas'),
  ('Lainnya', 'lainnya'),
];

/// [space]: 'global' | 'private' | 'profile'
Future<void> showReportDialog(BuildContext c, {
  required Map<String, String> auth,
  required String title,
  required String userId,
  required String space,
  String? threadId,
  String? messageId,
  Future<void> Function(String msg)? onDone,
}) async {
  String reason = 'spam';
  final noteCtrl = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: c, isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: Container(decoration: const BoxDecoration(
        color: Color(0xFF161616), borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Laporkan', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(title, style: const TextStyle(color: Colors.white54, fontSize: 13)),
          const SizedBox(height: 12),
          for (final r in kReportReasons) RadioListTile<String>(
            value: r.$2, groupValue: reason,
            activeColor: Colors.white,
            onChanged: (v) => setS(() => reason = v ?? 'spam'),
            title: Text(r.$1, style: const TextStyle(fontSize: 14.5)),
            contentPadding: EdgeInsets.zero, dense: true),
          TextField(controller: noteCtrl, maxLines: 2, maxLength: 500,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(hintText: 'Catatan (opsional)', hintStyle: const TextStyle(color: Colors.white38),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white24)),
              isDense: true)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kirim laporan', style: TextStyle(fontWeight: FontWeight.w800)))),
          ]),
        ])),
    )),
  );
  final note = noteCtrl.text.trim();
  noteCtrl.dispose();
  if (ok != true) return;
  try {
    final r = await http.post(Uri.parse('$apiUrl/chat/report'), headers: auth,
      body: jsonEncode({'user_id': userId, 'space': space,
        if (threadId != null) 'thread_id': threadId,
        if (messageId != null) 'message_id': messageId,
        'reason': reason, if (note.isNotEmpty) 'note': note}));
    final m = r.statusCode == 200 ? 'Laporan terkirim' : 'Gagal mengirim laporan (${r.statusCode})';
    if (onDone != null) await onDone(m);
  } catch (_) {
    if (onDone != null) await onDone('Gagal mengirim laporan');
  }
}
