import 'package:flutter/material.dart';
import 'playlists.dart' show coverBox;
import 'package:phosphor_flutter/phosphor_flutter.dart';

Future<List<Map>?> pickPosterSongs(BuildContext c, List songs) {
  final chosen = <int>[];
  return showModalBottomSheet<List<Map>>(
    context: c,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF14141A),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (d) => StatefulBuilder(
      builder: (ctx, setS) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.75,
          child: Column(children: [
            const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Pilih lagu poster (maks 4)',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)))),
            Expanded(
              child: ListView.builder(
                itemCount: songs.length,
                itemBuilder: (_, i) {
                  final s = songs[i] as Map;
                  final n = chosen.indexOf(i);
                  return ListTile(
                    leading: coverBox(s['thumbnail'], 44),
                    title: Text('${s['title']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${s['artist'] ?? ''}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: n >= 0
                        ? CircleAvatar(
                            radius: 13,
                            backgroundColor: Colors.white,
                            child: Text('${n + 1}',
                                style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800)))
                        : const Icon(PhosphorIconsRegular.circle,
                            color: Colors.white38),
                    onTap: () => setS(() {
                      if (n >= 0) {
                        chosen.removeAt(n);
                      } else if (chosen.length < 4) {
                        chosen.add(i);
                      }
                    }),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: chosen.isEmpty
                      ? null
                      : () => Navigator.pop(d, [
                            for (final i in chosen) Map.from(songs[i] as Map)
                          ]),
                  icon: const Icon(PhosphorIconsRegular.imageSquare),
                  label: Text(chosen.isEmpty
                      ? 'Pilih minimal 1 lagu'
                      : 'Buat poster (${chosen.length})'),
                ),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}
