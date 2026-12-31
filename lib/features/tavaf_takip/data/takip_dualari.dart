import 'package:flutter/material.dart';

import '../../dualar/data/dua_models.dart';
import '../../dualar/data/say_dualari_data.dart';
import '../../dualar/data/tavaf_dualari_data.dart';
import '../../info_screen/data/l10n_text.dart';

/// Konuma bağlı dua kartı: kullanıcı bir noktaya yaklaşınca öne çıkar.
///
/// Metin ilkeleri: yalnız Kur'an âyetleri ve dualar sayfasında da kullanılan,
/// kaynağı belli metinler. Belirli bir duası olmayan yerlerde (Mültezem, Hicr)
/// bu açıkça yazılır ve âyetlerden örnek dua verilir.
class KonumDuasi {
  const KonumDuasi({
    required this.id,
    required this.yer,
    required this.ikon,
    required this.dualar,
    this.aciklama,
    this.hervele = false,
  });

  final String id;

  /// Kart başlığı (yer adı).
  final L10nText yer;
  final IconData ikon;
  final L10nText? aciklama;
  final List<DuaMetni> dualar;

  /// Yeşil ışıklar arası: hervele uyarısı gösterilir.
  final bool hervele;
}

// ---------------------------------------------------------------------------
// Tek tek dua metinleri
// ---------------------------------------------------------------------------

const _istilam = DuaMetni(
  baslikEn: 'Istilam (saluting the Black Stone)',
  baslikAr: 'الاستلام (عند تحية الحجر الأسود)',
  baslik: 'İstilam (Hacerü\'l-Esved\'i selamlarken)',
  arapca: 'بِسْمِ اللَّهِ، اللَّهُ أَكْبَرُ',
  okunusEn: 'Bismillahi Allahu akbar.',
  okunus: 'Bismillâhi Allâhu ekber.',
  anlamEn: 'In the name of Allah, Allah is the Greatest. (Saying only "Allahu akbar" is also sufficient.)',
  anlam: 'Allah\'ın adıyla, Allah en büyüktür. (Sadece "Allâhu ekber" demek de yeterlidir.)',
  kaynakEn: 'Bukhari, Hajj (takbir); al-Bayhaqi (with the basmalah, from Ibn \'Umar)',
  kaynakAr: 'البخاري، الحج (التكبير)؛ البيهقي (مع البسملة عن ابن عمر)',
  kaynak: 'Buhârî, Hac (tekbir); Beyhakî (besmele ile, İbn Ömer\'den)',
);

const _ruknYemaniNotu = DuaMetni(
  baslikEn: 'The Yemeni Corner (al-Rukn al-Yamani)',
  baslikAr: 'الركن اليماني',
  baslik: 'Rükn-i Yemânî',
  okunusEn: 'Touch it with the right hand if possible; it is not kissed. In crowds do not try to touch it, and do not point to it.',
  okunusAr: 'يُستلم باليد اليمنى إن أمكن ولا يُقبَّل، ولا يُزاحَم عليه ولا يُشار إليه.',
  okunus: 'Mümkünse sağ elle dokunulur; öpülmez. Kalabalıkta dokunmaya çalışılmaz, işaret de edilmez.',
  anlamEn: 'From this corner until the Black Stone, the supplication "Rabbana atina..." is recited.',
  anlamAr: 'من هذا الركن إلى الحجر الأسود يُقرأ دعاء «ربنا آتنا...».',
  anlam: 'Bu köşeden sonra Hacerü\'l-Esved\'e kadar "Rabbenâ âtinâ..." duası okunur.',
  kaynakEn: 'Bukhari and Muslim, Hajj (hadith of Ibn \'Umar)',
  kaynakAr: 'البخاري ومسلم، الحج (حديث ابن عمر)',
  kaynak: 'Buhârî ve Müslim, Hac (İbn Ömer hadisi)',
);

