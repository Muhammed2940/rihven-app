import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../dualar/data/dua_models.dart';
import '../../info_screen/data/l10n_text.dart';
import '../../simulasyon/data/umre_adimlari.dart';

/// İhrama girme rehberi: aşamalar, konum durumu metinleri ve demo konumları.
///
/// BİLGİ KAYNAĞI: Diyanet İşleri Başkanlığı, "Hac ve Umre Rehberi" ve "İlmihal"
/// (ihram, mikat, ihram namazı, telbiye ve ihram yasakları bölümleri).
/// Niyet ve telbiye metinleri ile ihram/varış maddeleri tekrar yazılmaz;
/// `simulasyon/data/umre_adimlari.dart` içinden alınır.

/// Aşama kimlikleri (SharedPreferences'ta bunlar saklanır).
class IhramAsamaId {
  IhramAsamaId._();
  static const hazirlik = 'hazirlik';
  static const elbise = 'elbise';
  static const namaz = 'namaz';
  static const niyet = 'niyet';
  static const telbiye = 'telbiye';
  static const yasaklar = 'yasaklar';
  static const varis = 'varis';
}

/// Aşama kartındaki ek araçlar.
enum IhramAsamaAraci { telbiyeSayaci, yasaklarEkrani, tavafSimulasyonu }

/// Kartta başlıklı madde grubu (ör. "Erkekler", "Kadınlar").
class IhramMaddeGrubu {
  const IhramMaddeGrubu({this.baslik, this.ikon, required this.maddeler});

  final L10nText? baslik;
  final IconData? ikon;

  final List<L10nText> maddeler;
}

class IhramAsamasi {
  const IhramAsamasi({
    required this.id,
    required this.baslik,
    required this.ozet,
    required this.ikon,
    required this.gruplar,
    this.dua,
    this.notlar = const [],
    this.uyarilar = const [],
    this.araclar = const [],
  });

  final String id;
  final L10nText baslik;

  /// Kapalı kartta görünen tek satırlık açıklama.
  final L10nText ozet;
  final IconData ikon;
  final List<IhramMaddeGrubu> gruplar;
  final DuaMetni? dua;

  /// Bilgi notları (yeşil kutu).
  final List<L10nText> notlar;

  /// Uyarılar (sarı kutu).
  final List<L10nText> uyarilar;
  final List<IhramAsamaAraci> araclar;
}

// umre_adimlari.dart: [0] Niyet ve İhram, [1] Telbiye, [2] Mekke'ye Varış.
UmreAdimi get _ihramAdimi => umreAdimlari[0];
UmreAdimi get _telbiyeAdimi => umreAdimlari[1];
UmreAdimi get _varisAdimi => umreAdimlari[2];

/// Mikatı ihramsız geçme uyarısı (ortak veriden).
L10nText get mikatGecmeUyarisi => _ihramAdimi.dikkat[0];

/// İhram yasaklarının kısa özeti (ortak veriden).
L10nText get ihramYasaklariOzeti => _ihramAdimi.dikkat[2];

/// Telbiye için önerilen tekrar sayısı.
const int kTelbiyeHedef = 3;

