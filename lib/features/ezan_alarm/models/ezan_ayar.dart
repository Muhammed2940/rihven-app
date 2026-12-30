import '../data/ezan_sesleri.dart';

/// Hatırlatılan beş vakit. Sabah vaktinin girişi Diyanet'te "imsak", Ümmü'l-Kurâ'da fecirdir.
enum NamazVakti { sabah, ogle, ikindi, aksam, yatsi }

/// Uyarının türü.
/// - [bildirim]: normal bildirim (telefonun bildirim sesiyle).
/// - [ezan]: seçili müezzinin sesi çalar. Vaktinde tam ezan; vakitten önce ve vakit çıkmadan
///   önceki hatırlatmada yalnız ezanın başı (ilk tekbirler, ~20 sn) çalar, çünkü vakit girmeden
///   okunan ezan, ezan yerine geçmez.
enum UyariTuru { kapali, bildirim, ezan }

/// Ezan vakitlerinin hesaplandığı yer.
/// - [turkiye]: Diyanet, Namaz Vakitleri ekranında seçilen il/ilçe.
/// - [mekke], [medine]: Ümmü'l-Kurâ hesabı, cihazda (internetsiz).
enum EzanKonumu { turkiye, mekke, medine }

/// Uyarının vakte göre yeri.
enum UyariAni { once, vaktinde, cikis }

class VakitAyari {
  const VakitAyari({
    this.vaktinde = UyariTuru.ezan,
    this.onceTur = UyariTuru.kapali,
    this.onceDk = 15,
    this.cikisTur = UyariTuru.kapali,
    this.cikisDk = 30,
    this.sesId = kVarsayilanEzan,
  });

  final UyariTuru vaktinde;
  final UyariTuru onceTur;

  /// Vakitten kaç dakika önce.
  final int onceDk;
  final UyariTuru cikisTur;

  /// Vaktin çıkmasına kaç dakika kala.
  final int cikisDk;

  /// [kEzanSesleri] kimliği ya da cihazdan eklenen sesin kimliği (`ozel_...`).
  final String sesId;

  bool get hepsiKapali => vaktinde == UyariTuru.kapali && onceTur == UyariTuru.kapali && cikisTur == UyariTuru.kapali;

  VakitAyari copyWith({
    UyariTuru? vaktinde,
    UyariTuru? onceTur,
    int? onceDk,
    UyariTuru? cikisTur,
    int? cikisDk,
    String? sesId,
  }) => VakitAyari(
    vaktinde: vaktinde ?? this.vaktinde,
    onceTur: onceTur ?? this.onceTur,
    onceDk: onceDk ?? this.onceDk,
    cikisTur: cikisTur ?? this.cikisTur,
    cikisDk: cikisDk ?? this.cikisDk,
    sesId: sesId ?? this.sesId,
  );

  static UyariTuru _tur(Object? v, UyariTuru vars) =>
      UyariTuru.values.where((e) => e.name == v).firstOrNull ?? vars;

  factory VakitAyari.fromJson(Map<String, dynamic> j) => VakitAyari(
    vaktinde: _tur(j['v'], UyariTuru.ezan),
    onceTur: _tur(j['ot'], UyariTuru.kapali),
    onceDk: (j['od'] as num?)?.toInt() ?? 15,
    cikisTur: _tur(j['ct'], UyariTuru.kapali),
    cikisDk: (j['cd'] as num?)?.toInt() ?? 30,
    sesId: j['s'] as String? ?? kVarsayilanEzan,
  );

  Map<String, dynamic> toJson() => {
    'v': vaktinde.name,
    'ot': onceTur.name,
    'od': onceDk,
    'ct': cikisTur.name,
    'cd': cikisDk,
    's': sesId,
  };
}

class EzanAyar {
  const EzanAyar({
    this.acik = false,
    this.konum = EzanKonumu.mekke,
    this.vakitler = const {},
    this.ses = 0.8,
    this.sessizdeOkuma = true,
    this.titresim = true,
  });

  final bool acik;
  final EzanKonumu konum;
  final Map<NamazVakti, VakitAyari> vakitler;

  /// Ezan ses seviyesi 0..1 (alarm sesi kanalına göre).
  final double ses;

  /// Telefon sessiz / titreşimdeyken ezan çalmasın, yalnız bildirim gelsin.
  final bool sessizdeOkuma;
  final bool titresim;

  VakitAyari vakit(NamazVakti v) => vakitler[v] ?? const VakitAyari();

  EzanAyar copyWith({
    bool? acik,
    EzanKonumu? konum,
    Map<NamazVakti, VakitAyari>? vakitler,
    double? ses,
    bool? sessizdeOkuma,
    bool? titresim,
  }) => EzanAyar(
    acik: acik ?? this.acik,
    konum: konum ?? this.konum,
    vakitler: vakitler ?? this.vakitler,
    ses: ses ?? this.ses,
    sessizdeOkuma: sessizdeOkuma ?? this.sessizdeOkuma,
    titresim: titresim ?? this.titresim,
  );

  EzanAyar vakitDegistir(NamazVakti v, VakitAyari a) => copyWith(vakitler: {...vakitler, v: a});

  factory EzanAyar.fromJson(Map<String, dynamic> j) {
    final vm = <NamazVakti, VakitAyari>{};
    final raw = j['vakitler'];
    if (raw is Map) {
      for (final v in NamazVakti.values) {
        final x = raw[v.name];
        if (x is Map) vm[v] = VakitAyari.fromJson(Map<String, dynamic>.from(x));
      }
    }
    return EzanAyar(
      acik: j['acik'] == true,
      konum: EzanKonumu.values.where((e) => e.name == j['konum']).firstOrNull ?? EzanKonumu.mekke,
      vakitler: vm,
      ses: (j['ses'] as num?)?.toDouble().clamp(0.05, 1.0) ?? 0.8,
      sessizdeOkuma: j['sessiz'] != false,
      titresim: j['titresim'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'acik': acik,
    'konum': konum.name,
    'vakitler': {for (final e in vakitler.entries) e.key.name: e.value.toJson()},
    'ses': ses,
    'sessiz': sessizdeOkuma,
    'titresim': titresim,
  };
}

/// Planlanmış tek bir uyarı (ekrandaki "sıradaki uyarılar" ve Android'e verilen liste).
class EzanUyarisi {
  const EzanUyarisi({
    required this.zaman,
    required this.vakit,
    required this.an,
    required this.tur,
    required this.vakitSaati,
    this.dakika = 0,
  });

  final DateTime zaman;
  final NamazVakti vakit;
  final UyariAni an;
  final UyariTuru tur;

  /// Vaktin (ya da çıkışın) kendisi; "Öğle 12:58" gibi metinler için.
  final DateTime vakitSaati;

  /// [UyariAni.once] / [UyariAni.cikis] için dakika.
  final int dakika;
}
