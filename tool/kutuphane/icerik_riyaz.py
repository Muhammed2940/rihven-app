# Riyâzü's-Sâlihîn seçmeleri: bablar, ayetler, Rıhven tercümesi.
# Hadis numaraları Vikikaynak'taki baskı numaralandırmasıdır; Arapça metin build betiğinde eşleştirilir.

BABLAR = [
    dict(no=1, ad="İhlâs ve her işte niyeti hazır tutmak", ar="باب الإخلاص وإحضار النية في جميع الأعمال والأقوال البارزة والخفية",
         ayetler=[dict(sure=98, sureAd="Beyyine", ayet="5",
                       tr="Hâlbuki onlara ancak, dini yalnız O'na has kılarak ve hakka yönelerek Allah'a kulluk etmeleri, namazı kılmaları ve zekâtı vermeleri emredilmişti. İşte dosdoğru din budur.")],
         hadisler=[1, 3, 5, 7]),
    dict(no=2, ad="Tövbe", ar="باب التوبة",
         ayetler=[dict(sure=24, sureAd="Nûr", ayet="31", parca="وَتُوبُوٓا۟ إِلَى ٱللَّهِ جَمِيعًا أَيُّهَ ٱلْمُؤْمِنُونَ لَعَلَّكُمْ تُفْلِحُونَ",
                       tr="Ey mü'minler! Hep birlikte Allah'a tövbe edin ki kurtuluşa eresiniz.")],
         hadisler=[13, 14, 16, 17, 18]),
    dict(no=3, ad="Sabır", ar="باب الصبر",
         ayetler=[dict(sure=39, sureAd="Zümer", ayet="10", parca="إِنَّمَا يُوَفَّى ٱلصَّـٰبِرُونَ أَجْرَهُم بِغَيْرِ حِسَابٍ",
                       tr="Sabredenlere mükâfatları ancak hesapsız olarak ödenir.")],
         hadisler=[27, 31, 37, 45]),
    dict(no=4, ad="Doğruluk", ar="باب الصدق",
         ayetler=[dict(sure=9, sureAd="Tevbe", ayet="119",
                       tr="Ey îman edenler! Allah'tan sakının ve doğrularla beraber olun.")],
         hadisler=[54, 55, 57, 59]),
    dict(no=5, ad="Murâkabe (Allah'ın her an gördüğünü bilmek)", ar="باب المراقبة",
         ayetler=[dict(sure=26, sureAd="Şuarâ", ayet="218-219",
                       tr="O [Allah], [namaza] kalktığında seni görür; secde edenler arasında dönüp dolaşmanı da [görür].")],
         hadisler=[61, 64, 66, 67]),
    dict(no=6, ad="Takva", ar="باب التقوى",
         ayetler=[dict(sure=3, sureAd="Âl-i İmrân", ayet="102",
                       tr="Ey îman edenler! Allah'tan, O'na yaraşır şekilde sakının ve ancak Müslümanlar olarak can verin.")],
         hadisler=[70, 71, 72, 73]),
    dict(no=7, ad="Yakîn ve tevekkül", ar="باب اليقين والتوكل",
         ayetler=[dict(sure=65, sureAd="Talâk", ayet="3", parca="وَمَن يَتَوَكَّلْ عَلَى ٱللَّهِ فَهُوَ حَسْبُهُۥٓ",
                       tr="Kim Allah'a tevekkül ederse, O ona yeter.")],
         hadisler=[75, 76, 77, 79]),
    dict(no=39, ad="Komşu hakkı ve komşuya iyilik", ar="باب حق الجار والوصية به",
         ayetler=[dict(sure=4, sureAd="Nisâ", ayet="36",
                       tr="Allah'a kulluk edin ve O'na hiçbir şeyi ortak koşmayın. Anne babaya, akrabaya, yetimlere, yoksullara, yakın komşuya, uzak komşuya, yanınızdaki arkadaşa, yolda kalmışa ve elinizin altındakilere iyilik edin. Şüphesiz Allah, kendini beğenip övünen kimseyi sevmez.")],
         hadisler=[303, 305, 306, 308, 310]),
    dict(no=40, ad="Anne babaya iyilik ve akrabayı gözetmek", ar="باب بر الوالدين وصلة الأرحام",
         ayetler=[dict(sure=17, sureAd="İsrâ", ayet="23",
                       tr="Rabbin, kendisinden başkasına kulluk etmemenizi ve anne babaya iyilik etmenizi kesin olarak emretti. Onlardan biri ya da ikisi senin yanında yaşlılığa ulaşırsa onlara “öf” bile deme, onları azarlama; onlara güzel ve saygılı söz söyle.")],
         hadisler=[312, 316, 317, 319, 325]),
    dict(no=73, ad="Güzel ahlak", ar="باب حسن الخلق",
         ayetler=[dict(sure=68, sureAd="Kalem", ayet="4",
                       tr="Şüphesiz sen yüce bir ahlak üzeresin.")],
         hadisler=[621, 622, 624, 625, 626, 628]),
    dict(no=233, ad="Haccın farz oluşu ve fazileti (Kitâbü'l-Hac)", ar="باب وجوب الحج وفضله",
         ayetler=[dict(sure=3, sureAd="Âl-i İmrân", ayet="97", parca="وَلِلَّهِ عَلَى ٱلنَّاسِ حِجُّ ٱلْبَيْتِ مَنِ ٱسْتَطَاعَ إِلَيْهِ سَبِيلًا ۚ وَمَن كَفَرَ فَإِنَّ ٱللَّهَ غَنِىٌّ عَنِ ٱلْعَـٰلَمِينَ",
                       tr="Ona bir yol bulabilenlerin [gücü yetenlerin] o Evi haccetmesi, Allah'ın insanlar üzerindeki bir hakkıdır. Kim inkâr ederse bilsin ki Allah âlemlerden müstağnidir.")],
         hadisler=[1273, 1274, 1275, 1276, 1277, 1278]),
]