List<IhramAsamasi> get ihramAsamalari => [
      const IhramAsamasi(
        id: IhramAsamaId.hazirlik,
        baslik: L10nText(tr: 'Hazırlık ve Temizlik', en: 'Preparation and Cleanliness', ar: 'الاستعداد والنظافة'),
        ozet: L10nText(tr: 'Tırnak ve kıl temizliği, gusül ya da abdest', en: 'Trimming nails and hair, ghusl or wudu', ar: 'تقليم الأظافر وإزالة الشعر، والغسل أو الوضوء'),
        ikon: Icons.spa_outlined,
        gruplar: [
          IhramMaddeGrubu(maddeler: [
            L10nText(tr: 'Tırnaklar kesilir, bıyık kısaltılır; koltuk altı ve kasık temizliği yapılır. Saç ve sakal düzeltilebilir.', en: 'Trim the nails and moustache and remove underarm and pubic hair. The hair and beard may be tidied.', ar: 'تُقلم الأظافر ويُقص الشارب ويُزال شعر الإبط والعانة، ويجوز تهذيب شعر الرأس واللحية.'),
            L10nText(tr: 'Mümkünse gusül abdesti alınır; bu gusül temizlik içindir ve sünnettir. Gusül mümkün değilse abdest alınır.', en: 'If possible, perform ghusl; this ghusl is for cleanliness and is Sunnah. If ghusl is not possible, perform wudu.', ar: 'يُغتسل إن أمكن، وهذا الغسل للنظافة وهو سنة. فإن تعذر الغسل يُتوضأ.'),
            L10nText(tr: 'Âdet (hayız) ya da lohusa hâlindeki kadınlar da temizlik niyetiyle yıkanıp ihrama girebilir.', en: 'Women who are menstruating or in postnatal bleeding may also bathe for cleanliness and enter Ihram.', ar: 'وللحائض والنفساء أيضًا أن تغتسل للنظافة وتُحرم.'),
            L10nText(tr: 'İhrama girmeden önce bedene güzel koku sürünmek sünnettir. Koku ihram örtüsüne sürülmez.', en: 'It is Sunnah to apply fragrance to the body before entering Ihram. Fragrance is not applied to the Ihram garments.', ar: 'يُسن تطييب البدن قبل الإحرام، ولا يوضع الطيب على ثوب الإحرام.'),
          ]),
        ],
        notlar: [
          L10nText(tr: 'Bu temizlikler ihrama girmeden önce yapılır. Niyet edip telbiye getirdikten sonra tırnak kesmek, kıl almak ve koku sürünmek yasaktır.', en: 'This cleaning is done before entering Ihram. After the intention and Talbiyah, clipping nails, removing hair and applying perfume are prohibited.', ar: 'تكون هذه النظافة قبل الدخول في الإحرام، أما بعد النية والتلبية فيحرم تقليم الأظافر وإزالة الشعر والتطيب.'),
        ],
      ),
      const IhramAsamasi(
        id: IhramAsamaId.elbise,
        baslik: L10nText(tr: 'İhram Elbisesini Giyme', en: 'Putting on the Ihram Garments', ar: 'لبس ثياب الإحرام'),
        ozet: L10nText(tr: 'Erkekler izar ve rida; kadınlar tesettürlü normal kıyafet', en: 'Men wear the izar and rida; women wear normal modest clothing', ar: 'الإزار والرداء للرجال، والثياب الساترة المعتادة للنساء'),
        ikon: Icons.checkroom_outlined,
        gruplar: [
          IhramMaddeGrubu(baslik: L10nText(tr: 'Erkekler', en: 'Men', ar: 'الرجال'), ikon: Icons.man_rounded, maddeler: [
            L10nText(tr: 'Dikişli elbiseler ve iç çamaşırı çıkarılır.', en: 'Stitched clothes and underwear are taken off.', ar: 'تُنزع الثياب المخيطة والملابس الداخلية.'),
            L10nText(tr: 'Belden aşağısı izar ile sarılır, omuzlar rida ile örtülür. İki parçanın da beyaz ve temiz olması müstehaptır.', en: 'Wrap the izar below the waist and cover the shoulders with the rida. It is recommended that both be white and clean.', ar: 'يُلف الإزار على أسفل البدن وتُغطى الكتفان بالرداء، ويُستحب أن يكونا أبيضين نظيفين.'),
            L10nText(tr: 'Baş açık kalır; şapka, takke ya da sarık giyilmez.', en: 'The head stays uncovered; no hat, cap or turban is worn.', ar: 'يبقى الرأس مكشوفًا، فلا تُلبس قبعة ولا طاقية ولا عمامة.'),
            L10nText(tr: 'Ayağın üst kısmındaki kemiği açıkta bırakan terlik ya da sandalet giyilir.', en: 'Wear slippers or sandals that leave the bone on the top of the foot uncovered.', ar: 'يُلبس نعل أو صندل يُظهر العظم الذي في ظهر القدم.'),
          ]),
          IhramMaddeGrubu(baslik: L10nText(tr: 'Kadınlar', en: 'Women', ar: 'النساء'), ikon: Icons.woman_rounded, maddeler: [
            L10nText(tr: 'Tesettüre uygun normal kıyafetleriyle ihrama girer; özel bir ihram elbisesi yoktur.', en: 'Women enter Ihram in their normal modest clothing; there is no special Ihram garment.', ar: 'تُحرم المرأة بثيابها الساترة المعتادة، وليس لها لباس إحرام خاص.'),
            L10nText(tr: 'Başörtüsü takılır. Yüz ve eller açık kalır; peçe ve eldiven takılmaz.', en: 'A headscarf is worn. The face and hands stay uncovered; no face veil or gloves.', ar: 'تغطي رأسها، ويبقى وجهها وكفاها مكشوفين، فلا تلبس النقاب ولا القفازين.'),
            L10nText(tr: 'Çorap ve ayakkabı giyilebilir.', en: 'Socks and shoes may be worn.', ar: 'ويجوز لها لبس الجوارب والأحذية.'),
          ]),
        ],
        notlar: [
          L10nText(tr: 'İhram elbisesini giymek tek başına ihrama girmek değildir. İhram, niyet edip telbiye getirmekle başlar.', en: 'Putting on the garments alone is not entering Ihram. Ihram begins with the intention and the Talbiyah.', ar: 'مجرد لبس ثياب الإحرام ليس دخولًا فيه، وإنما يبدأ الإحرام بالنية والتلبية.'),
          L10nText(tr: 'Bel çantası ya da kemer, saat, yüzük ve gözlük kullanılabilir.', en: 'A waist bag or belt, a watch, a ring and glasses may be used.', ar: 'يجوز استعمال حقيبة الخصر أو الحزام والساعة والخاتم والنظارة.'),
        ],
      ),
      const IhramAsamasi(
        id: IhramAsamaId.namaz,
        baslik: L10nText(tr: 'İhram Namazı', en: 'Ihram Prayer', ar: 'صلاة الإحرام'),
        ozet: L10nText(tr: 'Kerahat vakti değilse iki rekât', en: 'Two rak\'ahs, unless it is a disliked time', ar: 'ركعتان في غير وقت الكراهة'),
        ikon: Icons.mosque_outlined,
        gruplar: [
          IhramMaddeGrubu(maddeler: [
            L10nText(tr: 'Kerahat vakti değilse iki rekât ihram namazı kılınır. Bu namaz sünnettir.', en: 'If it is not a disliked (makruh) time, pray two rak\'ahs of Ihram prayer. This prayer is Sunnah.', ar: 'تُصلّى ركعتا الإحرام في غير وقت الكراهة، وهي سنة.'),
            L10nText(tr: 'Birinci rekâtta Fâtiha\'dan sonra Kâfirûn, ikinci rekâtta İhlâs sûresinin okunması müstehaptır.', en: 'After al-Fatihah, it is recommended to recite Surah al-Kafirun in the first rak\'ah and Surah al-Ikhlas in the second.', ar: 'يُستحب أن يُقرأ بعد الفاتحة سورة الكافرون في الركعة الأولى وسورة الإخلاص في الثانية.'),
            L10nText(tr: 'Kerahat vaktinde namaz kılınmaz; doğrudan niyet edilip telbiye getirilir.', en: 'No prayer is performed at a disliked time; make the intention and recite the Talbiyah directly.', ar: 'لا تُصلّى في وقت الكراهة، بل يُنوى ويُلبّى مباشرة.'),
          ]),
        ],
        notlar: [
          L10nText(tr: 'Âdet ya da lohusa hâlindeki kadınlar namaz kılmaz; niyet edip telbiye getirerek ihrama girer.', en: 'Women who are menstruating or in postnatal bleeding do not pray; they enter Ihram with the intention and Talbiyah.', ar: 'لا تصلي الحائض والنفساء، بل تُحرم بالنية والتلبية.'),
          L10nText(tr: 'Uçakla gelenler namazı uçağa binmeden önce kılabilir. Kılamayanlar niyet ve telbiye ile ihrama girer.', en: 'Those travelling by plane may pray before boarding. Those who cannot enter Ihram with the intention and Talbiyah.', ar: 'يمكن للمسافر جوًا أن يصلي قبل ركوب الطائرة، ومن لم يتمكن أحرم بالنية والتلبية.'),
        ],
      ),
      IhramAsamasi(
        id: IhramAsamaId.niyet,
        baslik: L10nText(tr: 'Umreye Niyet', en: 'Intention for Umrah', ar: 'نية العمرة'),
        ozet: L10nText(tr: 'Kalben niyet edilir, dil ile de söylenir', en: 'The intention is made in the heart and also said aloud', ar: 'تُعقد النية بالقلب ويُتلفظ بها'),
        ikon: Icons.favorite_border_rounded,
        dua: _ihramAdimi.dua,
        gruplar: const [
          IhramMaddeGrubu(maddeler: [
            L10nText(tr: 'Niyet kalp ile yapılır; dil ile de söylenmesi müstehaptır.', en: 'The intention is made in the heart; saying it with the tongue is also recommended.', ar: 'النية محلها القلب، ويُستحب التلفظ بها.'),
            L10nText(tr: 'Niyetten hemen sonra telbiye getirilir. Niyet ve telbiye birlikte yapılınca ihrama girilmiş olur.', en: 'The Talbiyah is recited right after the intention. With the intention and Talbiyah together, you have entered Ihram.', ar: 'تُقال التلبية عقب النية مباشرة، وباجتماع النية والتلبية يحصل الدخول في الإحرام.'),
          ]),
        ],
        uyarilar: [mikatGecmeUyarisi],
      ),
      IhramAsamasi(
        id: IhramAsamaId.telbiye,
        baslik: L10nText(tr: 'Telbiye', en: 'Talbiyah', ar: 'التلبية'),
        ozet: L10nText(tr: 'Lebbeyk Allâhümme lebbeyk…', en: 'Labbayk Allahumma labbayk…', ar: 'لبيك اللهم لبيك…'),
        ikon: Icons.record_voice_over_outlined,
        dua: _telbiyeAdimi.dua,
        gruplar: [
          IhramMaddeGrubu(maddeler: [
            ..._telbiyeAdimi.yapilacaklar,
            L10nText(tr: 'Telbiyeyi üç kez tekrarlamak, ardından salavat getirip dua etmek sünnettir.', en: 'It is Sunnah to repeat the Talbiyah three times, then send blessings on the Prophet and make supplication.', ar: 'يُسن تكرار التلبية ثلاثًا ثم الصلاة على النبي ﷺ والدعاء.'),
          ]),
        ],
        notlar: _telbiyeAdimi.dikkat,
        araclar: const [IhramAsamaAraci.telbiyeSayaci],
      ),
      IhramAsamasi(
        id: IhramAsamaId.yasaklar,
        baslik: L10nText(tr: 'İhram Yasakları', en: 'Ihram Prohibitions', ar: 'محظورات الإحرام'),
        ozet: L10nText(tr: 'İhram yasakları niyet ve telbiye ile başlar', en: 'The prohibitions begin with the intention and Talbiyah', ar: 'تبدأ المحظورات بالنية والتلبية'),
        ikon: Icons.do_not_disturb_on_outlined,
        gruplar: [
          IhramMaddeGrubu(maddeler: [
            ihramYasaklariOzeti,
            L10nText(tr: 'Kavga etmek, kötü söz söylemek ve kimseyi incitmemek ihram hâlinde daha da önemlidir.', en: 'Avoiding quarrels, foul language and hurting anyone is even more important while in Ihram.', ar: 'اجتناب الجدال والكلام البذيء وإيذاء الناس آكد في حال الإحرام.'),
          ]),
          const IhramMaddeGrubu(baslik: L10nText(tr: 'Serbest olanlar', en: 'What is permitted', ar: 'المباحات'), ikon: Icons.check_circle_outline_rounded, maddeler: [
            L10nText(tr: 'Kokusuz sabunla yıkanmak, şemsiye ile gölgelenmek.', en: 'Washing with unscented soap, taking shade under an umbrella.', ar: 'الاغتسال بصابون غير معطر، والاستظلال بالمظلة.'),
            L10nText(tr: 'Saat, yüzük, gözlük ve bel çantası kullanmak.', en: 'Using a watch, ring, glasses and waist bag.', ar: 'استعمال الساعة والخاتم والنظارة وحقيبة الخصر.'),
          ]),
        ],
        uyarilar: const [
          L10nText(tr: 'Bir yasak işlenirse yasağa göre ceza (sadaka ya da dem) gerekebilir. Böyle bir durumda rehberinize danışın.', en: 'If a prohibition is violated, a penalty (sadaqah or dam) may be due depending on the violation. In that case, consult your guide.', ar: 'إذا وقع المحرم في محظور فقد تلزمه فدية (صدقة أو دم) بحسب المحظور، فاستشر مرشدك.'),
        ],
        araclar: const [IhramAsamaAraci.yasaklarEkrani],
      ),
      IhramAsamasi(
        id: IhramAsamaId.varis,
        baslik: L10nText(tr: 'Mekke\'ye Varış ve Tavafa Hazırlık', en: 'Arrival in Makkah and Preparing for Tawaf', ar: 'الوصول إلى مكة والاستعداد للطواف'),
        ozet: L10nText(tr: 'Otele yerleşme, abdest ve Mescid-i Haram\'a giriş', en: 'Checking in, wudu and entering Masjid al-Haram', ar: 'النزول في الفندق والوضوء ودخول المسجد الحرام'),
        ikon: Icons.location_city_outlined,
        dua: _varisAdimi.dua,
        gruplar: [IhramMaddeGrubu(maddeler: _varisAdimi.yapilacaklar)],
        notlar: [
          ..._varisAdimi.dikkat,
          L10nText(tr: 'Tavafa abdestli başlanır. Telbiye, tavafın başında Hacerü\'l-Esved selamlanınca kesilir.', en: 'Tawaf is begun in a state of wudu. The Talbiyah stops when the Black Stone is saluted at the start of Tawaf.', ar: 'يُبدأ الطواف على وضوء، وتُقطع التلبية عند استلام الحجر الأسود في أوله.'),
        ],
        araclar: const [IhramAsamaAraci.tavafSimulasyonu],
      ),
    ];