const _rabbenaZalemna = DuaMetni(
  baslikEn: 'Example supplication (from the Quran)',
  baslikAr: 'دعاء مقترح (من القرآن)',
  baslik: 'Örnek dua (Kur\'an\'dan)',
  arapca: 'رَبَّنَا ظَلَمْنَا أَنْفُسَنَا وَإِنْ لَمْ تَغْفِرْ لَنَا وَتَرْحَمْنَا لَنَكُونَنَّ مِنَ الْخَاسِرِينَ',
  okunusEn: 'Rabbana zalamna anfusana wa in lam taghfir lana wa tarhamna lanakunanna minal-khasirin.',
  okunus: 'Rabbenâ zalemnâ enfüsenâ ve in lem tağfir lenâ ve terhamnâ lenekûnenne mine\'l-hâsirîn.',
  anlamEn: 'Our Lord, we have wronged ourselves, and if You do not forgive us and have mercy upon us, we will surely be among the losers.',
  anlam: 'Rabbimiz! Biz kendimize zulmettik. Eğer bizi bağışlamaz ve bize merhamet etmezsen '
      'mutlaka ziyana uğrayanlardan oluruz.',
  kaynakEn: 'Al-A\'raf 7:23',
  kaynakAr: 'الأعراف ٢٣',
  kaynak: 'A\'râf 7/23',
);

const _makamAyeti = DuaMetni(
  baslikEn: 'The verse of Maqam Ibrahim',
  baslikAr: 'آية مقام إبراهيم',
  baslik: 'Makam-ı İbrahim âyeti',
  arapca: 'وَاتَّخِذُوا مِنْ مَقَامِ إِبْرَاهِيمَ مُصَلًّى',
  okunusEn: 'Wattakhidhu min maqami Ibrahima musalla.',
  okunus: 'Vettehizû min makâmi İbrâhîme musallâ.',
  anlamEn: 'And take, [O believers], from the standing place of Abraham a place of prayer.',
  anlam: 'İbrahim\'in makamından kendinize bir namaz yeri edinin.',
  kaynakEn: 'Al-Baqarah 2:125',
  kaynakAr: 'البقرة ١٢٥',
  kaynak: 'Bakara 2/125',
);

const _makamNamazi = DuaMetni(
  baslikEn: 'Tawaf prayer (two rak\'ahs)',
  baslikAr: 'ركعتا الطواف',
  baslik: 'Tavaf namazı (iki rekat)',
  okunusEn: 'After al-Fatihah, Surah al-Kafirun is recited in the first rak\'ah and Surah al-Ikhlas in the second.',
  okunusAr: 'يُقرأ بعد الفاتحة سورة الكافرون في الركعة الأولى وسورة الإخلاص في الثانية.',
  okunus: 'Birinci rekatta Fâtiha\'dan sonra Kâfirûn, ikinci rekatta İhlâs sûresi okunur.',
  anlamEn: 'If it is crowded, the prayer may be performed elsewhere in Masjid al-Haram. If it is a disliked time, wait until it passes.',
  anlamAr: 'إن كان هناك زحام جازت الصلاة في موضع آخر من المسجد الحرام، وإن كان وقت كراهة انتُظر حتى يخرج.',
  anlam: 'Kalabalıksa namaz Mescid-i Haram\'ın başka bir yerinde de kılınabilir. '
      'Kerahat vakti ise vaktin çıkması beklenir.',
  kaynakEn: 'Muslim, Hajj 147 (hadith of Jabir)',
  kaynakAr: 'مسلم، الحج ١٤٧ (حديث جابر)',
  kaynak: 'Müslim, Hac 147 (Câbir hadisi)',
);

const _tekabbel = DuaMetni(
  baslikEn: 'Example supplication: the prayer of Prophets Ibrahim and Ismail',
  baslikAr: 'دعاء مقترح: دعاء إبراهيم وإسماعيل عليهما السلام',
  baslik: 'Örnek dua: Hz. İbrahim ve Hz. İsmail\'in duası',
  arapca: 'رَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنْتَ السَّمِيعُ الْعَلِيمُ',
  okunusEn: 'Rabbana taqabbal minna innaka antas-sami\'ul-\'alim.',
  okunus: 'Rabbenâ tekabbel minnâ inneke ente\'s-semîu\'l-alîm.',
  anlamEn: 'Our Lord, accept [this] from us. Indeed, You are the Hearing, the Knowing.',
  anlam: 'Rabbimiz! Bizden kabul buyur. Şüphesiz sen hakkıyla işitensin, hakkıyla bilensin.',
  kaynakEn: 'Al-Baqarah 2:127',
  kaynakAr: 'البقرة ١٢٧',
  kaynak: 'Bakara 2/127',
);