H = {}

def h(no, ravi, kaynak, tr, aciklama=""):
    H[no] = dict(ravi=ravi, kaynak=kaynak, tr=tr, aciklama=aciklama)

h(1, "Hz. Ömer b. Hattâb", "Müttefekun aleyh (Buhârî, 1; Müslim, 1907).",
  "Mü'minlerin emîri Ebû Hafs Ömer b. Hattâb b. Nüfeyl b. Abdiluzzâ b. Riyâh b. Kurt b. Rezâh b. Adî b. Lüey b. Gâlib el-Kureşî el-Adevî (r.a.) şöyle dedi: Resûlullah'ı (s.a.v.) şöyle buyururken işittim: “Ameller ancak niyetlere göredir. Herkese ancak niyet ettiği şey vardır. Kimin hicreti Allah'a ve Resûlü'ne ise, onun hicreti Allah'a ve Resûlü'nedir. Kimin hicreti de elde edeceği bir dünyalık ya da evleneceği bir kadın için ise, onun hicreti de hicret ettiği şeyedir.”")
h(3, "Hz. Âişe", "Müttefekun aleyh. Hz. Âişe rivayeti: Müslim, 1864 [aynı söz İbn Abbâs'tan: Buhârî, 2783].",
  "Âişe (r.anhâ) şöyle dedi: Peygamber (s.a.v.) buyurdu ki: “Fetihten sonra hicret yoktur; fakat cihad ve niyet vardır. [Cihada] çıkmanız istendiğinde hemen çıkın.”",
  "Nevevî'nin açıklamasıyla: Mekke artık İslâm yurdu olduğu için oradan hicret gerekmez; ama hayırlı niyet ve Allah yolunda çaba devam eder.")