/// Konuma göre durum.
enum IhramKonumDurumu {
  /// Konum bilinmiyor (izin yok ya da seçilmedi).
  bilinmiyor,

  /// Mikata 50 km'den uzak.
  uzak,

  /// Mikata 50 km'den yakın, henüz geçilmedi.
  yaklasiyor,

  /// Mikat mahallindesiniz.
  mikatta,

  /// Mikat sınırının içindesiniz (Harem dışı).
  gecti,

  /// Mekke, Harem bölgesi.
  harem,
}

/// Durum kartı metinleri.
class IhramDurumMetni {
  const IhramDurumMetni({required this.baslik, required this.aciklama, required this.ikon, required this.oneCikan});

  final L10nText baslik;
  final L10nText aciklama;
  final IconData ikon;

  /// Bu durumda öne çıkarılacak aşama.
  final String oneCikan;
}

const Map<IhramKonumDurumu, IhramDurumMetni> kDurumMetinleri = {
  IhramKonumDurumu.bilinmiyor: IhramDurumMetni(
    baslik: L10nText(tr: 'Konum kullanılmıyor', en: 'Location not in use', ar: 'الموقع غير مستخدم'),
    aciklama: L10nText(tr: 'Aşamaları elle takip edebilirsiniz. Mikata uzaklığınızı görmek için konumu açın ya da bir demo konumu seçin.', en: 'You can follow the stages manually. To see your distance to the Miqat, turn on location or choose a demo location.', ar: 'يمكنك متابعة المراحل يدويًا. لمعرفة بُعدك عن الميقات فعّل الموقع أو اختر موقعًا تجريبيًا.'),
    ikon: Icons.location_disabled_rounded,
    oneCikan: IhramAsamaId.hazirlik,
  ),
  IhramKonumDurumu.uzak: IhramDurumMetni(
    baslik: L10nText(tr: 'Hazırlıkları yapın', en: 'Make your preparations', ar: 'أتمّ استعداداتك'),
    aciklama: L10nText(tr: 'Mikata henüz uzaksınız. Temizlik ve ihram elbisesi hazırlıklarınızı tamamlayın.', en: 'You are still far from the Miqat. Complete your cleanliness and Ihram garment preparations.', ar: 'ما زلت بعيدًا عن الميقات. أتمّ النظافة وجهّز ثياب الإحرام.'),
    ikon: Icons.luggage_outlined,
    oneCikan: IhramAsamaId.hazirlik,
  ),
  IhramKonumDurumu.yaklasiyor: IhramDurumMetni(
    baslik: L10nText(tr: 'Mikata yaklaşıyorsunuz', en: 'You are approaching the Miqat', ar: 'أنت تقترب من الميقات'),
    aciklama: L10nText(tr: 'İhrama girmeye hazırlanın. Gusül ya da abdest alıp ihram elbisenizi giyin.', en: 'Prepare to enter Ihram. Perform ghusl or wudu and put on your Ihram garments.', ar: 'استعد للإحرام: اغتسل أو توضأ والبس ثياب الإحرام.'),
    ikon: Icons.near_me_outlined,
    oneCikan: IhramAsamaId.elbise,
  ),
  IhramKonumDurumu.mikatta: IhramDurumMetni(
    baslik: L10nText(tr: 'Mikattasınız', en: 'You are at the Miqat', ar: 'أنت في الميقات'),
    aciklama: L10nText(tr: 'Niyet edip telbiye getirin. Kerahat vakti değilse önce iki rekât ihram namazı kılın.', en: 'Make the intention and recite the Talbiyah. If it is not a disliked time, first pray the two rak\'ahs of Ihram.', ar: 'انوِ ولبِّ. وإن لم يكن وقت كراهة فصلِّ ركعتي الإحرام أولًا.'),
    ikon: Icons.flag_outlined,
    oneCikan: IhramAsamaId.niyet,
  ),
  IhramKonumDurumu.gecti: IhramDurumMetni(
    baslik: L10nText(tr: 'Mikat sınırının içindesiniz', en: 'You are inside the Miqat boundary', ar: 'أنت داخل حدود الميقات'),
    aciklama: L10nText(tr: 'Niyet edip telbiye getirin. Yolculuk boyunca telbiyeye devam edin ve ihram yasaklarına dikkat edin.', en: 'Make the intention and recite the Talbiyah. Keep reciting it on the way and observe the Ihram prohibitions.', ar: 'انوِ ولبِّ، وواصل التلبية طوال الطريق واجتنب محظورات الإحرام.'),
    ikon: Icons.record_voice_over_outlined,
    oneCikan: IhramAsamaId.telbiye,
  ),
  IhramKonumDurumu.harem: IhramDurumMetni(
    baslik: L10nText(tr: 'Harem bölgesindesiniz', en: 'You are in the Haram area', ar: 'أنت في منطقة الحرم'),
    aciklama: L10nText(tr: 'Mekke\'ye hoş geldiniz. Otelinize yerleşip abdestinizi alın ve tavafa yönelin.', en: 'Welcome to Makkah. Settle into your hotel, perform wudu and head to Tawaf.', ar: 'مرحبًا بك في مكة. انزل في فندقك وتوضأ ثم توجّه إلى الطواف.'),
    ikon: Icons.mosque_outlined,
    oneCikan: IhramAsamaId.varis,
  ),
};

