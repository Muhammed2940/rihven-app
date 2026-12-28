import 'package:hijri/hijri_calendar.dart';

/// Haccın gün gün akışında bir durak: hangi Zilhicce günü(leri), hangi ilmihal konusu.
enum HacAsama { terviye, arefe, muzdelife, bayram, tesrik, veda }

extension HacAsamaKonu on HacAsama {
  /// `assets/ilmihal/hac_tr.json` içindeki konu kimliği.
  String get konuId => switch (this) {
    HacAsama.terviye => 'terviye',
    HacAsama.arefe => 'arefe',
    HacAsama.muzdelife => 'muzdelife',
    HacAsama.bayram => 'bayram',
    HacAsama.tesrik => 'teshrik',
    HacAsama.veda => 'veda',
  };

  /// Aşamanın başladığı Zilhicce günü (veda tavafı için null: tarih kişiye göre değişir).
  int? get zilhicce => switch (this) {
    HacAsama.terviye => 8,
    HacAsama.arefe => 9,
    HacAsama.muzdelife => 9,
    HacAsama.bayram => 10,
    HacAsama.tesrik => 11,
    HacAsama.veda => null,
  };
}

/// Yaklaşan (veya süren) hac döneminin miladi tarihleri; Ümmü'l-Kurâ hicri takviminden
/// her yıl yeniden hesaplanır. 13 Zilhicce geçince bir sonraki hicri yıla geçer.
class HacTakvimi {
  HacTakvimi._(this.hicriYil, this._bugun);

  factory HacTakvimi.hesapla({DateTime? bugun}) {
    final n = bugun ?? DateTime.now();
    final b = DateTime(n.year, n.month, n.day);
    final h = HijriCalendar.fromDate(b);
    final yil = (h.hMonth == 12 && h.hDay > 13) ? h.hYear + 1 : h.hYear;
    return HacTakvimi._(yil, b);
  }

  final int hicriYil;
  final DateTime _bugun;

  /// Hicri yılın verilen ay/gününün miladi karşılığı (saatsiz).
  DateTime tarih(int ay, int gun) {
    final m = HijriCalendar().hijriToGregorian(hicriYil, ay, gun);
    return DateTime(m.year, m.month, m.day);
  }

  DateTime zilhicce(int gun) => tarih(12, gun);

  DateTime get terviye => zilhicce(8);
  DateTime get arefe => zilhicce(9);
  DateTime get bayram => zilhicce(10);
  DateTime get sonGun => zilhicce(13);

  /// Arefe gününe kalan gün (bugün Arefe ise 0, geçtiyse negatif).
  int get arefeyeKalan => arefe.difference(_bugun).inDays;

  /// Hac ayları (1 Şevval – 13 Zilhicce) içinde miyiz?
  bool get mevsimde => !_bugun.isBefore(tarih(10, 1)) && !_bugun.isAfter(sonGun);

  /// Ana sayfa kartı: hacı adayları aylar önce hazırlandığından Arefe'ye 180 gün kala görünür.
  bool get anaSayfadaGoster => !_bugun.isAfter(sonGun) && arefeyeKalan <= 180;

  /// Bugün haccın menâsik günlerinden biriyse o aşama (8–13 Zilhicce).
  HacAsama? get bugunkuAsama {
    if (_bugun.isBefore(terviye) || _bugun.isAfter(sonGun)) return null;
    final g = _bugun.difference(zilhicce(1)).inDays + 1;
    return switch (g) {
      8 => HacAsama.terviye,
      9 => HacAsama.arefe,
      10 => HacAsama.bayram,
      _ => HacAsama.tesrik,
    };
  }

  /// Aşamanın gösterilecek tarih aralığı (başlangıç, bitiş); veda için null.
  (DateTime, DateTime)? aralik(HacAsama a) => switch (a) {
    HacAsama.terviye => (terviye, terviye),
    HacAsama.arefe => (arefe, arefe),
    HacAsama.muzdelife => (arefe, bayram),
    HacAsama.bayram => (bayram, bayram),
    HacAsama.tesrik => (zilhicce(11), sonGun),
    HacAsama.veda => null,
  };
}