h(5, "Ma'n b. Yezîd", "Buhârî rivayet etti (Buhârî, 1422).",
  "Ebû Yezîd Ma'n b. Yezîd b. Ahnes (r.anhum) –kendisi, babası ve dedesi sahâbîdir– şöyle dedi: Babam Yezîd sadaka olarak vermek üzere birkaç dinar çıkarmış ve onları mescitte bir adamın yanına bırakmıştı. Ben gelip onları aldım ve babama getirdim. Babam: “Vallahi ben seni kastetmemiştim” dedi. Bunun üzerine onunla Resûlullah'ın (s.a.v.) huzurunda davalaştım. Resûlullah (s.a.v.) buyurdu ki: “Ey Yezîd! Niyet ettiğin [sevap] senindir. Ey Ma'n! Aldığın da senindir.”")
h(7, "Ebû Hüreyre", "Müslim rivayet etti (Müslim, 2564).",
  "Ebû Hüreyre Abdurrahman b. Sahr (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Allah sizin bedenlerinize ve suretlerinize bakmaz; fakat kalplerinize ve amellerinize bakar.”")

h(13, "Ebû Hüreyre", "Buhârî rivayet etti (Buhârî, 6307).",
  "Ebû Hüreyre (r.a.) şöyle dedi: Resûlullah'ı (s.a.v.) şöyle buyururken işittim: “Vallahi ben günde yetmiş defadan fazla Allah'tan bağışlanma diler ve O'na tövbe ederim.”")
h(14, "Eğar b. Yesâr el-Müzenî", "Müslim rivayet etti (Müslim, 2702).",
  "Eğar b. Yesâr el-Müzenî (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Ey insanlar! Allah'a tövbe edin ve O'ndan bağışlanma dileyin. Çünkü ben günde yüz defa tövbe ederim.”")
h(16, "Ebû Mûsâ el-Eş'arî", "Müslim rivayet etti (Müslim, 2759).",
  "Ebû Mûsâ Abdullah b. Kays el-Eş'arî'den (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Yüce Allah, gündüz günah işleyen tövbe etsin diye gece elini açar; gece günah işleyen tövbe etsin diye de gündüz elini açar. Bu, güneş batıdan doğuncaya kadar [böyle devam eder].”")
h(17, "Ebû Hüreyre", "Müslim rivayet etti (Müslim, 2703).",
  "Ebû Hüreyre (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Kim güneş batıdan doğmadan önce tövbe ederse, Allah onun tövbesini kabul eder.”")
h(18, "Abdullah b. Ömer", "Tirmizî rivayet etti, “hasen” dedi (Tirmizî, 3537).",
  "Ebû Abdurrahman Abdullah b. Ömer b. Hattâb'dan (r.anhumâ) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Aziz ve celil olan Allah, kulun tövbesini can boğaza gelmedikçe kabul eder.”")

h(27, "Suheyb b. Sinân", "Müslim rivayet etti (Müslim, 2999).",
  "Ebû Yahyâ Suheyb b. Sinân (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Mü'minin hâli ne şaşılacak [güzel] bir şeydir! Onun her işi kendisi için hayırlıdır. Bu, mü'minden başka kimseye nasip olmaz: Kendisine bir sevinç ulaşırsa şükreder, bu onun için hayır olur. Başına bir sıkıntı gelirse sabreder, bu da onun için hayır olur.”")
h(31, "Enes b. Mâlik", "Müttefekun aleyh (Buhârî, 1283; Müslim, 926).",
  "Enes (r.a.) şöyle dedi: Peygamber (s.a.v.) bir kabrin başında ağlayan bir kadının yanından geçti ve: “Allah'tan kork ve sabret” buyurdu. Kadın: “Benden uzak dur! Benim başıma gelen musibet senin başına gelmedi” dedi; onu tanımamıştı. Kendisine: “O, Peygamber'di (s.a.v.)” denildi. Bunun üzerine Peygamber'in (s.a.v.) kapısına geldi; yanında kapıcılar bulamadı. “Seni tanıyamadım” dedi. Peygamber (s.a.v.) şöyle buyurdu: “Sabır, ancak [musibetin] ilk çarptığı andadır.”")