/// Uçakla gelenler için not.
const L10nText kUcakNotu = L10nText(
  tr: 'Türkiye\'den doğrudan Cidde\'ye uçanlar mikatı (Cuhfe hizası) Cidde\'den önce, uçakta geçer. '
          'İhram elbisesini yolculuktan önce giyin; uçakta mikat hizasına gelmeden niyet edip telbiye getirin. '
          'Cidde mikat sınırının içinde kalır, ihramsız Cidde\'ye inilmez.',
  en: 'Those flying directly from Türkiye to Jeddah pass the Miqat (the line of al-Juhfah) on the plane, before Jeddah. Put on the Ihram garments before the journey; make the intention and recite the Talbiyah on the plane before reaching the Miqat line. Jeddah lies inside the Miqat boundary, so do not land in Jeddah without Ihram.',
  ar: 'من يسافر جوًا من تركيا إلى جدة مباشرةً يمر بالميقات (محاذاة الجحفة) في الطائرة قبل جدة. البس ثياب الإحرام قبل السفر، وانوِ ولبِّ في الطائرة قبل بلوغ محاذاة الميقات. وجدة داخل حدود المواقيت، فلا تنزل فيها بغير إحرام.',
);

/// Uçaktayken gösterilen kısa uyarı.
const L10nText kUcaktaUyari = L10nText(
  tr: 'Uçaktasınız. Kabin anonsunu takip edin ve mikat hizasına gelmeden niyet edip telbiye getirin.',
  en: 'You are on the plane. Follow the cabin announcement; make the intention and recite the Talbiyah before reaching the Miqat line.',
  ar: 'أنت في الطائرة. انتبه لإعلان الطاقم، وانوِ ولبِّ قبل بلوغ محاذاة الميقات.',
);

