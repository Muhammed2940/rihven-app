import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../../../core/backend/backend_config.dart';
import '../../auth/models/user_model.dart';
import 'api_acente_katilim_service.dart';

/// Acenteye katılım talebi (`agency_link_requests/{uid}`). Acente admininin onay ekranında
/// gördüğü kısa profil bilgileri talep açılırken kullanıcının kendi belgesinden kopyalanır.
class KatilimTalebi {
  final String uid;
  final String agencyId;
  final String agencyName;
  final String userName;
  final String email;
  final String kod;
  final String kodNotu;
  final String telefon;
  final String saglayici; // google | apple
  final String cinsiyet;
  final String dogumTarihi;
  final String dil;
  final DateTime? hesapAcilis;
  final DateTime? createdAt;

  const KatilimTalebi({
    required this.uid,
    required this.agencyId,
    required this.agencyName,
    required this.userName,
    required this.email,
    this.kod = '',
    this.kodNotu = '',
    this.telefon = '',
    this.saglayici = '',
    this.cinsiyet = '',
    this.dogumTarihi = '',
    this.dil = '',
    this.hesapAcilis,
    this.createdAt,
  });

  factory KatilimTalebi.fromMap(String id, Map<String, dynamic> m) => KatilimTalebi(
        uid: id,
        agencyId: m['agency_id'] as String? ?? '',
        agencyName: m['agency_name'] as String? ?? '',
        userName: m['user_name'] as String? ?? '',
        email: m['email'] as String? ?? '',
        kod: m['code'] as String? ?? '',
        kodNotu: m['code_note'] as String? ?? '',
        telefon: m['phone'] as String? ?? '',
        saglayici: m['provider'] as String? ?? '',
        cinsiyet: m['gender'] as String? ?? '',
        dogumTarihi: m['birth_date'] as String? ?? '',
        dil: m['lang'] as String? ?? '',
        hesapAcilis: (m['account_created'] as Timestamp?)?.toDate(),
        createdAt: (m['created_at'] as Timestamp?)?.toDate(),
      );
}

/// Acentenin katılım kodu (`agency_codes/{kod}`): tek kullanımlık, süreli.
class KatilimKodu {
  final String kod;
  final String not;
  final DateTime? createdAt;
  final DateTime? expiresAt;

  const KatilimKodu({required this.kod, this.not = '', this.createdAt, this.expiresAt});

  bool get suresiDoldu => expiresAt == null || !expiresAt!.isAfter(DateTime.now());

  factory KatilimKodu.fromMap(String id, Map<String, dynamic> m) => KatilimKodu(
        kod: id,
        not: m['note'] as String? ?? '',
        createdAt: (m['created_at'] as Timestamp?)?.toDate(),
        expiresAt: (m['expires_at'] as Timestamp?)?.toDate(),
      );
}

/// Bireysel kullanıcının (Google/Apple) acente ONAYIYLA acenteye katılması.
///
/// 1. Acente admini katılım kodu açar (`agency_codes/{kod}`), umreciye verir. Kod TEK
///    KULLANIMLIKTIR ve süresi dolar (en çok 7 gün); aynı anda birden çok kod açık olabilir.
/// 2. Umreci kodu girer, acente adını görür, talep açar (`agency_link_requests/{uid}`); kod
///    aynı yazımda silinir, başkası kullanamaz.
/// 3. Acente admini onaylar: `users/{uid}.agency_id` + talep silinir (tek yazım) ve RTDB
///    `roles/{uid}` (konum paylaşımı) yazılır. Sefer/otel/oda ataması her zamanki gibi yapılır.
/// Kurallar: firestore.rules (agency_codes, agency_link_requests, linkApproveOk, unlinkOk).
///
/// API modunda (`BACKEND_API_FEATURES` içinde `agencies`) [ApiAcenteKatilimService] kullanılır
/// (API_SOZLESME §7.3); ekranlar aynı [instance]'ı çağırır.
class AcenteKatilimService {
  AcenteKatilimService._();

  /// Alt sınıflar (API uygulaması) için.
  AcenteKatilimService.base();

  static final AcenteKatilimService instance = BackendConfig.usesApi(BackendFeature.agencies)
      ? ApiAcenteKatilimService()
      : AcenteKatilimService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _codes => _db.collection('agency_codes');
  CollectionReference<Map<String, dynamic>> get _reqs => _db.collection('agency_link_requests');