h(37, "Ebû Saîd el-Hudrî ve Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 5641-5642; Müslim, 2573).",
  "Ebû Saîd ile Ebû Hüreyre'den (r.anhumâ) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Müslümana isabet eden yorgunluk, hastalık, kaygı, hüzün, eziyet ve gamdan –ayağına batan dikene varıncaya kadar– hiçbir şey yoktur ki, Allah onunla onun günahlarından bir kısmını bağışlamasın.” [Nevevî:] Vasab, hastalık demektir.")
h(45, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 6114; Müslim, 2609).",
  "Ebû Hüreyre'den (r.a.) rivayet edildiğine göre Resûlullah (s.a.v.) şöyle buyurdu: “Güçlü kimse, güreşte rakibini yenen değildir. Güçlü kimse, ancak öfke anında kendine hâkim olandır.”")

h(54, "Abdullah b. Mes'ûd", "Müttefekun aleyh (Buhârî, 6094; Müslim, 2607).",
  "İbn Mes'ûd'dan (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Doğruluk iyiliğe, iyilik de cennete götürür. Kişi doğru söyleye söyleye Allah katında ‘sıddîk’ [çok doğru sözlü] diye yazılır. Yalan ise kötülüğe, kötülük de cehenneme götürür. Kişi yalan söyleye söyleye Allah katında ‘kezzâb’ [çok yalancı] diye yazılır.”")
h(55, "Hz. Hasan b. Ali", "Tirmizî rivayet etti, “hasen sahih” dedi (Tirmizî, 2518).",
  "Ebû Muhammed Hasan b. Ali b. Ebî Tâlib (r.anhumâ) şöyle dedi: Resûlullah'tan (s.a.v.) şunu ezberledim: “Seni şüpheye düşüreni bırak, şüpheye düşürmeyene bak. Çünkü doğruluk gönül huzurudur, yalan ise kuşkudur.”")
h(57, "Sehl b. Huneyf", "Müslim rivayet etti (Müslim, 1909).",
  "Ebû Sâbit –Ebû Saîd ve Ebu'l-Velîd de denilmiştir– Sehl b. Huneyf'ten (r.a.) –ki Bedir'e katılmıştır– rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Kim yüce Allah'tan samimiyetle şehitlik isterse, yatağında ölse bile Allah onu şehitlerin derecelerine ulaştırır.”")
h(59, "Hakîm b. Hizâm", "Müttefekun aleyh (Buhârî, 2079; Müslim, 1532).",
  "Ebû Hâlid Hakîm b. Hizâm (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Alışveriş yapan iki taraf, birbirinden ayrılmadıkça [akdi bozup bozmamakta] serbesttir. Eğer doğru söyler ve [malın kusurunu] açıklarlarsa alışverişleri kendilerine bereketli kılınır. Eğer gizler ve yalan söylerlerse alışverişlerinin bereketi yok edilir.”")

h(61, "Ebû Zer ve Muâz b. Cebel", "Tirmizî rivayet etti, “hasen” dedi (Tirmizî, 1987).",
  "Ebû Zer Cündüb b. Cünâde ile Ebû Abdurrahman Muâz b. Cebel'den (r.anhumâ) rivayet edildiğine göre Resûlullah (s.a.v.) şöyle buyurdu: “Nerede olursan ol Allah'tan sakın. Kötülüğün ardından bir iyilik yap ki onu silsin. İnsanlara güzel ahlakla davran.”")
h(64, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 5223; Müslim, 2761).",
  "Ebû Hüreyre'den (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Yüce Allah gayret eder [kıskanır]. Allah'ın gayreti, kişinin Allah'ın kendisine haram kıldığı şeyi işlemesi [sebebiyle]dir.”")
