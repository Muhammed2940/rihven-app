/// Ezan sesleri kataloğu (müezzin / kurra seçimi).
///
/// İki ses uygulamanın içinde gelir (internetsiz ilk kurulumda da ezan okunsun diye):
/// Mescid-i Nebevî ve Türkiye ezanı. Diğerleri seçilince bir kez indirilir ve cihazda saklanır.
///
/// Kaynak: github.com/Kiwifu/adhan-mp3 ("Free for Islamic apps, prayer-time software, and
/// personal use"). Adres belirli bir işleme (commit) sabitlenmiştir; depo değişse de dosya
/// adresi bozulmaz. Süre ve boyutlar indirilen dosyalardan ölçülmüştür (30 Aralık 2026).
library;

enum EzanUlke { turkiye, mekke, medine, suudi, misir, yemen, kuveyt, kudus }

class EzanSesi {
  const EzanSesi({
    required this.id,
    required this.ad,
    required this.unvan,
    required this.ulke,
    required this.sure,
    required this.boyutKb,
    this.dosya,
    this.asset,
    this.sabah = false,
  });

  final String id;

  /// Okuyanın adı (Türkçe yazımıyla).
  final String ad;

  /// Kısa açıklama: görevi / okunduğu yer.
  final String unvan;
  final EzanUlke ulke;

  /// Saniye.
  final int sure;
  final int boyutKb;

  /// Kaynak depodaki dosya adı (indirilecekse).
  final String? dosya;

  /// Uygulamayla gelen ses (assets/ezan/...).
  final String? asset;

  /// Sabah ezanı ("es-salâtu hayrun mine'n-nevm" içerir): yalnız sabah vaktinde önerilir.
  final bool sabah;

  bool get gomulu => asset != null;

  static const _kaynak = 'https://raw.githubusercontent.com/Kiwifu/adhan-mp3/b9180a2bb769f74cff8e378ef2cc7aaf8db5cd5b/';

  String? get url => dosya == null ? null : '$_kaynak${Uri.encodeComponent(dosya!)}';

  String get sureEtiketi => '${sure ~/ 60}:${(sure % 60).toString().padLeft(2, '0')}';
}

const kVarsayilanEzan = 'medine_nebevi';
const kVarsayilanTurkEzan = 'tr_klasik';

