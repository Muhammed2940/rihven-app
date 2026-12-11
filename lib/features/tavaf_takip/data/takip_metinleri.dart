/// Tavaf/Sa'y takip ekranının metinleri (yalnız Türkçe; ARB'ye taşınmadı).
class TakipMetin {
  TakipMetin._();

  // Kaynak seçici
  static const elle = 'Elle';
  static const gps = 'GPS';
  static const demo = 'Demo / Simülasyon';

  // Kamera açıları
  static const kusbakisi = 'Kuşbakışı';
  static const izometrik = 'İzometrik';
  static const takip = 'Takip';
  static const yandan = 'Yandan';

  // Durumlar
  static const elleDurum = 'Elle sayım: şavtı bitirince + düğmesine dokunun';
  static const gpsBekleniyor = 'GPS konumu bekleniyor…';
  static const gpsZayif = 'GPS zayıf, okuma atlandı';
  static const gpsSicrama = 'Ani konum sıçraması atlandı';
  static const metafDisi = 'Tavaf alanı dışında';
  static const mesaDisi = 'Mes\'a (Safa–Merve) dışında';
  static const haremUzak = 'Mescid-i Haram\'dan uzaktasınız. Denemek için Demo modunu açın.';
  static const safadanBasla = 'Sa\'y Safa\'da başlar. Önce Safa\'ya gidin.';
  static const hacerdenBasla = 'Tavafa başlamak için Hacerü\'l-Esved hizasına gelin.';
  static const tavafBasladi = 'Tavaf başladı';
  static const sayBasladi = 'Sa\'y başladı';
  static String gpsDogruluk(double m) => 'GPS ±${m.round()} m';
  static String demoHiz(double h) => 'Demo ${h == h.roundToDouble() ? h.toInt() : h}x';

  // İzin
  static const izinYok = 'Konum izni verilmedi. Sayaç elle çalışmaya devam ediyor.';

  // Hervele
  static const herveleBaslik = 'Hervele bölgesi';
  static const herveleMetin = 'Yeşil ışıklar arası: erkekler hızlı yürür. Kadınlar normal yürür.';

  // Dua kartları
  static const konumaGore = 'Konuma göre';
  static const savtDuasi = 'Şavt duası';
  static const konumDuasiYok = 'Bir noktaya yaklaşınca o yerin duası burada öne çıkar.';

  // Sayaç
  static const azalt = 'Bir azalt';
  static const arttir = 'Bir artır';

  // Ayarlar
  static const ayarlar = 'Takip ayarları';
  static const demoHizi = 'Demo hızı';
  static const dogrulukEsigi = 'GPS doğruluk eşiği';
  static String dogrulukEsigiAciklama(double m) =>
      'Doğruluğu ±${m.round()} m\'den kötü olan konumlar sayıma katılmaz. Harem\'de yüksek binalar '
      'GPS\'i bozabilir; sayım kaçarsa +/− ile düzeltin.';
  static const titresim = 'Titreşim';
  static const titresimAciklama = 'Şavt bitince ve yeni bir duaya gelince hafif titreşim.';
  static const nasilCalisir = 'Nasıl çalışır?';
  static const nasilCalisirMetin =
      'Tavafta Kâbe merkezine göre açınız izlenir; Hacerü\'l-Esved hizasından saat yönünün tersine her tam '
      'geçişte bir şavt sayılır. Sa\'yde Safa ile Merve uçlarına her varışınız bir şavttır (Safa→Merve 1, '
      'Merve→Safa 2 …). Sayım yaklaşık bir yardımcıdır; asıl ölçü sizin takibinizdir.';
  static const demoAciklama =
      'Demo modunda sahte bir konum akışı tavafı ve sa\'yi dolaşır. Gerçek sayacınız etkilenmez.';
}