h(66, "Şeddâd b. Evs", "Tirmizî rivayet etti, “hasen” dedi (Tirmizî, 2459).",
  "Ebû Ya'lâ Şeddâd b. Evs'ten (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Akıllı kimse, nefsini hesaba çeken ve ölümden sonrası için çalışandır. Âciz kimse ise, nefsini arzularının peşine takan, sonra da Allah'tan [boş] umutlar besleyendir.”")
h(67, "Ebû Hüreyre", "Hasen bir hadistir; Tirmizî ve başkaları rivayet etti (Tirmizî, 2317).",
  "Ebû Hüreyre (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Kişinin kendisini ilgilendirmeyen şeyi bırakması, Müslümanlığının güzelliğindendir.”")

h(70, "Ebû Saîd el-Hudrî", "Müslim rivayet etti (Müslim, 2742).",
  "Ebû Saîd el-Hudrî'den (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Dünya tatlı ve yeşildir [göz alıcıdır]. Allah sizi orada halifeler kılacak ve nasıl davranacağınıza bakacaktır. Öyleyse dünyadan sakının, kadınlar [konusundaki fitneden] de sakının. Çünkü İsrâiloğulları'nın ilk fitnesi kadınlar hakkında olmuştu.”")
h(71, "Abdullah b. Mes'ûd", "Müslim rivayet etti (Müslim, 2721).",
  "İbn Mes'ûd'dan (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle dua ederdi: “Allah'ım! Senden hidayet, takva, iffet ve zenginlik [kimseye muhtaç olmamayı] isterim.”")
h(72, "Adî b. Hâtim et-Tâî", "Müslim rivayet etti (Müslim, 1651).",
  "Ebû Tarîf Adî b. Hâtim et-Tâî (r.a.) şöyle dedi: Resûlullah'ı (s.a.v.) şöyle buyururken işittim: “Kim bir şeye yemin eder, sonra Allah'a karşı takvaya daha uygun olanını görürse, takvaya uygun olanı yapsın.”",
  "Âlimlere göre böyle bir durumda kişi daha hayırlı olanı yapar ve bozduğu yemin için kefaret öder.")
h(73, "Ebû Ümâme el-Bâhilî", "Tirmizî, Kitâbü's-Salât'ın sonunda rivayet etti, “hasen sahih” dedi (Tirmizî, 616).",
  "Ebû Ümâme Sudey b. Aclân el-Bâhilî (r.a.) şöyle dedi: Resûlullah'ı (s.a.v.) Veda Haccı'nda hutbe verirken işittim. Şöyle buyurdu: “Allah'tan sakının, beş vakit namazınızı kılın, [Ramazan] ayınızın orucunu tutun, mallarınızın zekâtını verin, yöneticilerinize itaat edin; Rabbinizin cennetine girersiniz.”")

h(75, "Abdullah b. Abbâs", "Müttefekun aleyh; bu lafız Müslim'indir, Buhârî kısaltarak rivayet etti (Müslim, 2717; Buhârî, 7383).",
  "Yine İbn Abbâs'tan (r.anhumâ) rivayet edildiğine göre Resûlullah (s.a.v.) şöyle dua ederdi: “Allah'ım! Sana teslim oldum, sana îman ettim, sana tevekkül ettim, sana yöneldim ve senin [yardımınla] mücadele ettim. Allah'ım! Beni saptırmandan senin izzetine sığınırım; senden başka ilâh yoktur. Sen ölmeyen diri olansın; cinler ve insanlar ise ölürler.”")
