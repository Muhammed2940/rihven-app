import '../../../core/config/magaza_config.dart';
import '../../info_screen/data/l10n_text.dart';

/// Tavaf/Sa'y takip ekranının metinleri (tr/en/ar).
class TakipMetin {
  TakipMetin._();

  // Kaynak seçici
  static String get elle => const L10nText(tr: 'Elle', en: 'Manual', ar: 'يدوي').current;
  static String get gps => const L10nText(tr: 'GPS', en: 'GPS', ar: 'GPS').current;
  static String get demo => const L10nText(tr: 'Demo / Simülasyon', en: 'Demo / Simulation', ar: 'عرض تجريبي / محاكاة').current;

  // Kamera açıları
  static String get kusbakisi => const L10nText(tr: 'Kuşbakışı', en: 'Top view', ar: 'منظر علوي').current;
  static String get izometrik => const L10nText(tr: 'İzometrik', en: 'Isometric', ar: 'متساوي القياس').current;
  static String get takip => const L10nText(tr: 'Takip', en: 'Follow', ar: 'تتبع').current;
  static String get yandan => const L10nText(tr: 'Yandan', en: 'Side', ar: 'جانبي').current;

  // Durumlar
  static String get elleDurum => const L10nText(tr: 'Elle sayım: şavtı bitirince + düğmesine dokunun', en: 'Manual count: tap + when you finish a circuit', ar: 'العد اليدوي: المس زر + عند إتمام الشوط').current;
  static String get gpsBekleniyor => const L10nText(tr: 'GPS konumu bekleniyor…', en: 'Waiting for GPS location…', ar: 'في انتظار موقع GPS…').current;
  static String get gpsZayif => const L10nText(tr: 'GPS zayıf, okuma atlandı', en: 'Weak GPS, reading skipped', ar: 'إشارة GPS ضعيفة، تم تجاهل القراءة').current;
  static String get gpsSicrama => const L10nText(tr: 'Ani konum sıçraması atlandı', en: 'Sudden location jump skipped', ar: 'تم تجاهل قفزة مفاجئة في الموقع').current;
  static String get metafDisi => const L10nText(tr: 'Tavaf alanı dışında', en: 'Outside the Tawaf area', ar: 'خارج صحن المطاف').current;
  static String get mesaDisi => const L10nText(tr: 'Mes\'a (Safa–Merve) dışında', en: 'Outside the Mas\'a (Safa–Marwah)', ar: 'خارج المسعى (الصفا والمروة)').current;
  static String get haremUzak => kDemoKonum
      ? const L10nText(tr: 'Mescid-i Haram\'dan uzaktasınız. Denemek için Demo modunu açın.', en: 'You are far from Masjid al-Haram. Turn on Demo mode to try it.', ar: 'أنت بعيد عن المسجد الحرام. فعّل الوضع التجريبي للتجربة.').current
      : const L10nText(tr: 'Mescid-i Haram\'dan uzaktasınız.', en: 'You are far from Masjid al-Haram.', ar: 'أنت بعيد عن المسجد الحرام.').current;
  static String get safadanBasla => const L10nText(tr: 'Sa\'y Safa\'da başlar. Önce Safa\'ya gidin.', en: 'Sa\'i starts at Safa. Go to Safa first.', ar: 'يبدأ السعي من الصفا. توجّه إلى الصفا أولًا.').current;
  static String get hacerdenBasla => const L10nText(tr: 'Tavafa başlamak için Hacerü\'l-Esved hizasına gelin.', en: 'To start Tawaf, come in line with the Black Stone.', ar: 'لبدء الطواف قف بمحاذاة الحجر الأسود.').current;
  static String get tavafBasladi => const L10nText(tr: 'Tavaf başladı', en: 'Tawaf has started', ar: 'بدأ الطواف').current;
  static String get sayBasladi => const L10nText(tr: 'Sa\'y başladı', en: 'Sa\'i has started', ar: 'بدأ السعي').current;
  static String gpsDogruluk(double m) => L10nText(
        tr: 'GPS ±${m.round()} m',
        en: 'GPS ±${m.round()} m',
        ar: 'GPS ±${m.round()} م',
      ).current;
  static String demoHiz(double h) => L10nText(
        tr: 'Demo ${h == h.roundToDouble() ? h.toInt() : h}x',
        en: 'Demo ${h == h.roundToDouble() ? h.toInt() : h}x',
        ar: 'تجريبي ${h == h.roundToDouble() ? h.toInt() : h}x',
      ).current;

  // İzin
  static String get izinYok => const L10nText(tr: 'Konum izni verilmedi. Sayaç elle çalışmaya devam ediyor.', en: 'Location permission was not granted. The counter keeps working manually.', ar: 'لم يُمنح إذن الموقع. يستمر العداد بالعمل يدويًا.').current;

  // Hervele
  static String get herveleBaslik => const L10nText(tr: 'Hervele bölgesi', en: 'Harwalah zone', ar: 'منطقة الهرولة').current;
  static String get herveleMetin => const L10nText(tr: 'Yeşil ışıklar arası: erkekler hızlı yürür. Kadınlar normal yürür.', en: 'Between the green lights: men walk quickly. Women walk normally.', ar: 'بين العلمين الأخضرين: يُسرع الرجال، وتمشي النساء مشيًا عاديًا.').current;

