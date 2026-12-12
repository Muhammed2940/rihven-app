import 'package:flutter/foundation.dart';

import '../../dualar/data/quran_text_repository.dart';

/// Arapça arama normalizasyonu (yalnız arama içindir; ekranda orijinal metin gösterilir).
///
/// - Harekeler, tecvid ve Uthmani durak işaretleri, tatweel atılır.
/// - Elif çeşitleri (أ إ آ ٱ) → ا, ى → ي, ة → ه, ؤ → و, ئ → ي.
/// - Uthmani'deki küçük üst elif (U+0670) için iki biçim: atılmış (ذلك, هذا) ve
///   elife çevrilmiş (العالمين). Sorgu ikisinden birinde geçerse eşleşir.
String arapcaNormal(String s, {bool ustElifiYaz = false}) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r == 0x0670) {
      if (ustElifiYaz) b.writeCharCode(0x0627);
      continue;
    }
    if ((r >= 0x064B && r <= 0x065F) || // harekeler
        (r >= 0x06D6 && r <= 0x06ED) || // Uthmani durak/tecvid işaretleri, küçük vav/ye
        r == 0x0640 || // tatweel
        r == 0x0610 || (r >= 0x0611 && r <= 0x061A)) {
      continue;
    }
    switch (r) {
      case 0x0622 || 0x0623 || 0x0625 || 0x0671 || 0x0672 || 0x0673:
        b.writeCharCode(0x0627);
      case 0x0649:
        b.writeCharCode(0x064A);
      case 0x0629:
        b.writeCharCode(0x0647);
      case 0x0624:
        b.writeCharCode(0x0648);
      case 0x0626:
        b.writeCharCode(0x064A);
      default:
        b.writeCharCode(r);
    }
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Latin okunuş araması için sadeleştirme: "el-Mü'min" → "elmumin".
String latinNormal(String s) {
  const harita = {
    'â': 'a', 'î': 'i', 'û': 'u', 'ü': 'u', 'ö': 'o', 'ı': 'i', 'İ': 'i', 'ş': 's', 'ç': 'c', 'ğ': 'g',
  };
  final k = s.toLowerCase();
  final b = StringBuffer();
  for (final ch in k.split('')) {
    final m = harita[ch] ?? ch;
    if (RegExp(r'[a-z0-9]').hasMatch(m)) b.write(m);
  }
  return b.toString();
}

/// Tek arama sonucu.
class AyetSonucu {
  const AyetSonucu(this.sure, this.ayet, this.metin);

  final int sure;
  final int ayet;

  /// Değiştirilmemiş Uthmani metin.
  final String metin;
}

class _Kayit {
  const _Kayit(this.sure, this.ayet, this.a, this.b, this.k);

  final int sure;
  final int ayet;
  final String a;
  final String b;

  /// Kelime anahtarları (dinleyerek eşleştirme için).
  final Set<String> k;
}

/// Kelime anahtarı: normalize + baştaki و/ف ve ال atılır (konuşma tanıma farklarını tolere eder).
String kelimeAnahtari(String w) {
  var k = w;
  if (k.length > 3 && (k.startsWith('و') || k.startsWith('ف'))) k = k.substring(1);
  if (k.length > 3 && k.startsWith('ال')) k = k.substring(2);
  return k;
}

Set<String> _anahtarlar(String a, String b) => {
      for (final w in '$a $b'.split(' '))
        if (w.length >= 2) kelimeAnahtari(w),
    };

/// Dinleyerek bulunan olası ayet: [kapsama] sorgu kelimelerinin ayette bulunma oranı (0..1).
/// Olasılık değildir; yalnız sıralama içindir.
class OlasiAyet {
  const OlasiAyet(this.sonuc, this.kapsama, {this.sonrakiyleBirlikte = false});

  final AyetSonucu sonuc;
  final double kapsama;

  /// Okuyuş bir sonraki ayete de taşıyor.
  final bool sonrakiyleBirlikte;
}

/// Tanzil metninden yerel ayet arama dizini (ilk kullanımda arka planda kurulur).
class AyetArama {
  AyetArama._();

  static final AyetArama instance = AyetArama._();

