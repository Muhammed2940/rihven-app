import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../common/services/local_notification_service.dart';
import '../../../core/providers/locale_provider.dart';
import '../../auth/models/user_model.dart';
import '../mesh/mesh_chat.dart';
import 'arkadas_backend.dart';
import 'mesaj_backend.dart';
import 'mesaj_models.dart';

export 'mesaj_models.dart';

/// Mesajlaşma: okunmamış rozeti ve yerel bildirimler. Veri erişimi [MesajBackend] (Firestore ya da API).
/// İnternet yokken mesajlar [MeshChat] ile Bluetooth/yerel ağdan gider; ağdan gelenler sunucu
/// akışlarına eklenir (aynı mesaj iki kez görünmez), internet gelince sunucuya yazılır.
class MesajService {
  MesajService._();
  static final instance = MesajService._();

  MesajBackend get _b => MesajBackend.instance;
  MeshChat get _ag => MeshChat.instance;

  /// Kaynak akışın son değerini ağ katmanı her değiştiğinde [f] ile yeniden yayar.
  Stream<T> _agla<T>(Stream<T> kaynak, T Function(T) f) {
    late final StreamController<T> c;
    StreamSubscription<T>? sub;
    T? son;
    var geldi = false;
    void yay() {
      if (geldi && !c.isClosed) c.add(f(son as T));
    }

    c = StreamController<T>(
      onListen: () {
        _ag.addListener(yay);
        sub = kaynak.listen(
          (v) {
            son = v;
            geldi = true;
            yay();
          },
          onError: c.addError,
          onDone: c.close,
        );
      },
      onCancel: () async {
        _ag.removeListener(yay);
        await sub?.cancel();
      },
    );
    return c.stream;
  }

  Sohbet? _uygulaTek(Sohbet? s) => s == null || _ben.isEmpty ? s : _ag.uygula(s, _ben);
  List<Sohbet> _uygula(List<Sohbet> l) {
    if (_ben.isEmpty) return l;
    final out = [for (final s in l) _ag.uygula(s, _ben)];
    out.sort((a, b) => (b.guncellendi ?? DateTime(2000)).compareTo(a.guncellendi ?? DateTime(2000)));
    return out;
  }

  /// Ağ katmanı için oturumdaki kullanıcı (izle ile gelir).
  String _ben = '';

  static String grupId(String agencyId) => 'ag_$agencyId';

  static String dmId(String a, String b) {
    final l = [a, b]..sort();
    return 'dm_${l[0]}_${l[1]}';
  }

  /// Toplam okunmamış sohbet sayısı (ana sayfa rozeti).
  final okunmamis = ValueNotifier<int>(0);

  /// Şu an açık olan sohbet (bildirim gösterilmez).
  String? acikSohbet;

  StreamSubscription<Object?>? _grupSub, _dmSub, _istekSub, _oturumSub;
  String? _izlenen;
  Sohbet? _grup;
  List<Sohbet> _dmler = const [];
  List<Arkadaslik> _istekler = const [];
  final _sonBildirilen = <String, DateTime>{};
  final _bilinenIstekler = <String>{};
  bool _ilkGrup = true, _ilkDm = true, _ilkIstek = true;

  /// Grup, birebir ve arkadaş sohbetleri ile gelen arkadaşlık isteklerini izler; okunmamışları sayar,
  /// yeni mesajı/isteği yerel bildirimle gösterir. Acentesi olmayan kullanıcıda [agencyId] boştur.
  void izle({required String uid, required String agencyId, required String grupAdi}) {
    final anahtar = '$uid|$agencyId';
    if (_izlenen == anahtar) return;
    durdur();
    _izlenen = anahtar;
    _ben = uid;
    _ilkGrup = _ilkDm = _ilkIstek = true;
    // Çıkışta dinleyiciler kapanır; aynı kullanıcı yeniden girince yeniden kurulabilsin.
    _oturumSub = _b.oturumKapandi().listen((_) => durdur());
    _istekSub = ArkadasBackend.instance.arkadasliklar(uid).listen((l) {
      _istekler = [
        for (final a in l)
          if (a.gelenIstek(uid)) a,
      ];
      for (final a in _istekler) {
        if (!_bilinenIstekler.add(a.id) || _ilkIstek) continue;
        LocalNotificationService.show(
          l10n.mesajFriendRequestTitle,
          l10n.mesajFriendRequestBody(a.digerAd(uid)),
          key: 'arkadas_${a.id}',
        );
      }
      // Silinen istek yeniden gelirse yine bildirilsin.
      _bilinenIstekler.retainAll(_istekler.map((a) => a.id).toSet());
      _ilkIstek = false;
      _say(uid);
    }, onError: (Object e) => debugPrint('Arkadaşlık istekleri izlenemedi: $e'));
    if (agencyId.isNotEmpty) {
      _grupSub = _b.grup(agencyId).listen((s) {
        _grup = s;
        _guncelle(uid, grupAdi, ilk: _ilkGrup);
        _ilkGrup = false;
      }, onError: (Object e) => debugPrint('Grup sohbeti izlenemedi: $e'));
    }
    // Acentesiz kullanıcı yalnız arkadaş sohbetlerini listeleyebilir (kural `tur` filtresi ister).
    final birebirler = agencyId.isEmpty ? arkadasSohbetleri(uid) : _uyesiOldugum(uid);
    _dmSub = birebirler.listen((l) {
      _dmler = l;
      // İnternetsiz birebir için karşı tarafların açık anahtarları (internet varken) alınır.
      _ag.kisiler([
        for (final s in l)
          if (s.digeri(uid).isNotEmpty) (uid: s.digeri(uid), ad: s.adlar[s.digeri(uid)] ?? ''),
      ]);
      _guncelle(uid, grupAdi, ilk: _ilkDm);
      _ilkDm = false;
    }, onError: (Object e) => debugPrint('Birebir sohbetler izlenemedi: $e'));
  }

