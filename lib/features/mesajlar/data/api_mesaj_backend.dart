import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../../../core/backend/session_store.dart';
import '../../auth/data/user_repository.dart';
import '../../auth/models/user_model.dart';
import 'mesaj_backend.dart';
import 'mesaj_models.dart';

/// [MesajBackend]'in PHP API uygulaması (`/v1/sohbetler`, API_SOZLESME §P4.2).
///
/// Gerçek zaman kısa yoklamayla: açık sohbet `sohbet:<id>` kanalını 4 sn'de bir yoklar; gelen
/// `mesaj_yeni` olayında yalnız yeni mesajlar (`after_seq`) çekilir, `mesaj_silindi` olayında mesaj
/// listeden düşer. Sohbet listesi ve rozet `user:<ben>` (birebir/arkadaş) ve `sohbet:ag_<acente>`
/// (grup) kanallarıyla yenilenir. Gönderim `istemci_id` taşır; ağ hatasında aynı kimlikle yeniden
/// denenir (sunucu aynı mesajı döner, çift kayıt olmaz).
class ApiMesajBackend implements MesajBackend {
  ApiMesajBackend({ApiClient? client, RealtimeHub? hub, SessionStore? store, this.chatInterval = const Duration(seconds: 4)})
    : _client = client,
      _hub = hub,
      _store = store;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final SessionStore? _store;
  final Duration chatInterval;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;
  SessionStore get _s => _store ?? SessionStore.instance;

  /// Bu cihazdan gönderilen/silinen mesajlar açık sohbet akışlarına hemen yansısın.
  final _yerel = StreamController<({String sohbetId, Mesaj? mesaj, String? silinen})>.broadcast();
  final _okunduSuruyor = <String>{};

  static final _rnd = Random.secure();
  static const _abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

  /// `istemci_id`: 20 karakter, URL güvenli.
  @visibleForTesting
  static String yeniIstemciId() => List.generate(20, (_) => _abc[_rnd.nextInt(_abc.length)]).join();

  static String _e(String s) => Uri.encodeComponent(s);

  List<String> _benimKanallarim() {
    final u = _s.uid;
    return [if (u != null && u.isNotEmpty) 'user:$u'];
  }

  void _hizli(String kanal) {
    final h = _rt;
    if (h is PollingHub) h.setInterval(kanal, chatInterval);
  }

  // ---------------------------------------------------------------- okuma

  @override
  Stream<void> oturumKapandi() => _s.changes.where((u) => u == null);

