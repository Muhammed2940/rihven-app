"""Kütüphane JSON'larını üretir: assets/kutuphane/*.json

Arapça metinler sunnah.com kaynaklı açık veri setlerinden programla alınır (elle yazılmaz);
Türkçe tercüme, ravi, kaynak ve açıklamalar icerik_kirk.py, icerik_riyaz.py, icerik_semail.py içindedir.
Ham veri setleri depoya konmaz: ilk çalıştırmada indirilip sistem geçici klasöründe önbelleğe alınır.

Kullanım (proje kökünde):  python -I tool/kutuphane/build_kutuphane.py [--dump]
  --dump: üretilen Arapça metinleri ekrana basar (göz kontrolü için).
"""
import json
import os
import re
import sys
import tempfile
import urllib.request

sys.stdout.reconfigure(encoding="utf-8")
BURASI = os.path.dirname(os.path.abspath(__file__))
KOK = os.path.normpath(os.path.join(BURASI, "..", ".."))
OUT = os.path.join(KOK, "assets", "kutuphane")
QURAN_DOSYA = os.path.join(KOK, "assets", "quran", "quran-uthmani.txt")
ONBELLEK = os.path.join(tempfile.gettempdir(), "rihven_kutuphane_kaynak")
DUMP = "--dump" in sys.argv[1:]
sys.path.insert(0, BURASI)
import icerik_kirk  # noqa: E402
import icerik_riyaz  # noqa: E402
import icerik_semail  # noqa: E402

KAYNAKLAR = {
    # Nevevî, el-Erbaûn (Arapça, tahrîc dahil)
    "ara-nawawi.json": "https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/ara-nawawi.json",
    # Riyâzü's-Sâlihîn ve Şemâil (sunnah.com metni)
    "riyad_assalihin.json": "https://raw.githubusercontent.com/AhmedBaset/hadith-json/main/db/by_book/other_books/riyad_assalihin.json",
    "shamail_muhammadiyah.json": "https://raw.githubusercontent.com/AhmedBaset/hadith-json/main/db/by_book/other_books/shamail_muhammadiyah.json",
}


def kaynak(ad):
    """Ham veri setini önbellekten okur; yoksa indirir."""
    os.makedirs(ONBELLEK, exist_ok=True)
    yol = os.path.join(ONBELLEK, ad)
    if not os.path.exists(yol):
        print("indiriliyor:", KAYNAKLAR[ad])
        istek = urllib.request.Request(KAYNAKLAR[ad], headers={"User-Agent": "kutuphane-build"})
        with urllib.request.urlopen(istek, timeout=120) as r:
            veri = r.read()
        json.loads(veri.decode("utf8"))  # bozuk indirme önbelleğe girmesin
        with open(yol, "wb") as f:
            f.write(veri)
    with open(yol, encoding="utf8") as f:
        return json.load(f)


GORUNMEZ = re.compile(r"[\u200b-\u200f\u202a-\u202e\u2066-\u2069]")


def temizle(t):
    t = GORUNMEZ.sub("", t)
    t = t.replace("“", '"').replace("”", '"')
    if t.count('"') % 2 == 0:
        parca = t.split('"')
        t = "".join(p + ("«" if i % 2 == 0 else "»") if i < len(parca) - 1 else p for i, p in enumerate(parca))
        t = re.sub(r"«\s+", "«", t)
        t = re.sub(r"\s+»", "»", t)
    else:
        t = t.replace('"', "")
    t = t.replace("صلى الله عليه و سلم", "صلى الله عليه وسلم")
    t = re.sub(r"\s+([.،,:؛!؟?])", r"\1", t)
    t = re.sub(r"([.،,:؛])(?=[^\s.،,:؛)\]])", r"\1 ", t)
    t = re.sub(r"\s+", " ", t).strip()
    t = re.sub(r"\.{2,}$", ".", t)
    t = re.sub(r"([؟?!»])\.$", r"\1", t)
    t = t.replace("::", ":")
    return t


# ---------------- Kırk Hadis ----------------
n40 = {h["hadithnumber"]: h["text"] for h in kaynak("ara-nawawi.json")["hadiths"]}


