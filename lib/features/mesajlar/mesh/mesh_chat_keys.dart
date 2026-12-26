import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../../../core/backend/backend_config.dart';
import '../../sos/mesh/sos_relay_backend.dart';

/// İnternetsiz sohbetin sunucu yüzü: yalnız AÇIK anahtarlar ve acentenin ortak anahtarı.
/// Mesaj içeriği sunucuya bu yoldan gitmez (mesajın kendisi [MesajBackend] ile çıkar).
///
/// - Kimlik (X25519) açık anahtarı: birebir/arkadaş mesajının ikili anahtarı için
///   (RTDB `chat_pubs/{uid}`; kural database.rules.json).
/// - İmza (Ed25519) açık anahtarı: grup mesajında gönderenin gerçekten o kişi olduğunu
///   doğrulamak için (SOS ile ortak `sos_pubs/{uid}`).
/// - Acente anahtarı: SOS ile ortak ham anahtar (`agency_secrets`); sohbet için ayrı etiketle
///   türetilir, SOS anahtarıyla karışmaz.
abstract class MeshChatKeys {
  bool get available;
  String get uid;

  Future<void> publishPub(String pubB64u);
  Future<String?> pubOf(String uid);
  Future<void> publishSignPub(String pubB64u);
  Future<String?> signPubOf(String uid);
  Future<Uint8List?> agencyKey(String agencyId);

  static MeshChatKeys create() => BackendConfig.usesApi(BackendFeature.mesajlar)
      // PHP API'de kimlik anahtarı ucu henüz yok (/v1/me/chat-pub eklenecek): birebir internetsiz
      // mesaj o zamana kadar yalnız Firebase kipinde; grup (acente anahtarı + imza) iki kipte de çalışır.
      ? _SosKeys(SosRelayBackends.create(), pubs: null)
      : _SosKeys(SosRelayBackends.create(), pubs: _RtdbPubs());
}

class _RtdbPubs {
  final _db = FirebaseDatabase.instanceFor(app: Firebase.app());
  static const _timeout = Duration(seconds: 15);

  Future<void> publish(String uid, String pub) => _db.ref('chat_pubs/$uid').set(pub).timeout(_timeout);

  Future<String?> of(String uid) async {
    final s = await _db.ref('chat_pubs/$uid').get().timeout(_timeout);
    return s.value is String ? s.value as String : null;
  }
}

class _SosKeys implements MeshChatKeys {
  _SosKeys(this._sos, {required _RtdbPubs? pubs}) : _pubs = pubs;
  final SosRelayBackend _sos;
  final _RtdbPubs? _pubs;

  @override
  bool get available => _sos.available;

  @override
  String get uid => _sos.uid;

  @override
  Future<void> publishPub(String pubB64u) async {
    final p = _pubs;
    if (p == null || uid.isEmpty) return;
    await p.publish(uid, pubB64u);
  }

  @override
  Future<String?> pubOf(String uid) async => _pubs?.of(uid);

  @override
  Future<void> publishSignPub(String pubB64u) => _sos.publishSignPub(pubB64u);

  @override
  Future<String?> signPubOf(String uid) => _sos.signPubOf(uid);

  @override
  Future<Uint8List?> agencyKey(String agencyId) => _sos.agencyKey(agencyId);
}

/// Testler ve oturumsuz durum.
class MemoryMeshChatKeys implements MeshChatKeys {
  /// [pubs] ve [signPubs] birden çok örnek arasında paylaşılabilir (sunucu yerine).
  MemoryMeshChatKeys({this.uid = '', this.agencyRaw, Map<String, String>? pubs, Map<String, String>? signPubs})
    : pubs = pubs ?? {},
      signPubs = signPubs ?? {};
  @override
  String uid;
  Uint8List? agencyRaw;
  final Map<String, String> pubs;
  final Map<String, String> signPubs;

  @override
  bool get available => uid.isNotEmpty;
  @override
  Future<void> publishPub(String pubB64u) async => pubs[uid] = pubB64u;
  @override
  Future<String?> pubOf(String uid) async => pubs[uid];
  @override
  Future<void> publishSignPub(String pubB64u) async => signPubs[uid] = pubB64u;
  @override
  Future<String?> signPubOf(String uid) async => signPubs[uid];
  @override
  Future<Uint8List?> agencyKey(String agencyId) async => agencyRaw;
}
