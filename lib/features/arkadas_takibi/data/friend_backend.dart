import 'dart:async';

import '../models/arkadas_models.dart';

/// Sunucudan gelen arkadaşlık isteği (ham).
class BackendRequest {
  final String requesterUid;
  final String name;
  final String pub;
  final String inviteId;
  final String secret;
  const BackendRequest({
    required this.requesterUid,
    required this.name,
    required this.pub,
    required this.inviteId,
    required this.secret,
  });
}

/// Sunucudan gelen ikili mesaj (anahtar zarfı ya da buluşma noktası vb.).
class BackendMessage {
  final String id;
  final String fromUid;

  /// base64 paket (FriendPacket.typeMsg).
  final String packet;
  const BackendMessage(this.id, this.fromUid, this.packet);
}

/// Arkadaş Takibi'nin sunucu sözleşmesi. İş mantığı yalnız bu arayüzü bilir:
/// bugün Firebase RTDB ([FirebaseFriendBackend]), ileride PHP + SQL sunucusu.
/// Sunucu konumları hiçbir zaman açık görmez: [publishFix] ve mesajlar uçtan uca
/// şifreli opak paketlerdir. Sunucunun işi yetki (kim kimi okur), tek kullanımlık
/// davet ve kuyruklamadır.
abstract class FriendBackend {
  /// Oturum var mı (yoksa yalnız çevrimdışı yollar çalışır).
  bool get available;
  String get uid;

  /// Sunucuya bağlantı durumu (otomatik geçiş ve eşitleme bu akışla tetiklenir).
  Stream<bool> get connected;

  Future<void> publishFix(String packetB64);
  Future<void> clearFix();
  /// İzin hatası (ör. karşı taraf bizi henüz eklemedi) akışta hata olarak gelir; dinleyen yeniden dener.
  Stream<String> watchFix(String friendUid);

  Future<void> publishInvite(FriendInvite invite, {required String name, required String pubB64});
  Future<void> deleteInvite(FriendInvite invite);

  /// Arkadaşlık kodundan QR eşdeğerini bulur; kod yok/süresi dolmuşsa null.
  Future<FriendQr?> lookupCode(String code);

  /// İstek + davetin tek kullanım işareti + kendi bağlantımız + anahtar zarfımız (atomik).
  Future<void> sendRequest({
    required String ownerUid,
    required String inviteId,
    required String secret,
    required String name,
    required String pubB64,
    required String keyPacketB64,
  });

  /// Onay: bağlantımız + anahtar zarfımız + isteğin silinmesi (atomik).
  Future<void> acceptRequest({required String requesterUid, required String keyPacketB64});
  Future<void> rejectRequest(String requesterUid);

  Future<void> putKey(String toUid, String keyPacketB64);
  Future<void> sendMessage(String toUid, String packetB64, {bool unfriend = false});

  /// [packetB64] varsa önce karşıya bildirim mesajı, sonra iki yöndeki bağlantı ve anahtarlar silinir.
  Future<void> removeFriend(String friendUid, {String? packetB64});

  Stream<BackendRequest> watchRequests();

  /// (gönderen uid, anahtar paketi) — ilk dinlemede mevcut olanlar da gelir.
  Stream<({String fromUid, String packet})> watchKeys();
  Stream<BackendMessage> watchMessages();
  Future<void> deleteMessage(String id);
}

/// Oturum yokken: tüm çevrimiçi işlemler sessizce hiçbir şey yapmaz.
class NoFriendBackend implements FriendBackend {
  const NoFriendBackend();
  @override
  bool get available => false;
  @override
  String get uid => '';
  @override
  Stream<bool> get connected => Stream.value(false);
  @override
  Future<void> publishFix(String packetB64) async {}
  @override
  Future<void> clearFix() async {}
  @override
  Stream<String> watchFix(String friendUid) => const Stream.empty();
  @override
  Future<void> publishInvite(FriendInvite invite, {required String name, required String pubB64}) async {}
  @override
  Future<void> deleteInvite(FriendInvite invite) async {}
  @override
  Future<FriendQr?> lookupCode(String code) async => null;
  @override
  Future<void> sendRequest({
    required String ownerUid,
    required String inviteId,
    required String secret,
    required String name,
    required String pubB64,
    required String keyPacketB64,
  }) async =>
      throw StateError('oturum yok');
  @override
  Future<void> acceptRequest({required String requesterUid, required String keyPacketB64}) async =>
      throw StateError('oturum yok');
  @override
  Future<void> rejectRequest(String requesterUid) async {}
  @override
  Future<void> putKey(String toUid, String keyPacketB64) async => throw StateError('oturum yok');
  @override
  Future<void> sendMessage(String toUid, String packetB64, {bool unfriend = false}) async =>
      throw StateError('oturum yok');
  @override
  Future<void> removeFriend(String friendUid, {String? packetB64}) async {}
  @override
  Stream<BackendRequest> watchRequests() => const Stream.empty();
  @override
  Stream<({String fromUid, String packet})> watchKeys() => const Stream.empty();
  @override
  Stream<BackendMessage> watchMessages() => const Stream.empty();
  @override
  Future<void> deleteMessage(String id) async {}
}
