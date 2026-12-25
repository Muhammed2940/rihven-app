import '../../../common/constant/surahs_info.dart';
import '../../ayet_duvar/data/vakit_ayetleri.dart';
import '../../dualar/data/hadis_data.dart';
import '../../ibadet/data/esma_data.dart';
import 'soz_ek.dart';

/// Paylaşılabilir kart türü.
enum SozTuru { ayet, hadis, soz, esma }

/// Kartta gösterilen tek içerik.
class SozIcerik {
  const SozIcerik({required this.tur, required this.metin, required this.kaynak, this.arapca, this.baslik});

  final SozTuru tur;
  final String metin;
  final String kaynak;

  /// Ayetlerde Arapça metin, esmada ismin Arapçası (hadis ve sözlerde yok).
  final String? arapca;

  /// Esmada okunuş (ör. er-Rahmân): Arapçanın altında büyük yazılır.
  final String? baslik;
}

/// Buhârî / Müslim'den ek kısa hadisler (numaralar Fuâd Abdülbâkî baskısı).
/// Yalnız iki sahih kitapta geçen ve numarası doğrulanmış metinler; mana ile tercüme.
class _EkHadis {
  const _EkHadis(this.tr, this.en, this.kaynakTr, this.kaynakEn);

  final String tr;
  final String en;
  final String kaynakTr;
  final String kaynakEn;
}

const _ekHadisler = [
  _EkHadis(
    'Ameller ancak niyetlere göredir.',
    'Actions are only by intentions.',
    'Buhârî, 1; Müslim, 1907',
    'Bukhari 1; Muslim 1907',
  ),
  _EkHadis(
    'Kolaylaştırınız, zorlaştırmayınız; müjdeleyiniz, nefret ettirmeyiniz.',
    'Make things easy and do not make them difficult; give glad tidings and do not drive people away.',
    'Buhârî, 69; Müslim, 1734',
    'Bukhari 69; Muslim 1734',
  ),
  _EkHadis(
    'Sizin en hayırlınız Kur\'an\'ı öğrenen ve öğretendir.',
    'The best of you are those who learn the Qur\'an and teach it.',
    'Buhârî, 5027',
    'Bukhari 5027',
  ),
  _EkHadis(
    'Sizden biriniz, kendisi için istediğini kardeşi için de istemedikçe gerçek anlamda iman etmiş olmaz.',
    'None of you truly believes until he loves for his brother what he loves for himself.',
    'Buhârî, 13; Müslim, 45',
    'Bukhari 13; Muslim 45',
  ),
  _EkHadis(
    'Allah\'a ve ahiret gününe iman eden ya hayır söylesin ya da sussun.',
    'Whoever believes in Allah and the Last Day, let him speak good or remain silent.',
    'Buhârî, 6018; Müslim, 47',
    'Bukhari 6018; Muslim 47',
  ),
  _EkHadis(
    'Merhamet etmeyene merhamet olunmaz.',
    'Whoever does not show mercy will not be shown mercy.',
    'Buhârî, 5997; Müslim, 2318',
    'Bukhari 5997; Muslim 2318',
  ),
  _EkHadis(
    'Güçlü kimse, güreşte rakibini yenen değil; öfkelendiği anda kendine hâkim olandır.',
    'The strong one is not the one who overcomes others in wrestling, but the one who controls himself when angry.',
    'Buhârî, 6114; Müslim, 2609',
    'Bukhari 6114; Muslim 2609',
  ),
  _EkHadis(
    'Müslüman, elinden ve dilinden Müslümanların emin olduğu kimsedir.',
    'A Muslim is the one from whose tongue and hand the Muslims are safe.',
    'Buhârî, 10; Müslim, 41',
    'Bukhari 10; Muslim 41',
  ),
  _EkHadis(
    'Allah sizin suretlerinize ve mallarınıza bakmaz; fakat kalplerinize ve amellerinize bakar.',
    'Allah does not look at your appearance or your wealth, but He looks at your hearts and your deeds.',
    'Müslim, 2564',
    'Muslim 2564',
  ),
  _EkHadis(
    'Her iyilik bir sadakadır.',
    'Every good deed is charity.',
    'Buhârî, 6021; Müslim, 1005',
    'Bukhari 6021; Muslim 1005',
  ),
  _EkHadis('Temizlik imanın yarısıdır.', 'Purity is half of faith.', 'Müslim, 223', 'Muslim 223'),
  _EkHadis(
    'Amellerin Allah\'a en sevimli olanı, az da olsa devamlı olanıdır.',
    'The most beloved of deeds to Allah are those done consistently, even if they are few.',
    'Buhârî, 6464; Müslim, 783',
    'Bukhari 6464; Muslim 783',
  ),
  _EkHadis(
    'Dünyada sanki bir garip yahut bir yolcu gibi ol.',
    'Be in this world as though you were a stranger or a traveler.',
    'Buhârî, 6416',
    'Bukhari 6416',
  ),
  _EkHadis(
    'Zenginlik mal çokluğu değildir; asıl zenginlik gönül zenginliğidir.',
    'Richness is not having many possessions; true richness is the richness of the soul.',
    'Buhârî, 6446; Müslim, 1051',
    'Bukhari 6446; Muslim 1051',
  ),
  _EkHadis(
    'Allah\'ım! Senden hidayet, takva, iffet ve gönül zenginliği isterim.',
    'O Allah, I ask You for guidance, piety, chastity and self-sufficiency.',
    'Müslim, 2721',
    'Muslim 2721',
  ),
  _EkHadis(
    'Bir Müslüman bir ağaç diker veya ekin eker de ondan bir kuş, bir insan ya da bir hayvan yerse, '
        'bu onun için bir sadaka olur.',
    'No Muslim plants a tree or sows a crop from which a bird, a person or an animal eats, '
        'except that it is charity for him.',
    'Buhârî, 2320; Müslim, 1553',
    'Bukhari 2320; Muslim 1553',
  ),
];

