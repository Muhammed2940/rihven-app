import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../../../core/backend/session_store.dart';
import '../../arkadas_takibi/crypto/friend_crypto.dart';
import 'sos_relay_backend.dart';

/// [SosRelayBackend]'in PHP API uygulaması: `/v1/sos-relay/{etiket}/{paket}`, `/v1/me/sos-pub`,
/// `/v1/sos-pubs/{uid}`, `/v1/agency-secrets/{acente}` (`server/umre-api/src/Modules/Sos/SosBox.php`).
///
/// Kutu yalnız oluşturmaya açıktır: aynı paketi başka aracı bıraktıysa 409 normaldir (paket zaten
/// kutuda). Dinleme `sos_relay:<etiket>` kanalıyla ve [fallbackEvery] aralıkla yenilenir.
class ApiSosRelayBackend implements SosRelayBackend {
  ApiSosRelayBackend({
    ApiClient? client,
    RealtimeHub? hub,
    SessionStore? store,
    this.fallbackEvery = const Duration(seconds: 15),
    FlutterSecureStorage? secure,
  }) : _client = client,
       _hub = hub,
       _store = store,
       _secure = secure ?? const FlutterSecureStorage(
         iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
       );

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final SessionStore? _store;
  final FlutterSecureStorage _secure;
  final Duration fallbackEvery;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;
  SessionStore get _s => _store ?? SessionStore.instance;

  static const _timeout = Duration(seconds: 15);

  @override
  bool get available => uid.isNotEmpty;

  @override
  String get uid => _s.uid ?? '';

  @override
  Future<void> upload(String tagHex, String pid, String packetB64) async {
    try {
      await _c.put('/sos-relay/$tagHex/$pid', body: {'p': packetB64}).timeout(_timeout);
    } on ApiException catch (e) {
      if (e.statusCode == 409) return; // aynı paket kutuda (başka aracı bıraktı)
      rethrow;
    }
  }

  Future<List<SosRelayEntry>> _list(String tagHex) async {
    final j = await _c.getMap('/sos-relay/$tagHex');
    final items = ApiClient.asList(j['items']);
    // RTDB'deki gibi en yeni 30 paket.
    final last = items.length > 30 ? items.sublist(items.length - 30) : items;
    return [
      for (final i in last)
        if (i['p'] is String) SosRelayEntry('${i['pid']}', i['p'] as String, '${i['by'] ?? ''}'),
    ];
  }

  @override
  Stream<List<SosRelayEntry>> watch(String tagHex) {
    late StreamController<List<SosRelayEntry>> out;
    StreamSubscription<List<SosRelayEntry>>? sub;
    Timer? timer;
    String? lastSig;
    void emit(List<SosRelayEntry> v) {
      final sig = v.map((e) => e.pid).join(',');
      if (sig == lastSig) return;
      lastSig = sig;
      out.add(v);
    }

    out = StreamController<List<SosRelayEntry>>(
      onListen: () {
        sub = _rt.refreshing(['sos_relay:$tagHex'], () => _list(tagHex)).listen(emit, onError: out.addError);
        timer = Timer.periodic(fallbackEvery, (_) async {
          try {
            emit(await _list(tagHex));
          } catch (_) {}
        });
      },
      onCancel: () async {
        timer?.cancel();
        await sub?.cancel();
      },
    );
    return out.stream;
  }

  @override
  Future<void> publishSignPub(String pubB64u) => _c.put('/me/sos-pub', body: {'pub': pubB64u}).timeout(_timeout);

  @override
  Future<String?> signPubOf(String uid) async {
    try {
      final j = await _c.getMap('/sos-pubs/${Uri.encodeComponent(uid)}').timeout(_timeout);
      return j['pub'] is String ? j['pub'] as String : null;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<Uint8List?> agencyKey(String agencyId) async {
    final cacheKey = 'sos_agency_$agencyId';
    String? cached;
    try {
      cached = await _secure.read(key: cacheKey);
    } catch (_) {}
    final path = '/agency-secrets/${Uri.encodeComponent(agencyId)}';
    try {
      String? k;
      try {
        k = (await _c.getMap(path).timeout(_timeout))['sos_key'] as String?;
      } on ApiException catch (e) {
        if (e.statusCode != 404) rethrow;
        // İlk kez: acentedeki herhangi biri oluşturur; sunucu yarışta saklı anahtarı döndürür.
        final j = ApiClient.asMap(
          await _c.post(path, body: {'sos_key': base64.encode(FriendCrypto.randomBytes(32))}).timeout(_timeout),
        );
        k = j['sos_key'] as String?;
      }
      if (k != null) {
        if (k != cached) await _secure.write(key: cacheKey, value: k);
        return base64.decode(k);
      }
    } catch (e) {
      debugPrint('SOS acente anahtarı okunamadı: $e');
    }
    return cached == null ? null : base64.decode(cached);
  }
}
