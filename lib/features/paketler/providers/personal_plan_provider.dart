import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../admin/models/trip_model.dart';
import '../../../core/backend/api_client.dart';
import '../../auth/data/api_auth_service.dart';

/// Bireysel paket kimlikleri (docs/plan/BIREYSEL_PLAN.md).
enum PaketId { ucretsiz, umre, aile, full }

/// Bireysel kullanıcının seçtiği paket ve kendi girdiği Mekke/Medine yolculuk bilgisi.
///
/// Paket hakkının doğru kaynağı Firestore `entitlements/{uid}` (kurallar esnaf indirimini
/// buna göre açar). Umre/Aile hakkını YALNIZ sunucu yazar: App Store / Google Play satın
/// alması doğrulanınca ([MagazaOdemeService], server `/purchase`). İstemci yalnız Full Umre
/// talebi açar ([requestFull]) ve onay beklerken geri çeker ([cancelFullRequest]).
/// Mekke/Medine tarih ve otel bilgisi ile son bilinen paket `personal_plan_<uid>` anahtarında
/// bu cihazda tutulur (çevrimdışı açılış için); çıkışta ve hesap silmede temizlenir.
class PersonalPlanProvider extends ChangeNotifier {
  static const keyPrefix = 'personal_plan_';

  String? _uid;
  PaketId _paket = PaketId.ucretsiz;
  CityPlan _mekke = const CityPlan();
  CityPlan _medine = const CityPlan();

  PaketId get paket => _paket;
  bool get hasPaidPackage => _paket != PaketId.ucretsiz;

  /// Full Umre Paketi: ödemeden sonra yönetici onayı beklenir; tarihleri yönetici
  /// kullanıcıyla iletişime geçip belirler (kullanıcı kendisi girmez).
  bool get awaitingApproval => _paket == PaketId.full && !_approved;
  bool _approved = false;
  DateTime? _paidUntil;

  /// Paketin bitiş zamanı (sunucudaki `entitlements.paid_until`; geçerli hak yoksa null).
  DateTime? get paidUntil => _paidUntil;

  /// Aile Takibi hakkı: Aile veya Full paket, aktif (onaylı) ve süresi dolmamış.
  bool get canUseFamilyTracking =>
      (_paket == PaketId.aile || _paket == PaketId.full) &&
      _approved &&
      _paidUntil != null &&
      _paidUntil!.isAfter(DateTime.now());

  /// Esnaf indirimi, puan ve Harcamalarım: aktif (onaylı) ücretli paket.
  /// Onaylı Full: tarihleri yönetici girdi, kullanıcı düzenleyemez (Teknik Destek'e yönlenir).
  bool get isApprovedFull => _paket == PaketId.full && _approved;

  bool get canUseDiscounts => hasPaidPackage && !awaitingApproval;
  CityPlan get mekke => _mekke;
  CityPlan get medine => _medine;
  bool get hasAnyDates => _mekke.start != null || _medine.start != null;

  TripModel? get mekkeTrip => _mekke.toTrip('personal_mekke', 'Mekke');
  TripModel? get medineTrip => _medine.toTrip('personal_medine', 'Medine');

