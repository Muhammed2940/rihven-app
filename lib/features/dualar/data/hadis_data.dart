/// Dualar sekmesindeki hadis kartının verisi.
///
/// Yalnız sahih (Buhârî / Müslim) ya da Tirmizî'nin "hasen sahih" dediği,
/// dua, hac ve umre ile ilgili hadisler. Numaralar yaygın baskı numaralarıdır
/// (Buhârî ve Müslim: Fuâd Abdülbâkî; Tirmizî, Ebû Dâvûd, Nesâî: standart).
/// Metinler ARB dışında tutulur (l10n dosyalarına dokunulmaz); dil kodu
/// tr / en / ar ile seçilir, bilinmeyen dilde İngilizce gösterilir.
class Hadis {
  const Hadis({
    required this.tr,
    required this.en,
    required this.ar,
    required this.sourceTr,
    required this.sourceEn,
    required this.sourceAr,
  });

  final String tr;
  final String en;
  final String ar;
  final String sourceTr;
  final String sourceEn;
  final String sourceAr;

  String text(String lang) => switch (lang) {
        'tr' => tr,
        'ar' => ar,
        _ => en,
      };

  String source(String lang) => switch (lang) {
        'tr' => sourceTr,
        'ar' => sourceAr,
        _ => sourceEn,
      };
}

/// Kart başlıkları (ARB'ye eklenmeden, seçili dile göre).
class DualarTexts {
  static String hadisTitle(String lang) => switch (lang) {
        'tr' => 'Günün Hadisi',
        'ar' => 'حديث اليوم',
        _ => 'Hadith of the Day',
      };

  static String ayetTitle(String lang) => switch (lang) {
        'tr' => 'Ayet-i Kerîme',
        'ar' => 'آية كريمة',
        _ => 'From the Qur\'an',
      };

  static String nextHadis(String lang) => switch (lang) {
        'tr' => 'Başka bir hadis',
        'ar' => 'حديث آخر',
        _ => 'Another hadith',
      };
}

