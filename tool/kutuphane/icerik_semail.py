# eş-Şemâilü'l-Muhammediyye seçmeleri. idx: veri kümesindeki sıra (yalnız eşleştirme için; uygulamada gösterilmez).
# bas: Arapça metnin başladığı yer (senet kısaltılır). son: varsa kesilecek kuyruk.

BABLAR = [
    dict(cid=1, ad="Resûlullah'ın (s.a.v.) dış görünüşü", hadisler=[1, 4, 10]),
    dict(cid=23, ad="Resûlullah'ın (s.a.v.) yemek yemesi", hadisler=[135, 136]),
    dict(cid=33, ad="Resûlullah'ın (s.a.v.) konuşması", hadisler=[217, 218]),
    dict(cid=34, ad="Resûlullah'ın (s.a.v.) gülmesi", hadisler=[220, 221, 224]),
    dict(cid=35, ad="Resûlullah'ın (s.a.v.) şakalaşması", hadisler=[230, 231]),
    dict(cid=39, ad="Resûlullah'ın (s.a.v.) uykusu", hadisler=[247, 250]),
    dict(cid=40, ad="Resûlullah'ın (s.a.v.) ibadeti", hadisler=[252]),
    dict(cid=47, ad="Resûlullah'ın (s.a.v.) tevazuu", hadisler=[318, 323]),
    dict(cid=48, ad="Resûlullah'ın (s.a.v.) ahlakı", hadisler=[336, 337, 340, 341]),
    dict(cid=49, ad="Resûlullah'ın (s.a.v.) hayâsı", hadisler=[346]),
    dict(cid=52, ad="Resûlullah'ın (s.a.v.) geçimi", hadisler=[357]),
]

H = {}

def h(idx, bas, ravi, kaynak, tr, aciklama="", son=None):
    H[idx] = dict(bas=bas, son=son, ravi=ravi, kaynak=kaynak, tr=tr, aciklama=aciklama)

h(1, "كَانَ رَسُولُ اللهِ", "Enes b. Mâlik", "Benzerini Buhârî (3548) ve Müslim (2347) rivayet etti.",
  "Enes b. Mâlik (r.a.) şöyle dedi: Resûlullah (s.a.v.) ne aşırı uzun boylu ne de kısaydı; ne kireç gibi beyaz ne de koyu esmerdi; saçları ne çok kıvırcık ne de dümdüzdü. Allah onu kırk yaşının başında [peygamber olarak] gönderdi. Mekke'de on yıl, Medine'de on yıl kaldı. Allah onun ruhunu altmış yaşının başında aldı. Başında ve sakalında yirmi tane bile beyaz kıl yoktu.",
  "Enes'in bu rivayetinde Mekke'de kalış on yıl olarak geçer; başka sahih rivayetlerde on üç yıl olduğu bildirilir. Âlimler bu farkı sayıların yuvarlanmasıyla açıklamışlardır.")
h(4, "مَا رَأَيْتُ", "Berâ b. Âzib", "Benzerini Müslim (2337) ve Tirmizî (1724) rivayet etti.",
  "Berâ b. Âzib (r.a.) şöyle dedi: Saçları kulak memesini geçen, kırmızı [çizgili] bir takım elbise giymiş kimseler arasında Resûlullah'tan (s.a.v.) daha güzelini görmedim. Saçları omuzlarına değerdi; iki omzunun arası genişti; ne kısa ne de uzun boyluydu.")
h(10, "سَأَلَ رَجُلٌ", "Berâ b. Âzib", "Benzerini Buhârî (3552) ve Tirmizî (3636) rivayet etti.",
  "Bir adam Berâ b. Âzib'e (r.a.): “Resûlullah'ın (s.a.v.) yüzü kılıç gibi [parlak ve uzunca] mıydı?” diye sordu. O da: “Hayır, ay gibiydi” dedi.")

h(135, "قَالَ النَّبِيُّ", "Ebû Cühayfe", "Buhârî rivayet etti (Buhârî, 5398).",
  "Ebû Cühayfe (r.a.) şöyle dedi: Peygamber (s.a.v.) buyurdu ki: “Bana gelince, ben [bir yere] yaslanarak yemek yemem.”",
  son="  حَدَّثَنَا")