def kirk_ar(no):
    t = GORUNMEZ.sub("", n40[no])
    t = re.sub(r"\s*<br>.*$", "", t, flags=re.S)
    t = re.sub(r"\s*\[رقم:[^\]]*\]", "", t)
    t = re.sub(r"\s*\[راجع رقم:[^\]]*\]", "", t)
    t = re.sub(r"\s*\[\d+/\d+\]", "", t)
    t = re.sub(r"\s*\[في\s*\"?السنن\"?[^\]]*\]", "", t)
    t = t.replace("[ يشهد أن لا إله إلا الله، وأني رسول الله]", "")
    t = re.sub(r"\[\s*32 سورة السجدة[^\]]*\]", "", t)
    if no == 5:
        t = re.sub(r"\s*\[رَوَاهُ الْبُخَارِيُّ\]\s*،\s*\[وَمُسْلِمٌ\]\s*", ". ", t)
        assert "رَوَاهُ" not in t
    elif no == 19:
        t = t.replace("رَوَاهُ التِّرْمِذِيُّ وَقَالَ: حَدِيثٌ حَسَنٌ صَحِيحٌ. ", "")
    elif no == 27:
        t = t.replace(" رَوَاهُ مُسْلِمٌ [رَوَاهُ مُسْلِمٌ].", ".")
        t = t.split(" حَدِيثٌ حَسَنٌ، رَوَيْنَاهُ")[0]
    else:
        isaret = [" [رَوَاهُ", " رَوَاهُ ", " رَوَاهُ إِمَامَا", " حَدِيثٌ حَسَنٌ", " حديث حسن", " [رَوَاهُ أَبُو"]
        konum = [t.find(i) for i in isaret if t.find(i) > 0]
        if konum:
            t = t[: min(konum)]
    t = temizle(t)
    if not t.endswith((".", "؟", "!", "?")):
        t += "."
    return t


kirk_hadisler = []
for no in range(1, 43):
    c = icerik_kirk.K[no]
    kirk_hadisler.append(dict(no=no, baslik=c["baslik"], ar=kirk_ar(no), tr=c["tr"], ravi=c["ravi"],
                              kaynak=c["kaynak"], aciklama=c["aciklama"]))

# ---------------- Riyâz ----------------


def _riyaz_no(h):
    # sunnah.com veri kümesinde giriş babları chapterId 0; basılı hadis numarasına çevrilir.
    return h["idInBook"] - 1217 if h["chapterId"] == 0 else h["idInBook"] + 679


R = {str(_riyaz_no(h)): h["arabic"] for h in kaynak("riyad_assalihin.json")["hadiths"]}
SIRA = re.compile(r"^(?:وأما الأحاديث\s*)?(?:ف?الأول|الثاني|الثانى|الثالث|الرابع|الخامس|السادس|السابع|الثامن|التاسع)\s*:?\s*")
DUZELT = {
    54: [("رضي الله عن النبي", "رضي الله عنه عن النبي")],
    72: [("أبي ظريف", "أبي طريف")],
    336: [],
    1278: [("تعدل عمرة أو حجة معي", "تعدل حجة أو حجة معي")],
    37: [("'و الوصب ': المرض", "والوصب: المرض")],
}


SONRA = {
    37: [("خطاياه» والوصب", "خطاياه». والوصب")],
    1273: [("حج مبرور» «المبرور» هو", "حج مبرور». «المبرور» هو")],
    316: [("أبوك» وفي رواية", "أبوك». وفي رواية")],
}


def riyaz_ar(no):
    idx = no - 1 if 621 <= no <= 631 else no  # sunnah.com veri kümesi bu babda bir kaymış (Vikikaynak ile eşleştirildi)
    t = GORUNMEZ.sub("", R[str(idx)]).replace("\n", " ")
    t = t.replace("\u200d", "").replace("‍", "")
    t = t.replace("بمصيبتي ( ولم", "بمصيبتي، ولم")
    for a, b in DUZELT.get(no, []):
        assert a in t, (no, a)
        t = t.replace(a, b)
    t = re.sub(r"\s*\(\([^)]*\)\)\s*\.?", " ", t)
    t = re.sub(r"\s*\(\(.*$", "", t)
    t = SIRA.sub("", t.strip())
    t = temizle(t)
    t = t.rstrip(":").strip()
    for a, b in SONRA.get(no, []):
        assert a in t, (no, a)
        t = t.replace(a, b)
    if not t.endswith((".", "؟", "!", "?")):
        t += "."
    return t


def ayet_ar(sure, ayet, parca=None):
    if "-" in ayet:
        a, b = map(int, ayet.split("-"))
        return " ۝ ".join(QURAN[(sure, i)] for i in range(a, b + 1))
    v = QURAN[(sure, int(ayet))].lstrip("۞ ").strip()
    if parca:
        # Elle yazılan parçanın harf iskeletini ayette bul; ayetin kendi (Rıhven Kur'an) metnini döndür.
        harf = re.compile(r"[\u0621-\u063A\u0641-\u064A\u0671]")
        iskelet = [(i, ch) for i, ch in enumerate(v) if harf.match(ch)]
        hedef = "".join(ch for ch in parca if harf.match(ch))
        dizi = "".join(ch for _, ch in iskelet)
        k = dizi.find(hedef)
        assert k >= 0, (sure, ayet)
        bas, son = iskelet[k][0], iskelet[k + len(hedef) - 1][0]
        while son + 1 < len(v) and not harf.match(v[son + 1]) and v[son + 1] not in " ۚۖۗۛ":
            son += 1
        return v[bas : son + 1]
    return v


