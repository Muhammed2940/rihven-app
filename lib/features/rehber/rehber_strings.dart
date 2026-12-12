/// Rehber paneli metinleri (Türkçe). Bilerek ARB'ye eklenmedi; özellik kendi dosyasında tutulur
/// (bkz. sos_strings.dart).
class RehberStrings {
  RehberStrings._();

  // Rol
  static const roleLabel = 'Rehber';
  static const panelTitle = 'Rehber Paneli';
  static String welcome(String name) => name.isEmpty ? 'Hoş geldiniz' : 'Hoş geldiniz, $name';
  static const noAgency = 'Hesabınız bir acenteye bağlı değil. Acentenizle iletişime geçin.';
  static const loadFailed = 'Rehber verileri yüklenemedi. Aşağı çekerek yenileyin.';

  // Menü
  static const menuTrips = 'Seferlerim';
  static const menuTripsSub = 'Atandığınız seferler, otel ve odalar';
  static const menuGuests = 'Hacılarım';
  static const menuGuestsSub = 'Ara, WhatsApp, oda ve konum';
  static const menuMap = 'Canlı Konum';
  static const menuMapSub = 'Hacılarınızın konumu';
  static const menuCalendar = 'Takvim';
  static const menuCalendarSub = 'Seferlerinizin etkinlikleri';
  static const menuNotify = 'Duyuru';
  static const menuNotifySub = 'Seferinize duyuru gönderin';
  static const menuRadio = 'Telsiz';
  static const menuRadioSub = 'Hacılarınıza canlı ses';
  static const menuProfile = 'Profil';
  static const menuProfileSub = 'Hesap bilgileriniz';

  // İstatistik
  static const statTrips = 'Sefer';
  static const statGuests = 'Hacı';
  static const statHotels = 'Otel';
  static const statRooms = 'Oda';

  // Seferler
  static const noTrips = 'Size atanmış sefer yok.';
  static const noTripsHint = 'Acente yetkiliniz sizi bir sefere atadığında burada görünür.';
  static const hotels = 'Oteller';
  static const noHotel = 'Bu sefere bağlı otel yok.';
  static const rooms = 'Odalar';
  static String roomLine(String no, int occupied, int capacity) =>
      'Oda $no • $occupied/${capacity <= 0 ? '-' : capacity} kişi';
  static String guestsCount(int n) => '$n hacı';
  static const roomEmpty = 'Boş';

  // Hacılar
  static const allTrips = 'Tümü';
  static const searchHint = 'İsim ya da telefon ara';
  static const noGuests = 'Bu seçimde hacı yok.';
  static const call = 'Ara';
  static const whatsapp = 'WhatsApp';
  static const showOnMap = 'Haritada gör';
  static const noPhone = 'Telefon numarası kayıtlı değil.';
  static const notAssignedRoom = 'Oda atanmadı';
  static const directGuest = 'Kişisel atama';
  static String room(String city, String hotel, String no) =>
      [city, hotel, if (no.isNotEmpty) 'Oda $no'].where((s) => s.isNotEmpty).join(' • ');

  // Takvim
  static const tripRequired = 'Sefer seçin';

  // Duyuru
  static const notifyTrip = 'Sefer';
  static const notifyHint = 'Duyuru yalnız seçtiğiniz seferdeki hacılara gider.';
  static const notifyHistory = 'Seferlerinize giden duyurular';

  // Admin: kişi bazlı rehber ataması
  static const assignTitle = 'Rehber';
  static const assignNone = 'Rehber atanmadı';
  static const assignHint = 'Seferin rehberleri ayrıca hacıyı otomatik görür.';
  static const assignSaved = 'Rehber ataması kaydedildi.';
  static const assignFailed = 'Rehber ataması kaydedilemedi.';
}
