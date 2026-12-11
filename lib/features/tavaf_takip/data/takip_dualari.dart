import 'package:flutter/material.dart';

import '../../dualar/data/dua_models.dart';
import '../../dualar/data/say_dualari_data.dart';
import '../../dualar/data/tavaf_dualari_data.dart';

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
  final String yer;
  final IconData ikon;
  final String? aciklama;
  final List<DuaMetni> dualar;

  /// Yeşil ışıklar arası: hervele uyarısı gösterilir.
  final bool hervele;
}

// ---------------------------------------------------------------------------
// Tek tek dua metinleri
// ---------------------------------------------------------------------------

const _istilam = DuaMetni(
  baslik: 'İstilam (Hacerü\'l-Esved\'i selamlarken)',
  arapca: 'بِسْمِ اللَّهِ، اللَّهُ أَكْبَرُ',
  okunus: 'Bismillâhi Allâhu ekber.',
  anlam: 'Allah\'ın adıyla, Allah en büyüktür. (Sadece "Allâhu ekber" demek de yeterlidir.)',
  kaynak: 'Buhârî, Hac (tekbir); Beyhakî (besmele ile, İbn Ömer\'den)',
);

const _ruknYemaniNotu = DuaMetni(
  baslik: 'Rükn-i Yemânî',
  okunus: 'Mümkünse sağ elle dokunulur; öpülmez. Kalabalıkta dokunmaya çalışılmaz, işaret de edilmez.',
  anlam: 'Bu köşeden sonra Hacerü\'l-Esved\'e kadar "Rabbenâ âtinâ..." duası okunur.',
  kaynak: 'Buhârî ve Müslim, Hac (İbn Ömer hadisi)',
);

const _rabbenaZalemna = DuaMetni(
  baslik: 'Örnek dua (Kur\'an\'dan)',
  arapca: 'رَبَّنَا ظَلَمْنَا أَنْفُسَنَا وَإِنْ لَمْ تَغْفِرْ لَنَا وَتَرْحَمْنَا لَنَكُونَنَّ مِنَ الْخَاسِرِينَ',
  okunus: 'Rabbenâ zalemnâ enfüsenâ ve in lem tağfir lenâ ve terhamnâ lenekûnenne mine\'l-hâsirîn.',
  anlam: 'Rabbimiz! Biz kendimize zulmettik. Eğer bizi bağışlamaz ve bize merhamet etmezsen '
      'mutlaka ziyana uğrayanlardan oluruz.',
  kaynak: 'A\'râf 7/23',
);

const _makamAyeti = DuaMetni(
  baslik: 'Makam-ı İbrahim âyeti',
  arapca: 'وَاتَّخِذُوا مِنْ مَقَامِ إِبْرَاهِيمَ مُصَلًّى',
  okunus: 'Vettehizû min makâmi İbrâhîme musallâ.',
  anlam: 'İbrahim\'in makamından kendinize bir namaz yeri edinin.',
  kaynak: 'Bakara 2/125',
);

const _makamNamazi = DuaMetni(
  baslik: 'Tavaf namazı (iki rekat)',
  okunus: 'Birinci rekatta Fâtiha\'dan sonra Kâfirûn, ikinci rekatta İhlâs sûresi okunur.',
  anlam: 'Kalabalıksa namaz Mescid-i Haram\'ın başka bir yerinde de kılınabilir. '
      'Kerahat vakti ise vaktin çıkması beklenir.',
  kaynak: 'Müslim, Hac 147 (Câbir hadisi)',
);

const _tekabbel = DuaMetni(
  baslik: 'Örnek dua: Hz. İbrahim ve Hz. İsmail\'in duası',
  arapca: 'رَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنْتَ السَّمِيعُ الْعَلِيمُ',
  okunus: 'Rabbenâ tekabbel minnâ inneke ente\'s-semîu\'l-alîm.',
  anlam: 'Rabbimiz! Bizden kabul buyur. Şüphesiz sen hakkıyla işitensin, hakkıyla bilensin.',
  kaynak: 'Bakara 2/127',
);

const _safaAyeti = DuaMetni(
  baslik: 'Safa\'ya yaklaşırken (yalnız ilk şavtın başında)',
  arapca: 'إِنَّ الصَّفَا وَالْمَرْوَةَ مِنْ شَعَائِرِ اللَّهِ ۝ أَبْدَأُ بِمَا بَدَأَ اللَّهُ بِهِ',
  okunus: 'İnne\'s-Safâ ve\'l-Mervete min şeâirillâh. Ebdeü bimâ bedeallâhu bih.',
  anlam: 'Şüphesiz Safa ile Merve, Allah\'ın (dininin) nişanelerindendir. Allah\'ın başladığı yerden başlıyorum.',
  kaynak: 'Bakara 2/158; Müslim, Hac 147',
);

