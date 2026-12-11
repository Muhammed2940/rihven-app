import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../dualar/data/dua_models.dart';
import '../data/takip_dualari.dart';
import '../data/takip_konumlari.dart';
import '../data/takip_metinleri.dart';
import 'konum_kaynagi.dart';
import 'takip_mantigi.dart';

enum TakipTuru { tavaf, say }

enum TakipKaynagi { elle, gps, demo }

/// Tavaf/Sa'y sayacının durumu: elle, GPS ya da demo kaynağıyla.
///
/// Gerçek sayım SharedPreferences'ta `sayac_tavaf` / `sayac_say` anahtarlarında
/// saklanır. Demo modu ayrı tutulur, gerçek sayıyı değiştirmez.
class TavafTakipKontrolcu extends ChangeNotifier {
  TavafTakipKontrolcu();

  static const _kTavaf = 'sayac_tavaf';
  static const _kSay = 'sayac_say';
  static const _kKaynak = 'sayac_takip_kaynagi';

  static const uzakEsigi = 2000.0; // m: Harem'den bu kadar uzaksa GPS sayımı yapılmaz.

  final tavaf = TavafSayaci();
  final say = SaySayaci();
  final _tavafBolge = BolgeFiltresi<TavafBolge>(TavafBolge.diger);
  final _sayBolge = BolgeFiltresi<SayBolge>(SayBolge.disarida);

  TakipTuru tur = TakipTuru.tavaf;
  TakipKaynagi kaynak = TakipKaynagi.elle;
  double demoHizi = 4;
  bool titresim = true;

  /// Son geçerli konum (yerel, m) ve doğruluk.
  Vec2? konum;
  double? dogruluk;

  /// İz (her tür için ayrı).
  final List<Vec2> izTavaf = [];
  final List<Vec2> izSay = [];

  String? durum;
  KonumDuasi? konumDuasi;

  KonumKaynagi? _kaynakNesnesi;
  StreamSubscription<KonumOrnegi>? _abone;
  bool _kapandi = false;

  TavafBolge get tavafBolge => _tavafBolge.deger;
  SayBolge get sayBolge => _sayBolge.deger;
  bool get hervele => tur == TakipTuru.say && sayBolge == SayBolge.yesil && kaynak != TakipKaynagi.elle;

  int get mevcut => tur == TakipTuru.tavaf ? tavaf.savt : say.savt;
  bool get bitti => mevcut >= 7;
  bool get basladi => tur == TakipTuru.tavaf ? tavaf.basladi : say.basladi;
  double get ilerleme => tur == TakipTuru.tavaf ? tavaf.ilerleme : say.ilerleme;
  List<Vec2> get iz => tur == TakipTuru.tavaf ? izTavaf : izSay;

  /// Devam eden şavtın dua bölümü.
  DuaBolumu get savtBolumu {
    if (tur == TakipTuru.tavaf) {
      final basladiMi = tavaf.basladi || tavaf.savt > 0;
      return TakipDualari.tavafSavtBolumu(bitti ? 8 : tavaf.savt + 1, basladi: basladiMi);
    }
    return TakipDualari.saySavtBolumu(bitti ? 8 : say.savt + 1);
  }

  // ---------------------------------------------------------------------------

  Future<void> yukle() async {
    try {
      final p = await SharedPreferences.getInstance();
      tavaf.elleAyarla(p.getInt(_kTavaf) ?? 0);
      say.elleAyarla(p.getInt(_kSay) ?? 0);
    } catch (_) {}
    _elleKonumDuasi();
    _bildir();
  }