const _safaAyeti = DuaMetni(
  baslikEn: 'When approaching Safa (only at the start of the first lap)',
  baslikAr: 'عند الاقتراب من الصفا (في أول الشوط الأول فقط)',
  baslik: 'Safa\'ya yaklaşırken (yalnız ilk şavtın başında)',
  arapca: 'إِنَّ الصَّفَا وَالْمَرْوَةَ مِنْ شَعَائِرِ اللَّهِ ۝ أَبْدَأُ بِمَا بَدَأَ اللَّهُ بِهِ',
  okunusEn: 'Innas-Safa wal-Marwata min sha\'a\'irillah. Abda\'u bima bada\'allahu bih.',
  okunus: 'İnne\'s-Safâ ve\'l-Mervete min şeâirillâh. Ebdeü bimâ bedeallâhu bih.',
  anlamEn: 'Indeed, aṣ-Ṣafā and al-Marwah are among the symbols of Allāh… I begin with what Allah began with.',
  anlam: 'Şüphesiz Safa ile Merve, Allah\'ın (dininin) nişanelerindendir. Allah\'ın başladığı yerden başlıyorum.',
  kaynakEn: 'Al-Baqarah 2:158; Muslim, Hajj 147',
  kaynakAr: 'البقرة ١٥٨؛ مسلم، الحج ١٤٧',
  kaynak: 'Bakara 2/158; Müslim, Hac 147',
);

const _tepeDuasi = DuaMetni(
  baslikEn: 'On the hill, facing the Kaaba (takbir three times and this supplication)',
  baslikAr: 'على الصفا أو المروة مستقبلًا الكعبة (التكبير ثلاثًا ثم هذا الدعاء)',
  baslik: 'Tepede Kâbe\'ye dönerek (üç kez tekbir ve bu dua)',
  arapca: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، '
      'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ، أَنْجَزَ وَعْدَهُ، وَنَصَرَ عَبْدَهُ، وَهَزَمَ الْأَحْزَابَ وَحْدَهُ',
  okunusEn: 'La ilaha illallahu wahdahu la sharika lah, lahul-mulku wa lahul-hamdu wa huwa \'ala kulli shay\'in qadir. La ilaha illallahu wahdah, anjaza wa\'dah, wa nasara \'abdah, wa hazamal-ahzaba wahdah.',
  okunus: 'Lâ ilâhe illallâhu vahdehû lâ şerîke leh, lehü\'l-mülkü ve lehü\'l-hamdü ve hüve alâ külli şey\'in kadîr. '
      'Lâ ilâhe illallâhu vahdeh, enceze va\'deh, ve nasara abdeh, ve hezeme\'l-ahzâbe vahdeh.',
  anlamEn: 'There is no god but Allah alone, without partner. His is the dominion and His is the praise, and He is over all things competent. There is no god but Allah alone. He fulfilled His promise, supported His servant and defeated the confederates alone.',
  anlam: 'Allah\'tan başka ilah yoktur; O tektir, ortağı yoktur. Mülk O\'nundur, hamd O\'na aittir ve O her şeye '
      'gücü yetendir. Allah\'tan başka ilah yoktur, O tektir. Vaadini yerine getirdi, kuluna yardım etti ve '
      'düşman toplulukları tek başına yendi.',
  kaynakEn: 'Muslim, Hajj 147',
  kaynakAr: 'مسلم، الحج ١٤٧',
  kaynak: 'Müslim, Hac 147',
);

// ---------------------------------------------------------------------------
// Konum kartları
// ---------------------------------------------------------------------------

class TakipDualari {
  TakipDualari._();