QURAN = {}
for line in open(QURAN_DOSYA, encoding="utf8"):
    p = line.rstrip("\n").split("|", 2)
    if len(p) == 3:
        QURAN[(int(p[0]), int(p[1]))] = p[2]

riyaz_bablar = []
for b in icerik_riyaz.BABLAR:
    hs = []
    for no in b["hadisler"]:
        c = icerik_riyaz.H[no]
        hs.append(dict(no=no, ar=riyaz_ar(no), tr=c["tr"], ravi=c["ravi"], kaynak=c["kaynak"], aciklama=c["aciklama"]))
    ay = [dict(sure=a["sure"], sureAd=a["sureAd"], ayet=a["ayet"], ar=ayet_ar(a["sure"], a["ayet"], a.get("parca")),
               tr=a["tr"]) for a in b["ayetler"]]
    riyaz_bablar.append(dict(no=b["no"], ad=b["ad"], arapcaAd=b["ar"], ayetler=ay, hadisler=hs))

# ---------------- Şemâil ----------------
S = kaynak("shamail_muhammadiyah.json")
SH = {h["idInBook"]: h for h in S["hadiths"]}
SC = {str(c["id"]): c for c in S["chapters"]}


def semail_ar(idx, bas, son):
    t = GORUNMEZ.sub("", SH[idx]["arabic"]).replace("\n", " ")
    harf = re.compile(r"[\u0621-\u063A\u0641-\u064A\u0671]")
    iskelet = [(i, ch) for i, ch in enumerate(t) if harf.match(ch)]
    dizi = "".join(ch for _, ch in iskelet)
    k = dizi.find("".join(ch for ch in bas if harf.match(ch)))
    assert k >= 0, (idx, bas)
    t = t[iskelet[k][0]:]
    if son:
        t = re.split(r"\.\s*ح[\u064b-\u0652]*د[\u064b-\u0652]*ث", t)[0] + "."
    t = t.replace("َوِلا", "وَلا")
    t = temizle(t)
    if not t.endswith((".", "؟", "!", "?")):
        t += "."
    return t


semail_bablar = []
for b in icerik_semail.BABLAR:
    hs = []
    for idx in b["hadisler"]:
        c = icerik_semail.H[idx]
        assert SH[idx]["chapterId"] == b["cid"], (idx, b["cid"])
        hs.append(dict(no=None, ar=semail_ar(idx, c["bas"], c["son"]), tr=c["tr"], ravi=c["ravi"], kaynak=c["kaynak"],
                       aciklama=c["aciklama"]))
    arad = SC[str(b["cid"])]["arabic"].lstrip("-").strip().replace(" في السمر", "")
    semail_bablar.append(dict(no=None, ad=b["ad"], arapcaAd=arad, ayetler=[], hadisler=hs))