h(76, "Abdullah b. Abbâs", "Buhârî rivayet etti (Buhârî, 4563).",
  "Yine İbn Abbâs (r.anhumâ) şöyle dedi: “Hasbünallahu ve ni'me'l-vekîl [Allah bize yeter, O ne güzel vekildir]” sözünü İbrâhim (a.s.) ateşe atıldığında söyledi. Muhammed (s.a.v.) de, ‘İnsanlar size karşı toplandılar, onlardan korkun’ dendiğinde söyledi; bu onların îmanını artırdı ve ‘Allah bize yeter, O ne güzel vekildir’ dediler [Âl-i İmrân 173].")
h(77, "Ebû Hüreyre", "Müslim rivayet etti (Müslim, 2840).",
  "Ebû Hüreyre'den (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Cennete, kalpleri kuşların kalpleri gibi olan topluluklar girecektir.”",
  "Nevevî bunun iki anlamını nakleder: Kuşlar gibi Allah'a tevekkül edenler, ya da kalpleri yumuşak ve ince olanlar.")
h(79, "Hz. Ömer b. Hattâb", "Tirmizî rivayet etti, “hasen” dedi (Tirmizî, 2344).",
  "Ömer (r.a.) şöyle dedi: Resûlullah'ı (s.a.v.) şöyle buyururken işittim: “Eğer siz Allah'a hakkıyla tevekkül etseydiniz, kuşları rızıklandırdığı gibi sizi de rızıklandırırdı: Sabah aç çıkarlar, akşam tok dönerler.”",
  "Tevekkül, sebeplere sarılıp sonucu Allah'a bırakmaktır; kuşlar da rızık için yuvalarından çıkıp çaba gösterir.")

h(303, "Abdullah b. Ömer ve Hz. Âişe", "Müttefekun aleyh (Buhârî, 6014-6015; Müslim, 2624-2625).",
  "İbn Ömer ile Âişe (r.anhum) şöyle dediler: Resûlullah (s.a.v.) buyurdu ki: “Cebrâil bana komşu hakkında o kadar çok tavsiyede bulundu ki, onu [komşuyu] mirasçı kılacak sandım.”")
h(305, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 6016); Müslim'in rivayeti: Müslim, 46.",
  "Ebû Hüreyre'den (r.a.) rivayet edildiğine göre Peygamber (s.a.v.): “Vallahi îman etmiş olmaz! Vallahi îman etmiş olmaz! Vallahi îman etmiş olmaz!” buyurdu. “Kim, ey Allah'ın Resûlü?” denildi. “Komşusu kötülüklerinden emin olmayan kimse” buyurdu. Müslim'in bir rivayetinde ise: “Komşusu kötülüklerinden emin olmayan kimse cennete giremez.”")
h(306, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 2566, 6017).",
  "Yine Ebû Hüreyre (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Ey Müslüman kadınlar! Hiçbir komşu kadın, komşusuna [vereceği hediyeyi] bir koyun paçası bile olsa küçük görmesin.”")
h(308, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 6018; Müslim, 47).",
  "Yine Ebû Hüreyre'den (r.a.) rivayet edildiğine göre Resûlullah (s.a.v.) şöyle buyurdu: “Allah'a ve âhiret gününe îman eden komşusuna eziyet etmesin. Allah'a ve âhiret gününe îman eden misafirine ikram etsin. Allah'a ve âhiret gününe îman eden ya hayır söylesin ya da sussun.”")
h(310, "Hz. Âişe", "Buhârî rivayet etti (Buhârî, 2259, 6020).",
  "Âişe (r.anhâ) şöyle dedi: “Ey Allah'ın Resûlü! İki komşum var; hangisine hediye vereyim?” dedim. “Kapısı sana daha yakın olana” buyurdu.")

h(312, "Abdullah b. Mes'ûd", "Müttefekun aleyh (Buhârî, 527, 5970; Müslim, 85).",
  "Ebû Abdurrahman Abdullah b. Mes'ûd (r.a.) şöyle dedi: Peygamber'e (s.a.v.): “Hangi amel yüce Allah'a daha sevimlidir?” diye sordum. “Vaktinde kılınan namaz” buyurdu. “Sonra hangisi?” dedim. “Anne babaya iyilik” buyurdu. “Sonra hangisi?” dedim. “Allah yolunda cihad” buyurdu.")