  /// Son kullanılan kaynak (elle / gps). Demo hatırlanmaz.
  Future<TakipKaynagi> kayitliKaynak() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString(_kKaynak) == 'gps' ? TakipKaynagi.gps : TakipKaynagi.elle;
    } catch (_) {
      return TakipKaynagi.elle;
    }
  }

  Future<void> _kaydet() async {
    if (kaynak == TakipKaynagi.demo) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kTavaf, tavaf.savt);
      await p.setInt(_kSay, say.savt);
    } catch (_) {}
  }

  Future<void> _kaynagiKaydet() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kKaynak, kaynak == TakipKaynagi.gps ? 'gps' : 'elle');
    } catch (_) {}
  }

  void turSec(TakipTuru t) {
    if (t == tur) return;
    tur = t;
    konum = null;
    _tavafBolge.sifirla();
    _sayBolge.sifirla();
    if (kaynak == TakipKaynagi.demo) {
      _sayaciSifirla(t);
      iz.clear();
      _demoBaslat();
    }
    _elleKonumDuasi();
    _bildir();
  }

  /// Kaynağı değiştirir. GPS için izin önceden alınmış olmalı.
  Future<void> kaynakSec(TakipKaynagi k) async {
    final eski = kaynak;
    await _durdur();
    kaynak = k;
    konum = null;
    dogruluk = null;
    durum = null;
    _tavafBolge.sifirla();
    _sayBolge.sifirla();
    if (eski == TakipKaynagi.demo && k != TakipKaynagi.demo) {
      // Gerçek sayıya dön.
      tavaf.sifirla();
      say.sifirla();
      izTavaf.clear();
      izSay.clear();
      await yukle();
    }
    switch (k) {
      case TakipKaynagi.elle:
        _elleKonumDuasi();
        unawaited(_kaynagiKaydet());
      case TakipKaynagi.gps:
        durum = TakipMetin.gpsBekleniyor;
        konumDuasi = null;
        _baglan(GpsKonumKaynagi());
        unawaited(_kaynagiKaydet());
      case TakipKaynagi.demo:
        tavaf.sifirla();
        say.sifirla();
        izTavaf.clear();
        izSay.clear();
        konumDuasi = null;
        _demoBaslat();
    }
    _bildir();
  }

  void demoHiziAyarla(double h) {
    demoHizi = h;
    final k = _kaynakNesnesi;
    if (k is DemoKonumKaynagi) k.hiz = h;
    _bildir();
  }

  /// Demoyu baştan oynatır.
  void demoyuYenidenBaslat() {
    if (kaynak != TakipKaynagi.demo) return;
    _sayaciSifirla(tur);
    iz.clear();
    konumDuasi = null;
    _tavafBolge.sifirla();
    _sayBolge.sifirla();
    _demoBaslat();
    _bildir();
  }

  void dogrulukEsigiAyarla(double m) {
    tavaf.maxDogruluk = m;
    say.maxDogruluk = m;
    _bildir();
  }

  double get dogrulukEsigi => tavaf.maxDogruluk;

  void _demoBaslat() {
    unawaited(_durdur());
    final rota = tur == TakipTuru.tavaf ? TavafDemoRotasi() : SayDemoRotasi();
    _baglan(DemoKonumKaynagi(rota, hiz: demoHizi));
  }

  void _baglan(KonumKaynagi k) {
    _kaynakNesnesi = k;
    _abone = k.akis.listen(_isle, onError: (Object e) {
      durum = '$e';
      _bildir();
    });
  }

  Future<void> _durdur() async {
    final a = _abone;
    final k = _kaynakNesnesi;
    _abone = null;
    _kaynakNesnesi = null;
    final kapat = k?.durdur(); // demo zamanlayıcısı burada eşzamanlı durur
    await a?.cancel();
    await kapat;
  }

  // ---------------------------------------------------------------------------
  // Elle sayım
  // ---------------------------------------------------------------------------

  void arttir() => elleAyarla(mevcut + 1);
  void azalt() => elleAyarla(mevcut - 1);
  void sifirla() => elleAyarla(0);

  void elleAyarla(int n) {
    final onceki = mevcut;
    if (tur == TakipTuru.tavaf) {
      tavaf.elleAyarla(n);
    } else {
      say.elleAyarla(n);
    }
    if (mevcut == onceki) return;
    if (mevcut > onceki) _titret(mevcut >= 7 ? _Titresim.guclu : _Titresim.orta);
    if (kaynak == TakipKaynagi.elle) _elleKonumDuasi();
    if (kaynak != TakipKaynagi.elle) _duaGuncelle();
    unawaited(_kaydet());
    _bildir();
  }

  void _sayaciSifirla(TakipTuru t) => t == TakipTuru.tavaf ? tavaf.sifirla() : say.sifirla();

  /// Elle modda konum yoktur; sayıdan bulunulan yer çıkarılır.
  void _elleKonumDuasi() {
    if (kaynak != TakipKaynagi.elle) return;
    if (tur == TakipTuru.tavaf) {
      konumDuasi = tavaf.savt >= 7 ? TakipDualari.makamIbrahim : TakipDualari.hacerulEsved;
    } else {
      final n = say.savt;
      konumDuasi = n == 0
          ? TakipDualari.safaIlk
          : (n.isOdd ? TakipDualari.merve : TakipDualari.safa);
    }
  }

  // ---------------------------------------------------------------------------
  // Konum işleme
  // ---------------------------------------------------------------------------

  void _isle(KonumOrnegi o) {
    if (_kapandi) return;
    final p = haremCercevesi.yerel(o.nokta);
    dogruluk = o.dogruluk;
    if (p.uzunluk > uzakEsigi) {
      durum = TakipMetin.haremUzak;
      konum = null;
      _bildir();
      return;
    }
    final olay = tur == TakipTuru.tavaf ? tavaf.isle(p, o.dogruluk, o.zaman) : say.isle(p, o.dogruluk, o.zaman);
    switch (olay) {
      case Reddedildi(:final neden):
        durum = switch (neden) {
          Red.dogruluk => TakipMetin.gpsZayif,
          Red.sicrama => TakipMetin.gpsSicrama,
          Red.menzil => tur == TakipTuru.tavaf ? TakipMetin.metafDisi : TakipMetin.mesaDisi,
        };
        _bildir();
        return;
      case Basladi():
        durum = tur == TakipTuru.tavaf ? TakipMetin.tavafBasladi : TakipMetin.sayBasladi;
      case SavtTamam(:final savt):
        durum = null;
        _titret(savt >= 7 ? _Titresim.guclu : _Titresim.orta);
        unawaited(_kaydet());
      case Uyari():
        durum = TakipMetin.safadanBasla;
      case Kabul():
        if (durum == TakipMetin.gpsBekleniyor ||
            durum == TakipMetin.gpsZayif ||
            durum == TakipMetin.gpsSicrama ||
            durum == TakipMetin.metafDisi ||
            durum == TakipMetin.mesaDisi ||
            durum == TakipMetin.haremUzak) {
          durum = null;
        }
        if (tur == TakipTuru.tavaf && !tavaf.basladi) durum = TakipMetin.hacerdenBasla;
    }
    konum = p;
    _izEkle(p);
    _duaGuncelle(p);
    _bildir();
  }

  void _izEkle(Vec2 p) {
    final l = iz;
    if (l.isNotEmpty && l.last.mesafe(p) < 0.8) return;
    l.add(p);
    if (l.length > 600) l.removeRange(0, l.length - 600);
  }

  void _duaGuncelle([Vec2? p]) {
    final k = p ?? konum;
    if (k == null) return;
    KonumDuasi? yeni;
    var degisti = false;
    if (tur == TakipTuru.tavaf) {
      degisti = _tavafBolge.isle(tavaf.g.bolge(k, tavafBitti: tavaf.bitti));
      yeni = switch (_tavafBolge.deger) {
        TavafBolge.hacerulEsved => TakipDualari.hacerulEsved,
        TavafBolge.multezem => TakipDualari.multezem,
        TavafBolge.hicrIsmail => TakipDualari.hicrIsmail,
        TavafBolge.ruknYemani => TakipDualari.ruknYemani,
        TavafBolge.rabbena => TakipDualari.rabbena,
        TavafBolge.makam => TakipDualari.makamIbrahim,
        TavafBolge.diger => null,
      };
    } else {
      degisti = _sayBolge.isle(say.g.bolge(k));
      yeni = switch (_sayBolge.deger) {
        SayBolge.safa => say.savt == 0 ? TakipDualari.safaIlk : TakipDualari.safa,
        SayBolge.merve => TakipDualari.merve,
        SayBolge.yesil => TakipDualari.yesilIsiklar,
        SayBolge.yol || SayBolge.disarida => null,
      };
    }
    if (yeni?.id != konumDuasi?.id) {
      konumDuasi = yeni;
      if (yeni != null && degisti) _titret(_Titresim.hafif);
    }
  }

  void titresimAyarla(bool v) {
    titresim = v;
    _bildir();
  }

  void _titret(_Titresim t) {
    if (!titresim) return;
    switch (t) {
      case _Titresim.hafif:
        HapticFeedback.lightImpact();
      case _Titresim.orta:
        HapticFeedback.mediumImpact();
      case _Titresim.guclu:
        HapticFeedback.heavyImpact();
    }
  }

  void _bildir() {
    if (!_kapandi) notifyListeners();
  }

  @override
  void dispose() {
    _kapandi = true;
    unawaited(_durdur());
    super.dispose();
  }
}

enum _Titresim { hafif, orta, guclu }