h(136, "كَانَ رَسُولُ اللهِ", "Kâ'b b. Mâlik", "Benzerini Müslim rivayet etti (Müslim, 2032).",
  "Kâ'b b. Mâlik (r.a.) şöyle dedi: Resûlullah (s.a.v.) üç parmağıyla yer ve [yemekten sonra] onları yalardı.")

h(217, "مَا كَانَ رَسُولُ اللهِ", "Hz. Âişe", "Tirmizî, el-Câmi' (3639); benzeri Buhârî (3568) ve Müslim (2493).",
  "Âişe (r.anhâ) şöyle dedi: Resûlullah (s.a.v.) sizin bu şekilde art arda konuşmanız gibi konuşmazdı. Aksine açık, kelimeleri birbirinden ayrı bir sözle konuşurdu; yanında oturan onu ezberlerdi.")
h(218, "كَانَ رَسُولُ اللهِ", "Enes b. Mâlik", "Tirmizî, el-Câmi' (3640).",
  "Enes b. Mâlik (r.a.) şöyle dedi: Resûlullah (s.a.v.) sözü iyice anlaşılsın diye üç kez tekrar ederdi.")

h(220, "كَانَ فِي سَاقَيْ", "Câbir b. Semure", "Tirmizî, el-Câmi' (3645).",
  "Câbir b. Semure (r.a.) şöyle dedi: Resûlullah'ın (s.a.v.) bacakları inceceydi. Gülmesi ancak tebessümdü. Ona baktığımda “Gözlerine sürme çekmiş” derdim; oysa sürmeli değildi.")
h(221, "مَا رَأَيْتُ", "Abdullah b. Hâris b. Cez'", "Tirmizî, el-Câmi' (3641).",
  "Abdullah b. Hâris b. Cez' (r.a.) şöyle dedi: Resûlullah'tan (s.a.v.) daha çok tebessüm eden kimseyi görmedim.")
h(224, "مَا حَجَبَنِي", "Cerîr b. Abdullah", "Benzerini Buhârî (3822) ve Müslim (2475) rivayet etti.",
  "Cerîr b. Abdullah (r.a.) şöyle dedi: Müslüman olduğumdan beri Resûlullah (s.a.v.) [yanına girmemi] hiç engellemedi; beni her görüşünde güldü.")

h(230, "إِنْ كَانَ رَسُولُ اللهِ", "Enes b. Mâlik", "Benzerini Buhârî (6129, 6203) ve Müslim (2150) rivayet etti.",
  "Enes b. Mâlik (r.a.) şöyle dedi: Resûlullah (s.a.v.) bizimle o kadar iç içe olurdu ki, küçük kardeşime: “Ebû Umeyr! Serçecik ne yaptı?” derdi.",
  "Nugayr, çocuğun beslediği küçük bir kuştu; kuş ölünce Peygamber (s.a.v.) çocuğun gönlünü almak için böyle takılırdı.")
h(231, "قَالُوا: يَا رَسُولَ اللهِ", "Ebû Hüreyre", "Tirmizî, el-Câmi' (1990).",
  "Ebû Hüreyre (r.a.) şöyle dedi: [Sahâbîler]: “Ey Allah'ın Resûlü! Sen bizimle şakalaşıyorsun” dediler. Buyurdu ki: “Ben [şaka yaparken bile] ancak doğruyu söylerim.”")

h(247, "كَانَ النَّبِيُّ", "Huzeyfe b. Yemân", "Buhârî rivayet etti (Buhârî, 6312).",
  "Huzeyfe (r.a.) şöyle dedi: Peygamber (s.a.v.) yatağına girdiğinde: “Allah'ım! Senin adınla ölür ve dirilirim” der; uyandığında da: “Bizi öldürdükten sonra dirilten Allah'a hamdolsun; dönüş O'nadır” derdi.")
h(250, "أَنَّ رَسُولَ اللهِ", "Enes b. Mâlik", "Müslim rivayet etti (Müslim, 2715).",
  "Enes b. Mâlik'ten (r.a.) rivayet edildiğine göre Resûlullah (s.a.v.) yatağına girdiğinde şöyle derdi: “Bizi yediren, içiren, ihtiyacımızı gideren ve bizi barındıran Allah'a hamdolsun. Nice kimseler var ki, ne ihtiyacını gideren ne de onu barındıran biri vardır.”")

