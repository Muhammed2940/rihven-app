import 'package:flutter/foundation.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../../../core/backend/session_store.dart';
import 'arkadas_backend.dart';
import 'mesaj_backend.dart';
import 'mesaj_models.dart';

/// [ArkadasBackend]'in PHP API uygulaması (`/v1/arkadas-kodlari`, `/v1/arkadasliklar`; API_SOZLESME §P4.3).
/// Kod üretimi, tekillik ve karşılıklı istekte doğrudan kabul sunucuda tek işlemle yapılır.
/// Canlılık: `user:<ben>` kanalındaki `arkadaslik` olayı listeyi yeniler.
class ApiArkadasBackend implements ArkadasBackend {
  ApiArkadasBackend({ApiClient? client, RealtimeHub? hub, SessionStore? store})
    : _client = client,
      _hub = hub,
      _store = store;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final SessionStore? _store;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;
  String get _ben => (_store ?? SessionStore.instance).uid ?? '';

  static String _e(String s) => Uri.encodeComponent(s);

  static Arkadaslik fromApi(Map<String, dynamic> j) => Arkadaslik(
    id: '${j['id'] ?? ''}',
    a: '${j['a'] ?? ''}',
    b: '${j['b'] ?? ''}',
    adlar: {for (final e in ((j['adlar'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
    isteyen: '${j['isteyen'] ?? ''}',
    kabul: j['durum'] == 'kabul',
  );

  Future<T> _adli<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on ApiException catch (e) {
      if (e.code == 'name_required') throw AdEksik();
      rethrow;
    }
  }

  Future<String> _kod({required bool yenile}) => _adli(() async {
    final j = ApiClient.asMap(await _c.post('/arkadas-kodlari', body: {if (yenile) 'yenile': true}));
    return '${j['kod']}';
  });

  @override
  Future<String> kodum(String uid) => _kod(yenile: false);

  @override
  Future<String> yeniKod(String uid) => _kod(yenile: true);

  @override
  Future<KodSahibi?> ara(String kod) async {
    final k = ArkadasBackend.sadelestir(kod);
    if (k.length != ArkadasBackend.kodUzunlugu) return null;
    try {
      final j = await _c.getMap('/arkadas-kodlari/${_e(k)}');
      return (uid: '${j['uid']}', ad: '${j['ad'] ?? ''}', kod: '${j['kod']}');
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  @override
  Future<IstekSonucu> istekGonder(String ben, KodSahibi hedef) => _adli(() async {
    final j = ApiClient.asMap(await _c.post('/arkadasliklar', body: {'kod': hedef.kod}));
    return switch (j['sonuc']) {
      'kabul_edildi' => IstekSonucu.kabulEdildi,
      'zaten_arkadas' => IstekSonucu.zatenArkadas,
      'zaten_gonderildi' => IstekSonucu.zatenGonderildi,
      _ => IstekSonucu.gonderildi,
    };
  });

  @override
  Future<void> kabulEt(String id) async {
    await _c.post('/arkadasliklar/${_e(id)}/kabul');
  }

  @override
  Future<void> sil(String id) async {
    try {
      await _c.delete('/arkadasliklar/${_e(id)}');
    } on ApiException catch (e) {
      // Zaten silinmiş: istenen sonuç.
      if (!e.isNotFound) rethrow;
    }
  }

  Future<List<Arkadaslik>> _liste() async => [for (final j in await _c.getList('/arkadasliklar')) fromApi(j)];

  @override
  Stream<List<Arkadaslik>> arkadasliklar(String uid) =>
      _rt.refreshing<List<Arkadaslik>>(['user:$uid'], _liste, equals: _listeEsit);

  static bool _listeEsit(List<Arkadaslik> a, List<Arkadaslik> b) =>
      listEquals([for (final x in a) '${x.id}|${x.kabul}|${x.adlar}'], [for (final x in b) '${x.id}|${x.kabul}|${x.adlar}']);

  @override
  Stream<List<Sohbet>> sohbetler(String uid) => MesajBackend.instance.arkadasSohbetleri(uid);

  /// `ar_<a>_<b>` sohbetinin arkadaşlığı (`fr_<a>_<b>`) kabul durumunda mı.
  @override
  Stream<bool> arkadasMi(String sohbetId) {
    final fr = 'fr_${sohbetId.length > 3 ? sohbetId.substring(3) : ''}';
    return arkadasliklar(_ben).map((l) => l.any((a) => a.id == fr && a.kabul)).distinct();
  }

  @override
  Future<String> sohbetAc(String ben, Arkadaslik a) async {
    final j = ApiClient.asMap(await _c.post('/sohbetler', body: {'tur': 'arkadas', 'karsi_uid': a.digeri(ben)}));
    return '${ApiClient.asMap(j['sohbet'])['id']}';
  }

  @override
  Future<void> hesapVerileriniSil(String uid) async {
    await _c.delete('/arkadas-kodlari');
    await _c.delete('/arkadasliklar');
  }
}