  static const hacerulEsved = KonumDuasi(
    id: 'hacer',
    yer: L10nText(tr: 'Hacerü\'l-Esved hizası', en: 'In line with the Black Stone', ar: 'محاذاة الحجر الأسود'),
    ikon: Icons.back_hand_rounded,
    aciklama: L10nText(
      tr: 'Yeşil ışık çizgisinde Kâbe\'ye dönün, sağ elinizi Hacerü\'l-Esved\'e doğru kaldırıp selamlayın '
          've elinizi öpün. Kalabalıkta taşa ulaşmaya çalışmayın. Her şavtın başında tekrarlanır.',
      en: 'On the green-light line face the Kaaba, raise your right hand towards the Black Stone in salutation and kiss your hand. Do not try to reach the stone in crowds. Repeat at the start of every circuit.',
      ar: 'عند خط العلم الأخضر استقبل الكعبة، وارفع يدك اليمنى نحو الحجر الأسود مسلّمًا ثم قبّل يدك. لا تزاحم للوصول إلى الحجر. ويتكرر ذلك في بداية كل شوط.',
    ),
    dualar: [_istilam],
  );

  static const multezem = KonumDuasi(
    id: 'multezem',
    yer: L10nText(tr: 'Mültezem (Hacerü\'l-Esved ile Kapı arası)', en: 'Multazam (between the Black Stone and the Door)', ar: 'الملتزم (بين الحجر الأسود والباب)'),
    ikon: Icons.door_front_door_rounded,
    aciklama: L10nText(
      tr: 'Mültezem duaların kabul olunduğu yerlerdendir. Burada okunması gereken belirli bir dua yoktur; '
          'kişi dilediği gibi dua eder. Kalabalıkta tavaf akışını durdurmayın.',
      en: 'Multazam is one of the places where supplications are answered. There is no specific supplication to be recited here; pray as you wish. In crowds do not stop the flow of Tawaf.',
      ar: 'الملتزم من مواضع إجابة الدعاء. ليس له دعاء مخصوص، فادعُ بما شئت. ولا توقف حركة الطواف عند الزحام.',
    ),
    dualar: [_rabbenaZalemna],
  );

  static const hicrIsmail = KonumDuasi(
    id: 'hicr',
    yer: L10nText(tr: 'Hicr-i İsmail ve Altın Oluk (Mîzâb)', en: 'Hijr Ismail and the Golden Spout (Mizab)', ar: 'حجر إسماعيل والميزاب'),
    ikon: Icons.architecture_rounded,
    aciklama: L10nText(
      tr: 'Hicr, Kâbe\'nin parçasıdır; tavaf yarım duvarın dışından yapılır, içinden geçen tavaf geçersiz olur. '
          'Burada okunacak belirli bir dua yoktur.',
      en: 'The Hijr is part of the Kaaba; Tawaf is done outside the low wall, and a Tawaf that passes through it is invalid. There is no specific supplication to be recited here.',
      ar: 'الحِجر من الكعبة، فيكون الطواف من وراء الجدار القصير، ومن طاف من داخله لم يصح طوافه. وليس له دعاء مخصوص.',
    ),
    dualar: [_tekabbel],
  );

  static const ruknYemani = KonumDuasi(
    id: 'yemani',
    yer: L10nText(tr: 'Rükn-i Yemânî', en: 'The Yemeni Corner', ar: 'الركن اليماني'),
    ikon: Icons.pan_tool_alt_rounded,
    dualar: [_ruknYemaniNotu, OrtakDualar.rabbena],
  );

  static const rabbena = KonumDuasi(
    id: 'rabbena',
    yer: L10nText(tr: 'Rükn-i Yemânî ile Hacerü\'l-Esved arası', en: 'Between the Yemeni Corner and the Black Stone', ar: 'بين الركن اليماني والحجر الأسود'),
    ikon: Icons.favorite_rounded,
    aciklama: L10nText(
      tr: 'Peygamberimiz (s.a.v.) iki rükün arasında bu duayı okurdu (Ebû Dâvûd, Menâsik).',
      en: 'The Prophet (peace be upon him) used to recite this supplication between the two corners (Abu Dawud, Manasik).',
      ar: 'كان النبي ﷺ يدعو بهذا الدعاء بين الركنين (أبو داود، المناسك).',
    ),
    dualar: [OrtakDualar.rabbena],
  );