  /// Karışmayan harfler (0/O, 1/I yok); kuraldaki biçimle aynı.
  static const _harfler = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final kodBicimi = RegExp(r'^[A-HJ-NP-Z2-9]{6}$');

  // ------------------------------------------------------------------ acente admini

  /// Kod süre seçenekleri (kural en çok 7 gün izin verir).
  static const sureler = [Duration(hours: 1), Duration(hours: 24), Duration(days: 3), Duration(days: 7)];

  /// Acentenin henüz kullanılmamış ve süresi dolmamış kodları (yeniden eskiye).
  /// Süresi dolanlar bu sırada temizlenir.
  Stream<List<KatilimKodu>> aktifKodlar(String agencyId) =>
      _codes.where('agency_id', isEqualTo: agencyId).snapshots().map((s) {
        final out = <KatilimKodu>[];
        for (final d in s.docs) {
          final k = KatilimKodu.fromMap(d.id, d.data());
          if (k.suresiDoldu) {
            // Bekleyen sunucu zamanı (created_at yazılırken) olan yeni kodu silme.
            if (!d.metadata.hasPendingWrites) d.reference.delete().catchError((Object _) {});
          } else {
            out.add(k);
          }
        }
        out.sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
        return out;
      });

  /// Yeni tek kullanımlık kod üretir. Diğer açık kodlar geçerli kalır.
  Future<String> kodOlustur(String agencyId, String agencyName,
      {Duration sure = const Duration(hours: 24), String not = ''}) async {
    final rnd = Random.secure();
    final notu = not.trim().length > 60 ? not.trim().substring(0, 60) : not.trim();
    // Cihaz saati ileride olabilir; kural "sunucu zamanı + 7 gün"ü aşmayı reddeder, payı bırak.
    const enCok = Duration(days: 7, minutes: -10);
    final bitis = DateTime.now().add(sure > enCok ? enCok : sure);
    for (var deneme = 0; deneme < 8; deneme++) {
      final kod = List.generate(6, (_) => _harfler[rnd.nextInt(_harfler.length)]).join();
      final ref = _codes.doc(kod);
      try {
        await _db.runTransaction((tx) async {
          final var_ = await tx.get(ref);
          if (var_.exists) throw StateError('kod kullanımda');
          tx.set(ref, {
            'agency_id': agencyId,
            'agency_name': agencyName.length > 80 ? agencyName.substring(0, 80) : agencyName,
            'created_at': FieldValue.serverTimestamp(),
            'expires_at': Timestamp.fromDate(bitis),
            if (notu.isNotEmpty) 'note': notu,
          });
        });
      } on StateError {
        continue;
      } on FirebaseException catch (e) {
        // Başka acentenin kodu: okunabilir ama üzerine yazılamaz (izin hatası) → yeni kod dene.
        if (e.code == 'permission-denied') continue;
        rethrow;
      }
      return kod;
    }
    throw StateError('kod üretilemedi');
  }

  /// Kodu iptal eder (henüz kullanılmamışsa).
  Future<void> kodSil(String kod) => _codes.doc(kod).delete();

  Stream<List<KatilimTalebi>> bekleyenler(String agencyId) => _reqs
      .where('agency_id', isEqualTo: agencyId)
      .snapshots()
      .map((s) => s.docs.map((d) => KatilimTalebi.fromMap(d.id, d.data())).toList()
        ..sort((a, b) => (a.createdAt ?? DateTime.now()).compareTo(b.createdAt ?? DateTime.now())));

  static const _rtdbSure = Duration(seconds: 15);
  DatabaseReference get _rtdb => FirebaseDatabase.instanceFor(app: Firebase.app()).ref();

  /// Onay: kullanıcı acenteye bağlanır, talep kapanır; konum paylaşımı için RTDB rolü yazılır.
  /// Rol ÖNCE yazılır (yazılamazsa onay hiç yapılmaz); Firestore hata verirse rol geri alınır.
  Future<void> onayla(KatilimTalebi t, String agencyId) async {
    final rol = _rtdb.child('roles/${t.uid}');
    await rol.set({'role': UserType.misafir, 'agencyId': agencyId}).timeout(_rtdbSure);
    final batch = _db.batch()
      ..update(_db.collection('users').doc(t.uid), {
        'agency_id': agencyId,
        'updated_at': FieldValue.serverTimestamp(),
      })
      ..delete(_reqs.doc(t.uid));
    try {
      await batch.commit();
    } catch (_) {
      await rol.remove().timeout(_rtdbSure).catchError((Object _) {});
      rethrow;
    }
  }

