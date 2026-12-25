import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../../auth/models/user_model.dart';
import 'acente_katilim_service.dart';

/// [AcenteKatilimService]'in PHP API uygulaması (API_SOZLESME §7.3). Kod tüketme, onay (users.agency_id +
/// talep silme) ve ayrılma sunucuda tek işlemdir; akışlar `agency:<id>` / `user:<uid>` olaylarıyla yenilenir.
class ApiAcenteKatilimService extends AcenteKatilimService {
  ApiAcenteKatilimService({ApiClient? client, RealtimeHub? hub}) : _client = client, _hub = hub, super.base();

  final ApiClient? _client;
  final RealtimeHub? _hub;
  ApiClient get _api => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  /// Kod → acente (kodSil yolu için; açılan/listelenen kodlardan öğrenilir).
  final Map<String, String> _codeAgency = {};

  static String _seg(String s) => Uri.encodeComponent(s);
  static DateTime? _date(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;
  static String _s(Object? v) => v?.toString() ?? '';

  KatilimKodu _kod(Map<String, dynamic> m) {
    final kod = _s(m['code']);
    final ag = _s(m['agency_id']);
    if (ag.isNotEmpty) _codeAgency[kod] = ag;
    return KatilimKodu(kod: kod, not: _s(m['note']), createdAt: _date(m['created_at']), expiresAt: _date(m['expires_at']));
  }

  static KatilimTalebi _talep(Map<String, dynamic> m) => KatilimTalebi(
    uid: _s(m['uid'] ?? m['user_id']),
    agencyId: _s(m['agency_id']),
    agencyName: _s(m['agency_name']),
    userName: _s(m['user_name']),
    email: _s(m['email']),
    kod: _s(m['code']),
    kodNotu: _s(m['code_note']),
    telefon: _s(m['phone']),
    saglayici: _s(m['provider']),
    cinsiyet: _s(m['gender']),
    dogumTarihi: _s(m['birth_date']),
    dil: _s(m['lang']),
    hesapAcilis: _date(m['account_created']),
    createdAt: _date(m['created_at']),
  );

  static bool _sameKodlar(List<KatilimKodu> a, List<KatilimKodu> b) =>
      a.length == b.length && [for (var i = 0; i < a.length; i++) a[i].kod == b[i].kod].every((x) => x);

  static bool _sameTalepler(List<KatilimTalebi> a, List<KatilimTalebi> b) =>
      a.length == b.length && [for (var i = 0; i < a.length; i++) a[i].uid == b[i].uid].every((x) => x);

  Future<T?> _orNull<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  // ------------------------------------------------------------------ acente admini

  @override
  Stream<List<KatilimKodu>> aktifKodlar(String agencyId) => _rt.refreshing(
    ['agency:$agencyId'],
    () async => (await _api.getList('/agencies/${_seg(agencyId)}/codes')).map(_kod).toList(),
    equals: _sameKodlar,
  );

  @override
  Future<String> kodOlustur(String agencyId, String agencyName,
      {Duration sure = const Duration(hours: 24), String not = ''}) async {
    const enCok = Duration(days: 7);
    final ttl = (sure > enCok ? enCok : sure).inSeconds;
    final notu = not.trim().length > 60 ? not.trim().substring(0, 60) : not.trim();
    final res = ApiClient.asMap(await _api.post('/agencies/${_seg(agencyId)}/codes', body: {
      if (notu.isNotEmpty) 'note': notu,
      'ttl_seconds': ttl < 300 ? 300 : ttl,
    }));
    return _kod(ApiClient.asMap(res['code'])).kod;
  }

  @override
  Future<void> kodSil(String kod) async {
    var ag = _codeAgency[kod];
    if (ag == null) {
      final k = await kodBul(kod);
      ag = k?.agencyId;
    }
    if (ag == null || ag.isEmpty) return; // kod zaten yok
    await _api.delete('/agencies/${_seg(ag)}/codes/${_seg(kod)}');
    _codeAgency.remove(kod);
  }

  @override
  Stream<List<KatilimTalebi>> bekleyenler(String agencyId) => _rt.refreshing(
    ['agency:$agencyId'],
    () async => (await _api.getList('/agencies/${_seg(agencyId)}/link-requests')).map(_talep).toList(),
    equals: _sameTalepler,
  );

  @override
  Future<void> onayla(KatilimTalebi t, String agencyId) => _api.post('/link-requests/${_seg(t.uid)}/approve');

  @override
  Future<void> reddet(String uid) => _api.delete('/link-requests/${_seg(uid)}');

  // ------------------------------------------------------------------ bireysel kullanıcı

  @override
  Future<({String agencyId, String agencyName, String not})?> kodBul(String kod) async {
    if (!AcenteKatilimService.kodBicimi.hasMatch(kod)) return null;
    final m = await _orNull(() => _api.getMap('/agency-codes/${_seg(kod)}'));
    if (m == null) return null;
    return (agencyId: _s(m['agency_id']), agencyName: _s(m['agency_name']), not: _s(m['note']));
  }

  @override
  Future<void> talepEt(UserModel u,
      {required String kod, required String agencyId, required String agencyName, String kodNotu = '', String dil = ''}) =>
      _api.post('/link-requests', body: {
        'code': kod,
        if (dil.isNotEmpty) 'lang': dil.length > 5 ? dil.substring(0, 5) : dil,
      });

  @override
  Stream<KatilimTalebi?> talebim(String uid) => _rt.refreshing<KatilimTalebi?>(
    ['user:$uid'],
    () => _orNull(() async => _talep(ApiClient.asMap((await _api.getMap('/link-requests/${_seg(uid)}'))['request']))),
    equals: (a, b) => a?.uid == b?.uid && a?.createdAt == b?.createdAt,
  );

  @override
  Future<void> geriCek(String uid) => _api.delete('/link-requests/${_seg(uid)}');

  @override
  Stream<String> acentem(String uid) => _rt.refreshing<String>(
    ['user:$uid'],
    () async => _s(ApiClient.asMap((await _api.getMap('/users/${_seg(uid)}'))['user'])['agency_id']),
  );

  @override
  Future<void> ayril(String uid) => _api.post('/users/${_seg(uid)}/unlink');
}