h(316, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 5971; Müslim, 2548).",
  "Yine Ebû Hüreyre (r.a.) şöyle dedi: Bir adam Resûlullah'a (s.a.v.) gelip: “Ey Allah'ın Resûlü! İyi davranmama insanlardan en çok kim lâyıktır?” dedi. “Annen” buyurdu. “Sonra kim?” dedi. “Annen” buyurdu. “Sonra kim?” dedi. “Annen” buyurdu. “Sonra kim?” dedi. “Baban” buyurdu. Bir rivayette ise: “Ey Allah'ın Resûlü! İyi davranılmaya en çok kim lâyıktır?” dedi. “Annen, sonra annen, sonra annen, sonra baban, sonra sana en yakın olan, sonra en yakın olan” buyurdu.")
h(317, "Ebû Hüreyre", "Müslim rivayet etti (Müslim, 2551).",
  "Yine Ebû Hüreyre'den (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Burnu yere sürtülsün, sonra burnu yere sürtülsün, sonra burnu yere sürtülsün o kimsenin ki, anne babasından birinin ya da ikisinin yaşlılığına yetişti de [onlara iyilik ederek] cennete giremedi.”")
h(319, "Enes b. Mâlik", "Müttefekun aleyh (Buhârî, 5986; Müslim, 2557).",
  "Enes'ten (r.a.) rivayet edildiğine göre Resûlullah (s.a.v.) şöyle buyurdu: “Kim rızkının genişletilmesini ve ömrünün uzatılmasını isterse, akrabalık bağını gözetsin.”")
h(325, "Esmâ bint Ebî Bekir", "Müttefekun aleyh (Buhârî, 2620, 5979; Müslim, 1003).",
  "Ebû Bekir es-Sıddîk'ın kızı Esmâ (r.anhumâ) şöyle dedi: Resûlullah (s.a.v.) zamanında, müşrik olan annem yanıma geldi. Resûlullah'a (s.a.v.) danışıp: “Annem [benden iyilik] umarak yanıma geldi; anneme iyilik edeyim mi?” dedim. “Evet, annene iyilik et” buyurdu.")

h(621, "Enes b. Mâlik", "Müttefekun aleyh (Buhârî, 6203; Müslim, 2310).",
  "Enes (r.a.) şöyle dedi: Resûlullah (s.a.v.) ahlak bakımından insanların en güzeliydi.")
h(622, "Enes b. Mâlik", "Müttefekun aleyh (Buhârî, 3561; Müslim, 2309, 2330).",
  "Yine Enes (r.a.) şöyle dedi: Resûlullah'ın (s.a.v.) avucundan daha yumuşak ne bir atlas ne de bir ipek tuttum. Resûlullah'ın (s.a.v.) kokusundan daha güzel bir koku asla koklamadım. Resûlullah'a (s.a.v.) on yıl hizmet ettim; bana bir kez bile “Öf!” demedi. Yaptığım bir şey için “Bunu niçin yaptın?”, yapmadığım bir şey için de “Şunu yapsaydın ya!” demedi.")
h(624, "Nevvâs b. Sem'ân", "Müslim rivayet etti (Müslim, 2553).",
  "Nevvâs b. Sem'ân (r.a.) şöyle dedi: Resûlullah'a (s.a.v.) iyiliği ve günahı sordum. Buyurdu ki: “İyilik güzel ahlaktır. Günah ise içinde rahatsızlık veren ve insanların öğrenmesinden hoşlanmadığın şeydir.”")