h(252, "صَلَّى رَسُولُ اللهِ", "Muğîre b. Şu'be", "Buhârî (1130) ve Müslim (2819) rivayet etti.",
  "Muğîre b. Şu'be (r.a.) şöyle dedi: Resûlullah (s.a.v.) ayakları şişinceye kadar namaz kıldı. Kendisine: “Allah senin geçmiş ve gelecek günahlarını bağışlamışken bu zahmete mi giriyorsun?” denildi. Buyurdu ki: “Çok şükreden bir kul olmayayım mı?”")

h(318, "قَالَ رَسُولُ اللهِ", "Hz. Ömer b. Hattâb", "Buhârî rivayet etti (Buhârî, 3445).",
  "Ömer b. Hattâb (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Hıristiyanların Meryem oğlu [Îsâ'yı] aşırı övdükleri gibi beni aşırı övmeyin. Ben ancak bir kulum. ‘Allah'ın kulu ve Resûlü’ deyin.”")
h(323, "لَمْ يَكُنْ شَخْصٌ", "Enes b. Mâlik", "Tirmizî, el-Câmi' (2754).",
  "Enes b. Mâlik (r.a.) şöyle dedi: [Sahâbîlere] Resûlullah'tan (s.a.v.) daha sevgili hiç kimse yoktu. Buna rağmen onu gördüklerinde, bundan hoşlanmadığını bildikleri için ayağa kalkmazlardı.")

h(336, "مَا ضَرَبَ رَسُولُ اللهِ", "Hz. Âişe", "Müslim rivayet etti (Müslim, 2328).",
  "Âişe (r.anhâ) şöyle dedi: Resûlullah (s.a.v.), Allah yolunda cihad etmesi dışında, eliyle hiçbir şeye asla vurmadı; ne bir hizmetçiye ne de bir kadına vurdu.")
h(337, "مَا رَأَيْتُ رَسُولَ اللهِ", "Hz. Âişe", "Benzerini Buhârî (6786) ve Müslim (2327) rivayet etti.",
  "Âişe (r.anhâ) şöyle dedi: Resûlullah'ın (s.a.v.) kendisine yapılan bir haksızlık için [kendi adına] öç aldığını asla görmedim; yeter ki Allah'ın haram kıldığı şeylerden biri çiğnenmesin. Allah'ın haramlarından biri çiğnendiğinde ise bu konuda insanların en çok öfkelenenlerinden olurdu. İki şey arasında serbest bırakıldığında, günah olmadıkça daima kolay olanını seçerdi.")
h(340, "مَا سُئِلَ", "Câbir b. Abdullah", "Müslim rivayet etti (Müslim, 2311).",
  "Câbir b. Abdullah (r.a.) şöyle dedi: Resûlullah'tan (s.a.v.) bir şey istenip de “Hayır” dediği asla olmadı.")
h(341, "كَانَ رَسُولُ اللهِ", "Abdullah b. Abbâs", "Buhârî (6) ve Müslim (2308) rivayet etti.",
  "İbn Abbâs (r.anhumâ) şöyle dedi: Resûlullah (s.a.v.) hayır konusunda insanların en cömerdiydi. En cömert olduğu zaman ise, ay bitinceye kadar Ramazan'dı. Cebrâil ona gelir, Kur'an'ı ona arz ederdi [karşılıklı okurlardı]. Cebrâil onunla buluştuğunda Resûlullah (s.a.v.) hayır konusunda salıverilmiş rüzgârdan daha cömert olurdu.")

h(346, "كَانَ النَّبِيُّ", "Ebû Saîd el-Hudrî", "Buhârî (3562) ve Müslim (2320) rivayet etti.",
  "Ebû Saîd el-Hudrî (r.a.) şöyle dedi: Peygamber (s.a.v.), perdesi ardındaki bir genç kızdan daha hayâlıydı. Bir şeyden hoşlanmadığında bunu yüzünden anlardık.")

h(357, "إِنْ كُنَّا", "Hz. Âişe", "Tirmizî, el-Câmi' (2471).",
  "Âişe (r.anhâ) şöyle dedi: Biz Muhammed'in ailesi, [kimi zaman] bir ay boyunca [yemek pişirmek için] ateş yakmadan kalırdık; [yiyeceğimiz] yalnız hurma ve sudan ibaretti.")
