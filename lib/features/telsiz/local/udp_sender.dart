import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// UDP gönderimi kuyrukla: `RawDatagramSocket.send` soket meşgulse 0 döner ve paket
/// düşer (Windows'ta tek bekleyen yazım; Android'de tampon dolunca). Dönmeyen paketler
/// sıraya alınır ve soket yazılabilir olunca gönderilir. Ses için eski paketler atılır.
class UdpSender {
  UdpSender(this.socket);

  final RawDatagramSocket socket;
  static const int _maxQueue = 256;
  final Queue<(Uint8List, InternetAddress, int)> _q = Queue();

  void send(Uint8List data, InternetAddress to, int port) {
    if (_q.isEmpty && socket.send(data, to, port) > 0) return;
    _q.add((data, to, port));
    while (_q.length > _maxQueue) {
      _q.removeFirst();
    }
    socket.writeEventsEnabled = true;
  }

  /// Soket olaylarından `write` gelince çağrılır.
  void onWritable() {
    while (_q.isNotEmpty) {
      final (d, a, p) = _q.first;
      if (socket.send(d, a, p) == 0) {
        socket.writeEventsEnabled = true;
        return;
      }
      _q.removeFirst();
    }
  }

  void clear() => _q.clear();
}