/// Mescid-i Haram'a çok yakınken.
const L10nText kMescidiHaramYakin = L10nText(
  tr: 'Mescid-i Haram\'a çok yakınsınız. Abdestinizi alıp tavafa yönelin.',
  en: 'You are very close to Masjid al-Haram. Perform wudu and head to Tawaf.',
  ar: 'أنت قريب جدًا من المسجد الحرام. توضأ وتوجّه إلى الطواف.',
);

/// Bildirim metinleri.
const L10nText kBildirimBaslik = L10nText(
  tr: 'Mikata yaklaşıyorsunuz',
  en: 'You are approaching the Miqat',
  ar: 'أنت تقترب من الميقات',
);
const L10nText kBildirimMetin = L10nText(
  tr: 'İhrama girmeye hazırlanın: gusül ya da abdest alıp ihram elbisenizi giyin.',
  en: 'Prepare to enter Ihram: perform ghusl or wudu and put on your Ihram garments.',
  ar: 'استعد للإحرام: اغتسل أو توضأ والبس ثياب الإحرام.',
);
const L10nText kBildirimMikattaBaslik = L10nText(
  tr: 'Mikattasınız',
  en: 'You are at the Miqat',
  ar: 'أنت في الميقات',
);
const L10nText kBildirimMikattaMetin = L10nText(
  tr: 'Niyet edip telbiye getirin.',
  en: 'Make the intention and recite the Talbiyah.',
  ar: 'انوِ ولبِّ.',
);

