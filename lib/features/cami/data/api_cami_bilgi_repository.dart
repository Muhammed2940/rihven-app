import 'dart:convert';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../models/cami.dart';
import 'cami_bilgi_repository.dart';

/// API uygulaması; canlı izleme `cami:<id>` kanalıyla ([RealtimeHub.refreshing]).
class ApiCamiBilgiRepository implements CamiBilgiRepository {
  ApiCamiBilgiRepository({ApiClient? client, RealtimeHub? hub}) : _client = client, _hub = hub;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  ApiClient get _api => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  static String _id(String id) => Uri.encodeComponent(id);
  static bool _same(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

  /// `GET /v1/cami/{id}` (girişsiz) -> bilgi haritası (güncellenme zamanı dahil) ya da null.
  Future<Map<String, dynamic>?> bilgiGetir(String camiId) async {
    final j = ApiClient.asMap(await _api.getCached('/cami/${_id(camiId)}', auth: false));
    final b = j['bilgi'];
    return b is Map ? {...Map<String, dynamic>.from(b), 'updated_at': j['updated_at']} : null;
  }

  @override
  Stream<CamiBilgisi?> bilgiIzle(String camiId) => _rt
      .refreshing(['cami:$camiId'], () => bilgiGetir(camiId), equals: _same)
      .map((m) => m == null ? null : CamiBilgisi.fromMap(m));

  @override
  Future<void> bilgiKaydet(Cami c, CamiBilgisi b) async {
    await _api.put('/cami/${_id(c.id)}', body: CamiBilgiRepository.govde(c, b));
  }

  @override
  Future<void> oneriGonder(Cami c, CamiBilgisi b) async {
    await _api.post('/cami/${_id(c.id)}/oneriler', body: CamiBilgiRepository.govde(c, b));
  }

  Future<List<Map<String, dynamic>>> onerileriGetir(String camiId) => _api.getList('/cami/${_id(camiId)}/oneriler');

  static CamiOnerisi oneri(Map<String, dynamic> j) {
    final b = j['bilgi'];
    return CamiOnerisi(
      id: '${j['id'] ?? ''}',
      uid: '${j['uid'] ?? ''}',
      bilgi: CamiBilgisi.fromMap({if (b is Map) ...Map<String, dynamic>.from(b), 'created_at': j['created_at']}),
    );
  }

  @override
  Stream<List<CamiOnerisi>> onerileriIzle(String camiId) => _rt
      .refreshing(['cami:$camiId'], () => onerileriGetir(camiId), equals: _same)
      .map((l) => l.map(oneri).toList());

  @override
  Future<void> oneriyiUygula(Cami c, CamiOnerisi o) async {
    await _api.post('/cami-oneriler/${_id(o.id)}/apply');
  }

  @override
  Future<void> oneriyiSil(CamiOnerisi o) async {
    await _api.delete('/cami-oneriler/${_id(o.id)}');
  }
}
