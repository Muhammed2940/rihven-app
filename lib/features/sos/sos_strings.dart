/// SOS – Kayboldum özelliğinin ekran metinleri (Türkçe).
/// Bilerek ARB'ye eklenmedi; özellik kendi dosyasında tutulur.
class SosStrings {
  SosStrings._();

  // Buton
  static const button = 'SOS';
  static const buttonTooltip = 'SOS – Kayboldum';
  static const buttonActive = 'SOS aktif';

  // Geri sayım
  static const countdownTitle = 'SOS gönderiliyor';
  static String countdownBody(int s) =>
      '$s saniye içinde rehberinize ve tur şirketinize konumunuzla birlikte acil uyarı gidecek.';
  static const countdownCancel = 'İptal';
  static const countdownSendNow = 'Hemen gönder';
  static const sending = 'Konumunuz alınıyor ve uyarı gönderiliyor…';

  // Misafir: aktif durum
  static const activeTitle = 'Yardım çağrıldı';
  static const activeBody = 'Bulunduğunuz yerde kalın. Rehberiniz konumunuzu görüyor ve size ulaşacak.';
  static const activePending =
      'Uyarı telefonunuzda bekliyor, internet gelince gönderilecek. Bu arada rehberinizi arayın ya da SMS gönderin.';
  static String ackedBy(String name) => '$name uyarınızı gördü, size ulaşıyor.';
  static const notAckedYet = 'Rehberinizin görmesi bekleniyor…';
  static String lastLocation(String when, int? acc) =>
      'Son konum: $when${acc == null ? '' : ' (±$acc m)'}';
  static const noLocation = 'Konum alınamadı. Konum servisini açın; rehberinizi arayın.';
  static const locationAutoUpdate = 'Konumunuz her 20 saniyede bir güncelleniyor.';
  static const found = 'Bulundum';
  static const cancelSos = 'Yanlışlıkla bastım, iptal et';
  static const foundConfirmTitle = 'SOS kapatılsın mı?';
  static const foundConfirmBody = 'Rehberinize uyarının kapandığı bildirilecek.';
  static const close = 'Kapat';
  static const resolvedByStaff = 'Rehberiniz uyarıyı kapattı. Geçmiş olsun.';
  static const resolvedSelf = 'SOS kapatıldı.';
  static const closedBody = 'Geçmiş olsun.';
  static const callGuide = 'Rehberi ara';
  static const callAgency = 'Tur şirketini ara';
  static const smsGuide = 'SMS ile konum gönder';
  static const emergency = 'Acil çağrı (911)';
  static const emergencyNumber = '911'; // Suudi Arabistan birleşik acil hattı

  // Yedek (gönderilemedi)
  static const fallbackTitle = 'Uyarı gönderilemedi';
  static const fallbackBody =
      'İnternet bağlantısı yok ya da uyarı sunucuya ulaşmadı. Rehberinizi arayın ya da konumunuzu SMS ile gönderin.';
  static const fallbackBireysel =
      'Hesabınız bir tur şirketine bağlı değil. Yakınınıza konumunuzu SMS ile gönderin ya da acil hattı arayın.';
  static const noGuidePhone = 'Rehber telefonu bulunamadı.';
  static String smsBody(String name, String? mapsUrl) => mapsUrl == null
      ? 'ACİL: $name kayboldu, yardım gerekiyor. (Rıhven SOS)'
      : 'ACİL: $name kayboldu, yardım gerekiyor. Konumum: $mapsUrl (Rıhven SOS)';
  static const launchFailed = 'Uygulama açılamadı.';
  static const notLoggedIn = 'SOS için giriş yapmalısınız.';

  // Yönetici / rehber
  static String cardTitle(int n) => n == 1 ? 'AKTİF SOS UYARISI' : 'AKTİF SOS UYARISI ($n)';
  static const cardSubtitle = 'Misafiriniz yardım istiyor. Konumunu açıp hemen arayın.';
  static const call = 'Ara';
  static const map = 'Harita';
  static const directions = 'Yol tarifi';
  static const ack = 'Gördüm, ilgileniyorum';
  static const acked = 'İlgileniliyor';
  static const resolve = 'Çözüldü';
  static const resolveConfirmTitle = 'SOS çözüldü mü?';
  static const resolveConfirmBody = 'Misafir bulunduysa uyarıyı kapatın. Misafirin ekranında da kapanacak.';
  static const resolvedOk = 'SOS uyarısı kapatıldı.';
  static const ackOk = 'Misafire uyarıyı gördüğünüz bildirildi.';
  static const actionFailed = 'İşlem yapılamadı. Bağlantınızı kontrol edin.';
  static const detailTitle = 'SOS uyarısı';
  static const phone = 'Telefon';
  static const trip = 'Sefer';
  static const hotel = 'Otel';
  static const sentAt = 'Gönderildi';
  static const locationAt = 'Son konum';
  static const accuracy = 'Doğruluk';
  static const noLocationStaff = 'Misafirin konumu henüz gelmedi.';
  static const alertClosed = 'Bu uyarı kapatıldı.';
  static String closedBy(String name) => 'Kapatan: $name';
  static const closedByGuest = 'Misafir kendisi kapattı';

  // Bildirim
  static const channelName = 'Acil SOS uyarıları';
  static const channelDesc = 'Misafir "Kayboldum" butonuna bastığında yüksek sesli uyarı';
  static String notifTitle(String name) => 'ACİL SOS: $name kayboldu';
  static String notifBody(String trip, String? mapsUrl) =>
      [if (trip.isNotEmpty) trip, mapsUrl ?? 'Konum bekleniyor', 'Uygulamayı açıp arayın.'].join(' · ');
}