  static const makamIbrahim = KonumDuasi(
    id: 'makam',
    yer: L10nText(tr: 'Makam-ı İbrahim', en: 'Maqam Ibrahim', ar: 'مقام إبراهيم'),
    ikon: Icons.mosque_rounded,
    aciklama: L10nText(
      tr: 'Tavafı bitirince Makam-ı İbrahim\'in arkasında (mümkün değilse Harem\'in uygun bir yerinde) '
          'iki rekat tavaf namazı kılınır. Ardından zemzem içilir.',
      en: 'After finishing Tawaf, pray two rak\'ahs of Tawaf prayer behind Maqam Ibrahim (or, if not possible, at a suitable place in the Haram). Then drink Zamzam.',
      ar: 'بعد إتمام الطواف تُصلّى ركعتا الطواف خلف مقام إبراهيم (فإن تعذّر ففي موضع مناسب من الحرم)، ثم يُشرب ماء زمزم.',
    ),
    dualar: [_makamAyeti, _makamNamazi],
  );

  static const safaIlk = KonumDuasi(
    id: 'safa_ilk',
    yer: L10nText(tr: 'Safa tepesi (sa\'yin başlangıcı)', en: 'Safa hill (start of Sa\'i)', ar: 'الصفا (بداية السعي)'),
    ikon: Icons.terrain_rounded,
    aciklama: L10nText(
      tr: 'Sa\'y Safa\'da başlar. Kâbe\'ye dönülür, eller dua eder gibi kaldırılır.',
      en: 'Sa\'i starts at Safa. Face the Kaaba and raise your hands in supplication.',
      ar: 'يبدأ السعي من الصفا، فيُستقبل الكعبة وتُرفع اليدان بالدعاء.',
    ),
    dualar: [_safaAyeti, _tepeDuasi],
  );

  static const safa = KonumDuasi(
    id: 'safa',
    yer: L10nText(tr: 'Safa tepesi', en: 'Safa hill', ar: 'الصفا'),
    ikon: Icons.terrain_rounded,
    aciklama: L10nText(
      tr: 'Kâbe\'ye dönün, tekbir getirip dua edin; sonra Merve\'ye yürüyün.',
      en: 'Face the Kaaba, say takbir and supplicate; then walk to Marwah.',
      ar: 'استقبل الكعبة وكبّر وادعُ، ثم امشِ إلى المروة.',
    ),
    dualar: [_tepeDuasi],
  );

  static const merve = KonumDuasi(
    id: 'merve',
    yer: L10nText(tr: 'Merve tepesi', en: 'Marwah hill', ar: 'المروة'),
    ikon: Icons.landscape_rounded,
    aciklama: L10nText(
      tr: 'Merve\'de de Safa\'da yapılanın aynısı yapılır: Kâbe\'ye dönülür, tekbir getirilir ve dua edilir.',
      en: 'At Marwah do the same as at Safa: face the Kaaba, say takbir and supplicate.',
      ar: 'يُفعل على المروة ما يُفعل على الصفا: تُستقبل الكعبة ويُكبَّر ويُدعى.',
    ),
    dualar: [_tepeDuasi],
  );

  static const yesilIsiklar = KonumDuasi(
    id: 'yesil',
    yer: L10nText(tr: 'Yeşil ışıklar (Mîleyn-i Ahdarayn)', en: 'Green lights (al-Milayn al-Akhdarayn)', ar: 'الميلان الأخضران'),
    ikon: Icons.directions_run_rounded,
    hervele: true,
    aciklama: L10nText(
      tr: 'İki yeşil ışık arasında erkekler hızlı yürür (hervele); kadınlar normal yürür.',
      en: 'Men walk quickly (harwalah) between the two green lights; women walk normally.',
      ar: 'يُسرع الرجال (الهرولة) بين العلمين الأخضرين، وتمشي النساء مشيًا عاديًا.',
    ),
    dualar: [OrtakDualar.rabbigfir],
  );

  /// Tavaf şavt duası bölümü: 0 başlamadan, 1-7 şavt, 8 bitiş (namazdan sonra).
  static DuaBolumu tavafSavtBolumu(int savtDevam, {required bool basladi}) {
    if (savtDevam >= 8) return tavafDualari.last;
    if (!basladi || savtDevam <= 0) return tavafDualari.first;
    return tavafDualari[savtDevam.clamp(1, 7)];
  }

  /// Sa'y şavt duası bölümü: 1-7 şavt, 8 bitiş.
  static DuaBolumu saySavtBolumu(int savtDevam) {
    if (savtDevam >= 8) return sayDualari.last;
    return sayDualari[(savtDevam.clamp(1, 7)) - 1];
  }
}