const kEzanSesleri = <EzanSesi>[
  // ── Türkiye
  EzanSesi(
    id: 'tr_klasik',
    ad: 'Türkiye ezanı',
    unvan: 'Türk ezan üslubu, klasik makam',
    ulke: EzanUlke.turkiye,
    sure: 178,
    boyutKb: 352,
    asset: 'assets/ezan/istanbul.mp3',
  ),
  EzanSesi(
    id: 'tr_duman',
    ad: 'A. Duman',
    unvan: 'Türk ezan üslubu, uzun okuyuş',
    ulke: EzanUlke.turkiye,
    sure: 295,
    boyutKb: 4606,
    dosya: 'Anuar_Duman_-_Turkey_(أنوار_دومان_-_تركيا).mp3',
  ),
  EzanSesi(
    id: 'tr_kisa',
    ad: 'Türkiye ezanı (kısa)',
    unvan: 'Türk ezan üslubu, kısa okuyuş',
    ulke: EzanUlke.turkiye,
    sure: 47,
    boyutKb: 96,
    dosya: 'Adhan_Turkey_2_(أذان_تركيا).mp3',
  ),
  // ── Mekke · Mescid-i Haram
  EzanSesi(
    id: 'mekke_ali_molla',
    ad: 'Ali Ahmed Molla',
    unvan: 'Mescid-i Haram başmüezzini',
    ulke: EzanUlke.mekke,
    sure: 246,
    boyutKb: 481,
    dosya: 'Ali_Ibn_Ahmad_Mala_1_-_Al_Haram_Al_Maki_(علي_بن_أحمد_ملا_-_الحرم_المكي).mp3',
  ),
  EzanSesi(
    id: 'mekke_ali_molla_2',
    ad: 'Ali Ahmed Molla (2)',
    unvan: 'Mescid-i Haram başmüezzini',
    ulke: EzanUlke.mekke,
    sure: 215,
    boyutKb: 420,
    dosya: 'Ali_Ibn_Ahmad_Mala_2_-_Al_Haram_Al_Maki_(علي_بن_أحمد_ملا_-_الحرم_المكي).mp3',
  ),
  EzanSesi(
    id: 'mekke_nayif_feyde',
    ad: 'Nâyif Feyde',
    unvan: 'Mescid-i Haram müezzini',
    ulke: EzanUlke.mekke,
    sure: 211,
    boyutKb: 411,
    dosya: 'Nayf_Fedah_-_Al_Haram_Al_Maki_(نايف_فداح_-_الحرم_المكي).mp3',
  ),
  EzanSesi(
    id: 'mekke_faruk_hadravi',
    ad: 'Fârûk Hadravî',
    unvan: 'Mescid-i Haram müezzini',
    ulke: EzanUlke.mekke,
    sure: 280,
    boyutKb: 546,
    dosya: 'Faruq_Abdul_Rahman_Hadrawe_-_Al_Haram_Al_Maki_(فاروق_عبدالرحمن_حضراوي_-_الحرم_المكي).mp3',
  ),
  EzanSesi(
    id: 'mekke_asim_buhari',
    ad: 'Âsım Buhârî',
    unvan: 'Mescid-i Haram müezzini',
    ulke: EzanUlke.mekke,
    sure: 282,
    boyutKb: 550,
    dosya: 'Assem_Bukhrare_-_Al_Haram_Al_Maki_(عاصم_بخراري_-_الحرم_المكي).mp3',
  ),
  EzanSesi(
    id: 'mekke_halil_reml',
    ad: 'Muhammed Halîl Reml',
    unvan: 'Mescid-i Haram müezzini',
    ulke: EzanUlke.mekke,
    sure: 192,
    boyutKb: 375,
    dosya: 'Muhammad_Khaleel_Raml_-_Al_Haram_Al_Maki_(محمد_خليل_رمل_-_الحرم_المكي).mp3',
  ),
  EzanSesi(
    id: 'mekke_sureyhi',
    ad: 'Abdülmecîd es-Süreyhî',
    unvan: 'Mescid-i Nebevî müezzini',
    ulke: EzanUlke.medine,
    sure: 206,
    boyutKb: 810,
    dosya: 'Abdul_Majid_Al_Surehi_1_(عبدالمجيد_السريحي).mp3',
  ),
  EzanSesi(
    id: 'mekke_sabah',
    ad: 'Mescid-i Haram sabah ezanı',
    unvan: 'Mekke, fecir ezanı',
    ulke: EzanUlke.mekke,
    sure: 223,
    boyutKb: 439,
    dosya: 'Adhan_Fajr_Al_Haram_Al_Maki_(أذان_الفجر_الحرم_المكي).mp3',
    sabah: true,
  ),
  EzanSesi(
    id: 'suud_katami',
    ad: 'Nâsır el-Katâmî',
    unvan: 'Suudi kurra, Riyad',
    ulke: EzanUlke.suudi,
    sure: 132,
    boyutKb: 518,
    dosya: 'Nasser_Al_Qatami_-_HQ_(ناصر_القطامي).mp3',
  ),
  EzanSesi(
    id: 'suud_devseri',
    ad: 'Yâsir ed-Devserî',
    unvan: 'Mescid-i Haram imamı',
    ulke: EzanUlke.mekke,
    sure: 182,
    boyutKb: 1429,
    dosya: 'Yasser_Al-Dosari_-_Saudi_Arabia_(ياسر_الدوسري_-_المملكة_العربية_السعودية).mp3',
  ),
  // ── Medine · Mescid-i Nebevî
  EzanSesi(
    id: 'medine_nebevi',
    ad: 'Mescid-i Nebevî ezanı',
    unvan: 'Medine-i Münevvere',
    ulke: EzanUlke.medine,
    sure: 190,
    boyutKb: 371,
    asset: 'assets/ezan/medine.mp3',
  ),
  EzanSesi(
    id: 'medine_nebevi_2',
    ad: 'Mescid-i Nebevî ezanı (2)',
    unvan: 'Medine-i Münevvere',
    ulke: EzanUlke.medine,
    sure: 236,
    boyutKb: 464,
    dosya: 'Adhan_Al_Haram_Al_Madani_-_Al_Madinah_2_(أذان_الحرم_المدني_-_المدينة_المنورة).mp3',
  ),
  EzanSesi(
    id: 'medine_sabah',
    ad: 'Mescid-i Nebevî sabah ezanı',
    unvan: 'Medine, fecir ezanı',
    ulke: EzanUlke.medine,
    sure: 279,
    boyutKb: 549,
    dosya: 'Adhan_Fajr_Al_Haram_Al_Madani_(أذان_الفجر_الحرم_المدني).mp3',
    sabah: true,
  ),
  // ── Mısır
  EzanSesi(
    id: 'misir_abdulbasit',
    ad: 'Abdülbâsıt Abdüssamed',
    unvan: 'Mısırlı kurra',
    ulke: EzanUlke.misir,
    sure: 245,
    boyutKb: 478,
    dosya: 'Abdulbasit_Abdusamad_1_-_Egypt_(عبد_الباسط_عبد_الصمد_-_مصر).mp3',
  ),
  EzanSesi(
    id: 'misir_abdulbasit_sabah',
    ad: 'Abdülbâsıt Abdüssamed (sabah)',
    unvan: 'Mısırlı kurra, fecir ezanı',
    ulke: EzanUlke.misir,
    sure: 193,
    boyutKb: 3023,
    dosya: 'Abdulbasit_Abdusamad_7_-_Fajr_Egypt_(عبد_الباسط_عبد_الصمد_-_فجر_مصر).mp3',
    sabah: true,
  ),
  EzanSesi(
    id: 'misir_rifat',
    ad: 'Muhammed Rif\'at',
    unvan: 'Mısırlı kurra, Kahire',
    ulke: EzanUlke.misir,
    sure: 204,
    boyutKb: 402,
    dosya: 'Muhammad_Refaat_-_Cairo_(محمد_رفعت_-_القاهرة).mp3',
  ),
  EzanSesi(
    id: 'misir_minsavi',
    ad: 'Muhammed Sıddîk el-Minşâvî',
    unvan: 'Mısırlı kurra',
    ulke: EzanUlke.misir,
    sure: 252,
    boyutKb: 491,
    dosya: 'Mohamed_Siddiq_El-Minshawi_-_Egypt_1_(محمد_صديق_المنشاوي_-_مصر).mp3',
  ),
  EzanSesi(
    id: 'misir_husari',
    ad: 'Mahmûd Halîl el-Husarî',
    unvan: 'Mısırlı kurra, Kahire',
    ulke: EzanUlke.misir,
    sure: 128,
    boyutKb: 253,
    dosya: 'Mahmoud_Khalil_Al_Hussary_-_Cairo_(محمود_خليل_الحصري_-_القاهرة).mp3',
  ),
  EzanSesi(
    id: 'misir_mustafa_ismail',
    ad: 'Mustafa İsmâil',
    unvan: 'Mısırlı kurra',
    ulke: EzanUlke.misir,
    sure: 184,
    boyutKb: 723,
    dosya: 'Mustafa_Ismail_-_Egypt_(مصطفى_إسماعيل_-_مصر).mp3',
  ),
  EzanSesi(
    id: 'misir_benna',
    ad: 'Mahmûd Ali el-Bennâ',
    unvan: 'Mısırlı kurra, Kahire',
    ulke: EzanUlke.misir,
    sure: 166,
    boyutKb: 328,
    dosya: 'Mahmoud_Ali_Al_Banna_-_Cairo_(محمود_علي_البنا_-_القاهرة).mp3',
  ),
  EzanSesi(
    id: 'misir_tubar_sabah',
    ad: 'Nasreddin Tûbâr (sabah)',
    unvan: 'Mısırlı münşid, fecir ezanı',
    ulke: EzanUlke.misir,
    sure: 288,
    boyutKb: 4544,
    dosya: 'Fajr_Adhan_by_Nasreddine_Toubar_(اذان_الفجر_بصوت_نصر_الدين_طوبار).mp3',
    sabah: true,
  ),
  // ── Yemen
  EzanSesi(
    id: 'yemen_vedi',
    ad: 'Vedî el-Yemânî',
    unvan: 'Yemenli müezzin',
    ulke: EzanUlke.yemen,
    sure: 200,
    boyutKb: 3129,
    dosya: 'Wadi_Al_Yamani_(وديع_اليمني).mp3',
  ),
  // ── Kuveyt
  EzanSesi(
    id: 'kuveyt_afasi',
    ad: 'Mişârî Râşid el-Afâsî',
    unvan: 'Kuveytli kurra',
    ulke: EzanUlke.kuveyt,
    sure: 154,
    boyutKb: 607,
    dosya: 'Mishary_Al_Afasy_-_HQ_(مشاري_العفاسي).mp3',
  ),
  EzanSesi(
    id: 'kuveyt_afasi_sabah',
    ad: 'Mişârî Râşid el-Afâsî (sabah)',
    unvan: 'Kuveytli kurra, fecir ezanı',
    ulke: EzanUlke.kuveyt,
    sure: 187,
    boyutKb: 1468,
    dosya: 'Mishary_Rashid_Alafasy_3_-_Fajr_Kuwait_(مشاري_راشد_العفاسي_-_فجر_الكويت).mp3',
    sabah: true,
  ),
  // ── Kudüs
  EzanSesi(
    id: 'kudus_aksa',
    ad: 'Mescid-i Aksâ ezanı',
    unvan: 'Kudüs-i Şerif',
    ulke: EzanUlke.kudus,
    sure: 152,
    boyutKb: 300,
    dosya: 'Adhan_Al_Aqsa_-_Jerusalem_(أذان_المسجد_الأقصى_-_القدس).mp3',
  ),
];

EzanSesi? ezanSesiBul(String id) {
  for (final s in kEzanSesleri) {
    if (s.id == id) return s;
  }
  return null;
}
