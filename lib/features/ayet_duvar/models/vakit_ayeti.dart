import '../../../common/constant/surahs_info.dart';

/// Duvar kâğıdının değiştiği beş vakit (güneş vakti hariç).
enum AyetVakti { imsak, ogle, ikindi, aksam, yatsi }

/// Duvar kâğıdına yazılan ayet (veya ardışık kısa ayetler).
class VakitAyeti {
  const VakitAyeti({
    required this.sure,
    required this.ayet,
    this.ayetSon,
    required this.ar,
    required this.tr,
    required this.en,
  });

  final int sure;
  final int ayet;

  /// Ardışık ayetlerde son ayet numarası.
  final int? ayetSon;

  /// Arapça (Uthmani, ayet sonu işaretli).
  final String ar;

  /// Diyanet İşleri meali.
  final String tr;

  /// Saheeh International.
  final String en;

  String get anahtar => '$sure:$ayet${ayetSon == null ? '' : '-$ayetSon'}';

  /// Arapça arayüzde meal gösterilmez (null).
  String? meal(String dil) => switch (dil) {
    'tr' => tr,
    'ar' => null,
    _ => en,
  };

  /// "Bakara, 153" / "Asr, 1–3".
  String kaynak(String dil) => '${surahName(sure, dil)}, $ayet${ayetSon == null ? '' : '–$ayetSon'}';
}

/// Duvar kâğıdının hedefi.
enum DuvarHedef { ikisi, ana, kilit }

/// Arka plan türü.
enum DuvarGorsel { gokyuzu, harem, karisik }

/// Kullanıcı ayarları (SharedPreferences `ayet_duvar_ayar`).
class AyetDuvarAyar {
  const AyetDuvarAyar({this.acik = false, this.hedef = DuvarHedef.ikisi, this.gorsel = DuvarGorsel.gokyuzu});

  final bool acik;
  final DuvarHedef hedef;
  final DuvarGorsel gorsel;

  AyetDuvarAyar kopya({bool? acik, DuvarHedef? hedef, DuvarGorsel? gorsel}) =>
      AyetDuvarAyar(acik: acik ?? this.acik, hedef: hedef ?? this.hedef, gorsel: gorsel ?? this.gorsel);

  Map<String, dynamic> toJson() => {'acik': acik, 'hedef': hedef.name, 'gorsel': gorsel.name};

  factory AyetDuvarAyar.fromJson(Map<String, dynamic> j) => AyetDuvarAyar(
    acik: j['acik'] == true,
    hedef: DuvarHedef.values.asNameMap()[j['hedef']] ?? DuvarHedef.ikisi,
    gorsel: DuvarGorsel.values.asNameMap()[j['gorsel']] ?? DuvarGorsel.gokyuzu,
  );
}

/// Planlanmış tek değişim: vakit girince [ayet] ve arka plan uygulanır.
class DuvarSlotu {
  const DuvarSlotu({required this.zaman, required this.vakit, required this.ayet, required this.fotograf});

  final DateTime zaman;
  final AyetVakti vakit;
  final VakitAyeti ayet;

  /// Harem fotoğrafının asset yolu; null ise vakte uygun gökyüzü çizilir.
  final String? fotograf;

  /// Dosya adı: aynı slot ve aynı içerik tekrar çizilmesin.
  String dosyaAdi(String dil) =>
      'ayet_${zaman.millisecondsSinceEpoch}_${ayet.anahtar.replaceAll(':', '_')}_${fotograf == null ? 'g' : fotograf!.split('/').last.split('.').first}_$dil.png';
}
