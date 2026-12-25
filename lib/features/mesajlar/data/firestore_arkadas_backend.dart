import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'arkadas_backend.dart';
import 'mesaj_service.dart';

/// [ArkadasBackend]'in Firestore uygulaması (Spark planı, Functions yok).
/// Kurallar: firestore.rules "ARKADAŞ MESAJLAŞMASI".
class FirestoreArkadasBackend implements ArkadasBackend {
  static const _sure = Duration(seconds: 15);

  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _kodlar => _db.collection('arkadas_kodlari');
  CollectionReference<Map<String, dynamic>> get _liste => _db.collection('arkadasliklar');

  /// Belge kimliği `fr_<küçükUid>_<büyükUid>`.
  static String _istekId(String x, String y) {
    final l = [x, y]..sort();
    return 'fr_${l[0]}_${l[1]}';
  }

  static Arkadaslik _oku(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final u = [for (final x in (d['uyeler'] as List? ?? const [])) '$x'];
    return Arkadaslik(
      id: doc.id,
      a: u.isEmpty ? '' : u.first,
      b: u.length < 2 ? '' : u.last,
      adlar: {for (final e in ((d['adlar'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      isteyen: '${d['isteyen'] ?? ''}',
      kabul: d['durum'] == 'kabul',
    );
  }

  static String _rastgeleKod() {
    final r = Random.secure();
    return List.generate(
      ArkadasBackend.kodUzunlugu,
      (_) => ArkadasBackend.alfabe[r.nextInt(ArkadasBackend.alfabe.length)],
    ).join();
  }

  /// Kurallar adın users belgesindekiyle birebir aynı olmasını ister.
  Future<String> _adim(String uid) async {
    final d = await _db.collection('users').doc(uid).get().timeout(_sure);
    final ad = d.data()?['user_name'];
    if (ad is! String || ad.isEmpty || ad.length > 80) throw AdEksik();
    return ad;
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _kodlarim(String uid) =>
      _kodlar.where('uid', isEqualTo: uid).get().timeout(_sure);

  /// Kullanıcının kodu; yoksa oluşturur. Ad değiştiyse koddaki adı günceller.
  @override
  Future<String> kodum(String uid) async {
    final q = await _kodlarim(uid);
    if (q.docs.isEmpty) {
      // Çevrimdışı boş önbellek "kodum yok" demek değildir.
      if (q.metadata.isFromCache) throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
      return _yeniKod(uid, const []);
    }
    final d = q.docs.first;
    final ad = await _adim(uid);
    if (d.data()['ad'] != ad) await d.reference.update({'ad': ad}).timeout(_sure);
    return d.id;
  }

  /// Eski kod(lar)ı siler, yenisini üretir. Eski kodla artık istek gönderilemez.
  @override
  Future<String> yeniKod(String uid) async {
    final q = await _kodlarim(uid);
    return _yeniKod(uid, [for (final d in q.docs) d.reference]);
  }

  Future<String> _yeniKod(String uid, List<DocumentReference> eskiler) async {
    final ad = await _adim(uid);
    for (var deneme = 1; ; deneme++) {
      final kod = _rastgeleKod();
      final b = _db.batch();
      for (final e in eskiler) {
        b.delete(e);
      }
      b.set(_kodlar.doc(kod), {'uid': uid, 'ad': ad, 'olusturuldu': FieldValue.serverTimestamp()});
      try {
        await b.commit().timeout(_sure);
        return kod;
      } on FirebaseException catch (e) {
        // Kod başkasındaysa kural reddeder: başka kodla dene.
        if (e.code != 'permission-denied' || deneme >= 3) rethrow;
      }
    }
  }

  /// Koda ait kişi; yoksa null.
  @override
  Future<KodSahibi?> ara(String kod) async {
    if (kod.length != ArkadasBackend.kodUzunlugu) return null;
    final d = await _kodlar.doc(kod).get().timeout(_sure);
    final v = d.data();
    if (v == null) return null;
    return (uid: '${v['uid']}', ad: '${v['ad']}', kod: kod);
  }

  @override
  Future<IstekSonucu> istekGonder(String ben, KodSahibi hedef) async {
    final ref = _liste.doc(_istekId(ben, hedef.uid));
    final s = await ref.get().timeout(_sure);
    if (s.exists) {
      final a = _oku(s);
      if (a.kabul) return IstekSonucu.zatenArkadas;
      if (a.isteyen == ben) return IstekSonucu.zatenGonderildi;
      // O da bana istek göndermiş: doğrudan kabul et.
      await kabulEt(a.id);
      return IstekSonucu.kabulEdildi;
    }
    final ad = await _adim(ben);
    await ref
        .set({
          'uyeler': [ben, hedef.uid]..sort(),
          'adlar': {ben: ad, hedef.uid: hedef.ad},
          'isteyen': ben,
          'kod': hedef.kod,
          'durum': 'bekliyor',
          'olusturuldu': FieldValue.serverTimestamp(),
          'guncellendi': FieldValue.serverTimestamp(),
        })
        .timeout(_sure);
    return IstekSonucu.gonderildi;
  }

  @override
  Future<void> kabulEt(String id) =>
      _liste.doc(id).update({'durum': 'kabul', 'guncellendi': FieldValue.serverTimestamp()}).timeout(_sure);

  /// Reddetme, isteği geri çekme ve arkadaşlıktan çıkarma.
  @override
  Future<void> sil(String id) => _liste.doc(id).delete().timeout(_sure);

  @override
  Stream<List<Arkadaslik>> arkadasliklar(String uid) =>
      _liste.where('uyeler', arrayContains: uid).snapshots().map((q) => [for (final d in q.docs) _oku(d)]);

  @override
  Stream<List<Sohbet>> sohbetler(String uid) => MesajService.instance.arkadasSohbetleri(uid);

  /// `ar_` kimlikli sohbette arkadaşlık sürüyor mu (yeni mesaj yazılabilir mi)?
  @override
  Stream<bool> arkadasMi(String sohbetId) =>
      _liste.doc('fr_${sohbetId.substring(3)}').snapshots().map((s) => s.data()?['durum'] == 'kabul');

  /// Arkadaşla sohbeti yoksa açar; kimliğini döndürür.
  @override
  Future<String> sohbetAc(String ben, Arkadaslik a) async {
    final id = ArkadasBackend.sohbetId(ben, a.digeri(ben));
    final ref = _db.collection('sohbetler').doc(id);
    final s = await ref.get().timeout(_sure);
    if (!s.exists) {
      await ref
          .set({
            'tur': 'arkadas',
            'uyeler': [a.a, a.b],
            'adlar': a.adlar,
            'guncellendi': FieldValue.serverTimestamp(),
            'son_mesaj': {'metin': '', 'gonderen': ''},
            'okundu': <String, Object>{},
          })
          .timeout(_sure);
    }
    return id;
  }

  /// Hesap silinirken: arkadaş kodu ve arkadaşlıklar kaldırılır.
  @override
  Future<void> hesapVerileriniSil(String uid) async {
    for (final d in (await _kodlarim(uid)).docs) {
      await d.reference.delete().timeout(_sure);
    }
    final q = await _liste.where('uyeler', arrayContains: uid).get().timeout(_sure);
    for (final d in q.docs) {
      await d.reference.delete().timeout(_sure);
    }
  }
}
