import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../info_screen/data/l10n_text.dart';

class HazirlikMadde {
  const HazirlikMadde(this.id, this.metin);
  final String id;
  final L10nText metin;
}

class HazirlikGrup {
  const HazirlikGrup(this.baslik, this.ikon, this.maddeler);
  final L10nText baslik;

  /// evrak, saglik, bavul, manevi
  final String ikon;
  final List<HazirlikMadde> maddeler;
}

/// Hacca gitmeden önce yapılacaklar.
const kHacHazirlik = <HazirlikGrup>[
  HazirlikGrup(L10nText(tr: 'Evrak', en: 'Documents', ar: 'الوثائق'), 'evrak', [
    HazirlikMadde('pasaport', L10nText(tr: 'Pasaport (dönüş tarihinden sonra en az 6 ay geçerli)', en: 'Passport (valid at least 6 months beyond the return date)', ar: 'جواز السفر (صالح 6 أشهر على الأقل بعد تاريخ العودة)')),
    HazirlikMadde('vize', L10nText(tr: 'Hac vizesi ve kafile kayıt belgesi', en: 'Hajj visa and group registration document', ar: 'تأشيرة الحج ووثيقة التسجيل في الحملة')),
    HazirlikMadde('kimlik', L10nText(tr: 'Nüfus cüzdanı ve fotokopileri', en: 'National ID card and photocopies', ar: 'بطاقة الهوية ونسخ منها')),
    HazirlikMadde('kafile_kart', L10nText(tr: 'Kafile kartı ve bilekliği (her an üzerinizde)', en: 'Group card and wristband (on you at all times)', ar: 'بطاقة الحملة والسوار (معك دائمًا)')),
    HazirlikMadde('saglik_rapor', L10nText(tr: 'Sağlık raporu ve aşı kartı', en: 'Medical report and vaccination card', ar: 'التقرير الطبي وبطاقة التطعيم')),
    HazirlikMadde('acil_numara', L10nText(tr: 'Kafile başkanı, rehber ve konsolosluk numaraları', en: 'Numbers of the group leader, guide and consulate', ar: 'أرقام رئيس الحملة والمرشد والقنصلية')),
  ]),
  HazirlikGrup(L10nText(tr: 'Sağlık', en: 'Health', ar: 'الصحة'), 'saglik', [
    HazirlikMadde('menenjit', L10nText(tr: 'Menenjit aşısı (zorunlu)', en: 'Meningitis vaccine (mandatory)', ar: 'لقاح الحمى الشوكية (إلزامي)')),
    HazirlikMadde('grip', L10nText(tr: 'Grip ve doktorun önerdiği diğer aşılar', en: 'Flu and other vaccines recommended by your doctor', ar: 'لقاح الإنفلونزا وسائر ما يوصي به الطبيب')),
    HazirlikMadde('ilac', L10nText(tr: 'Düzenli ilaçlar ve reçeteleri (yedekli)', en: 'Regular medicines and prescriptions (with spares)', ar: 'الأدوية الدائمة ووصفاتها (مع كمية احتياطية)')),
    HazirlikMadde('olcum', L10nText(tr: 'Şeker / tansiyon ölçüm cihazı (gerekiyorsa)', en: 'Blood sugar / blood pressure monitor (if needed)', ar: 'جهاز قياس السكر أو الضغط (عند الحاجة)')),
    HazirlikMadde('yara_bandi', L10nText(tr: 'Yara bandı, pişik kremi, ağrı kesici', en: 'Plasters, anti-chafing cream, painkillers', ar: 'لصقات جروح، مرهم للتسلخات، مسكن للألم')),
    HazirlikMadde('doktor', L10nText(tr: 'Gitmeden önce genel sağlık kontrolü', en: 'A general health check before leaving', ar: 'فحص صحي عام قبل السفر')),
  ]),
  HazirlikGrup(L10nText(tr: 'Bavul', en: 'Luggage', ar: 'الأمتعة'), 'bavul', [
    HazirlikMadde('ihram', L10nText(tr: '2 takım ihram ve ihram kemeri (erkek)', en: '2 sets of Ihram and an Ihram belt (men)', ar: 'طقمان من ملابس الإحرام وحزام الإحرام (للرجال)')),
    HazirlikMadde('tesettur', L10nText(tr: 'Rahat, açık renkli tesettür kıyafetleri (kadın)', en: 'Comfortable, light-coloured modest clothing (women)', ar: 'ملابس ساترة مريحة فاتحة اللون (للنساء)')),
    HazirlikMadde('terlik', L10nText(tr: 'Topuğu ve üst kemiği açık terlik / sandalet', en: 'Slippers / sandals leaving the heel and the top bone of the foot uncovered', ar: 'نعل أو صندل يُظهر الكعب وعظم ظهر القدم')),
    HazirlikMadde('semsiye', L10nText(tr: 'Güneş şemsiyesi ve şapka (ihram dışı)', en: 'Sun umbrella, and a hat (for outside Ihram)', ar: 'مظلة شمسية، وقبعة (لغير وقت الإحرام)')),
    HazirlikMadde('canta', L10nText(tr: 'Mina–Arafat için küçük sırt çantası ve taş kesesi', en: 'Small backpack for Mina–Arafat and a pebble pouch', ar: 'حقيبة ظهر صغيرة لمنى وعرفة وكيس للحصى')),
    HazirlikMadde('kokusuz', L10nText(tr: 'Kokusuz sabun, şampuan, ıslak mendil', en: 'Unscented soap, shampoo and wet wipes', ar: 'صابون وشامبو ومناديل مبللة دون عطر')),
    HazirlikMadde('powerbank', L10nText(tr: 'Telefon şarj aleti ve powerbank', en: 'Phone charger and power bank', ar: 'شاحن الهاتف وبطارية متنقلة')),
    HazirlikMadde('gozluk', L10nText(tr: 'Yedek gözlük, güneş gözlüğü', en: 'Spare glasses, sunglasses', ar: 'نظارة احتياطية ونظارة شمسية')),
    HazirlikMadde('battaniye', L10nText(tr: 'İnce battaniye veya şişme yastık', en: 'A light blanket or inflatable pillow', ar: 'بطانية خفيفة أو وسادة قابلة للنفخ')),
  ]),
  HazirlikGrup(L10nText(tr: 'Manevi hazırlık', en: 'Spiritual preparation', ar: 'الاستعداد الروحي'), 'manevi', [
    HazirlikMadde('helallesme', L10nText(tr: 'Aile, akraba ve komşularla helalleşme', en: 'Seeking forgiveness from family, relatives and neighbours', ar: 'التحلل من حقوق الأهل والأقارب والجيران')),
    HazirlikMadde('borc', L10nText(tr: 'Borçları ödeme veya yazıya geçirme', en: 'Paying debts or putting them in writing', ar: 'سداد الديون أو توثيقها كتابةً')),
    HazirlikMadde('vasiyet', L10nText(tr: 'Vasiyet ve emanetleri düzenleme', en: 'Arranging your will and any trusts you hold', ar: 'ترتيب الوصية ورد الأمانات')),
    HazirlikMadde('ogrenme', L10nText(tr: 'Haccın aşamalarını ve dualarını öğrenme', en: 'Learning the stages and supplications of Hajj', ar: 'تعلم مناسك الحج وأدعيته')),
    HazirlikMadde('niyet', L10nText(tr: 'Niyeti ve gönlü yalnız Allah rızası için arındırma', en: 'Purifying intention and heart for the sake of Allah alone', ar: 'إخلاص النية والقلب لله وحده')),
  ]),
];

/// İşaretlenen maddeler cihazda saklanır.
class HacHazirlikDeposu {
  HacHazirlikDeposu._();
  static final instance = HacHazirlikDeposu._();

  static const _anahtar = 'hac_hazirlik';

  final isaretli = ValueNotifier<Set<String>>({});
  bool _yuklendi = false;

  int get toplam => kHacHazirlik.fold(0, (t, g) => t + g.maddeler.length);

  Future<void> yukle() async {
    if (_yuklendi) return;
    _yuklendi = true;
    try {
      final p = await SharedPreferences.getInstance();
      isaretli.value = (p.getStringList(_anahtar) ?? const []).toSet();
    } catch (_) {}
  }

  Future<void> degistir(String id) async {
    final s = {...isaretli.value};
    if (!s.remove(id)) s.add(id);
    isaretli.value = s;
    await _kaydet();
  }

  Future<void> sifirla() async {
    isaretli.value = {};
    await _kaydet();
  }

  Future<void> _kaydet() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_anahtar, isaretli.value.toList());
    } catch (_) {}
  }
}