/// Sunum için hazır konumlar (Türkiye'de sunarken akışı göstermek için).
class DemoKonum {
  const DemoKonum({required this.ad, required this.aciklama, required this.konum, required this.ikon, this.ucakta = false});

  final L10nText ad;
  final L10nText aciklama;
  final LatLng konum;
  final IconData ikon;
  final bool ucakta;
}

const List<DemoKonum> kDemoKonumlari = [
  DemoKonum(
    ad: L10nText(tr: 'İstanbul', en: 'Istanbul', ar: 'إسطنبول'),
    aciklama: L10nText(tr: 'Yolculuk öncesi, Türkiye', en: 'Before the journey, Türkiye', ar: 'قبل السفر، تركيا'),
    konum: LatLng(41.0082, 28.9784),
    ikon: Icons.home_outlined,
  ),
  DemoKonum(
    ad: L10nText(tr: 'Medine', en: 'Madinah', ar: 'المدينة المنورة'),
    aciklama: L10nText(tr: 'Mescid-i Nebevî, yola çıkış', en: 'Masjid an-Nabawi, setting off', ar: 'المسجد النبوي، الانطلاق'),
    konum: LatLng(24.4672, 39.6111),
    ikon: Icons.mosque_outlined,
  ),
  DemoKonum(
    ad: L10nText(tr: 'Zülhuleyfe', en: 'Dhul-Hulayfah', ar: 'ذو الحليفة'),
    aciklama: L10nText(tr: 'Mikat, Mescid-i Şecere', en: 'Miqat, Masjid ash-Shajarah', ar: 'الميقات، مسجد الشجرة'),
    konum: UmreYerleri.zulhuleyfe,
    ikon: Icons.flag_outlined,
  ),
  DemoKonum(
    ad: L10nText(tr: 'Mekke yolu', en: 'Road to Makkah', ar: 'طريق مكة'),
    aciklama: L10nText(tr: 'Medine–Mekke otoyolu', en: 'Madinah–Makkah highway', ar: 'الطريق السريع بين المدينة ومكة'),
    konum: LatLng(23.30, 39.50),
    ikon: Icons.directions_bus_outlined,
  ),
  DemoKonum(
    ad: L10nText(tr: 'Mekke', en: 'Makkah', ar: 'مكة المكرمة'),
    aciklama: L10nText(tr: 'Mescid-i Haram', en: 'Masjid al-Haram', ar: 'المسجد الحرام'),
    konum: UmreYerleri.kralAbdulazizKapisi,
    ikon: Icons.location_city_outlined,
  ),
  DemoKonum(
    ad: L10nText(tr: 'Uçakta', en: 'On the plane', ar: 'في الطائرة'),
    aciklama: L10nText(tr: 'Cidde\'ye inmeden, Cuhfe hizası', en: 'Before landing in Jeddah, in line with al-Juhfah', ar: 'قبل الهبوط في جدة، بمحاذاة الجحفة'),
    konum: LatLng(22.95, 38.95),
    ikon: Icons.flight_outlined,
    ucakta: true,
  ),
  DemoKonum(
    ad: L10nText(tr: 'Cidde', en: 'Jeddah', ar: 'جدة'),
    aciklama: L10nText(tr: 'Havalimanı, mikat sınırı içi', en: 'Airport, inside the Miqat boundary', ar: 'المطار، داخل حدود المواقيت'),
    konum: LatLng(21.6796, 39.1565),
    ikon: Icons.flight_land_outlined,
  ),
];
