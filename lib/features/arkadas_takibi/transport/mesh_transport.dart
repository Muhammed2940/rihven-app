import 'package:flutter/foundation.dart';

import '../models/arkadas_models.dart';

/// Taşıma katmanının durumu (ekranda dürüstçe gösterilir).
enum TransportState {
  off,

  /// Bu cihaz/platform desteklemiyor (ör. BLE reklamı yok).
  unsupported,
  permissionDenied,

  /// Bluetooth ya da Wi-Fi kapalı.
  radioOff,

  /// Çalışıyor; yalnız tarama/dinleme (ör. reklam desteklenmiyor).
  limited,
  running,
}

@immutable
class TransportStatus {
  final TransportState state;

  /// Son 2 dakikada veri alışverişi yapılan eş sayısı.
  final int peers;
  final DateTime? lastExchange;
  const TransportStatus(this.state, {this.peers = 0, this.lastExchange});

  bool get working => state == TransportState.running || state == TransportState.limited;
}

/// Taşımaların motorla konuştuğu yüz. Taşıma şifre çözmez; yalnız demet taşır.
abstract class MeshHub {
  /// Kendi 3 baytlık düğüm kimliğimiz (her açılışta rastgele; kişiyi tanıtmaz).
  Uint8List get nodeId;

  /// [peer] eşine gönderilecek paketler (aynı eşe tekrar gönderilmeyenler).
  List<Uint8List> packetsFor(String peer, int maxBytes);

  /// Eşten gelen paketler.
  void onPackets(String peer, List<Uint8List> packets, FixSource source);
}

abstract class MeshTransport {
  FixSource get source;
  ValueListenable<TransportStatus> get status;

  Future<void> start(MeshHub hub);
  Future<void> stop();

  /// Pil: hareket yokken tarama ve yayın aralığı uzar.
  void setMoving(bool moving);

  /// Acil durum (SOS etkin ya da aktarılacak SOS var): pil yerine hız öncelikli.
  void setUrgent(bool urgent);

  /// Yeni paket var (kendi konumumuz değişti): uygunsa hemen yay.
  void nudge();
}

String hexOf(List<int> b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