  Future<void> reddet(String uid) => _reqs.doc(uid).delete();

  // ------------------------------------------------------------------ bireysel kullanıcı

  /// Kodun acentesi. Kod yoksa, kullanılmışsa ya da süresi dolmuşsa null.
  Future<({String agencyId, String agencyName, String not})?> kodBul(String kod) async {
    if (!kodBicimi.hasMatch(kod)) return null;
    final d = await _codes.doc(kod).get(const GetOptions(source: Source.server));
    final m = d.data();
    if (m == null) return null;
    if (KatilimKodu.fromMap(d.id, m).suresiDoldu) return null;
    return (
      agencyId: m['agency_id'] as String? ?? '',
      agencyName: m['agency_name'] as String? ?? '',
      not: m['note'] as String? ?? '',
    );
  }

  static String _kisa(String? s, int n) {
    final t = (s ?? '').trim();
    return t.length > n ? t.substring(0, n) : t;
  }

  /// Talep açar ve kodu AYNI yazımda tüketir (tek kullanımlık; kural bunu şart koşar).
  Future<void> talepEt(UserModel u,
      {required String kod, required String agencyId, required String agencyName, String kodNotu = '', String dil = ''}) async {
    // Önceki acenteden kalmış bir RTDB rolü yeni acentenin onayını engellemesin (varsa silinir).
    try {
      await _rtdb.child('roles/${u.id}').remove().timeout(const Duration(seconds: 5));
    } catch (_) {}
    final batch = _db.batch()
      ..set(_reqs.doc(u.id), {
        'uid': u.id,
        'agency_id': agencyId,
        'agency_name': agencyName,
        'code': kod,
        if (kodNotu.isNotEmpty) 'code_note': kodNotu,
        'user_name': _kisa(u.userName, 60),
        'email': _kisa(u.email, 120),
        if (u.userTel.trim().isNotEmpty) 'phone': _kisa(u.userTel, 30),
        if ((u.authProvider ?? '').isNotEmpty) 'provider': _kisa(u.authProvider, 20),
        if ((u.cinsiyet ?? '').trim().isNotEmpty) 'gender': _kisa(u.cinsiyet, 20),
        if ((u.dogumTarihi ?? '').trim().isNotEmpty) 'birth_date': _kisa(u.dogumTarihi, 30),
        if (dil.isNotEmpty) 'lang': _kisa(dil, 5),
        if (u.createdAt != null) 'account_created': Timestamp.fromDate(u.createdAt!),
        'created_at': FieldValue.serverTimestamp(),
      })
      ..delete(_codes.doc(kod));
    return batch.commit();
  }

  Stream<KatilimTalebi?> talebim(String uid) =>
      _reqs.doc(uid).snapshots().map((s) => s.exists ? KatilimTalebi.fromMap(s.id, s.data()!) : null);

  Future<void> geriCek(String uid) => _reqs.doc(uid).delete();

  /// Kullanıcının acente alanı (onay gelince dolar).
  Stream<String> acentem(String uid) =>
      _db.collection('users').doc(uid).snapshots().map((s) => s.data()?['agency_id'] as String? ?? '');

  /// Acenteden ayrılma: önce RTDB konumu ve rolü (eski acente konum görmesin), sonra acente ve
  /// sefer/otel/oda atamaları temizlenir. RTDB silinemezse ayrılma yapılmaz; Firestore hata
  /// verirse rol geri yazılamaz (yalnız silme izni var), kullanıcı yeniden dener.
  Future<void> ayril(String uid) async {
    final ref = _db.collection('users').doc(uid);
    final acente = (await ref.get()).data()?['agency_id'] as String? ?? '';
    // Tek çok yollu yazım: konum kuralı, silinmeden ÖNCEKİ role bakar.
    await _rtdb.update({
      if (acente.isNotEmpty) 'locations/$acente/$uid': null,
      'roles/$uid': null,
    }).timeout(_rtdbSure);
    await ref.update({
      'agency_id': '',
      'mekke_seferi_id': null,
      'medine_seferi_id': null,
      'mekke_otel_id': null,
      'medine_otel_id': null,
      'mekke_oda_id': null,
      'medine_oda_id': null,
      'updated_at': FieldValue.serverTimestamp(),
    });
  }
}
