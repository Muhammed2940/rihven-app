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

  final String? baslik;
  final IconData? ikon;

  /// Metinler; [L10nText] (ortak veriden) ya da düz [String] olabilir.
  final List<Object> maddeler;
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
  final String baslik;

  /// Kapalı kartta görünen tek satırlık açıklama.
  final String ozet;
  final IconData ikon;
  final List<IhramMaddeGrubu> gruplar;
  final DuaMetni? dua;

  /// Bilgi notları (yeşil kutu).
  final List<Object> notlar;

  /// Uyarılar (sarı kutu).
  final List<Object> uyarilar;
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
        baslik: 'Hazırlık ve Temizlik',
        ozet: 'Tırnak ve kıl temizliği, gusül ya da abdest',
        ikon: Icons.spa_outlined,
        gruplar: [
          IhramMaddeGrubu(maddeler: [
            'Tırnaklar kesilir, bıyık kısaltılır; koltuk altı ve kasık temizliği yapılır. Saç ve sakal düzeltilebilir.',
            'Mümkünse gusül abdesti alınır; bu gusül temizlik içindir ve sünnettir. Gusül mümkün değilse abdest alınır.',
            'Âdet (hayız) ya da lohusa hâlindeki kadınlar da temizlik niyetiyle yıkanıp ihrama girebilir.',
            'İhrama girmeden önce bedene güzel koku sürünmek sünnettir. Koku ihram örtüsüne sürülmez.',
          ]),
        ],
        notlar: [
          'Bu temizlikler ihrama girmeden önce yapılır. Niyet edip telbiye getirdikten sonra tırnak kesmek, kıl almak ve koku sürünmek yasaktır.',
        ],
      ),
      const IhramAsamasi(
        id: IhramAsamaId.elbise,
        baslik: 'İhram Elbisesini Giyme',
        ozet: 'Erkekler izar ve rida; kadınlar tesettürlü normal kıyafet',
        ikon: Icons.checkroom_outlined,
        gruplar: [
          IhramMaddeGrubu(baslik: 'Erkekler', ikon: Icons.man_rounded, maddeler: [
            'Dikişli elbiseler ve iç çamaşırı çıkarılır.',
            'Belden aşağısı izar ile sarılır, omuzlar rida ile örtülür. İki parçanın da beyaz ve temiz olması müstehaptır.',
            'Baş açık kalır; şapka, takke ya da sarık giyilmez.',
            'Ayağın üst kısmındaki kemiği açıkta bırakan terlik ya da sandalet giyilir.',
          ]),
          IhramMaddeGrubu(baslik: 'Kadınlar', ikon: Icons.woman_rounded, maddeler: [
            'Tesettüre uygun normal kıyafetleriyle ihrama girer; özel bir ihram elbisesi yoktur.',
            'Başörtüsü takılır. Yüz ve eller açık kalır; peçe ve eldiven takılmaz.',
            'Çorap ve ayakkabı giyilebilir.',
          ]),
        ],
        notlar: [
          'İhram elbisesini giymek tek başına ihrama girmek değildir. İhram, niyet edip telbiye getirmekle başlar.',
          'Bel çantası ya da kemer, saat, yüzük ve gözlük kullanılabilir.',
        ],
      ),
      const IhramAsamasi(
        id: IhramAsamaId.namaz,
        baslik: 'İhram Namazı',
        ozet: 'Kerahat vakti değilse iki rekât',
        ikon: Icons.mosque_outlined,
        gruplar: [
          IhramMaddeGrubu(maddeler: [
            'Kerahat vakti değilse iki rekât ihram namazı kılınır. Bu namaz sünnettir.',
            'Birinci rekâtta Fâtiha\'dan sonra Kâfirûn, ikinci rekâtta İhlâs sûresinin okunması müstehaptır.',
            'Kerahat vaktinde namaz kılınmaz; doğrudan niyet edilip telbiye getirilir.',
          ]),
        ],
        notlar: [
          'Âdet ya da lohusa hâlindeki kadınlar namaz kılmaz; niyet edip telbiye getirerek ihrama girer.',
          'Uçakla gelenler namazı uçağa binmeden önce kılabilir. Kılamayanlar niyet ve telbiye ile ihrama girer.',
        ],
      ),
      IhramAsamasi(
        id: IhramAsamaId.niyet,
        baslik: 'Umreye Niyet',
        ozet: 'Kalben niyet edilir, dil ile de söylenir',
        ikon: Icons.favorite_border_rounded,
        dua: _ihramAdimi.dua,
        gruplar: const [
          IhramMaddeGrubu(maddeler: [
            'Niyet kalp ile yapılır; dil ile de söylenmesi müstehaptır.',
            'Niyetten hemen sonra telbiye getirilir. Niyet ve telbiye birlikte yapılınca ihrama girilmiş olur.',
          ]),
        ],
        uyarilar: [mikatGecmeUyarisi],
      ),
      IhramAsamasi(
        id: IhramAsamaId.telbiye,
        baslik: 'Telbiye',
        ozet: 'Lebbeyk Allâhümme lebbeyk…',
        ikon: Icons.record_voice_over_outlined,
        dua: _telbiyeAdimi.dua,
        gruplar: [
          IhramMaddeGrubu(maddeler: [
            ..._telbiyeAdimi.yapilacaklar,
            'Telbiyeyi üç kez tekrarlamak, ardından salavat getirip dua etmek sünnettir.',
          ]),
        ],
        notlar: _telbiyeAdimi.dikkat,
        araclar: const [IhramAsamaAraci.telbiyeSayaci],
      ),
      IhramAsamasi(
        id: IhramAsamaId.yasaklar,
        baslik: 'İhram Yasakları',
        ozet: 'İhram yasakları niyet ve telbiye ile başlar',
        ikon: Icons.do_not_disturb_on_outlined,
        gruplar: [
          IhramMaddeGrubu(maddeler: [
            ihramYasaklariOzeti,
            'Kavga etmek, kötü söz söylemek ve kimseyi incitmemek ihram hâlinde daha da önemlidir.',
          ]),
          const IhramMaddeGrubu(baslik: 'Serbest olanlar', ikon: Icons.check_circle_outline_rounded, maddeler: [
            'Kokusuz sabunla yıkanmak, şemsiye ile gölgelenmek.',
            'Saat, yüzük, gözlük ve bel çantası kullanmak.',
          ]),
        ],
        uyarilar: const [
          'Bir yasak işlenirse yasağa göre ceza (sadaka ya da dem) gerekebilir. Böyle bir durumda rehberinize danışın.',
        ],
        araclar: const [IhramAsamaAraci.yasaklarEkrani],
      ),
      IhramAsamasi(
        id: IhramAsamaId.varis,
        baslik: 'Mekke\'ye Varış ve Tavafa Hazırlık',
        ozet: 'Otele yerleşme, abdest ve Mescid-i Haram\'a giriş',
        ikon: Icons.location_city_outlined,
        dua: _varisAdimi.dua,
        gruplar: [IhramMaddeGrubu(maddeler: _varisAdimi.yapilacaklar)],
        notlar: [
          ..._varisAdimi.dikkat,
          'Tavafa abdestli başlanır. Telbiye, tavafın başında Hacerü\'l-Esved selamlanınca kesilir.',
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

  final String baslik;
  final String aciklama;
  final IconData ikon;

  /// Bu durumda öne çıkarılacak aşama.
  final String oneCikan;
}

const Map<IhramKonumDurumu, IhramDurumMetni> kDurumMetinleri = {
  IhramKonumDurumu.bilinmiyor: IhramDurumMetni(
    baslik: 'Konum kullanılmıyor',
    aciklama: 'Aşamaları elle takip edebilirsiniz. Mikata uzaklığınızı görmek için konumu açın ya da bir demo konumu seçin.',
    ikon: Icons.location_disabled_rounded,
    oneCikan: IhramAsamaId.hazirlik,
  ),
  IhramKonumDurumu.uzak: IhramDurumMetni(
    baslik: 'Hazırlıkları yapın',
    aciklama: 'Mikata henüz uzaksınız. Temizlik ve ihram elbisesi hazırlıklarınızı tamamlayın.',
    ikon: Icons.luggage_outlined,
    oneCikan: IhramAsamaId.hazirlik,
  ),
  IhramKonumDurumu.yaklasiyor: IhramDurumMetni(
    baslik: 'Mikata yaklaşıyorsunuz',
    aciklama: 'İhrama girmeye hazırlanın. Gusül ya da abdest alıp ihram elbisenizi giyin.',
    ikon: Icons.near_me_outlined,
    oneCikan: IhramAsamaId.elbise,
  ),
  IhramKonumDurumu.mikatta: IhramDurumMetni(
    baslik: 'Mikattasınız',
    aciklama: 'Niyet edip telbiye getirin. Kerahat vakti değilse önce iki rekât ihram namazı kılın.',
    ikon: Icons.flag_outlined,
    oneCikan: IhramAsamaId.niyet,
  ),
  IhramKonumDurumu.gecti: IhramDurumMetni(
    baslik: 'Mikat sınırının içindesiniz',
    aciklama: 'Niyet edip telbiye getirin. Yolculuk boyunca telbiyeye devam edin ve ihram yasaklarına dikkat edin.',
    ikon: Icons.record_voice_over_outlined,
    oneCikan: IhramAsamaId.telbiye,
  ),
  IhramKonumDurumu.harem: IhramDurumMetni(
    baslik: 'Harem bölgesindesiniz',
    aciklama: 'Mekke\'ye hoş geldiniz. Otelinize yerleşip abdestinizi alın ve tavafa yönelin.',
    ikon: Icons.mosque_outlined,
    oneCikan: IhramAsamaId.varis,
  ),
};

/// Uçakla gelenler için not.
const String kUcakNotu =
    'Türkiye\'den doğrudan Cidde\'ye uçanlar mikatı (Cuhfe hizası) Cidde\'den önce, uçakta geçer. '
    'İhram elbisesini yolculuktan önce giyin; uçakta mikat hizasına gelmeden niyet edip telbiye getirin. '
    'Cidde mikat sınırının içinde kalır, ihramsız Cidde\'ye inilmez.';

/// Uçaktayken gösterilen kısa uyarı.
const String kUcaktaUyari =
    'Uçaktasınız. Kabin anonsunu takip edin ve mikat hizasına gelmeden niyet edip telbiye getirin.';

/// Mescid-i Haram'a çok yakınken.
const String kMescidiHaramYakin = 'Mescid-i Haram\'a çok yakınsınız. Abdestinizi alıp tavafa yönelin.';

/// Bildirim metinleri.
const String kBildirimBaslik = 'Mikata yaklaşıyorsunuz';
const String kBildirimMetin = 'İhrama girmeye hazırlanın: gusül ya da abdest alıp ihram elbisenizi giyin.';
const String kBildirimMikattaBaslik = 'Mikattasınız';
const String kBildirimMikattaMetin = 'Niyet edip telbiye getirin.';

/// Sunum için hazır konumlar (Türkiye'de sunarken akışı göstermek için).
class DemoKonum {
  const DemoKonum({required this.ad, required this.aciklama, required this.konum, required this.ikon, this.ucakta = false});

  final String ad;
  final String aciklama;
  final LatLng konum;
  final IconData ikon;
  final bool ucakta;
}

const List<DemoKonum> kDemoKonumlari = [
  DemoKonum(
    ad: 'İstanbul',
    aciklama: 'Yolculuk öncesi, Türkiye',
    konum: LatLng(41.0082, 28.9784),
    ikon: Icons.home_outlined,
  ),
  DemoKonum(
    ad: 'Medine',
    aciklama: 'Mescid-i Nebevî, yola çıkış',
    konum: LatLng(24.4672, 39.6111),
    ikon: Icons.mosque_outlined,
  ),
  DemoKonum(
    ad: 'Zülhuleyfe',
    aciklama: 'Mikat, Mescid-i Şecere',
    konum: UmreYerleri.zulhuleyfe,
    ikon: Icons.flag_outlined,
  ),
  DemoKonum(
    ad: 'Mekke yolu',
    aciklama: 'Medine–Mekke otoyolu',
    konum: LatLng(23.30, 39.50),
    ikon: Icons.directions_bus_outlined,
  ),
  DemoKonum(
    ad: 'Mekke',
    aciklama: 'Mescid-i Haram',
    konum: UmreYerleri.kralAbdulazizKapisi,
    ikon: Icons.location_city_outlined,
  ),
  DemoKonum(
    ad: 'Uçakta',
    aciklama: 'Cidde\'ye inmeden, Cuhfe hizası',
    konum: LatLng(22.95, 38.95),
    ikon: Icons.flight_outlined,
    ucakta: true,
  ),
  DemoKonum(
    ad: 'Cidde',
    aciklama: 'Havalimanı, mikat sınırı içi',
    konum: LatLng(21.6796, 39.1565),
    ikon: Icons.flight_land_outlined,
  ),
];