const _tepeDuasi = DuaMetni(
  baslik: 'Tepede Kâbe\'ye dönerek (üç kez tekbir ve bu dua)',
  arapca: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، '
      'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ، أَنْجَزَ وَعْدَهُ، وَنَصَرَ عَبْدَهُ، وَهَزَمَ الْأَحْزَابَ وَحْدَهُ',
  okunus: 'Lâ ilâhe illallâhu vahdehû lâ şerîke leh, lehü\'l-mülkü ve lehü\'l-hamdü ve hüve alâ külli şey\'in kadîr. '
      'Lâ ilâhe illallâhu vahdeh, enceze va\'deh, ve nasara abdeh, ve hezeme\'l-ahzâbe vahdeh.',
  anlam: 'Allah\'tan başka ilah yoktur; O tektir, ortağı yoktur. Mülk O\'nundur, hamd O\'na aittir ve O her şeye '
      'gücü yetendir. Allah\'tan başka ilah yoktur, O tektir. Vaadini yerine getirdi, kuluna yardım etti ve '
      'düşman toplulukları tek başına yendi.',
  kaynak: 'Müslim, Hac 147',
);

// ---------------------------------------------------------------------------
// Konum kartları
// ---------------------------------------------------------------------------

class TakipDualari {
  TakipDualari._();

  static const hacerulEsved = KonumDuasi(
    id: 'hacer',
    yer: 'Hacerü\'l-Esved hizası',
    ikon: Icons.back_hand_rounded,
    aciklama: 'Yeşil ışık çizgisinde Kâbe\'ye dönün, sağ elinizi Hacerü\'l-Esved\'e doğru kaldırıp selamlayın '
        've elinizi öpün. Kalabalıkta taşa ulaşmaya çalışmayın. Her şavtın başında tekrarlanır.',
    dualar: [_istilam],
  );

  static const multezem = KonumDuasi(
    id: 'multezem',
    yer: 'Mültezem (Hacerü\'l-Esved ile Kapı arası)',
    ikon: Icons.door_front_door_rounded,
    aciklama: 'Mültezem duaların kabul olunduğu yerlerdendir. Burada okunması gereken belirli bir dua yoktur; '
        'kişi dilediği gibi dua eder. Kalabalıkta tavaf akışını durdurmayın.',
    dualar: [_rabbenaZalemna],
  );

  static const hicrIsmail = KonumDuasi(
    id: 'hicr',
    yer: 'Hicr-i İsmail ve Altın Oluk (Mîzâb)',
    ikon: Icons.architecture_rounded,
    aciklama: 'Hicr, Kâbe\'nin parçasıdır; tavaf yarım duvarın dışından yapılır, içinden geçen tavaf geçersiz olur. '
        'Burada okunacak belirli bir dua yoktur.',
    dualar: [_tekabbel],
  );

  static const ruknYemani = KonumDuasi(
    id: 'yemani',
    yer: 'Rükn-i Yemânî',
    ikon: Icons.pan_tool_alt_rounded,
    dualar: [_ruknYemaniNotu, OrtakDualar.rabbena],
  );

  static const rabbena = KonumDuasi(
    id: 'rabbena',
    yer: 'Rükn-i Yemânî ile Hacerü\'l-Esved arası',
    ikon: Icons.favorite_rounded,
    aciklama: 'Peygamberimiz (s.a.v.) iki rükün arasında bu duayı okurdu (Ebû Dâvûd, Menâsik).',
    dualar: [OrtakDualar.rabbena],
  );

  static const makamIbrahim = KonumDuasi(
    id: 'makam',
    yer: 'Makam-ı İbrahim',
    ikon: Icons.mosque_rounded,
    aciklama: 'Tavafı bitirince Makam-ı İbrahim\'in arkasında (mümkün değilse Harem\'in uygun bir yerinde) '
        'iki rekat tavaf namazı kılınır. Ardından zemzem içilir.',
    dualar: [_makamAyeti, _makamNamazi],
  );

  static const safaIlk = KonumDuasi(
    id: 'safa_ilk',
    yer: 'Safa tepesi (sa\'yin başlangıcı)',
    ikon: Icons.terrain_rounded,
    aciklama: 'Sa\'y Safa\'da başlar. Kâbe\'ye dönülür, eller dua eder gibi kaldırılır.',
    dualar: [_safaAyeti, _tepeDuasi],
  );

  static const safa = KonumDuasi(
    id: 'safa',
    yer: 'Safa tepesi',
    ikon: Icons.terrain_rounded,
    aciklama: 'Kâbe\'ye dönün, tekbir getirip dua edin; sonra Merve\'ye yürüyün.',
    dualar: [_tepeDuasi],
  );

  static const merve = KonumDuasi(
    id: 'merve',
    yer: 'Merve tepesi',
    ikon: Icons.landscape_rounded,
    aciklama: 'Merve\'de de Safa\'da yapılanın aynısı yapılır: Kâbe\'ye dönülür, tekbir getirilir ve dua edilir.',
    dualar: [_tepeDuasi],
  );

  static const yesilIsiklar = KonumDuasi(
    id: 'yesil',
    yer: 'Yeşil ışıklar (Mîleyn-i Ahdarayn)',
    ikon: Icons.directions_run_rounded,
    hervele: true,
    aciklama: 'İki yeşil ışık arasında erkekler hızlı yürür (hervele); kadınlar normal yürür.',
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