  List<_Kayit>? _dizin;
  QuranText? _metin;
  Future<void>? _kuruluyor;

  Future<void> hazirla() => _kuruluyor ??= _kur();

  Future<void> _kur() async {
    final metin = await QuranTextRepository.instance.load();
    final girdiler = <(int, int, String)>[];
    for (var s = 1; s <= 114; s++) {
      final ayetler = metin.surahs[s - 1];
      for (var a = 1; a <= ayetler.length; a++) {
        girdiler.add((s, a, ayetler[a - 1]));
      }
    }
    _dizin = await compute(_dizinKur, girdiler);
    _metin = metin;
    final ters = <String, List<int>>{};
    for (var i = 0; i < _dizin!.length; i++) {
      for (final k in _dizin![i].k) {
        (ters[k] ??= <int>[]).add(i);
      }
    }
    _ters = ters;
  }

  Map<String, List<int>>? _ters;

  /// Konuşma tanımadan gelen metne en çok benzeyen ayetler ("Shazam" mantığı).
  /// En az 3 anlamlı kelime gerekir; kapsaması [esik] altındakiler elenir.
  Future<List<OlasiAyet>> dinlemeEslestir(String duyulan, {int adet = 5, double esik = 0.5}) async {
    await hazirla();
    final q = {
      for (final w in arapcaNormal(duyulan).split(' '))
        if (w.length >= 2) kelimeAnahtari(w),
    };
    if (q.length < 3) return const [];
    final d = _dizin!;
    // Ters dizinle aday ayetler (en az bir ortak kelime).
    final isabet = <int, int>{};
    for (final k in q) {
      for (final i in _ters![k] ?? const <int>[]) {
        isabet[i] = (isabet[i] ?? 0) + 1;
      }
    }
    final adaylar = isabet.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final sonuc = <OlasiAyet>[];
    final goruldu = <int>{};
    for (final e in adaylar.take(80)) {
      final i = e.key;
      final tek = q.where(d[i].k.contains).length / q.length;
      var iki = 0.0;
      if (i + 1 < d.length && d[i + 1].sure == d[i].sure) {
        final birlesik = {...d[i].k, ...d[i + 1].k};
        iki = q.where(birlesik.contains).length / q.length;
      }
      final iyi = iki > tek + 0.15 ? iki : tek;
      if (iyi < esik || !goruldu.add(i)) continue;
      sonuc.add(OlasiAyet(
        AyetSonucu(d[i].sure, d[i].ayet, _metin!.ayahText(d[i].sure, d[i].ayet)),
        iyi,
        sonrakiyleBirlikte: iki > tek + 0.15,
      ));
    }
    sonuc.sort((a, b) {
      final c = b.kapsama.compareTo(a.kapsama);
      if (c != 0) return c;
      final s = a.sonuc.sure.compareTo(b.sonuc.sure);
      return s != 0 ? s : a.sonuc.ayet.compareTo(b.sonuc.ayet);
    });
    return sonuc.take(adet).toList();
  }

  /// En az 2 harflik sorgu; en fazla [limit] sonuç (mushaf sırasıyla).
  /// Dönüş: (sonuçlar, toplam eşleşme sayısı).
  Future<(List<AyetSonucu>, int)> ara(String sorgu, {int limit = 100}) async {
    await hazirla();
    final q = arapcaNormal(sorgu);
    if (q.replaceAll(' ', '').length < 2) return (const <AyetSonucu>[], 0);
    final sonuc = <AyetSonucu>[];
    var toplam = 0;
    for (final k in _dizin!) {
      if (k.a.contains(q) || k.b.contains(q)) {
        toplam++;
        if (sonuc.length < limit) sonuc.add(AyetSonucu(k.sure, k.ayet, _metin!.ayahText(k.sure, k.ayet)));
      }
    }
    return (sonuc, toplam);
  }
}

List<_Kayit> _dizinKur(List<(int, int, String)> girdiler) => [
      for (final (s, a, t) in girdiler)
        () {
          final na = arapcaNormal(t);
          final nb = arapcaNormal(t, ustElifiYaz: true);
          return _Kayit(s, a, na, nb, _anahtarlar(na, nb));
        }(),
    ];
