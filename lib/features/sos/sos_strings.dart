import 'mesh/sos_mesh.dart';
import 'mesh/sos_protocol.dart';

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
  static String locationAutoUpdate(int sec) =>
      'Konumunuz pil durumuna göre her ${sec < 60 ? '$sec saniyede' : '${sec ~/ 60} dakikada'} bir güncelleniyor.';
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


  // ---- Basılı tutma (yanlışlıkla gönderimi önler)
  static const holdHint = 'SOS için butona 3 saniye basılı tutun';
  static const holding = 'Bırakmayın…';

  // ---- Acil durum türleri
  static const kindTitle = 'Durumunuz (rehberiniz ve arkadaşlarınız görür)';
  static String kind(SosKind k) => switch (k) {
        SosKind.lost => 'Kayboldum',
        SosKind.health => 'Sağlık sorunu yaşıyorum',
        SosKind.separated => 'Kafilemden ayrıldım',
        SosKind.unsafe => 'Kendimi güvende hissetmiyorum',
        SosKind.other => 'Diğer acil durum',
      };
  static String kindFromCode(String code) => kind(SosKind.fromCode(code));

  // ---- İletim aşamaları
  static const stagesTitle = 'Çağrınızın durumu';
  static String stage(SosStage s) => switch (s) {
        SosStage.sent => 'Gönderildi',
        SosStage.nearby => 'Yakındaki bir telefona (aracı) ulaştı',
        SosStage.server => 'Sunucuya ulaştı',
        SosStage.delivered => 'Alıcıya ulaştı',
        SosStage.seen => 'Yardım çağrısı görüldü',
      };
  static String stageBy(String name) => name.isEmpty ? '' : ' · $name';
  static const noChannel =
      'Yardım çağrınız henüz iletilemedi: internet yok ve yakında uygulamayı kullanan telefon bulunamadı. '
      'Bağlantı bulunduğu anda otomatik yeniden gönderilecek. Bu arada arayın ya da SMS gönderin.';
  static const noAudience =
      'Tur şirketi bağlantınız ve eklediğiniz arkadaşınız yok: çağrı internetsiz kimseye ulaşamaz. '
      'Şimdi arama ya da SMS kullanın; sonra Arkadaş Takibi\'nden yakınlarınızı ekleyin.';
  static String channels(bool internet, int ble, int lan) => [
        internet ? 'İnternet: var' : 'İnternet: yok',
        'Bluetooth: $ble telefon',
        if (lan > 0) 'Yerel ağ: $lan telefon',
      ].join(' · ');
  static String battery(int? b, {bool charging = false}) =>
      b == null ? 'Pil: bilinmiyor' : 'Pil: %$b${charging ? ' (şarjda)' : ''}';
  static String lastKnown(String when, int? acc) => 'Son bilinen konum: $when${acc == null ? '' : ' (±$acc m)'}';
  static const gpsWaiting = 'Yeni konum alınamıyor; son bilinen konum gönderiliyor.';

  // ---- Suudi Arabistan acil numaraları (internetsiz aranır; uygulama içinde sabit)
  static const emergencyTitle = 'Suudi Arabistan acil numaraları';
  static const emergencyNote = 'Bu numaralar internet gerektirmez; mobil şebeke yeterlidir. Arama ücretsizdir.';
  static const emergencyNumbers = <(String, String)>[
    ('911', 'Birleşik acil hattı (Mekke, Medine, Riyad)'),
    ('997', 'Ambulans (Suudi Kızılayı)'),
    ('999', 'Polis'),
    ('998', 'Sivil Savunma (yangın, kurtarma)'),
  ];

  // ---- Acil durum kişileri ve SMS
  static const myContactsTitle = 'Acil durum kişilerim';
  static const myContactsSub = 'SOS ekranından tek dokunuşla bu kişilere konumunuzu SMS ile gönderebilirsiniz.';
  static const myContactsEmpty = 'Henüz kişi eklemediniz.';
  static const addContact = 'Kişi ekle';
  static const contactName = 'Ad';
  static const contactPhone = 'Telefon (ülke koduyla, örn. +90 5xx)';
  static const contactSave = 'Kaydet';
  static const contactDelete = 'Sil';
  static const smsContacts = 'Acil kişilerime SMS ile konum gönder';
  static const smsConfirmTitle = 'SMS gönderilsin mi?';
  static String smsConfirmBody(int n) =>
      'SMS uygulaması $n kişiyle ve hazır mesajla açılacak; gönder tuşuna siz basarsınız. '
      'İnternet gerekmez, mobil şebeke gerekir. Operatör ücreti uygulanabilir.';
  static const smsOpen = 'SMS uygulamasını aç';
  static String smsBodyKind(String name, SosKind k, String? mapsUrl) => mapsUrl == null
      ? 'ACİL: $name yardım istiyor (${kind(k)}). (Rıhven SOS)'
      : 'ACİL: $name yardım istiyor (${kind(k)}). Konumum: $mapsUrl (Rıhven SOS)';
  static const callConfirmTitle = 'Arama yapılsın mı?';
  static String callConfirmBody(String number, String label) => '$number – $label aranacak.';
  static const callNow = 'Ara';

  // ---- Gelen çağrı (arkadaş / rehber, internetsiz ağdan)
  static String incomingTitle(String name) => 'ACİL: $name yardım istiyor';
  static const incomingCardTitle = 'YAKINDAN GELEN YARDIM ÇAĞRISI';
  static const viaMesh = 'İnternetsiz ağdan geldi';
  static String unverifiedName(String name) => '$name (kafileden, doğrulanmadı)';
  static String viaHops(int n) => n == 0 ? 'Doğrudan geldi' : '$n telefon üzerinden aktarıldı';
  static const identityUnverified = 'Kimlik henüz doğrulanamadı (internet gelince doğrulanır).';
  static const identityVerified = 'Kimlik doğrulandı';
  static const seenButton = 'Gördüm, ilgileniyorum';
  static const seenSent = 'Gördüğünüz yardım isteyene bildirildi.';
  static const compass = 'Pusula ile git';
  static const mapButton = 'Haritada göster';
  static const cancelledNotif = 'Yardım çağrısı iptal edildi';
  static String cancelledBody(String name) => '$name SOS çağrısını kapattı.';
  static String helpers(List<String> names) => 'İlgilenenler: ${names.join(', ')}';
  static const dismiss = 'Kaldır';
  static const relayedToServer = 'Sunucuya aktarıldı; tüm rehberler görüyor.';
  static String relayedBy(String name) => 'İnternetsiz geldi, $name aktardı';
  static const staleWarning = 'Bu konum canlı değil; kişi o zamandan beri yer değiştirmiş olabilir.';

  // ---- İnternetsiz SOS dinleme (rehber)
  static const listenTitle = 'İnternetsiz SOS alma';
  static const listenSub =
      'Açıkken Bluetooth ve yerel ağ çalışır: internetsiz misafirin SOS\'u size ulaşır ve internetiniz varsa sunucuya aktarılır.';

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