# ---------------- Yaz ----------------
kitaplar = [
    dict(id="nevevi_kirk_hadis", dosya="nevevi_kirk_hadis.json", ad="Kırk Hadis", arapcaAd="الأربعون النووية",
         muellif="İmam Nevevî", vefat="ö. 676/1277", renk="petrol", numarali=True, secme=False,
         ozet="Dinin temel esaslarını özetleyen 42 hadis",
         tanitim="Ebû Zekeriyyâ Yahyâ b. Şeref en-Nevevî (ö. 676/1277), Şam'da yaşamış büyük Şâfiî fakihi ve hadis âlimidir. el-Erbaûn (Kırk Hadis), dinin temel esaslarını özetleyen hadislerden oluşan kısa bir derlemedir. Nevevî kırk hadis toplamayı amaçlamış, eser kırk iki hadisle tamamlanmıştır. Asırlardır ezberlenen, şerh edilen ve hadis öğretiminde ilk okutulan kitaplardandır.",
         kaynakNotu="Arapça metin, Nevevî'nin el-Erbaûn'udur (sunnah.com metni; Vikikaynak nüshasıyla tek tek karşılaştırıldı). Nevevî'nin kendi tahrîci (“Buhârî ve Müslim rivayet etti” gibi) Kaynak satırında Türkçe verilmiş, yanına hadis numaraları eklenmiştir: Buhârî (Fethu'l-Bârî), Müslim (M. Fuâd Abdülbâkî), Tirmizî, Ebû Dâvûd ve İbn Mâce'nin yaygın numaraları. Numaralar, hadis metni bu kitaplardaki metinle eşleştirilerek doğrulanmıştır. Tercüme ve açıklamalar Rıhven'e aittir; tercümeye eklenen açıklayıcı ifadeler köşeli parantez [ ] içindedir."),
    dict(id="riyazus_salihin", dosya="riyazus_salihin.json", ad="Riyâzü's-Sâlihîn", arapcaAd="رياض الصالحين",
         muellif="İmam Nevevî", vefat="ö. 676/1277", renk="zumrut", numarali=True, secme=True,
         ozet="Sâlihlerin bahçeleri: ahlak ve ibadet babları (seçmeler)",
         tanitim="Riyâzü's-Sâlihîn (Sâlihlerin Bahçeleri), İmam Nevevî'nin (ö. 676/1277) ahlak, ibadet ve günlük hayatla ilgili hadisleri bablar hâlinde topladığı eseridir. Her babın başında konuyla ilgili ayetler, ardından hadisler yer alır. İslâm dünyasında en çok okunan hadis kitaplarındandır. Burada bazı bablardan seçmeler verilmiştir.",
         kaynakNotu="Arapça metin, Riyâzü's-Sâlihîn'dir (sunnah.com metni; Vikikaynak nüshasıyla tek tek karşılaştırıldı). Bab ve hadis numaraları yaygın baskı numaralandırmasına göredir. Nevevî'nin “müttefekun aleyh” (Buhârî ve Müslim'in birlikte rivayet ettiği) gibi tahrîcleri korunmuş, yanına Buhârî ve Müslim numaraları eklenmiştir. Hadislerin başındaki “birinci, ikinci” gibi sıra ifadeleri çıkarılmıştır. Ayetlerin Arapçası Rıhven'deki Kur'an metninden alınmıştır. Tercüme Rıhven'e aittir; açıklayıcı ifadeler köşeli parantez [ ] içindedir."),
    dict(id="semail", dosya="semail.json", ad="Şemâil-i Şerîf", arapcaAd="الشمائل المحمدية",
         muellif="İmam Tirmizî", vefat="ö. 279/892", renk="bordo", numarali=False, secme=True,
         ozet="Peygamberimizin (s.a.v.) görünüşü, ahlakı ve yaşayışı (seçmeler)",
         tanitim="Ebû Îsâ Muhammed b. Îsâ et-Tirmizî (ö. 279/892), Kütüb-i Sitte'den el-Câmi'in müellifi olan büyük hadis âlimidir. eş-Şemâilü'l-Muhammediyye, Peygamberimizin (s.a.v.) görünüşünü, ahlakını ve günlük yaşayışını anlatan rivayetleri bablar hâlinde toplayan en meşhur eserdir. Burada bazı bablardan seçmeler verilmiştir.",
         kaynakNotu="Arapça metin, eş-Şemâilü'l-Muhammediyye'dir (sunnah.com metni). Senetler kısaltılmış, yalnız sahâbî ravi belirtilmiştir. Rivayet numaraları baskılar arasında farklılık gösterdiği için verilmemiştir. Her rivayetin metni Buhârî, Müslim veya Tirmizî'nin el-Câmi'indeki karşılığıyla eşleştirilerek doğrulanmış ve bu yerler Kaynak satırında gösterilmiştir. Tercüme Rıhven'e aittir; açıklayıcı ifadeler köşeli parantez [ ] içindedir."),
]

json.dump(dict(kitaplar=kitaplar), open(os.path.join(OUT, "kitaplar.json"), "w", encoding="utf8"), ensure_ascii=False, indent=1)
json.dump(dict(id="nevevi_kirk_hadis", bablar=[dict(no=None, ad="Kırk Hadis", arapcaAd="الأربعون النووية", ayetler=[],
                                                   hadisler=kirk_hadisler)]),
          open(os.path.join(OUT, "nevevi_kirk_hadis.json"), "w", encoding="utf8"), ensure_ascii=False, indent=1)
json.dump(dict(id="riyazus_salihin", bablar=riyaz_bablar), open(os.path.join(OUT, "riyazus_salihin.json"), "w", encoding="utf8"),
          ensure_ascii=False, indent=1)
json.dump(dict(id="semail", bablar=semail_bablar), open(os.path.join(OUT, "semail.json"), "w", encoding="utf8"), ensure_ascii=False,
          indent=1)

print("kirk", len(kirk_hadisler), "riyaz", sum(len(b["hadisler"]) for b in riyaz_bablar), "babs", len(riyaz_bablar),
      "semail", sum(len(b["hadisler"]) for b in semail_bablar), "babs", len(semail_bablar))
if DUMP:
    for x in kirk_hadisler:
        print("K", x["no"], x["ar"])
    for b in riyaz_bablar:
        for a in b["ayetler"]:
            print("A", b["no"], a["ar"])
        for x in b["hadisler"]:
            print("R", x["no"], x["ar"])
    for b in semail_bablar:
        print("SB", b["arapcaAd"])
        for x in b["hadisler"]:
            print("S", x["ar"])