h(625, "Abdullah b. Amr b. Âs", "Müttefekun aleyh (Buhârî, 3559, 6035; Müslim, 2321).",
  "Abdullah b. Amr b. Âs (r.anhumâ) şöyle dedi: Resûlullah (s.a.v.) ne kötü sözlüydü ne de kötü söz söylemeye yeltenirdi. Şöyle buyururdu: “Ahlakı en güzel olanlarınız, sizin en hayırlılarınızdandır.”")
h(626, "Ebu'd-Derdâ", "Tirmizî rivayet etti, “hasen sahih” dedi (Tirmizî, 2002; Ebû Dâvûd, 4799).",
  "Ebu'd-Derdâ'dan (r.a.) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Kıyamet günü mü'minin terazisinde güzel ahlaktan daha ağır gelecek hiçbir şey yoktur. Allah, kötü ve çirkin sözlü kimseye buğzeder.”")
h(628, "Ebû Hüreyre", "Tirmizî rivayet etti, “hasen sahih” dedi (Tirmizî, 1162).",
  "Yine Ebû Hüreyre (r.a.) şöyle dedi: Resûlullah (s.a.v.) buyurdu ki: “Mü'minlerin îmanca en olgunu, ahlakça en güzel olanıdır. Sizin en hayırlılarınız da hanımlarına karşı en hayırlı olanlarınızdır.”")

h(1273, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 26, 1519; Müslim, 83).",
  "Yine Ebû Hüreyre (r.a.) şöyle dedi: Peygamber'e (s.a.v.): “Hangi amel daha faziletlidir?” diye soruldu. “Allah'a ve Resûlü'ne îman” buyurdu. “Sonra hangisi?” denildi. “Allah yolunda cihad” buyurdu. “Sonra hangisi?” denildi. “Mebrûr hac” buyurdu. [Nevevî:] Mebrûr, sahibinin içinde hiçbir günah işlemediği hactır.")
h(1274, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 1521; Müslim, 1350).",
  "Yine Ebû Hüreyre (r.a.) şöyle dedi: Resûlullah'ı (s.a.v.) şöyle buyururken işittim: “Kim hacceder de [ihramlıyken] cinsel ilişkiden ve çirkin sözden uzak durur, günaha da dalmazsa, annesinden doğduğu günkü gibi [günahsız olarak] döner.”")
h(1275, "Ebû Hüreyre", "Müttefekun aleyh (Buhârî, 1773; Müslim, 1349).",
  "Yine Ebû Hüreyre'den (r.a.) rivayet edildiğine göre Resûlullah (s.a.v.) şöyle buyurdu: “Bir umre, diğer umreye kadar [aradaki günahlara] kefarettir. Mebrûr haccın karşılığı ise ancak cennettir.”")
h(1276, "Hz. Âişe", "Buhârî rivayet etti (Buhârî, 1520).",
  "Âişe (r.anhâ) şöyle dedi: “Ey Allah'ın Resûlü! Cihadı amellerin en faziletlisi olarak görüyoruz; biz de cihad etmeyelim mi?” dedim. Buyurdu ki: “Sizin [kadınlar] için cihadın en faziletlisi mebrûr bir hactır.”")
h(1277, "Hz. Âişe", "Müslim rivayet etti (Müslim, 1348).",
  "Yine Âişe'den (r.anhâ) rivayet edildiğine göre Resûlullah (s.a.v.) şöyle buyurdu: “Allah'ın kulları cehennemden azat ettiği, Arefe gününden daha çok [azat ettiği] bir gün yoktur.”")
h(1278, "Abdullah b. Abbâs", "Müttefekun aleyh (Buhârî, 1782, 1863).",
  "İbn Abbâs'tan (r.anhumâ) rivayet edildiğine göre Peygamber (s.a.v.) şöyle buyurdu: “Ramazan'da yapılan umre bir hacca –ya da benimle yapılan bir hacca– denktir.”",
  "Âlimler bunun sevapta denklik olduğunu, Ramazan umresinin farz olan haccın yerini tutmadığını belirtmişlerdir.")