const hadisler = <Hadis>[
  Hadis(
    tr: 'Bir umre, diğer umreye kadar (aradaki günahlara) kefarettir. '
        'Mebrur haccın karşılığı ise ancak cennettir.',
    en: 'One umrah to the next is an expiation for what lies between them, '
        'and an accepted (mabrur) hajj has no reward but Paradise.',
    ar: 'الْعُمْرَةُ إِلَى الْعُمْرَةِ كَفَّارَةٌ لِمَا بَيْنَهُمَا، وَالْحَجُّ الْمَبْرُورُ لَيْسَ لَهُ جَزَاءٌ إِلَّا الْجَنَّةُ',
    sourceTr: 'Buhârî, 1773; Müslim, 1349',
    sourceEn: 'Bukhari 1773; Muslim 1349',
    sourceAr: 'رواه البخاري (1773) ومسلم (1349)',
  ),
  Hadis(
    tr: 'Kim Allah için hacceder de (hac sırasında) cinsel yakınlıkta bulunmaz ve günaha '
        'girmezse, annesinden doğduğu günkü gibi (günahsız olarak) döner.',
    en: 'Whoever performs hajj for Allah and avoids obscenity and sin '
        'returns as on the day his mother gave birth to him.',
    ar: 'مَنْ حَجَّ لِلَّهِ فَلَمْ يَرْفُثْ وَلَمْ يَفْسُقْ رَجَعَ كَيَوْمِ وَلَدَتْهُ أُمُّهُ',
    sourceTr: 'Buhârî, 1521; Müslim, 1350',
    sourceEn: 'Bukhari 1521; Muslim 1350',
    sourceAr: 'رواه البخاري (1521) ومسلم (1350)',
  ),
  Hadis(
    tr: 'Ramazan ayında yapılan umre, (sevapta) bir hacca denktir.',
    en: 'An umrah in Ramadan is equal to a hajj (in reward).',
    ar: 'عُمْرَةٌ فِي رَمَضَانَ تَعْدِلُ حَجَّةً',
    sourceTr: 'Buhârî, 1782; Müslim, 1256',
    sourceEn: 'Bukhari 1782; Muslim 1256',
    sourceAr: 'رواه البخاري (1782) ومسلم (1256)',
  ),
  Hadis(
    tr: 'Hz. Âişe: "Ey Allah\'ın Resûlü, cihadı amellerin en faziletlisi görüyoruz; biz de '
        'cihad etmeyelim mi?" dedi. Resûlullah: "Ancak cihadın en faziletlisi mebrur hacdır." buyurdu.',
    en: 'Aisha said: "O Messenger of Allah, we see jihad as the best of deeds; should we not '
        'take part in it?" He said: "But the best jihad is an accepted (mabrur) hajj."',
    ar: 'قَالَتْ عَائِشَةُ: يَا رَسُولَ اللَّهِ، نَرَى الْجِهَادَ أَفْضَلَ الْعَمَلِ، أَفَلَا نُجَاهِدُ؟ '
        'قَالَ: «لَكِنَّ أَفْضَلَ الْجِهَادِ حَجٌّ مَبْرُورٌ»',
    sourceTr: 'Buhârî, 1520',
    sourceEn: 'Bukhari 1520',
    sourceAr: 'رواه البخاري (1520)',
  ),
  Hadis(
    tr: 'Resûlullah\'a "Hangi amel daha faziletlidir?" diye soruldu. "Allah\'a ve Resûlüne iman" '
        'buyurdu. "Sonra hangisi?" denildi. "Allah yolunda cihad" buyurdu. "Sonra hangisi?" '
        'denildi. "Mebrur hac" buyurdu.',
    en: 'The Prophet was asked: "Which deed is best?" He said: "Faith in Allah and His Messenger." '
        '"Then what?" "Jihad in the way of Allah." "Then what?" "An accepted (mabrur) hajj."',
    ar: 'سُئِلَ النَّبِيُّ ﷺ: أَيُّ الْعَمَلِ أَفْضَلُ؟ فَقَالَ: «إِيمَانٌ بِاللَّهِ وَرَسُولِهِ». '
        'قِيلَ: ثُمَّ مَاذَا؟ قَالَ: «الْجِهَادُ فِي سَبِيلِ اللَّهِ». قِيلَ: ثُمَّ مَاذَا؟ قَالَ: «حَجٌّ مَبْرُورٌ»',
    sourceTr: 'Buhârî, 26; Müslim, 83',
    sourceEn: 'Bukhari 26; Muslim 83',
    sourceAr: 'رواه البخاري (26) ومسلم (83)',
  ),
  Hadis(
    tr: 'Allah\'ın, Arefe gününden daha çok kulunu cehennemden azat ettiği bir gün yoktur.',
    en: 'There is no day on which Allah frees more servants from the Fire than the Day of Arafah.',
    ar: 'مَا مِنْ يَوْمٍ أَكْثَرَ مِنْ أَنْ يُعْتِقَ اللَّهُ فِيهِ عَبْدًا مِنَ النَّارِ مِنْ يَوْمِ عَرَفَةَ',
    sourceTr: 'Müslim, 1348',
    sourceEn: 'Muslim 1348',
    sourceAr: 'رواه مسلم (1348)',
  ),
  Hadis(
    tr: 'Hac ile umreyi art arda yapın. Çünkü bu ikisi, körüğün demirin, altının ve gümüşün '
        'pasını giderdiği gibi fakirliği ve günahları giderir.',
    en: 'Perform hajj and umrah one after the other, for they remove poverty and sins '
        'just as the bellows removes impurity from iron, gold and silver.',
    ar: 'تَابِعُوا بَيْنَ الْحَجِّ وَالْعُمْرَةِ، فَإِنَّهُمَا يَنْفِيَانِ الْفَقْرَ وَالذُّنُوبَ '
        'كَمَا يَنْفِي الْكِيرُ خَبَثَ الْحَدِيدِ وَالذَّهَبِ وَالْفِضَّةِ',
    sourceTr: 'Tirmizî, 810 (hasen sahih); Nesâî, 2631',
    sourceEn: 'Tirmidhi 810 (hasan sahih); Nasa\'i 2631',
    sourceAr: 'رواه الترمذي (810) وقال: حسن صحيح، والنسائي (2631)',
  ),
  Hadis(
    tr: 'Dua, ibadetin ta kendisidir.',
    en: 'Supplication is worship itself.',
    ar: 'الدُّعَاءُ هُوَ الْعِبَادَةُ',
    sourceTr: 'Tirmizî, 3372 (hasen sahih); Ebû Dâvûd, 1479',
    sourceEn: 'Tirmidhi 3372 (hasan sahih); Abu Dawud 1479',
    sourceAr: 'رواه الترمذي (3372) وقال: حسن صحيح، وأبو داود (1479)',
  ),
  Hadis(
    tr: 'Sizden birinizin duası, acele etmediği sürece kabul olunur. (Acele eden) '
        '"Dua ettim ama kabul edilmedi." der.',
    en: 'The supplication of any of you is answered as long as he is not hasty, saying: '
        '"I supplicated, but it was not answered."',
    ar: 'يُسْتَجَابُ لِأَحَدِكُمْ مَا لَمْ يَعْجَلْ، يَقُولُ: دَعَوْتُ فَلَمْ يُسْتَجَبْ لِي',
    sourceTr: 'Buhârî, 6340; Müslim, 2735',
    sourceEn: 'Bukhari 6340; Muslim 2735',
    sourceAr: 'رواه البخاري (6340) ومسلم (2735)',
  ),
  Hadis(
    tr: 'Rabbimiz her gece, gecenin son üçte biri kaldığında dünya semasına iner ve şöyle buyurur: '
        '"Bana dua eden yok mu, duasını kabul edeyim! Benden isteyen yok mu, ona vereyim! '
        'Benden bağışlanma dileyen yok mu, onu bağışlayayım!"',
    en: 'Our Lord descends every night to the lowest heaven when the last third of the night remains '
        'and says: "Who is calling upon Me, that I may answer him? Who is asking of Me, that I may '
        'give him? Who is seeking My forgiveness, that I may forgive him?"',
    ar: 'يَنْزِلُ رَبُّنَا تَبَارَكَ وَتَعَالَى كُلَّ لَيْلَةٍ إِلَى السَّمَاءِ الدُّنْيَا حِينَ يَبْقَى ثُلُثُ اللَّيْلِ الْآخِرُ، '
        'يَقُولُ: مَنْ يَدْعُونِي فَأَسْتَجِيبَ لَهُ، مَنْ يَسْأَلُنِي فَأُعْطِيَهُ، مَنْ يَسْتَغْفِرُنِي فَأَغْفِرَ لَهُ',
    sourceTr: 'Buhârî, 1145; Müslim, 758',
    sourceEn: 'Bukhari 1145; Muslim 758',
    sourceAr: 'رواه البخاري (1145) ومسلم (758)',
  ),
];

/// Güne göre hadis sırası (gün içinde aynı kalır).
int hadisIndexOfTheDay([DateTime? now]) {
  final d = now ?? DateTime.now();
  final dayOfYear = d.difference(DateTime(d.year)).inDays;
  return (dayOfYear + d.year) % hadisler.length;
}