  Future<Sohbet?> _getir(String id) async {
    try {
      final j = await _c.getMap('/sohbetler/${_e(id)}');
      return Sohbet.fromApi(ApiClient.asMap(j['sohbet']));
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  @override
  Stream<Sohbet?> grup(String agencyId) => sohbet('ag_$agencyId');

  @override
  Stream<Sohbet?> sohbet(String sohbetId) {
    // Aralık açık sohbet ekranında [mesajlar] ile kısalır; rozet için grup olağan aralıkta yoklanır.
    return _rt.refreshing<Sohbet?>(['sohbet:$sohbetId', ..._benimKanallarim()], () => _getir(sohbetId));
  }

  Future<List<Sohbet>> _liste({String? tur}) async {
    final l = await _c.getList('/sohbetler', query: {'tur': tur});
    return [for (final j in l) Sohbet.fromApi(j)];
  }

  @override
  Stream<List<Sohbet>> uyesiOldugum(String uid) => _rt.refreshing<List<Sohbet>>(
    ['user:$uid'],
    () async => [
      for (final s in await _liste())
        if (!s.grup) s,
    ],
    equals: listEquals,
  );

  @override
  Stream<List<Sohbet>> arkadasSohbetleri(String uid) =>
      _rt.refreshing<List<Sohbet>>(['user:$uid'], () => _liste(tur: 'arkadas'), equals: listEquals);

  @override
  Stream<List<Mesaj>> mesajlar(String sohbetId, {int limit = 200}) {
    final kanal = 'sohbet:$sohbetId';
    late StreamController<List<Mesaj>> c;
    StreamSubscription<RtEvent>? rtSub;
    StreamSubscription<({String sohbetId, Mesaj? mesaj, String? silinen})>? yerelSub;
    var liste = <Mesaj>[];
    var hazir = false, mesgul = false, tekrar = false;

    void yay() {
      if (c.isClosed) return;
      liste.sort((a, b) => (b.seq ?? 0).compareTo(a.seq ?? 0));
      if (liste.length > limit) liste = liste.sublist(0, limit);
      c.add(List.unmodifiable(liste));
    }

    void ekle(Iterable<Mesaj> yeni) {
      final ids = {for (final m in liste) m.id};
      liste = [...liste, ...yeni.where((m) => !ids.contains(m.id))];
    }

    Future<void> cek() async {
      if (mesgul) {
        tekrar = true;
        return;
      }
      mesgul = true;
      try {
        do {
          tekrar = false;
          final son = hazir && liste.isNotEmpty ? liste.map((m) => m.seq ?? 0).reduce(max) : null;
          final l = await _c.getList(
            '/sohbetler/${_e(sohbetId)}/mesajlar',
            query: {'limit': limit, 'after_seq': son},
          );
          final gelen = [for (final j in l) Mesaj.fromApi(j)];
          if (!hazir) {
            liste = gelen;
            hazir = true;
            yay();
          } else if (gelen.isNotEmpty) {
            ekle(gelen);
            yay();
          }
        } while (tekrar && !c.isClosed);
      } catch (e, st) {
        if (!c.isClosed) c.addError(e, st);
      } finally {
        mesgul = false;
      }
    }

    c = StreamController<List<Mesaj>>(
      onListen: () {
        _hizli(kanal);
        rtSub = _rt.watch(kanal).listen((ev) {
          if (ev.kind == 'mesaj_silindi' && ev.refId != null) {
            final once = liste.length;
            liste = [
              for (final m in liste)
                if (m.id != ev.refId) m,
            ];
            if (liste.length != once) yay();
          } else if (ev.kind == 'mesaj_yeni') {
            cek();
          }
        });
        yerelSub = _yerel.stream.where((x) => x.sohbetId == sohbetId).listen((x) {
          if (!hazir) return;
          final m = x.mesaj;
          if (m != null) {
            ekle([m]);
          } else if (x.silinen != null) {
            liste = [
              for (final y in liste)
                if (y.id != x.silinen) y,
            ];
          }
          yay();
        });
        cek();
      },
      onCancel: () async {
        await rtSub?.cancel();
        await yerelSub?.cancel();
      },
    );
    return c.stream;
  }

  // ---------------------------------------------------------------- yazma

  @override
  Future<void> grubuHazirla(String agencyId) async {
    await _c.post('/sohbetler', body: {'tur': 'grup'});
  }

  @override
  Future<String> dmAc({
    required String ben,
    required String benAd,
    required String diger,
    required String digerAd,
    required String agencyId,
  }) async {
    final j = ApiClient.asMap(await _c.post('/sohbetler', body: {'tur': 'dm', 'karsi_uid': diger}));
    return '${ApiClient.asMap(j['sohbet'])['id']}';
  }

  @override
  Future<void> gonder({
    required String sohbetId,
    required String ben,
    required String benAd,
    required String metin,
    double? lat,
    double? lng,
    required String onizleme,
    String? id,
    DateTime? yazildi,
  }) async {
    final body = <String, Object?>{
      'tur': lat != null && lng != null ? 'konum' : 'yazi',
      'metin': metin,
      if (lat != null && lng != null) 'lat': lat,
      if (lat != null && lng != null) 'lng': lng,
      'onizleme': onizleme.length > 300 ? onizleme.substring(0, 300) : onizleme,
      // İnternetsiz gönderilen mesajda istemci kimliği ağdaki kimliktir (tekrar gönderim güvenli;
      // sunucu `istemci_id`yi geri döner, ağdan gelen kopyayla tekilleştirme bununla yapılır).
      // Not: sunucu henüz `yazildi` almıyor (Json::only); mesaj sunucuya çıktığı saatle görünür.
      'istemci_id': id ?? yeniIstemciId(),
    };
    for (var deneme = 1; ; deneme++) {
      try {
        final j = ApiClient.asMap(await _c.post('/sohbetler/${_e(sohbetId)}/mesajlar', body: body));
        _yerel.add((sohbetId: sohbetId, mesaj: Mesaj.fromApi(ApiClient.asMap(j['mesaj'])), silinen: null));
        return;
      } on ApiException catch (e) {
        // Aynı istemci_id ile yeniden gönderim güvenli.
        if (!e.isNetwork || deneme >= 3) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 400 * deneme));
      }
    }
  }

  @override
  Future<void> okundu(String sohbetId, String ben) async {
    if (!_okunduSuruyor.add(sohbetId)) return;
    try {
      await _c.post('/sohbetler/${_e(sohbetId)}/okundu');
    } catch (e) {
      debugPrint('Okundu yazılamadı: $e');
    } finally {
      _okunduSuruyor.remove(sohbetId);
    }
  }

  @override
  Future<void> sil(String sohbetId, String mesajId) async {
    await _c.delete('/sohbetler/${_e(sohbetId)}/mesajlar/${_e(mesajId)}');
    _yerel.add((sohbetId: sohbetId, mesaj: null, silinen: mesajId));
  }

  /// Kişi listesi kullanıcı deposundan (P1 `/v1/users`; yetki süzgeci sunucuda).
  @override
  Future<List<UserModel>> kisiler(UserModel b) async {
    final repo = UserRepository.instance;
    final ag = b.agencyId ?? '';
    final sonuc = <UserModel>[];
    if (ag.isNotEmpty && (b.isAgencyAdmin || b.isGlobalAdmin)) {
      sonuc.addAll(await repo.getUsersByAgency(ag));
    } else if (ag.isNotEmpty && b.isRehber) {
      sonuc.addAll((await repo.getUsersByAgency(ag)).where((u) => u.rehberUid == b.id));
    }
    final r = b.rehberUid ?? '';
    if (r.isNotEmpty && !sonuc.any((u) => u.id == r)) {
      final u = await repo.getUserById(r);
      if (u != null) sonuc.insert(0, u);
    }
    return sonuc;
  }
}
