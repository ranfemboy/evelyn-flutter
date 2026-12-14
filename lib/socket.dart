// Koneksi socket.io real-time untuk chat (global + DM).
// Backend: event 'join' (jwt) -> room 'global' & 'u:<uid>'; server emit 'global_msg' & 'dm'.
import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as sio;
import 'main.dart' show apiUrl, token;

class LiveSocket {
  LiveSocket._();
  static final LiveSocket I = LiveSocket._();

  sio.Socket? _s;
  final dm = StreamController<Map>.broadcast();
  final global = StreamController<Map>.broadcast();
  bool _tried = false;

  bool get connected => _s != null && _s!.connected;

  void ensure() {
    if (connected || _tried) return;
    _tried = true;
    try {
      final s = sio.io(apiUrl, sio.OptionBuilder()
        .setTransports(['websocket'])
        .enableReconnection()
        .setReconnectionDelay(3000)
        .build());
      s.onConnect((_) => s.emit('join', {'token': token}));
      s.on('dm', (d) { if (d is Map) dm.add(Map.from(d)); });
      s.on('global_msg', (d) { if (d is Map) global.add(Map.from(d)); });
      _s = s;
    } catch (_) { _tried = false; }
  }

  void refreshDmListener(void Function(Map) fn) => dm.stream.listen(fn);
}