/// Güzel sözler: yalnız kaynağı kesin olan beyitler (Yunus Emre Dîvânı, Mesnevî).
/// Mevlânâ'ya yaygın biçimde yanlış atfedilen sözler ("Ne olursan ol yine gel" vb.) bilerek alınmadı.
const _sozler = [
  ('Gelin tanış olalım, işi kolay kılalım\nSevelim sevilelim, dünya kimseye kalmaz', 'Yunus Emre'),
  ('İlim ilim bilmektir, ilim kendin bilmektir\nSen kendini bilmezsin, ya nice okumaktır', 'Yunus Emre'),
  ('Bir kez gönül yıktın ise bu kıldığın namaz değil\nYetmiş iki millet dahi elin yüzün yumaz değil', 'Yunus Emre'),
  ('Dövene elsiz gerek, sövene dilsiz gerek\nDerviş gönülsüz gerek, sen derviş olamazsın', 'Yunus Emre'),
  ('Dinle, bu ney nasıl şikâyet ediyor\nAyrılıklardan nasıl bahsediyor', 'Mevlânâ, Mesnevî, 1/1'),
];

/// Seçili dile göre tür listesi.
List<SozIcerik> sozListesi(SozTuru tur, String dil) {
  switch (tur) {
    case SozTuru.ayet:
      return [
        for (final liste in kVakitAyetleri.values)
          for (final a in liste)
            SozIcerik(
              tur: tur,
              metin: a.meal(dil) ?? a.tr,
              arapca: a.ar,
              kaynak: '${surahName(a.sure, dil)}, ${a.ayet}${a.ayetSon == null ? '' : '–${a.ayetSon}'}',
            ),
      ];
    case SozTuru.hadis:
      return [
        for (final h in hadisler) SozIcerik(tur: tur, metin: h.text(dil), kaynak: h.source(dil)),
        for (final h in _ekHadisler)
          SozIcerik(tur: tur, metin: dil == 'tr' ? h.tr : h.en, kaynak: dil == 'tr' ? h.kaynakTr : h.kaynakEn),
        for (final (tr, en, ktr, ken) in kEkHadislerB)
          SozIcerik(tur: tur, metin: dil == 'tr' ? tr : en, kaynak: dil == 'tr' ? ktr : ken),
      ];
    case SozTuru.soz:
      return [
        for (final (m, k) in _sozler) SozIcerik(tur: tur, metin: m, kaynak: k),
        for (final (m, k) in kEkSozlerB) SozIcerik(tur: tur, metin: m, kaynak: k),
      ];
    case SozTuru.esma:
      // Esmaül Hüsna: büyük Arapça isim, okunuşu başlık, anlamı metin.
      return [
        for (final e in kEsmaulHusna)
          SozIcerik(
            tur: tur,
            metin: e.anlam.forCode(dil),
            arapca: e.ar,
            kaynak: "Esmâü'l-Hüsnâ · ${e.no}",
            baslik: e.okunus,
          ),
      ];
  }
}