  // Dua kartları
  static String get konumaGore => const L10nText(tr: 'Konuma göre', en: 'By location', ar: 'حسب الموقع').current;
  static String get savtDuasi => const L10nText(tr: 'Şavt duası', en: 'Circuit supplication', ar: 'دعاء الشوط').current;
  static String get konumDuasiYok => const L10nText(tr: 'Bir noktaya yaklaşınca o yerin duası burada öne çıkar.', en: 'When you approach a point, the supplication for that place appears here.', ar: 'عند اقترابك من موضع ما يظهر دعاؤه هنا.').current;

  // Sayaç
  static String get azalt => const L10nText(tr: 'Bir azalt', en: 'Decrease by one', ar: 'إنقاص واحد').current;
  static String get arttir => const L10nText(tr: 'Bir artır', en: 'Increase by one', ar: 'زيادة واحد').current;

  // Ayarlar
  static String get ayarlar => const L10nText(tr: 'Takip ayarları', en: 'Tracking settings', ar: 'إعدادات التتبع').current;
  static String get demoHizi => const L10nText(tr: 'Demo hızı', en: 'Demo speed', ar: 'سرعة العرض التجريبي').current;
  static String get dogrulukEsigi => const L10nText(tr: 'GPS doğruluk eşiği', en: 'GPS accuracy threshold', ar: 'حد دقة GPS').current;
  static String dogrulukEsigiAciklama(double m) => L10nText(
        tr: 'Doğruluğu ±${m.round()} m\'den kötü olan konumlar sayıma katılmaz. Harem\'de yüksek binalar GPS\'i bozabilir; sayım kaçarsa +/− ile düzeltin.',
        en: 'Locations less accurate than ±${m.round()} m are not counted. Tall buildings around the Haram can disturb GPS; if a count is missed, correct it with +/−.',
        ar: 'لا تُحتسب المواقع التي تقل دقتها عن ±${m.round()} م. قد تؤثر المباني العالية حول الحرم في إشارة GPS؛ فإن فات عدّ فصحّحه بـ +/−.',
      ).current;
  static String get titresim => const L10nText(tr: 'Titreşim', en: 'Vibration', ar: 'الاهتزاز').current;
  static String get titresimAciklama => const L10nText(tr: 'Şavt bitince ve yeni bir duaya gelince hafif titreşim.', en: 'A light vibration when a circuit ends and when a new supplication appears.', ar: 'اهتزاز خفيف عند انتهاء الشوط وعند ظهور دعاء جديد.').current;
  static String get nasilCalisir => const L10nText(tr: 'Nasıl çalışır?', en: 'How does it work?', ar: 'كيف يعمل؟').current;
  static String get nasilCalisirMetin => const L10nText(tr: 'Tavafta Kâbe merkezine göre açınız izlenir; Hacerü\'l-Esved hizasından saat yönünün tersine her tam geçişte bir şavt sayılır. Sa\'yde Safa ile Merve uçlarına her varışınız bir şavttır (Safa→Merve 1, Merve→Safa 2 …). Sayım yaklaşık bir yardımcıdır; asıl ölçü sizin takibinizdir.', en: 'In Tawaf your angle around the centre of the Kaaba is tracked; each full counter-clockwise pass from the line of the Black Stone counts as one circuit. In Sa\'i each arrival at Safa or Marwah is one lap (Safa→Marwah 1, Marwah→Safa 2 …). The count is an approximate aid; your own counting is what matters.', ar: 'في الطواف تُتابَع زاويتك حول مركز الكعبة، ويُحتسب شوط عند كل دورة كاملة عكس عقارب الساعة من محاذاة الحجر الأسود. وفي السعي يُحتسب شوط عند كل وصول إلى الصفا أو المروة (من الصفا إلى المروة 1، ومن المروة إلى الصفا 2 …). العدّ وسيلة مساعدة تقريبية، والمعتمد هو عدّك أنت.').current;
  static String get demoAciklama => const L10nText(tr: 'Demo modunda sahte bir konum akışı tavafı ve sa\'yi dolaşır. Gerçek sayacınız etkilenmez.', en: 'In Demo mode a simulated location walks through Tawaf and Sa\'i. Your real counter is not affected.', ar: 'في الوضع التجريبي يتنقل موقع محاكى في الطواف والسعي، ولا يتأثر عدادك الحقيقي.').current;

  // 3B sahne etiketleri
  static String get etYesil => const L10nText(tr: 'Yeşil ışık', en: 'Green light', ar: 'العلم الأخضر').current;
  static String get etKabe => const L10nText(tr: 'Kâbe', en: 'Kaaba', ar: 'الكعبة').current;
  static String get etHacer => const L10nText(tr: 'Hacerü\'l-Esved', en: 'Black Stone', ar: 'الحجر الأسود').current;
  static String get etMultezem => const L10nText(tr: 'Mültezem', en: 'Multazam', ar: 'الملتزم').current;
  static String get etIraki => const L10nText(tr: 'Rükn-i Irâkî', en: 'Iraqi Corner', ar: 'الركن العراقي').current;
  static String get etSami => const L10nText(tr: 'Rükn-i Şâmî', en: 'Shami Corner', ar: 'الركن الشامي').current;
  static String get etYemani => const L10nText(tr: 'Rükn-i Yemânî', en: 'Yemeni Corner', ar: 'الركن اليماني').current;
  static String get etHicr => const L10nText(tr: 'Hicr-i İsmail', en: 'Hijr Ismail', ar: 'حجر إسماعيل').current;
  static String get etMakam => const L10nText(tr: 'Makam-ı İbrahim', en: 'Maqam Ibrahim', ar: 'مقام إبراهيم').current;
  static String get etBaslangic => const L10nText(tr: 'Başlangıç çizgisi', en: 'Starting line', ar: 'خط البداية').current;
}