  /// Oturumdaki kullanıcı için yükler; aynı uid için tekrar çağrılırsa bir şey yapmaz.
  Future<void> loadFor(String uid) async {
    if (_uid == uid) return;
    _uid = uid;
    _reset();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$keyPrefix$uid');
      if (raw != null && _uid == uid) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        _paket = PaketId.values.firstWhere((p) => p.name == m['paket'], orElse: () => PaketId.ucretsiz);
        _approved = m['approved'] == true;
        final pu = m['paid_until'];
        _paidUntil = pu is String ? DateTime.tryParse(pu) : null;
        _mekke = CityPlan.fromJson(m['mekke']);
        _medine = CityPlan.fromJson(m['medine']);
      }
    } catch (e) {
      debugPrint('Kişisel plan okunamadı: $e');
    }
    notifyListeners();
    await _syncFromServer(uid);
  }

  DocumentReference<Map<String, dynamic>> _entRef(String uid) =>
      FirebaseFirestore.instance.collection('entitlements').doc(uid);

  /// Sunucudaki hak yerel kopyanın önüne geçer (süresi dolmuş hak = ücretsiz).
  /// Okunamazsa (çevrimdışı) son bilinen yerel durum kalır. Kaynak: Firebase modunda
  /// `entitlements/{uid}`, API modunda `GET /v1/me` yanıtındaki `entitlement`.
  Future<void> _syncFromServer(String uid) async {
    try {
      final d = ApiAuthService.enabled ? await _apiEntitlement() : await _firestoreEntitlement(uid);
      if (_uid != uid) return;
      await _applyEntitlement(d);
    } catch (e) {
      debugPrint('Paket hakkı sunucudan okunamadı: $e');
    }
  }

  /// Firestore belgesi; tarihler DateTime'a çevrilir.
  Future<Map<String, dynamic>?> _firestoreEntitlement(String uid) async {
    final snap = await _entRef(uid).get(const GetOptions(source: Source.server));
    final d = snap.data();
    if (d == null) return null;
    return {for (final e in d.entries) e.key: e.value is Timestamp ? (e.value as Timestamp).toDate() : e.value};
  }

  /// API: `me.entitlement` (`{paket, status, paid_until, active}`, ISO tarih) ya da null.
  Future<Map<String, dynamic>?> _apiEntitlement() async =>
      entitlementFromApi((await ApiAuthService.fetchMe()).entitlement);

  /// API'nin `entitlement` nesnesini bu sağlayıcının biçimine çevirir (tarihler DateTime).
  @visibleForTesting
  static Map<String, dynamic>? entitlementFromApi(Map<String, dynamic>? e) {
    if (e == null) return null;
    return {
      for (final x in e.entries)
        x.key: (x.key == 'paid_until' || x.key.endsWith('_start') || x.key.endsWith('_end')) && x.value is String
            ? DateTime.tryParse(x.value as String)
            : x.value,
    };
  }

  /// Sunucudaki hakkı uygular. [d]: `paket`, `status`, `paid_until` (DateTime) ve Full için
  /// `mekke_start`/`mekke_end`/`mekke_hotel` (aynısı medine). null = hak yok.
  Future<void> _applyEntitlement(Map<String, dynamic>? d) async {
    final until = d?['paid_until'];
    final valid = d != null && until is DateTime && until.isAfter(DateTime.now());
    final paket = valid
        ? PaketId.values.firstWhere((p) => p.name == d['paket'], orElse: () => PaketId.ucretsiz)
        : PaketId.ucretsiz;
    final approved = valid && d['status'] == 'active';
    final newUntil = valid ? until : null;
    if (newUntil != _paidUntil) {
      _paidUntil = newUntil;
      await _save();
    }
    if (paket == PaketId.full && approved) {
      // Full: tarih ve otel bilgisini yönetici girer (entitlements), kullanıcı değiştiremez.
      CityPlan city(String p) {
        final s = d['${p}_start'], e = d['${p}_end'];
        return CityPlan(
          start: s is DateTime ? s : null,
          end: e is DateTime ? e : null,
          hotel: (d['${p}_hotel'] as String?) ?? '',
        );
      }

      _paket = paket;
      _approved = true;
      _mekke = city('mekke');
      _medine = city('medine');
      await _save();
      return;
    }
    if (paket == _paket && approved == _approved) return;
    _paket = paket;
    _approved = approved;
    if (paket == PaketId.ucretsiz || paket == PaketId.full && !approved) {
      _mekke = const CityPlan();
      _medine = const CityPlan();
    }
    await _save();
  }

  /// Sunucudaki hakkı yeniden okur (satın alma doğrulandıktan sonra, "geri yükle").
  Future<void> refreshFromServer() async {
    final uid = _uid;
    if (uid == null) return;
    await _syncFromServer(uid);
    notifyListeners();
  }

  /// Full Umre talebi: ödeme uygulamada alınmaz (uçak/otel/vize, mağaza ödemesiyle satılamaz).
  /// "Onay bekliyor" hakkı açılır; yönetici iletişime geçer, ödeme ve onaydan sonra aktif olur.
  /// Ücretli Umre/Aile hakkı varken açılamaz (kural: yalnız hak yokken).
  Future<void> requestFull() async {
    final uid = _uid;
    if (uid == null) throw StateError('oturum yok');
    if (hasPaidPackage) throw StateError('mevcut hak var');
    if (ApiAuthService.enabled) {
      await ApiClient.instance.post('/entitlements/full-request').timeout(const Duration(seconds: 15));
    } else {
      await _entRef(uid).set({
      'paket': PaketId.full.name,
      'status': 'pending_approval',
      'paid_until': Timestamp.fromDate(DateTime.now().add(const Duration(days: 30))),
      'source': 'request',
      'updated_at': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 15));
    }
    _paket = PaketId.full;
    _approved = false;
    _paidUntil = null;
    _mekke = const CityPlan();
    _medine = const CityPlan();
    await _save();
  }

  /// Onay bekleyen Full talebini geri çeker (onaylanmışsa kural reddeder).
  Future<void> cancelFullRequest() async {
    final uid = _uid;
    if (uid == null || !awaitingApproval) return;
    if (ApiAuthService.enabled) {
      await ApiClient.instance.delete('/entitlements/full-request').timeout(const Duration(seconds: 15));
    } else {
      await _entRef(uid).delete().timeout(const Duration(seconds: 15));
    }
    _reset();
    await _save();
  }

  Future<void> saveCities({required CityPlan mekke, required CityPlan medine}) async {
    _mekke = mekke;
    _medine = medine;
    await _save();
  }

  /// Çıkışta bellekteki veriyi bırakır (yerel anahtarlar LoginProvider'da silinir).
  void clear() {
    _uid = null;
    _reset();
    notifyListeners();
  }

  void _reset() {
    _paket = PaketId.ucretsiz;
    _approved = false;
    _paidUntil = null;
    _mekke = const CityPlan();
    _medine = const CityPlan();
  }

  Future<void> _save() async {
    notifyListeners();
    final uid = _uid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$keyPrefix$uid',
        jsonEncode({
          'paket': _paket.name,
          'approved': _approved,
          'paid_until': _paidUntil?.toIso8601String(),
          'mekke': _mekke.toJson(),
          'medine': _medine.toJson(),
        }),
      );
    } catch (e) {
      debugPrint('Kişisel plan kaydedilemedi: $e');
    }
  }
}

/// Bir şehirdeki konaklama: giriş-çıkış tarihi ve otel adı.
@immutable
class CityPlan {
  final DateTime? start;
  final DateTime? end;
  final String hotel;

  const CityPlan({this.start, this.end, this.hotel = ''});

  factory CityPlan.fromJson(dynamic j) {
    if (j is! Map) return const CityPlan();
    DateTime? d(dynamic v) => v is String ? DateTime.tryParse(v) : null;
    return CityPlan(start: d(j['start']), end: d(j['end']), hotel: (j['hotel'] as String?) ?? '');
  }

  Map<String, dynamic> toJson() => {
        'start': start?.toIso8601String(),
        'end': end?.toIso8601String(),
        'hotel': hotel,
      };

  TripModel? toTrip(String id, String city) {
    if (start == null || end == null) return null;
    return TripModel(id: id, name: city, location: city, startDate: start, endDate: end);
  }
}

/// Uygulama genelinde tek örnek (localeProvider gibi); main.dart'ta Provider'a da verilir.
final personalPlan = PersonalPlanProvider();
