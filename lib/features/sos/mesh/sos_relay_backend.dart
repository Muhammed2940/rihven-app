import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/backend/backend_config.dart';
import '../../arkadas_takibi/crypto/friend_crypto.dart';
import 'api_sos_relay_backend.dart';

/// Sunucudaki opak SOS kutusunda bir kayıt.
class SosRelayEntry {
  final String pid;
  final String packet;
  final String by;
  const SosRelayEntry(this.pid, this.packet, this.by);
}

/// SOS'un sunucu yüzü. İş mantığı Firebase'e bağlı değildir: kendi sunucuya (PHP + SQL)
/// geçişte bu arayüzün yeni bir uygulaması yazılır.
///
/// - [upload]: herhangi bir oturumlu telefon (aracı), okuyamadığı SOS/alındı paketini
///   kutuya bırakır. Kutu yalnız oluşturmaya açıktır; kimse başkasının paketini değiştiremez.
/// - [watch]: alıcılar kendi kitle etiketlerinin kutusunu dinler.
/// - [signPubOf]: personel, acente kitlesinden gelen SOS'taki imza anahtarının gerçekten o
///   hacıya ait olduğunu doğrular.
abstract class SosRelayBackend {
  bool get available;
  String get uid;
  Future<void> upload(String tagHex, String pid, String packetB64);
  Stream<List<SosRelayEntry>> watch(String tagHex);
  Future<void> publishSignPub(String pubB64u);
  Future<String?> signPubOf(String uid);

  /// Acentenin SOS anahtarı (yoksa oluşturulur). İnternetsizken son kayıtlı anahtar.
  Future<Uint8List?> agencyKey(String agencyId);
}

/// Arka uç seçimi (`BACKEND_API_FEATURES=sos`).
class SosRelayBackends {
  SosRelayBackends._();

  static SosRelayBackend create() =>
      BackendConfig.usesApi(BackendFeature.sos) ? ApiSosRelayBackend() : FirebaseSosRelayBackend();
}

class NoSosRelayBackend implements SosRelayBackend {
  const NoSosRelayBackend();
  @override
  bool get available => false;
  @override
  String get uid => '';
  @override
  Future<void> upload(String tagHex, String pid, String packetB64) async => throw StateError('oturum yok');
  @override
  Stream<List<SosRelayEntry>> watch(String tagHex) => const Stream.empty();
  @override
  Future<void> publishSignPub(String pubB64u) async {}
  @override
  Future<String?> signPubOf(String uid) async => null;
  @override
  Future<Uint8List?> agencyKey(String agencyId) async => null;
}

/// RTDB `sos_relay/{etiket}/{paket}` + `sos_pubs/{uid}` ve Firestore `agency_secrets/{acente}`.
/// Kurallar: database.rules.json, firestore.rules; testler tool/rules-test/sos_relay_rules.test.mjs.
class FirebaseSosRelayBackend implements SosRelayBackend {
  FirebaseSosRelayBackend({FirebaseDatabase? db, FirebaseAuth? auth, FirebaseFirestore? fs})
      : _db = db ?? FirebaseDatabase.instanceFor(app: Firebase.app()),
        _auth = auth ?? FirebaseAuth.instance,
        _fs = fs ?? FirebaseFirestore.instance;

  final FirebaseDatabase _db;
  final FirebaseAuth _auth;
  final FirebaseFirestore _fs;
  static const _secure = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const _timeout = Duration(seconds: 15);

  @override
  bool get available => _auth.currentUser != null;

  @override
  String get uid => _auth.currentUser?.uid ?? '';

  @override
  Future<void> upload(String tagHex, String pid, String packetB64) async {
    try {
      await _db
          .ref('sos_relay/$tagHex/$pid')
          .set({'p': packetB64, 'at': ServerValue.timestamp, 'by': uid}).timeout(_timeout);
    } on FirebaseException catch (e) {
      // Kutu yalnız oluşturmaya açık: aynı paketi başka aracı bıraktıysa ret normaldir.
      // Kayıt gerçekten varsa başarı; yoksa (kural/oturum sorunu) hata (yeniden denenir).
      if (e.code.contains('permission')) {
        final s = await _db.ref('sos_relay/$tagHex/$pid/p').get().timeout(_timeout);
        if (s.value == packetB64) return;
      }
      rethrow;
    }
  }

  @override
  Stream<List<SosRelayEntry>> watch(String tagHex) =>
      _db.ref('sos_relay/$tagHex').orderByChild('at').limitToLast(30).onValue.map((e) {
        final v = e.snapshot.value;
        if (v is! Map) return const <SosRelayEntry>[];
        return [
          for (final x in v.entries)
            if (x.value is Map && (x.value as Map)['p'] is String)
              SosRelayEntry('${x.key}', (x.value as Map)['p'] as String, '${(x.value as Map)['by'] ?? ''}'),
        ];
      });

  @override
  Future<void> publishSignPub(String pubB64u) => _db.ref('sos_pubs/$uid').set(pubB64u).timeout(_timeout);

  @override
  Future<String?> signPubOf(String uid) async {
    final s = await _db.ref('sos_pubs/$uid').get().timeout(_timeout);
    return s.value is String ? s.value as String : null;
  }

  @override
  Future<Uint8List?> agencyKey(String agencyId) async {
    final cacheKey = 'sos_agency_$agencyId';
    String? cached;
    try {
      cached = await _secure.read(key: cacheKey);
    } catch (_) {}
    try {
      final ref = _fs.collection('agency_secrets').doc(agencyId);
      var snap = await ref.get().timeout(_timeout);
      var k = snap.data()?['sos_key'];
      if (k is! String) {
        // İlk kez: acentedeki herhangi biri oluşturur. Yarışı kaybeden mevcut anahtarı okur.
        try {
          await ref.set({
            'sos_key': base64.encode(FriendCrypto.randomBytes(32)),
            'created_by': uid,
            'created_at': FieldValue.serverTimestamp(),
          }).timeout(_timeout);
        } catch (e) {
          debugPrint('SOS acente anahtarı oluşturulamadı: $e');
        }
        snap = await ref.get(const GetOptions(source: Source.server)).timeout(_timeout);
        k = snap.data()?['sos_key'];
      }
      if (k is String) {
        if (k != cached) await _secure.write(key: cacheKey, value: k);
        return base64.decode(k);
      }
    } catch (e) {
      debugPrint('SOS acente anahtarı okunamadı: $e');
    }
    return cached == null ? null : base64.decode(cached);
  }
}