  void durdur() {
    _grupSub?.cancel();
    _dmSub?.cancel();
    _istekSub?.cancel();
    _oturumSub?.cancel();
    _grupSub = _dmSub = _istekSub = _oturumSub = null;
    _izlenen = null;
    _ben = '';
    _grup = null;
    _dmler = const [];
    _istekler = const [];
    _sonBildirilen.clear();
    _bilinenIstekler.clear();
    okunmamis.value = 0;
  }

  /// Rozet: okunmamış sohbetler + bekleyen arkadaşlık istekleri.
  void _say(String uid) =>
      okunmamis.value = [?_grup, ..._dmler].where((s) => s.okunmadi(uid)).length + _istekler.length;

  void _guncelle(String uid, String grupAdi, {required bool ilk}) {
    final hepsi = [?_grup, ..._dmler];
    _say(uid);
    for (final s in hepsi) {
      final g = s.guncellendi;
      if (g == null || !s.okunmadi(uid)) continue;
      final once = _sonBildirilen[s.id];
      _sonBildirilen[s.id] = g;
      // Açılışta eski okunmamışlar için bildirim yağdırma; yalnız sonradan gelenler.
      if (ilk || (once != null && !g.isAfter(once)) || acikSohbet == s.id) continue;
      final kim = s.grup ? grupAdi : s.baslik(uid, grupAdi);
      LocalNotificationService.show(kim, s.sonMetin, key: 'mesaj_${s.id}');
    }
  }

  Stream<Sohbet?> grup(String agencyId) => _agla(_b.grup(agencyId), _uygulaTek);

  /// Tek sohbet (sohbet ekranının başlığı ve okundu bilgisi).
  Stream<Sohbet?> sohbet(String sohbetId) => _agla(_b.sohbet(sohbetId), _uygulaTek);

  /// Acente içi birebir sohbetler (arkadaş sohbetleri hariç).
  Stream<List<Sohbet>> dmler(String uid) => _uyesiOldugum(uid).map(
    (l) => [
      for (final s in l)
        if (s.tur == SohbetTuru.dm) s,
    ],
  );

  Stream<List<Sohbet>> arkadasSohbetleri(String uid) => _agla(_b.arkadasSohbetleri(uid), _uygula);

  /// Acenteli kullanıcının üyesi olduğu bütün iki kişilik sohbetler.
  Stream<List<Sohbet>> _uyesiOldugum(String uid) => _agla(_b.uyesiOldugum(uid), _uygula);

  /// Sunucudaki mesajlar + ağdan gelenler + sunucuya henüz çıkmamış kendi mesajlarımız.
  Stream<List<Mesaj>> mesajlar(String sohbetId, {int limit = 200}) =>
      _agla(_b.mesajlar(sohbetId, limit: limit), (l) => _ag.birlestir(sohbetId, l));

  /// İnternet yok: mesaj ağdan gider (bu sohbet için anahtar varsa).
  bool agdanGider(String sohbetId) => !_ag.internet && _ag.yazilabilir(sohbetId);

  /// Acente grubu yoksa oluşturur.
  Future<void> grubuHazirla(String agencyId) => _b.grubuHazirla(agencyId);

  /// Birebir sohbeti yoksa açar; kimliğini döndürür.
  Future<String> dmAc({
    required String ben,
    required String benAd,
    required String diger,
    required String digerAd,
    required String agencyId,
  }) => _b.dmAc(ben: ben, benAd: benAd, diger: diger, digerAd: digerAd, agencyId: agencyId);

  Future<void> gonder({
    required String sohbetId,
    required String ben,
    required String benAd,
    required String metin,
    double? lat,
    double? lng,
    required String onizleme,
  }) async {
    if (agdanGider(sohbetId)) {
      await _ag.gonder(sohbetId: sohbetId, metin: metin, lat: lat, lng: lng, onizleme: onizleme);
      return;
    }
    final f = _b.gonder(
      sohbetId: sohbetId,
      ben: ben,
      benAd: benAd,
      metin: metin,
      lat: lat,
      lng: lng,
      onizleme: onizleme,
    );
    // İnternet yok ve ağ yolu yok: Firestore yazmayı kuyruğa alır ama sunucu onayı gelene kadar
    // beklenmez (yazı alanı takılı kalmasın). API ise ağ hatası verir.
    if (!_ag.internet) {
      await f.timeout(const Duration(seconds: 8), onTimeout: () {});
      return;
    }
    await f;
  }

  Future<void> okundu(String sohbetId, String ben) {
    _ag.okunduYap(sohbetId);
    return _b.okundu(sohbetId, ben);
  }

  Future<void> sil(String sohbetId, String mesajId) => _b.sil(sohbetId, mesajId);

  /// Yeni birebir için seçilebilecek kişiler.
  Future<List<UserModel>> kisiler(UserModel ben) => _b.kisiler(ben);
}
