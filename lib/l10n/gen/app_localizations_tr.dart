// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get acilKartAllergy => 'Alerjiler';

  @override
  String get acilKartBlood => 'Kan grubu';

  @override
  String get acilKartCardSubtitle =>
      'Kan grubu, alerji, acil kişi — Arapça başlıklarla';

  @override
  String get acilKartContact => 'Acil durumda aranacak kişi';

  @override
  String get acilKartContactPhone => 'Acil kişinin telefonu';

  @override
  String get acilKartEdit => 'Düzenle';

  @override
  String get acilKartGuidePhone => 'Rehber telefonu';

  @override
  String get acilKartHealth => 'Hastalıklar ve kullanılan ilaçlar';

  @override
  String get acilKartName => 'Ad soyad';

  @override
  String get acilKartPrivacy =>
      'Bu bilgiler yalnız telefonunuzda saklanır ve hiçbir yere gönderilmez. Acil durumda kartı sağlık görevlisine ya da polise gösterin.';

  @override
  String get acilKartTitle => 'Acil Durum Kartı';

  @override
  String get adimCalories => 'Kalori';

  @override
  String get adimDailyAvg => 'Günlük Ortalama';

  @override
  String get adimDistance => 'Mesafe';

  @override
  String get adimDuration => 'Süre';

  @override
  String adimGoalOf(String goal) {
    return 'Hedef: $goal';
  }

  @override
  String get adimGoalTitle => 'Günlük hedef';

  @override
  String adimHourMin(int h, int m) {
    return '$h sa $m dk';
  }

  @override
  String get adimLast7 => 'Son 7 Gün';

  @override
  String adimMin(int m) {
    return '$m dk';
  }

  @override
  String get adimNoPermission =>
      'Adımlarınızı saymak için \"Fiziksel aktivite\" izni gerekiyor.';

  @override
  String get adimNoSensor => 'Bu telefonda adım sensörü bulunamadı.';

  @override
  String get adimNote =>
      'Adımlar telefonun adım sensöründen sayılır; mesafe ve kalori ortalama adım uzunluğuyla tahmin edilir. Veriler yalnız telefonunuzda tutulur.';

  @override
  String get adimOpenSettings => 'İzin ver';

  @override
  String adimSteps(String count) {
    return '$count adım';
  }

  @override
  String get adimStepsWord => 'adım';

  @override
  String get adminActive => 'Aktif';

  @override
  String get adminAdd => 'Ekle';

  @override
  String get adminAddress => 'Adres';

  @override
  String get adminAgencies => 'Acentalar';

  @override
  String get adminAgencyActive => 'Aktif Acenta';

  @override
  String get adminAgencyAddTitle => 'Yeni Acenta Ekle';

  @override
  String get adminAgencyCreateFailed => 'Acenta oluşturulamadı';

  @override
  String get adminAgencyCreated => 'Acenta oluşturuldu';

  @override
  String get adminAgencyDelete => 'Acentayı Sil';

  @override
  String adminAgencyDeleteConfirm(String name) {
    return '\"$name\" acentasını silmek istediğinize emin misiniz?\n\nBu işlem geri alınamaz ve acentaya bağlı veriler etkilenebilir.';
  }

  @override
  String get adminAgencyDeleteFailed => 'Acenta silinemedi';

  @override
  String get adminAgencyDeleted => 'Acenta silindi';

  @override
  String get adminAgencyDetail => 'Acenta Detayı';

  @override
  String get adminAgencyEdit => 'Acenta Düzenle';

  @override
  String get adminAgencyEmpty => 'Henüz acenta eklenmemiş';

  @override
  String adminAgencyLabel(String name) {
    return 'Acente: $name';
  }

  @override
  String get adminAgencyLoadFailed => 'Acentalar yüklenemedi';

  @override
  String get adminAgencyNameMissing => 'Acenta adı gerekli';

  @override
  String get adminAgencyNameRequired => 'Acenta Adı *';

  @override
  String get adminAgencyNew => 'Yeni Acenta';

  @override
  String get adminAgencyNotFound => 'Acenta bulunamadı';

  @override
  String get adminAgencyRequired => 'Acenta *';

  @override
  String adminAgencySummary(int users, int trips, int hotels, int currencies) {
    return '$users kişi • $trips sefer • $hotels otel • $currencies döviz';
  }

  @override
  String get adminAgencyTotal => 'Toplam Acenta';

  @override
  String get adminAgencyUpdateFailed => 'Acenta güncellenemedi';

  @override
  String get adminAgencyUpdated => 'Acenta güncellendi';

  @override
  String get adminAllTrips => 'Tüm seferler';

  @override
  String adminAnalyticsAssignedGuests(int assigned, int total) {
    return '$assigned / $total misafir bir sefere atanmış';
  }

  @override
  String get adminAnalyticsAssignment => 'Atama Durumu';

  @override
  String get adminAnalyticsGender => 'Misafir Cinsiyet Dağılımı';

  @override
  String get adminAnalyticsOverview => 'Genel Durum';

  @override
  String get adminAreYouSure => 'Emin misiniz?';

  @override
  String get adminAssignFailed => 'Atama kaydedilemedi';

  @override
  String adminAssignGenderMismatch(String gender) {
    return 'Bu oda $gender için ayrılmış! Cinsiyet uyumsuz.';
  }

  @override
  String adminAssignHotel(String city) {
    return '$city Oteli';
  }

  @override
  String adminAssignRoom(String city) {
    return '$city Odası';
  }

  @override
  String get adminAssignRoomFull => 'Oda kapasitesi dolu! Başka bir oda seçin.';

  @override
  String get adminAssignRoomRequired =>
      'Otel seçildiğinde oda seçim zorunludur.';

  @override
  String adminAssignTitle(String city) {
    return '$city Ataması';
  }

  @override
  String adminAssignTrip(String city) {
    return '$city Seferi';
  }

  @override
  String get adminAssignUpdated => 'Atama güncellendi';

  @override
  String get adminBirthDate => 'Doğum Tarihi';

  @override
  String get adminCapacityInvalid => 'Geçerli kapasite girin';

  @override
  String get adminCapacityRequired => 'Kapasite *';

  @override
  String get adminCityJeddah => 'Cidde';

  @override
  String get adminCityOther => 'Diğer';

  @override
  String get adminCurrencyAdd => 'Döviz Ekle';

  @override
  String get adminCurrencyAddFailed => 'Döviz eklenemedi';

  @override
  String get adminCurrencyAddTitle => 'Yeni Döviz Ekle';

  @override
  String get adminCurrencyAdded => 'Döviz eklendi';

  @override
  String get adminCurrencyDelete => 'Dövizi Sil';

  @override
  String adminCurrencyDeleteConfirm(String name) {
    return '$name dövizini silmek istediğinize emin misiniz?';
  }

  @override
  String get adminCurrencyDeleteFailed => 'Döviz silinemedi';

  @override
  String get adminCurrencyDeleted => 'Döviz silindi';

  @override
  String get adminCurrencyEdit => 'Döviz Düzenle';

  @override
  String get adminCurrencyEmpty => 'Henüz döviz eklenmedi.';

  @override
  String get adminCurrencyFlag => 'Bayrak';

  @override
  String get adminCurrencyLoadFailed => 'Döviz kurları yüklenemedi';

  @override
  String get adminCurrencyName => 'Ad (USD, EUR...)';

  @override
  String get adminCurrencyQuickAdd => 'Hızlı ekle';

  @override
  String get adminCurrencyTab => 'Döviz';

  @override
  String get adminCurrencyUpdateFailed => 'Döviz güncellenemedi';

  @override
  String get adminCurrencyUpdated => 'Döviz güncellendi';

  @override
  String get adminCurrencyValue => 'Değer (₺)';

  @override
  String get adminCurrencyValueInvalid => 'Geçerli bir değer girin';

  @override
  String get adminDataLoadFailed => 'Veriler yüklenirken bir hata oluştu';

  @override
  String get adminDateHint => 'gg/aa/yyyy';

  @override
  String get adminDateInvalid => 'Geçerli bir tarih girin (gg/aa/yyyy)';

  @override
  String get adminDescription => 'Açıklama';

  @override
  String get adminDetail => 'Detay';

  @override
  String get adminDurationMin => 'Süre (dk)';

  @override
  String get adminEmail => 'E-posta';

  @override
  String get adminEndDate => 'Bitiş';

  @override
  String get adminEsnafAccountActive => 'Esnaf hesabı açık';

  @override
  String get adminEsnafAccountNone =>
      'Bu dükkanın esnaf hesabı yok. Hesap açılınca esnaf kod ve PIN ile giriş yapar, misafirin QR kodunu okutarak indirimli satışı kaydeder.';

  @override
  String get adminEsnafAccountSection => 'Esnaf Hesabı';

  @override
  String adminEsnafAlertBigTx(String guest, String shop, String amount) {
    return '$guest – $shop: tek işlemde $amount';
  }

  @override
  String adminEsnafAlertManyTx(
    String guest,
    String shop,
    String date,
    int count,
  ) {
    return '$guest – $shop: $date tarihinde $count işlem';
  }

  @override
  String adminEsnafAlertQuickCancel(String guest, String shop, String amount) {
    return '$guest – $shop: $amount tutarlı işlem 24 saat içinde iptal edildi';
  }

  @override
  String get adminEsnafAlerts => 'Uyarılar';

  @override
  String get adminEsnafBadgeNo => 'Esnaf hesabı yok';

  @override
  String get adminEsnafBadgeYes => 'Esnaf hesabı var';

  @override
  String get adminEsnafByShop => 'Dükkan bazında';

  @override
  String get adminEsnafCancelDone => 'İşlem iptal edildi';

  @override
  String get adminEsnafCancelReason => 'İptal sebebi';

  @override
  String adminEsnafCancelReasonLabel(String reason) {
    return 'Sebep: $reason';
  }

  @override
  String get adminEsnafCancelReasonRequired => 'Sebep girin';

  @override
  String get adminEsnafCancelTx => 'İşlemi iptal et';

  @override
  String get adminEsnafCancelled => 'İptal';

  @override
  String get adminEsnafClose => 'Hesabı kapat';

  @override
  String adminEsnafCloseConfirm(String name) {
    return '$name için esnaf hesabı kapatılsın mı? Esnaf artık giriş yapamaz.';
  }

  @override
  String get adminEsnafClosed => 'Esnaf hesabı kapatıldı';

  @override
  String get adminEsnafCode => 'Kod';

  @override
  String get adminEsnafCodeExists =>
      'Bu kod başka bir hesapta kullanılıyor. Tekrar deneyin.';

  @override
  String adminEsnafCodeLabel(String code) {
    return 'Esnaf kodu: $code';
  }

  @override
  String get adminEsnafCommission => 'Komisyon oranı (%)';

  @override
  String get adminEsnafCommissionHint => '0-30 arası, boş = 0';

  @override
  String get adminEsnafCommissionRange => 'Komisyon 0 ile 30 arasında olmalı';

  @override
  String adminEsnafCommissionShort(int percent) {
    return 'Komisyon %$percent';
  }

  @override
  String get adminEsnafContinue => 'Devam';

  @override
  String get adminEsnafCopied => 'Panoya kopyalandı';

  @override
  String get adminEsnafCopy => 'Kopyala';

  @override
  String get adminEsnafCreate => 'Esnaf hesabı oluştur';

  @override
  String get adminEsnafCreated => 'Esnaf hesabı oluşturuldu';

  @override
  String get adminEsnafCredsTitle => 'Esnaf giriş bilgileri';

  @override
  String get adminEsnafCredsWarning =>
      'Bu bilgileri esnafa iletin. PIN bir daha gösterilmeyecek.';

  @override
  String get adminEsnafDailyChart => 'Günlük net ciro (SAR)';

  @override
  String get adminEsnafDone => 'Tamam';

  @override
  String get adminEsnafEmpty => 'Bu dönemde anlaşmalı esnafta alışveriş yok.';

  @override
  String adminEsnafFailed(String error) {
    return 'İşlem başarısız: $error';
  }

  @override
  String get adminEsnafLoadFailed =>
      'Rapor yüklenemedi. Aşağı çekerek yenileyin.';

  @override
  String adminEsnafLoyaltyInfo(int points, String sar) {
    return 'Sadakat puanı: 1 SAR = $points puan, 100 puan = $sar SAR';
  }

  @override
  String get adminEsnafMenu => 'Esnaf Raporları';

  @override
  String get adminEsnafMenuSub => 'Anlaşmalı esnaf satışları ve komisyon';

  @override
  String get adminEsnafMethodCard => 'Kart';

  @override
  String get adminEsnafMethodCash => 'Nakit';

  @override
  String get adminEsnafMethodChart => 'Ödeme türü dağılımı';

  @override
  String get adminEsnafMethodPoints => 'Puan';

  @override
  String get adminEsnafNoAgencyHint =>
      'Raporu görmek için süper admin panelinden bir acente seçip yönetin.';

  @override
  String get adminEsnafNoAlerts => 'Şüpheli işlem yok.';

  @override
  String get adminEsnafPeriod30 => 'Son 30 gün';

  @override
  String get adminEsnafPeriodCustom => 'Özel aralık';

  @override
  String get adminEsnafPeriodLastMonth => 'Geçen ay';

  @override
  String get adminEsnafPeriodThisMonth => 'Bu ay';

  @override
  String get adminEsnafPin => 'PIN';

  @override
  String get adminEsnafPinField => '6 haneli PIN';

  @override
  String get adminEsnafPinInvalid => 'PIN 6 haneli rakam olmalı';

  @override
  String get adminEsnafPinManual => 'PIN\'i ben gireyim';

  @override
  String get adminEsnafPinRandom => 'Rastgele PIN üret';

  @override
  String adminEsnafRange(String from, String to) {
    return '$from – $to';
  }

  @override
  String get adminEsnafResetConfirm =>
      'Yeni bir kod ve PIN oluşturulacak. Eski kod ve PIN ile giriş artık çalışmaz. Devam edilsin mi?';

  @override
  String get adminEsnafResetPin => 'PIN sıfırla';

  @override
  String get adminEsnafSaveFirst =>
      'Esnaf hesabı açmak için önce dükkanı kaydedin.';

  @override
  String get adminEsnafShare => 'Komisyon dökümü paylaş';

  @override
  String get adminEsnafShareByShop => 'Dükkan bazında:';

  @override
  String get adminEsnafShareCopied => 'Komisyon dökümü panoya kopyalandı';

  @override
  String get adminEsnafShareHeader => 'Esnaf Komisyon Dökümü';

  @override
  String adminEsnafShareMessage(String shop, String code, String pin) {
    return 'السلام عليكم\nتم إنشاء حساب التاجر لمتجر $shop في تطبيق Rıhven.\n1) ثبّت تطبيق Rıhven على هاتفك.\n2) افتح التطبيق واختر «تاجر».\n3) الرمز: $code\n4) الرقم السري (PIN): $pin\nلا تشارك الرقم السري مع أحد.\n\nSelamün aleyküm\n$shop için Rıhven esnaf hesabınız açıldı.\n1) Rıhven uygulamasını telefonunuza yükleyin.\n2) Uygulamayı açıp giriş tipi olarak \"Esnaf\"ı seçin.\n3) Kod: $code\n4) PIN: $pin\nPIN\'inizi kimseyle paylaşmayın.';
  }

  @override
  String adminEsnafSharePeriod(String range) {
    return 'Dönem: $range';
  }

  @override
  String adminEsnafShareTotals(int count, String net, String commission) {
    return 'Toplam: $count işlem, net ciro $net, komisyon $commission';
  }

  @override
  String get adminEsnafShareWhatsapp => 'WhatsApp ile paylaş';

  @override
  String adminEsnafShopRow(
    int count,
    String net,
    int percent,
    String commission,
  ) {
    return '$count işlem · Net $net · %$percent → $commission';
  }

  @override
  String adminEsnafShowAll(int count) {
    return 'Tümünü göster ($count)';
  }

  @override
  String get adminEsnafSumCommission => 'Biriken komisyon';

  @override
  String get adminEsnafSumCount => 'Alışveriş sayısı';

  @override
  String get adminEsnafSumDiscount => 'Misafirlere sağlanan indirim';

  @override
  String get adminEsnafSumGross => 'Brüt ciro';

  @override
  String get adminEsnafSumNet => 'Net ciro';

  @override
  String get adminEsnafSumPointsEarned => 'Dağıtılan puan';

  @override
  String get adminEsnafSumPointsSpent => 'Harcanan puan';

  @override
  String get adminEsnafTransactions => 'İşlemler';

  @override
  String get adminEsnafWhatsappFailed =>
      'WhatsApp açılamadı; bilgiler panoya kopyalandı';

  @override
  String get adminEventAdd => 'Etkinlik Ekle';

  @override
  String get adminEventAddFailed => 'Etkinlik eklenemedi';

  @override
  String get adminEventAdded => 'Etkinlik eklendi';

  @override
  String get adminEventDelete => 'Etkinliği Sil';

  @override
  String adminEventDeleteConfirm(String title) {
    return '\"$title\" silinsin mi?';
  }

  @override
  String get adminEventDeleteFailed => 'Etkinlik silinemedi';

  @override
  String get adminEventDeleted => 'Etkinlik silindi';

  @override
  String get adminEventEdit => 'Etkinliği Düzenle';

  @override
  String get adminEventEmpty => 'Bu gün için etkinlik yok';

  @override
  String get adminEventEmptySub =>
      'Başka bir gün seçerek etkinlikleri görüntüleyin';

  @override
  String get adminEventLoadFailed => 'Etkinlikler yüklenemedi';

  @override
  String get adminEventPast => 'Gerçekleşti';

  @override
  String get adminEventUpcoming => 'Yaklaşan';

  @override
  String get adminEventUpdateFailed => 'Etkinlik güncellenemedi';

  @override
  String get adminEventUpdated => 'Etkinlik güncellendi';

  @override
  String get adminFilterAll => 'Tümü';

  @override
  String get adminGender => 'Cinsiyet';

  @override
  String get adminGenderFemale => 'Kadın';

  @override
  String get adminGenderMale => 'Erkek';

  @override
  String get adminGenderMixed => 'Karma';

  @override
  String get adminGenderRequired => 'Cinsiyet *';

  @override
  String get adminGenderUnspecified => 'Belirtilmemiş';

  @override
  String get adminHotelAdd => 'Otel Ekle';

  @override
  String adminHotelCapacityShort(int count) {
    return 'Kap. $count';
  }

  @override
  String get adminHotelCreateFailed => 'Otel oluşturulamadı';

  @override
  String get adminHotelCreated => 'Otel oluşturuldu';

  @override
  String get adminHotelDelete => 'Oteli Sil';

  @override
  String adminHotelDeleteConfirm(String name) {
    return '\"$name\" otelini ve tüm odalarını silmek istediğinize emin misiniz? Bu işlem geri alınamaz.';
  }

  @override
  String get adminHotelDeleteFailed => 'Otel silinemedi';

  @override
  String get adminHotelDeleted => 'Otel silindi';

  @override
  String get adminHotelEdit => 'Otel Düzenle';

  @override
  String get adminHotelEmpty => 'Henüz otel eklenmedi.';

  @override
  String get adminHotelNameRequired => 'Otel Adı *';

  @override
  String get adminHotelUpdateFailed => 'Otel güncellenemedi';

  @override
  String get adminHotelUpdated => 'Otel güncellendi';

  @override
  String get adminHotels => 'Oteller';

  @override
  String get adminInactive => 'Pasif';

  @override
  String get adminLiveMap => 'Canlı Konum Haritası';

  @override
  String get adminLiveMapSub => 'Acentenizdeki herkesin son konumu';

  @override
  String get adminLogout => 'Çıkış Yap';

  @override
  String get adminLogoutConfirm =>
      'Oturumu kapatmak istediğinize emin misiniz?';

  @override
  String get adminMakeActive => 'Aktif Yap';

  @override
  String get adminMakeInactive => 'Pasif Yap';

  @override
  String get adminManage => 'Yönet';

  @override
  String get adminManagement => 'Yönetim';

  @override
  String get adminMapDirections => 'Google Maps\'te yol tarifi';

  @override
  String get adminMapEveryoneOnMap => 'Haritada herkes';

  @override
  String adminMapLastUpdate(String time) {
    return 'Son güncelleme: $time';
  }

  @override
  String adminMapLatLng(String lat, String lng) {
    return 'Enlem: $lat  Boylam: $lng';
  }

  @override
  String get adminMapLoadFailed =>
      'Konumlar yüklenemedi. Yetkiniz olmayabilir.';

  @override
  String get adminMapLoading => 'Konum yükleniyor...';

  @override
  String get adminMapLocation => 'Konum';

  @override
  String get adminMapNoOneSharing => 'Henüz konum paylaşan kimse yok';

  @override
  String get adminMapNoSharedLocation => 'Bu kişinin paylaşılan konumu yok.';

  @override
  String get adminMapOpenFailed => 'Harita açılamadı';

  @override
  String get adminMapPeopleList => 'Kişi listesi';

  @override
  String get adminMapReadFailed => 'Konum okunamadı.';

  @override
  String get adminMapSelectAgencyHint =>
      'Konumları görmek için önce bir acente seçin.\nAcenteler sayfasından bir acenteyi \"Yönet\" ile açabilirsiniz.';

  @override
  String get adminMapSelectPerson => 'Kişi Seç';

  @override
  String get adminMapShowAll => 'Herkesi göster';

  @override
  String adminMapVisiblePeople(int count) {
    return 'Konumu görünen kişiler ($count)';
  }

  @override
  String get adminMenuAnalytics => 'Analiz';

  @override
  String get adminMenuAnalyticsSub => 'İstatistik ve grafikler';

  @override
  String get adminMenuCalendar => 'Takvim';

  @override
  String get adminMenuCalendarSub => 'Etkinlikleri yönet';

  @override
  String get adminMenuCurrency => 'Döviz Kurları';

  @override
  String get adminMenuCurrencySub => 'Döviz kurlarını yönet';

  @override
  String get adminMenuHome => 'Anasayfa';

  @override
  String get adminMenuHomeSub => 'Yönetim paneline dön';

  @override
  String get adminMenuHotels => 'Otel & Oda';

  @override
  String get adminMenuHotelsSub => 'Otelleri ve odaları yönet';

  @override
  String get adminMenuLiveLocation => 'Canlı Konum';

  @override
  String get adminMenuLiveLocationSub => 'Misafirleri haritada gör';

  @override
  String get adminMenuNotify => 'Bildirim Gönder';

  @override
  String get adminMenuNotifySub => 'Kullanıcılara bildirim gönder';

  @override
  String get adminMenuPeople => 'Kişiler';

  @override
  String get adminMenuPeopleSub => 'Kullanıcıları yönet';

  @override
  String get adminMenuRadio => 'Telsiz';

  @override
  String get adminMenuRadioSub => 'Misafirlere canlı sesli yayın';

  @override
  String get adminMenuShops => 'Anlaşmalı Dükkanlar';

  @override
  String get adminMenuShopsSub => 'İndirimli esnafı yönet';

  @override
  String get adminMenuTracking => 'Konum Takibi';

  @override
  String get adminMenuTrackingSub => 'Konum takibini yönet';

  @override
  String get adminMenuTrips => 'Seferler';

  @override
  String get adminMenuTripsSub => 'Seferleri yönet';

  @override
  String adminMinutes(int count) {
    return '$count dk';
  }

  @override
  String get adminNext => 'Sonraki';

  @override
  String get adminNoAgencySelected => 'Acente seçilmedi.';

  @override
  String get adminNoDate => 'Tarih yok';

  @override
  String get adminNoGuestsYet => 'Henüz misafir yok.';

  @override
  String get adminNoResults => 'Sonuç bulunamadı.';

  @override
  String get adminNotAssigned => 'Atanmadı';

  @override
  String get adminNotSelected => 'Seçilmedi';

  @override
  String get adminNote => 'Not';

  @override
  String adminNoteValue(String note) {
    return 'Not: $note';
  }

  @override
  String get adminNotifyEmpty => 'Henüz bildirim gönderilmedi.';

  @override
  String get adminNotifyHistoryLoadFailed => 'Bildirim geçmişi yüklenemedi';

  @override
  String get adminNotifyMessage => 'Mesaj';

  @override
  String get adminNotifyNoAgencyHint =>
      'Bildirim göndermek için önce bir acenteyi yönetmeye başlayın.';

  @override
  String get adminNotifyRequired => 'Başlık ve mesaj zorunlu';

  @override
  String get adminNotifySendFailed => 'Bildirim gönderilirken hata oluştu.';

  @override
  String get adminNotifySent => 'Gönderilen Bildirimler';

  @override
  String get adminNotifySentOk => 'Duyuru gönderildi';

  @override
  String get adminNotifyTarget => 'Gönderilecek Hedef';

  @override
  String get adminNotifyTargetAll => 'Tüm Acente';

  @override
  String get adminNotifyTargetInvalid => 'Lütfen geçerli bir hedef seçiniz.';

  @override
  String get adminNotifyTitle => 'Başlık';

  @override
  String get adminPanelTitle => 'Yönetim Paneli';

  @override
  String adminPeopleRatio(int count, int capacity) {
    return '$count/$capacity kişi';
  }

  @override
  String adminPersonCount(int count) {
    return '$count kişi';
  }

  @override
  String get adminPhone => 'Telefon';

  @override
  String get adminPickDate => 'Tarih Seçiniz';

  @override
  String get adminPickDay => 'Gün Seç';

  @override
  String get adminPrevious => 'Önceki';

  @override
  String get adminRemove => 'Çıkar';

  @override
  String get adminRequired => 'Gerekli';

  @override
  String get adminRequiredField => 'Zorunlu alan';

  @override
  String get adminRoleGuest => 'Misafir';

  @override
  String get adminRoleManager => 'Yönetici';

  @override
  String get adminRoleSuperAdmin => 'Süper Admin';

  @override
  String get adminRoomAdd => 'Oda Ekle';

  @override
  String adminRoomCount(int count) {
    return '$count oda';
  }

  @override
  String get adminRoomCreateFailed => 'Oda oluşturulamadı';

  @override
  String get adminRoomCreated => 'Oda oluşturuldu';

  @override
  String get adminRoomDelete => 'Odayı Sil';

  @override
  String adminRoomDeleteConfirm(String number) {
    return '$number numaralı oda silinecek. Emin misiniz?';
  }

  @override
  String get adminRoomDeleteFailed => 'Oda silinemedi';

  @override
  String get adminRoomDeleted => 'Oda silindi';

  @override
  String get adminRoomEdit => 'Oda Düzenle';

  @override
  String get adminRoomEmpty => 'Bu otele ait oda eklenmedi';

  @override
  String get adminRoomGenderMissing => 'Cinsiyet türü seçiniz';

  @override
  String get adminRoomNoOccupants => 'Bu odada kimse yok.';

  @override
  String adminRoomNumber(String number) {
    return 'Oda $number';
  }

  @override
  String get adminRoomNumberMissing => 'Oda numarası girin';

  @override
  String get adminRoomNumberRequired => 'Oda Numarası *';

  @override
  String adminRoomOccupancy(int count, int capacity) {
    return '$count/$capacity kişilik';
  }

  @override
  String adminRoomOccupantsTitle(String number) {
    return 'Oda $number - Kişiler';
  }

  @override
  String get adminRoomRemoveUser => 'Odadan Çıkar';

  @override
  String adminRoomRemoveUserConfirm(String name) {
    return '$name kullanıcısını bu odadan çıkarmak istediğinize emin misiniz?';
  }

  @override
  String get adminRoomUpdateFailed => 'Oda güncellenemedi';

  @override
  String get adminRoomUpdated => 'Oda güncellendi';

  @override
  String get adminRoomUserRemoveFailed => 'Kullanıcı odadan çıkarılamadı';

  @override
  String adminRoomUserRemoved(String name) {
    return '$name odadan çıkarıldı';
  }

  @override
  String get adminRooms => 'Odalar';

  @override
  String adminRoomsOfHotel(String name) {
    return '$name - Odalar';
  }

  @override
  String get adminSaving => 'Kaydediliyor...';

  @override
  String get adminSearchUser => 'Kullanıcı ara...';

  @override
  String get adminSend => 'Gönder';

  @override
  String get adminSending => 'Gönderiliyor...';

  @override
  String get adminStartDate => 'Başlangıç';

  @override
  String get adminStatHotel => 'Otel';

  @override
  String get adminStatPeople => 'Kayıtlı Kişi';

  @override
  String get adminStatRoom => 'Oda';

  @override
  String get adminStatTrip => 'Sefer';

  @override
  String get adminTc => 'TC';

  @override
  String get adminTcUnspecified => 'TC belirtilmemiş';

  @override
  String adminTcValue(String tc) {
    return 'TC: $tc';
  }

  @override
  String get adminTime => 'Saat';

  @override
  String get adminTitleRequired => 'Başlık *';

  @override
  String get adminTrackingDescription =>
      'Konum takibi aktif olduğunda, misafirleriniz sizin konumunuzu harita üzerinde görebilir. Bu özellik rehber olarak görev yaptığınızda faydalıdır.';

  @override
  String get adminTrip => 'Sefer';

  @override
  String adminTripAssignedCount(int count) {
    return '$count kişi atanmış';
  }

  @override
  String get adminTripCreate => 'Sefer Oluştur';

  @override
  String get adminTripCreateFailed => 'Sefer oluşturulamadı';

  @override
  String get adminTripCreated => 'Sefer oluşturuldu';

  @override
  String get adminTripDelete => 'Seferi Sil';

  @override
  String adminTripDeleteConfirm(String name) {
    return '\"$name\" seferini silmek istediğinize emin misiniz? Bu işlem geri alınamaz.';
  }

  @override
  String get adminTripDeleteFailed => 'Sefer silinemedi';

  @override
  String get adminTripDeleted => 'Sefer silindi';

  @override
  String get adminTripEdit => 'Sefer Düzenle';

  @override
  String get adminTripEmpty => 'Henüz sefer oluşturulmadı.';

  @override
  String get adminTripEmptySub => 'Sefer oluştur, düzenle ve listele.';

  @override
  String get adminTripEndBeforeStart => 'Bitiş tarihi başlangıçtan önce olamaz';

  @override
  String adminTripManagerLabel(String names) {
    return 'Yönetici: $names';
  }

  @override
  String adminTripManagersSelected(int count) {
    return 'Sefer Yöneticileri ($count seçili)';
  }

  @override
  String get adminTripNameRequired => 'Sefer Adı *';

  @override
  String get adminTripNoLocation => 'Yer belirtilmedi';

  @override
  String get adminTripNoManagers => 'Yönetici tipinde kullanıcı bulunamadı.';

  @override
  String get adminTripUpdateFailed => 'Sefer güncellenemedi';

  @override
  String get adminTripUpdated => 'Sefer güncellendi';

  @override
  String get adminUnknown => 'Bilinmeyen';

  @override
  String get adminUnnamed => 'İsimsiz';

  @override
  String get adminUnnamedGuest => 'İsimsiz Misafir';

  @override
  String get adminUpdate => 'Güncelle';

  @override
  String get adminUpdating => 'Güncelleniyor...';

  @override
  String adminUserAccountCreateFailed(String code) {
    return 'Kişi hesabı oluşturulamadı ($code)';
  }

  @override
  String get adminUserAdd => 'Kişi Ekle';

  @override
  String get adminUserAgencyRequired =>
      'Yönetici için acenta seçimi zorunludur';

  @override
  String get adminUserCreate => 'Kişi Oluştur';

  @override
  String get adminUserCreateFailed => 'Kişi oluşturulamadı';

  @override
  String get adminUserCreateOffline =>
      'İnternet bağlantısı yok. Kişi oluşturulamadı.';

  @override
  String get adminUserCreated => 'Kişi oluşturuldu';

  @override
  String get adminUserDelete => 'Kişiyi Sil';

  @override
  String adminUserDeleteConfirm(String name) {
    return '\"$name\" kişisini silmek istediğinize emin misiniz? Bu işlem geri alınamaz.';
  }

  @override
  String get adminUserDeleteFailed => 'Kişi silinemedi';

  @override
  String get adminUserDeleted => 'Kişi silindi';

  @override
  String get adminUserDetail => 'Kişi Detayı';

  @override
  String get adminUserEdit => 'Kişiyi Düzenle';

  @override
  String get adminUserEmpty => 'Henüz kullanıcı bulunmuyor.';

  @override
  String get adminUserNameMissing => 'Ad soyad gerekli';

  @override
  String get adminUserNameRequired => 'Ad Soyad *';

  @override
  String get adminUserNotFound => 'Kişi bulunamadı.';

  @override
  String get adminUserRoleWriteFailed =>
      'Kişi kaydedildi ama konum yetkisi yazılamadı. Kişiyi açıp yeniden kaydedin.';

  @override
  String get adminUserSearchHint => 'İsim veya TC ile ara';

  @override
  String get adminUserTcExists => 'Bu TC ile kayıtlı bir hesap zaten var.';

  @override
  String get adminUserTcLength => 'TC 11 haneli olmalı';

  @override
  String get adminUserTcLocked => 'TC kimlik numarası değiştirilemez';

  @override
  String get adminUserTcMissing => 'TC gerekli';

  @override
  String get adminUserTcRequired => 'TC Kimlik No *';

  @override
  String get adminUserType => 'Kullanıcı Tipi';

  @override
  String get adminUserUpdateFailed => 'Kullanıcı bilgileri kaydedilemedi';

  @override
  String get adminUserUpdated => 'Kullanıcı bilgileri güncellendi';

  @override
  String get adminWelcome => 'Hoş geldiniz';

  @override
  String adminWelcomeName(String name) {
    return 'Hoş geldiniz, $name';
  }

  @override
  String get aileAgencyShareNote =>
      'Konum paylaşımınız Profil > Konum Takibi bölümünden yönetilir. Aşağıdan aileniz için bağlantı oluşturabilirsiniz.';

  @override
  String get aileApproxSub =>
      'Tam nokta yerine yaklaşık 1 km\'lik bölge gösterilir.';

  @override
  String get aileApproxTitle => 'Yaklaşık konum';

  @override
  String get aileBadgeApprox => 'Yaklaşık';

  @override
  String get aileBadgeExpired => 'Süresi doldu';

  @override
  String get aileBadgeHidden => 'Gizli';

  @override
  String get aileBadgeRevoked => 'İptal edildi';

  @override
  String get aileCancel => 'Vazgeç';

  @override
  String get aileCreateAndShare => 'Oluştur ve paylaş';

  @override
  String aileDaysLeft(int count) {
    return '$count gün kaldı';
  }

  @override
  String get aileDeviceDesktop => 'Bilgisayar';

  @override
  String get aileDeviceMobile => 'Telefon';

  @override
  String get aileEmpty => 'Henüz bağlantı yok';

  @override
  String get aileEmptyBody =>
      'Yeni bağlantı oluşturup WhatsApp ile ailenize gönderin.';

  @override
  String get aileError =>
      'İşlem tamamlanamadı. İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get aileGateBody =>
      'Konumunuzu ailenizle bağlantı üzerinden paylaşmak için Aile/Arkadaş veya Full Umre paketini seçin.';

  @override
  String get aileGateTitle => 'Aile Takibi, Aile ve Full paketlerde';

  @override
  String aileHiddenUntil(String time) {
    return '$time saatine kadar gizli';
  }

  @override
  String get aileHide2h => '2 saat gizle';

  @override
  String aileHoursLeft(int count) {
    return '$count saat kaldı';
  }

  @override
  String get aileIntro =>
      'Evdeki yakınlarınız uygulama kurmadan, size özel bağlantıyla tarayıcıdan son konumunuzu görür. Geçmiş konumlar saklanmaz.';

  @override
  String get aileLabelField => 'Kimin için? (ör. Annem)';

  @override
  String get aileLimitReached =>
      'En fazla 5 etkin bağlantınız olabilir. Yenisi için birini iptal edin.';

  @override
  String get aileLinksTitle => 'Bağlantılar';

  @override
  String get aileLocationDenied => 'Konum izni verilmedi, paylaşım açılamadı.';

  @override
  String get aileNewLink => 'Yeni bağlantı';

  @override
  String get aileNoToken =>
      'Bu bağlantı başka bir cihazda oluşturulmuş; buradan yeniden paylaşılamaz. Yeni bir bağlantı oluşturun.';

  @override
  String get aileQuickSub => 'Ailenizle konumunuzu bağlantıyla paylaşın';

  @override
  String get aileRevoke => 'İptal et';

  @override
  String get aileRevokeBody =>
      'Bu bağlantıyı bilen kimse artık konumunuzu göremez. Bu işlem geri alınamaz.';

  @override
  String get aileRevokeTitle => 'Bağlantı iptal edilsin mi?';

  @override
  String get aileShare => 'Paylaş';

  @override
  String aileShareMessage(String url) {
    return 'Rıhven: Konumumu bu bağlantıdan takip edebilirsin: $url';
  }

  @override
  String get aileShareSwitchSub =>
      'Açıkken konumunuz arka planda güncellenir. Bağlantıyı bilenler son konumunuzu görür.';

  @override
  String get aileShareSwitchTitle => 'Konumumu paylaş';

  @override
  String get aileTitle => 'Aile Takibi';

  @override
  String get aileUnavailableBody =>
      'Aile Takibi, acente ile seyahat eden hacılara ve Aile/Full paket sahiplerine sunulur.';

  @override
  String get aileUnavailableTitle =>
      'Bu özellik şu an hesabınız için kullanılamıyor';

  @override
  String get aileUnhide => 'Gizlemeyi kaldır';

  @override
  String get aileViews => 'Kim baktı';

  @override
  String aileViewsCount(int count) {
    return '$count kez';
  }

  @override
  String get aileViewsEmpty => 'Henüz kimse bakmadı';

  @override
  String get aileViewsTitle => 'Kim baktı';

  @override
  String get appTitle => 'Rıhven';

  @override
  String get arkadasAccept => 'Onayla';

  @override
  String arkadasAcceptedNotif(String name) {
    return '$name isteğinizi onayladı. Artık birbirinizi görebilirsiniz.';
  }

  @override
  String get arkadasAddFriend => 'Arkadaş ekle';

  @override
  String get arkadasAddIntro =>
      'Yanınızdaki kişi QR\'ınızı okutsun ya da siz onunkini okutun. İkiniz de onaylayınca konum paylaşımı başlar. QR 10 dakika geçerlidir ve bir kez kullanılır.';

  @override
  String get arkadasAlertDistance => 'Uzaklaşma uyarısı';

  @override
  String arkadasAlertFarBody(String name, int meters) {
    return '$name şu an yaklaşık $meters m uzakta.';
  }

  @override
  String arkadasAlertFarTitle(String name) {
    return '$name uzaklaştı';
  }

  @override
  String get arkadasAlertLost => 'Bağlantı kaybı uyarısı';

  @override
  String arkadasAlertLostBody(String name) {
    return '10 dakikadır $name konumundan haber yok. Son bilinen konumu ekranda.';
  }

  @override
  String get arkadasAlertLostSub =>
      'Bir arkadaşınızdan 10 dakika konum gelmezse';

  @override
  String arkadasAlertLostTitle(String name) {
    return '$name ile bağlantı koptu';
  }

  @override
  String get arkadasAlertOff => 'Kapalı';

  @override
  String get arkadasAlertsNote =>
      'Uyarılar yalnız elde güncel konum varken verilir; eski konumla uzaklaşma uyarısı verilmez.';

  @override
  String get arkadasAlertsTitle => 'Uyarılar';

  @override
  String get arkadasBleLimitedNote =>
      'Bu telefon Bluetooth yayını yapamıyor: başkalarını bulur, ama başkaları onu ancak kendileri bağlanınca görür.';

  @override
  String get arkadasBleNoPermission => 'Bluetooth izni yok';

  @override
  String get arkadasBleNoPermissionNote =>
      'Yakındaki cihazlar (Bluetooth) izni verilmedi. Ayarlardan izin verirseniz internetsiz takip çalışır.';

  @override
  String get arkadasBleOff => 'Bluetooth kapalı';

  @override
  String get arkadasBleOffNote => 'İnternetsiz takip için Bluetooth\'u açın.';

  @override
  String get arkadasBleUnsupported => 'Bluetooth desteklenmiyor';

  @override
  String get arkadasBleUnsupportedNote =>
      'Bu cihazda Bluetooth LE yok. İnternet ve yerel ağ kullanılır.';

  @override
  String get arkadasCancel => 'Vazgeç';

  @override
  String get arkadasChipNoAccount => 'Hesap yok: yalnız çevrimdışı';

  @override
  String get arkadasChipOffline => 'Sunucu: bağlantı yok';

  @override
  String get arkadasChipOnline => 'Sunucu: bağlı';

  @override
  String get arkadasCodeLabel => 'Arkadaşlık kodu';

  @override
  String get arkadasCodeNeedsOnline =>
      'Arkadaşlık kodu için internet ve oturum gerekir.';

  @override
  String get arkadasCodeOfflineNote =>
      'Kodla ekleme internet ister. İnternet yoksa QR kullanın.';

  @override
  String get arkadasCompassNoGps =>
      'Konumunuz bekleniyor. Açık havada GPS daha hızlı bulunur.';

  @override
  String get arkadasCompassNoSensor =>
      'Bu telefonda pusula sensörü yok: ok kuzeye göre gösterilir.';

  @override
  String get arkadasCompassStale =>
      'Bu konum canlı değil. Arkadaşınız o zamandan beri yer değiştirmiş olabilir.';

  @override
  String get arkadasCompassTip =>
      'Telefonu düz tutun. Metal ve mıknatıslardan uzak durun; ok sapıyorsa telefonu 8 çizerek kalibre edin.';

  @override
  String get arkadasDurationAlways => 'Sürekli (ben kapatana kadar)';

  @override
  String get arkadasDurationEndOfDay => 'Gün sonuna kadar';

  @override
  String arkadasDurationHours(int hours) {
    return '$hours saat';
  }

  @override
  String get arkadasDurationTitle => 'Ne kadar süre paylaşılsın?';

  @override
  String get arkadasEmpty => 'Henüz arkadaş eklemediniz';

  @override
  String get arkadasEmptyBody =>
      'Yanınızdaki kişiye QR\'ınızı okutun ya da onun QR\'ını okutun. İnternet gerekmez.';

  @override
  String get arkadasErrCode => 'Kod bulunamadı ya da süresi doldu.';

  @override
  String get arkadasErrExists => 'Bu kişi zaten arkadaşınız.';

  @override
  String get arkadasErrExpired =>
      'QR\'ın süresi dolmuş. Arkadaşınızdan yenisini isteyin.';

  @override
  String get arkadasErrInvalid => 'Geçersiz QR ya da kod.';

  @override
  String get arkadasErrSelf => 'Kendi QR\'ınızı okuttunuz.';

  @override
  String get arkadasError => 'İşlem tamamlanamadı. Tekrar deneyin.';

  @override
  String arkadasFingerprint(String code) {
    return 'Güvenlik kodu: $code';
  }

  @override
  String get arkadasFriendsTitle => 'Arkadaşlarım';

  @override
  String get arkadasGroupAll => 'Tümü';

  @override
  String get arkadasGroupDelete => 'Grubu sil';

  @override
  String get arkadasGroupHint =>
      'Örn. Aile, Oda arkadaşları. Gruplar yalnız bu telefonda tutulur.';

  @override
  String arkadasGroupMembers(int count) {
    return '$count kişi';
  }

  @override
  String get arkadasGroupNew => 'Yeni grup';

  @override
  String arkadasGroupsFor(String name) {
    return '$name hangi gruplarda?';
  }

  @override
  String get arkadasGroupsTitle => 'Aile ve arkadaş grupları';

  @override
  String get arkadasHotspotBadQr => 'Bu bir Wi-Fi QR\'ı değil.';

  @override
  String get arkadasHotspotClose => 'Hotspot\'u kapat';

  @override
  String get arkadasHotspotFailed =>
      'Hotspot açılamadı. Wi-Fi\'ı kapatıp tekrar deneyin.';

  @override
  String get arkadasHotspotIos =>
      'iPhone uygulama içinden hotspot açamaz. Ayarlar > Kişisel Erişim Noktası\'ndan açabilir ya da başkasının hotspot\'una katılabilirsiniz.';

  @override
  String get arkadasHotspotJoin => 'Hotspot QR\'ı okut ve katıl';

  @override
  String arkadasHotspotJoinManual(String ssid, String password) {
    return 'Ayarlar > Wi-Fi\'dan $ssid ağına bağlanın. Şifre: $password';
  }

  @override
  String arkadasHotspotJoined(String ssid) {
    return '$ssid ağına bağlandınız.';
  }

  @override
  String get arkadasHotspotLocationOff => 'Hotspot için konum servisini açın.';

  @override
  String get arkadasHotspotNote =>
      'Hotspot\'a bağlıyken bu telefonun interneti o ağdan geçer; ağda internet yoksa sunucu bağlantısı kesilir, Bluetooth ve yerel ağ çalışmaya devam eder.';

  @override
  String get arkadasHotspotOpen => 'Hotspot aç';

  @override
  String get arkadasHotspotPermission =>
      'Hotspot için konum / yakındaki cihazlar izni gerekli.';

  @override
  String get arkadasHotspotScanHint =>
      'Hotspot\'u açan telefondaki Wi-Fi QR\'ını okutun';

  @override
  String get arkadasIntro =>
      'Rehberden ve kafileden bağımsız olarak eklediğiniz kişilerle konumunuzu karşılıklı paylaşırsınız. İnternet varsa sunucu üzerinden, yoksa Bluetooth ve aynı Wi-Fi ağı üzerinden çalışır. Konumlar şifreli gider.';

  @override
  String get arkadasIosNote =>
      'iPhone\'da en iyi sonuç için uygulamayı açık tutun. Arka plandayken iPhone\'unuz diğer telefonlara Bluetooth ile görünmeyebilir; internet üzerinden paylaşım sürer.';

  @override
  String get arkadasLanBody =>
      'Aynı Wi-Fi ağındaki telefonlar internet olmadan konum paylaşır: otel Wi-Fi\'ı, rehberin ya da bir arkadaşın hotspot\'u. Bluetooth\'tan daha uzak mesafede çalışır.';

  @override
  String get arkadasLanOff => 'Yerel ağ: kapalı';

  @override
  String arkadasLanPeers(int count) {
    return 'Yerel ağ: $count telefon';
  }

  @override
  String get arkadasLanTitle => 'Yerel ağ (hotspot)';

  @override
  String get arkadasLimitAndroid =>
      'Ekran kapalıyken de kalıcı bildirimle çalışır. Pil tasarrufu uygulamayı durdurursa pil ayarlarından \"kısıtlama yok\" seçin.';

  @override
  String get arkadasLimitBattery =>
      'Hareket etmediğinizde tarama ve gönderim seyrekleşir; pil daha az harcanır.';

  @override
  String get arkadasLimitIos =>
      'iPhone: arka planda konum sürer, ama Bluetooth bulunabilirliği azalır. En iyi sonuç için uygulamayı açık tutun.';

  @override
  String get arkadasLimitPrivacy =>
      'Konumlar uçtan uca şifrelidir (AES-256-GCM); sunucu dahil kimse okuyamaz. Geçmiş konum saklanmaz.';

  @override
  String get arkadasLimitRange =>
      'Bluetooth menzili açık alanda 50-100 m, kalabalıkta 20-40 m\'dir. Yerel ağ Wi-Fi kapsamı kadar çalışır.';

  @override
  String get arkadasLimitRelay =>
      'Kafile aktarma: uygulamayı kullanan yakındaki telefonlar şifreli konumları birbirine iletir; böylece menzil dışındaki arkadaşın son konumu da gelebilir. Aktaranlar konumu okuyamaz.';

  @override
  String get arkadasLimitsTitle => 'Bilmeniz gerekenler';

  @override
  String get arkadasLinkInternet => 'İnternet bağlı: canlı takip';

  @override
  String get arkadasLinkNone =>
      'Bağlantı yok: son bilinen konumlar gösteriliyor';

  @override
  String get arkadasLinkOffline =>
      'İnternet yok: Bluetooth ve yerel ağ ile çalışıyor';

  @override
  String get arkadasLinkStopped => 'Takip kapalı';

  @override
  String get arkadasLive => 'Canlı';

  @override
  String get arkadasLocationDenied =>
      'Konum izni verilmedi, paylaşım açılamadı.';

  @override
  String get arkadasMakeCode => 'Kod oluştur';

  @override
  String get arkadasMapHint =>
      'Gri işaretler eski konumdur. Buluşma noktası için haritaya uzun basın.';

  @override
  String get arkadasMapsOpen => 'Mekke ve Medine haritalarını indir';

  @override
  String get arkadasMapsSub => 'İnternet yokken de harita açılır';

  @override
  String get arkadasMapsTitle => 'Çevrimdışı haritalar';

  @override
  String get arkadasMeetingClear => 'Kaldır';

  @override
  String get arkadasMeetingDuration => 'Ne kadar geçerli?';

  @override
  String arkadasMeetingFrom(String name) {
    return '$name belirledi';
  }

  @override
  String get arkadasMeetingHereSub =>
      'Şu anki konumunuz buluşma noktası olur. Haritada uzun basarak başka yer seçebilirsiniz.';

  @override
  String get arkadasMeetingLabel => 'Yer adı';

  @override
  String get arkadasMeetingLabelHint => 'Örn. Kral Fahd kapısı';

  @override
  String get arkadasMeetingMapSub =>
      'Haritada seçtiğiniz yer buluşma noktası olur.';

  @override
  String get arkadasMeetingMine => 'Sizin belirlediğiniz';

  @override
  String get arkadasMeetingNoFriends => 'Önce bir arkadaş ekleyin.';

  @override
  String get arkadasMeetingNoPos =>
      'Konumunuz henüz bulunamadı. Haritada uzun basarak yer seçin.';

  @override
  String arkadasMeetingNotifTitle(String name) {
    return '$name buluşma noktası belirledi';
  }

  @override
  String get arkadasMeetingSend => 'Gönder';

  @override
  String get arkadasMeetingSent => 'Buluşma noktası gönderildi.';

  @override
  String get arkadasMeetingSet => 'Buluşma noktası';

  @override
  String get arkadasMeetingTitle => 'Buluşma noktası';

  @override
  String get arkadasMeetingTo => 'Kimlere gönderilsin?';

  @override
  String arkadasMeetingUntil(String time) {
    return '$time saatine kadar';
  }

  @override
  String get arkadasMenuAlertsOff => 'Uyarıları kapat';

  @override
  String get arkadasMenuAlertsOn => 'Uyarıları aç';

  @override
  String get arkadasMenuCompass => 'Pusula ile bul';

  @override
  String get arkadasMenuGroups => 'Gruplar';

  @override
  String get arkadasMenuMap => 'Haritada göster';

  @override
  String get arkadasMenuRemove => 'Arkadaşlıktan çıkar';

  @override
  String get arkadasMenuRename => 'Yeniden adlandır';

  @override
  String get arkadasMyCode => 'Uzaktaki biri için kod';

  @override
  String get arkadasMyCodeSub =>
      '8 karakterlik kodu telefonla ya da mesajla verin. 10 dakika geçerli, tek kullanımlık. Karşı taraf girince size onay isteği gelir.';

  @override
  String get arkadasMyQr => 'Benim QR\'ım';

  @override
  String get arkadasNoLocation => 'Konum yok';

  @override
  String get arkadasNoLocationSub =>
      'Henüz konum gelmedi. Paylaşımı kapalı olabilir.';

  @override
  String get arkadasNotifText => 'Konumunuz arkadaşlarınızla paylaşılıyor';

  @override
  String get arkadasNotifTitle => 'Arkadaş Takibi açık';

  @override
  String get arkadasPausedByThem => 'Paylaşımı durdurdu';

  @override
  String arkadasPeers(int count) {
    return 'Bluetooth: $count yakın telefon';
  }

  @override
  String get arkadasPending => 'Onay bekliyor';

  @override
  String get arkadasPendingSub => 'Karşı taraf onaylayınca konumu görünür.';

  @override
  String get arkadasQrNote =>
      'İnternet gerekmez. Yalnız güvendiğiniz kişiye gösterin.';

  @override
  String get arkadasQrRenew => 'Yeni QR';

  @override
  String arkadasQrValid(String time) {
    return 'Geçerlilik: $time';
  }

  @override
  String get arkadasQuickSub =>
      'İnternetsiz de: arkadaşlarınızla birbirinizi bulun';

  @override
  String get arkadasRecent => 'Son bilinen';

  @override
  String get arkadasReject => 'Reddet';

  @override
  String get arkadasRemoveBody =>
      'Birbirinizin konumunu artık göremezsiniz. Güvenlik için konum anahtarınız yenilenir; diğer arkadaşlarınız etkilenmez.';

  @override
  String arkadasRemoveTitle(String name) {
    return '$name çıkarılsın mı?';
  }

  @override
  String get arkadasReqBody =>
      'Onaylarsanız birbirinizin konumunu görürsünüz. Onaylamazsanız hiçbir konum paylaşılmaz.';

  @override
  String arkadasReqNotifBody(String name) {
    return '$name konum paylaşmak istiyor. Onaylamak için Arkadaş Takibi\'ni açın.';
  }

  @override
  String get arkadasReqNotifTitle => 'Arkadaşlık isteği';

  @override
  String arkadasReqTitle(String name) {
    return '$name sizi eklemek istiyor';
  }

  @override
  String get arkadasReqVerifying =>
      'İstek doğrulanıyor… Kişinin anahtarı gelince onaylayabilirsiniz.';

  @override
  String get arkadasRequestSent =>
      'İstek gönderildi. Arkadaşınız onaylayınca birbirinizi göreceksiniz.';

  @override
  String get arkadasRequestsTitle => 'Arkadaşlık istekleri';

  @override
  String get arkadasSave => 'Kaydet';

  @override
  String get arkadasScanButton => 'Arkadaşın QR\'ını okut';

  @override
  String get arkadasScanHint =>
      'Arkadaşınızın ekranındaki QR\'ı çerçeveye getirin';

  @override
  String get arkadasScanTitle => 'QR okut ya da kod gir';

  @override
  String get arkadasSettings => 'Ayarlar';

  @override
  String get arkadasShareOff => 'Paylaşım kapalı';

  @override
  String get arkadasShareOffSub =>
      'Ne gönderilir ne alınır. Açtığınızda internet yoksa da Bluetooth ile çalışır.';

  @override
  String get arkadasShareOn => 'Konumum paylaşılıyor';

  @override
  String get arkadasShareOnSub =>
      'Sürekli paylaşım. Arkadaşlarınız sizi görür.';

  @override
  String get arkadasSharePause => 'Duraklat';

  @override
  String get arkadasSharePaused => 'Paylaşım duraklatıldı';

  @override
  String get arkadasSharePausedSub =>
      'Konumunuz gönderilmiyor. Arkadaşlarınızın konumunu görmeye devam edersiniz.';

  @override
  String get arkadasShareStart => 'Paylaşımı aç';

  @override
  String get arkadasShareStop => 'Kapat';

  @override
  String arkadasShareUntil(String time) {
    return 'Geçici paylaşım: $time saatine kadar';
  }

  @override
  String get arkadasSosListen => 'Yakındaki yardım çağrılarını al ve aktar';

  @override
  String get arkadasSosListenSub =>
      'Paylaşım kapalıyken de Bluetooth ve yerel ağ açık kalır: arkadaşınızın ya da kafilenizin internetsiz SOS çağrısı size ulaşır ve sizin telefonunuz onu iletir. Pil kullanımı artar.';

  @override
  String get arkadasSourceBluetooth => 'Bluetooth';

  @override
  String get arkadasSourceInternet => 'İnternet';

  @override
  String get arkadasSourceLan => 'Yerel ağ';

  @override
  String arkadasSourceRelay(int hops) {
    return 'Kafile aktarma ×$hops';
  }

  @override
  String get arkadasStale => 'Eski konum';

  @override
  String get arkadasTabList => 'Liste';

  @override
  String get arkadasTabMap => 'Harita';

  @override
  String get arkadasTempEnded =>
      'Geçici konum paylaşımınız sona erdi ve duraklatıldı.';

  @override
  String get arkadasTitle => 'Arkadaş Takibi';

  @override
  String arkadasUpdated(String time) {
    return 'Güncelleme: $time';
  }

  @override
  String get arkadasVeryClose => 'Çok yakın';

  @override
  String get arkadasWipe => 'Tüm arkadaşlık verisini sil';

  @override
  String get arkadasWipeBody =>
      'Tüm arkadaşlarınız çıkarılır, anahtarlarınız ve son konumlar bu telefondan silinir.';

  @override
  String get arkadasWipeTitle => 'Her şey silinsin mi?';

  @override
  String get arkadasWiped => 'Arkadaşlık verisi silindi.';

  @override
  String get arkadasWipedOffline =>
      'Bu telefondaki veri silindi. İnternet olmadığı için arkadaşlarınıza ayrılma bildirimi gidemedi.';

  @override
  String get authAccountIsAdmin => 'Bu hesap yönetici hesabıdır.';

  @override
  String get authAccountIsGuest => 'Bu hesap misafir hesabıdır.';

  @override
  String get authAdmin => 'Yönetici';

  @override
  String get authApiActMigrate => 'Hesaplar yeni girişe taşındı';

  @override
  String get authApiActSecretReset => 'PIN/şifre yenilendi';

  @override
  String get authApiCancel => 'Vazgeç';

  @override
  String get authApiChangePassword => 'Şifremi değiştir';

  @override
  String get authApiChangePin => 'PIN\'imi değiştir';

  @override
  String get authApiChangeSubtitle =>
      'Giriş için kullandığınız gizli bilgiyi yenileyin';

  @override
  String get authApiCopied => 'Panoya kopyalandı.';

  @override
  String get authApiCopy => 'Kopyala';

  @override
  String get authApiCopyAllCsv => 'Tümünü kopyala (CSV)';

  @override
  String get authApiCreate => 'Oluştur';

  @override
  String get authApiCredName => 'Ad Soyad';

  @override
  String get authApiCredTitle => 'Giriş Bilgileri';

  @override
  String get authApiCredWarningPassword =>
      'Bu şifre yalnızca şimdi görünür; kapatınca bir daha gösterilemez.';

  @override
  String get authApiCredWarningPin =>
      'Bu PIN yalnızca şimdi görünür; kapatınca bir daha gösterilemez.';

  @override
  String get authApiDocWriteFailed =>
      'Hesap açıldı ancak kişi kaydı yazılamadı. Aşağıdaki bilgileri not edin ve formu yeniden kaydedin; aynı hesap kullanılacak.';

  @override
  String get authApiErrAccountDisabled =>
      'Bu hesap devre dışı bırakılmış. Rehberinize veya acentenize başvurun.';

  @override
  String get authApiErrAccountNotReady =>
      'Hesabınızın kaydı henüz tamamlanmamış. Rehberinize veya acentenize başvurun.';

  @override
  String get authApiErrAgencyNotFound => 'Acente bulunamadı.';

  @override
  String get authApiErrForbidden => 'Bu işlem için yetkiniz yok.';

  @override
  String get authApiErrInvalidCredentials =>
      'Kullanıcı ID veya PIN hatalı ya da çok fazla deneme yapıldı; biraz sonra tekrar deneyin.';

  @override
  String get authApiErrInvalidSecret => 'Yeni PIN/şifre kurallara uymuyor.';

  @override
  String authApiErrLocked(int minutes) {
    return 'Çok fazla hatalı deneme yapıldı. Hesap geçici olarak kilitlendi; $minutes dakika sonra tekrar deneyin.';
  }

  @override
  String get authApiErrLockedShort =>
      'Çok fazla hatalı deneme yapıldı. Hesap geçici olarak kilitlendi; biraz sonra tekrar deneyin.';

  @override
  String get authApiErrMigrationDone =>
      'Taşıma tamamlanmış; bu işlem artık kapalı.';

  @override
  String get authApiErrNetwork =>
      'Sunucuya ulaşılamadı. İnternet bağlantınızı kontrol edin.';

  @override
  String get authApiErrNoSecret =>
      'Bu hesabın henüz PIN/şifresi yok. Rehberinizden yeni PIN isteyin.';

  @override
  String get authApiErrNotFound => 'Kullanıcı bulunamadı.';

  @override
  String get authApiErrRateLimited =>
      'Çok fazla deneme yapıldı. Lütfen birkaç dakika sonra tekrar deneyin.';

  @override
  String authApiErrRateLimitedWait(int minutes) {
    return 'Çok fazla deneme yapıldı. Lütfen $minutes dakika sonra tekrar deneyin.';
  }

  @override
  String get authApiErrReauth =>
      'Güvenlik için çıkış yapıp yeniden giriş yapmanız gerekiyor.';

  @override
  String get authApiErrServer =>
      'Sunucuda bir hata oluştu. Lütfen daha sonra tekrar deneyin.';

  @override
  String get authApiErrUnauthenticated =>
      'Oturumunuz doğrulanamadı. Lütfen çıkış yapıp tekrar giriş yapın.';

  @override
  String get authApiErrUnknown => 'Beklenmeyen bir hata oluştu.';

  @override
  String get authApiErrValidation => 'Girilen bilgiler geçersiz.';

  @override
  String get authApiErrWeakSecret =>
      'Bu PIN kolay tahmin edilir (ör. 123456, 111111). Başka bir PIN seçin.';

  @override
  String get authApiErrWrongOldSecret => 'Mevcut PIN/şifre hatalı.';

  @override
  String get authApiFieldRequired => 'Bu alan zorunludur.';

  @override
  String get authApiForgot => 'Kullanıcı ID veya PIN\'imi unuttum';

  @override
  String get authApiForgotBody =>
      'Kullanıcı ID ve PIN\'inizi rehberiniz veya acenteniz verir. Unuttuysanız rehberinize veya acentenize başvurun; size yeni bir PIN oluşturabilirler.';

  @override
  String get authApiForgotTitle => 'Giriş bilgilerinizi mi unuttunuz?';

  @override
  String get authApiHideSecret => 'Gizle';

  @override
  String get authApiLeave => 'Çık';

  @override
  String get authApiLoginIdError =>
      'Kullanıcı ID 7 haneli bir numara olmalıdır.';

  @override
  String get authApiLoginIdLabel => 'Kullanıcı ID';

  @override
  String get authApiLoginIdNone => 'Henüz yok';

  @override
  String authApiMigrateConfirm(int count) {
    return '$count hesap yeni girişe taşınacak ve TC ile giriş kapanacak. Bu işlem geri alınamaz. Devam edilsin mi?';
  }

  @override
  String authApiMigrateCount(int count) {
    return '$count hesap taşınacak.';
  }

  @override
  String get authApiMigrateDesc => 'Kullanıcı ID ve PIN/şifre ile girişe geçiş';

  @override
  String authApiMigrateDone(int count) {
    return '$count hesap taşındı.';
  }

  @override
  String get authApiMigrateDryRun => 'Önizle (değişiklik yapmaz)';

  @override
  String get authApiMigrateIntro =>
      'Kullanıcı ID\'si olmayan tüm hesaplara (esnaf hariç) Kullanıcı ID ve PIN/şifre üretilir ve TC ile giriş kapanır. Bu işlem bir kez yapılır. Önce önizleyin.';

  @override
  String get authApiMigrateLeaveBody =>
      'Giriş bilgileri bir daha gösterilemez. Kopyaladığınızdan emin misiniz?';

  @override
  String get authApiMigrateLeaveTitle => 'Sayfadan çıkılsın mı?';

  @override
  String get authApiMigrateNone => 'Taşınacak hesap yok.';

  @override
  String get authApiMigrateOnceWarning =>
      'DİKKAT: Bu giriş bilgileri yalnızca şimdi gösterilir ve bir daha görüntülenemez. Sayfayı kapatmadan önce \"Tümünü kopyala (CSV)\" ile kopyalayıp güvenli bir yerde saklayın.';

  @override
  String authApiMigratePartial(int count, int failed) {
    return '$count hesap taşındı, $failed hesap taşınamadı. Uyarıları okuyup taşımayı yeniden başlatın.';
  }

  @override
  String get authApiMigrateRun => 'Taşımayı başlat';

  @override
  String get authApiMigrateTitle => 'Hesapları yeni girişe taşı';

  @override
  String get authApiMigrateWarnings => 'Uyarılar';

  @override
  String get authApiMismatch => 'Yeni değerler birbiriyle aynı değil.';

  @override
  String get authApiMustChangePassword =>
      'Güvenliğiniz için size verilen şifreyi şimdi değiştirin.';

  @override
  String get authApiMustChangePin =>
      'Güvenliğiniz için size verilen PIN\'i şimdi değiştirin.';

  @override
  String get authApiNewPassword => 'Yeni şifre';

  @override
  String get authApiNewPin => 'Yeni PIN';

  @override
  String get authApiNotConnected => 'Sunucu henüz bağlı değil.';

  @override
  String get authApiOk => 'Tamam';

  @override
  String get authApiOldPassword => 'Mevcut şifre';

  @override
  String get authApiOldPin => 'Mevcut PIN';

  @override
  String get authApiPasswordChanged => 'Şifreniz değiştirildi.';

  @override
  String get authApiPasswordError => 'Şifre en az 8 karakter olmalıdır.';

  @override
  String get authApiPasswordLabel => 'Şifre';

  @override
  String get authApiPinChanged => 'PIN\'iniz değiştirildi.';

  @override
  String get authApiPinError => 'PIN 6 haneli bir sayı olmalıdır.';

  @override
  String get authApiPinLabel => 'PIN';

  @override
  String get authApiReloginPassword =>
      'Şifre değiştirildi. Güvenlik için tüm oturumlar kapatıldı; yeni şifre ile giriş yapın.';

  @override
  String get authApiReloginPin =>
      'PIN değiştirildi. Güvenlik için tüm oturumlar kapatıldı; yeni PIN ile giriş yapın.';

  @override
  String get authApiRepeatPassword => 'Yeni şifre (tekrar)';

  @override
  String get authApiRepeatPin => 'Yeni PIN (tekrar)';

  @override
  String get authApiResetPassword => 'Yeni şifre ver';

  @override
  String authApiResetPasswordConfirm(String name) {
    return '$name için yeni şifre oluşturulsun mu? Eski şifre geçersiz olur.';
  }

  @override
  String get authApiResetPin => 'Yeni PIN ver';

  @override
  String authApiResetPinConfirm(String name) {
    return '$name için yeni PIN oluşturulsun mu? Eski PIN geçersiz olur.';
  }

  @override
  String get authApiSameAsOld => 'Yeni değer mevcut olanla aynı olamaz.';

  @override
  String get authApiSave => 'Kaydet';

  @override
  String get authApiShareIntro => 'Rıhven giriş bilgileriniz';

  @override
  String get authApiShareWhatsapp => 'WhatsApp ile paylaş';

  @override
  String get authApiShowSecret => 'Göster';

  @override
  String get authApiSoon => 'Yakında';

  @override
  String get authApiViewAs => 'Kullanıcı gözünden görüntüle';

  @override
  String get authApiViewAsSoon => 'Bu özellik yakında aktif olacak';

  @override
  String get authFbErrIdUnavailable =>
      'Kullanıcı ID üretilemedi. Lütfen tekrar deneyin.';

  @override
  String get authFbErrInvalidCredentials => 'Kullanıcı ID veya şifre hatalı.';

  @override
  String get authFbErrWeakPassword =>
      'Bu şifre kolay tahmin edilir (ör. 12345678, yalnız rakam, ardışık veya tekrarlı karakterler). Harf ve rakam karıştırarak başka bir şifre seçin.';

  @override
  String get authFbErrWrongOldPassword => 'Mevcut şifre hatalı.';

  @override
  String get authFbForgot => 'Kullanıcı ID veya şifremi unuttum';

  @override
  String get authFbForgotBody =>
      'Kullanıcı ID ve şifrenizi rehberiniz veya acenteniz verir. Unuttuysanız rehberinize veya acentenize başvurun.';

  @override
  String get authFbResetUnavailable =>
      'Şifre sıfırlama sunucu kurulunca açılacak.';

  @override
  String get authFieldRequired => 'Bu alan boş bırakılamaz';

  @override
  String get authGreeting => 'Selamün Aleyküm!';

  @override
  String get authGuest => 'Misafir';

  @override
  String get authKvkkAbroadBody =>
      'Hizmetin çalışması için gerekli ölçüde yurt dışındaki sağlayıcılara aktarılır: Google (giriş, bildirim, çökme kayıtları, konuşma tanıma), Apple (giriş, bildirim, konuşma tanıma), LiveKit (telsiz sesi, kaydedilmez), OpenStreetMap (cami araması ve harita görüntüleme: IP adresi ve bakılan bölge), döviz ve hava durumu servisleri (ExchangeRate-API, jsDelivr, Cloudflare, MET Norway: yalnız IP adresi). Aktarım KVKK md. 9\'daki güvencelerle yapılır.';

  @override
  String get authKvkkAbroadTitle => 'Yurt Dışına Veri Aktarımı:';

  @override
  String get authKvkkAccept => 'Okudum';

  @override
  String get authKvkkCheckbox => 'KVKK Aydınlatma Metni\'ni okudum';

  @override
  String get authKvkkControllerBody =>
      'HEKZAPOT SOFTWARE, Bahçesaray Mah. Necmettin Erbakan Blv. No: 13/2, Merkez / Aksaray';

  @override
  String get authKvkkControllerTitle => 'Veri Sorumlusu:';

  @override
  String get authKvkkDataBody =>
      'Kimlik (ad, soyad; acenteli kayıtta T.C. kimlik no, cinsiyet, doğum tarihi), iletişim (e-posta, telefon), yolculuk (sefer, otel, oda), bireysel hesapta sizin girdiğiniz konaklama (otel adı, adresi, telefonu, konumu, tarihler), yaşadığınız şehir ve ülke, acil durum kişisinin adı ve telefonu, konum (paylaşımı açtığınızda), mesajlar ve paylaştığınız içerik, satın alma ve esnaf işlemleri, cihaz ve çökme kayıtları.';

  @override
  String get authKvkkDataTitle => 'İşlenen Kişisel Veriler:';

  @override
  String get authKvkkFullText => 'Tam metni oku';

  @override
  String get authKvkkLocationBody =>
      'Konumunuz yalnız siz paylaşımı açtığınızda, uygulama kapalıyken de (arka planda) işlenir ve yalnız seçtiğiniz kişilerle, acenteli yolculukta acentenizle paylaşılır. Bunun için ayrıca açık rızanız istenir; paylaşımı istediğiniz zaman kapatabilirsiniz. Kıble ve vakit için kullanılan anlık konum saklanmaz.';

  @override
  String get authKvkkLocationTitle => 'Konum Bilgisi:';

  @override
  String get authKvkkMethodBody =>
      'Uygulama üzerinden elektronik ortamda toplanır. Hesap ve hizmetler sözleşmenin ifasına (KVKK md. 5/2-c), güvenlik meşru menfaate (md. 5/2-f), mali kayıtlar hukuki yükümlülüğe (md. 5/2-ç), konum paylaşımı ve SOS açık rızanıza (md. 5/1) dayanır.';

  @override
  String get authKvkkMethodTitle => 'Toplanma Yöntemi ve Hukuki Sebebi:';

  @override
  String get authKvkkPurposeBody =>
      'Hesabınızın açılması ve yönetimi, umre rehberliği hizmetleri, otelinize yol tarifi ve acil durumda yakınınıza ulaşılması, acenteli yolculukta kafile organizasyonu ve duyurular, konum paylaşımı ve SOS, mesajlaşma ve telsiz, paket satışı, bildirimler, güvenlik ve hataların giderilmesi.';

  @override
  String get authKvkkPurposeTitle => 'İşlenme Amaçları:';

  @override
  String get authKvkkReject => 'Kapat';

  @override
  String get authKvkkRequired =>
      'Devam etmek için KVKK Aydınlatma Metni\'ni okuyun.';

  @override
  String get authKvkkRightsBody =>
      'KVKK md. 11 kapsamında verilerinizin işlenip işlenmediğini öğrenme, bilgi isteme, düzeltme, silme, aktarılan kişileri bilme, itiraz ve zararın giderilmesini isteme haklarınız vardır. Başvuru: info@rihven.com veya hekzapotsoftwaree@gmail.com';

  @override
  String get authKvkkRightsTitle => 'KVKK Kapsamındaki Haklarınız:';

  @override
  String get authKvkkTitle => 'KVKK Aydınlatma Metni';

  @override
  String get authKvkkTransferBody =>
      'Verileriniz Türkiye\'deki sunucularımızda saklanır. Acenteniz ve rehberiniz, konum paylaştığınız kişiler, hizmet sağlayıcılarımız ve talep hâlinde yetkili makamlarla paylaşılır. Verileriniz satılmaz, reklam için kullanılmaz.';

  @override
  String get authKvkkTransferTitle => 'Kişisel Verilerin Aktarılması:';

  @override
  String get authLoginButton => 'Giriş Yap';

  @override
  String get authLoginFailed => 'Giriş yapılırken bir hata oluştu.';

  @override
  String get authLoginType => 'Giriş Tipi';

  @override
  String get authNoInternet =>
      'İnternet bağlantısı yok. Lütfen bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get authOr => 'veya';

  @override
  String get authSplashCheckingInternet =>
      'İnternet bağlantısı kontrol ediliyor...';

  @override
  String get authSplashDataLoadFailed =>
      'Veriler yüklenemedi. Lütfen internet bağlantınızı kontrol edin.';

  @override
  String get authSplashDataNotFound =>
      'Veriler bulunamadı. Lütfen internet bağlantınızı kontrol edin.';

  @override
  String get authSplashDataStale =>
      'Verileriniz güncel değil. Lütfen internet bağlantınızı kontrol edin.';

  @override
  String get authSplashLoadingData => 'Veriler yükleniyor...';

  @override
  String get authSplashLoadingLocal => 'Yerel veriler yükleniyor...';

  @override
  String get authSplashLoadingUser => 'Kullanıcı bilgileri yükleniyor...';

  @override
  String get authSplashNoInternetLogin =>
      'İnternet bağlantısı yok. Lütfen Kullanıcı ID\'niz ile giriş yapın.';

  @override
  String get authSplashOfflineStart => 'Offline modda başlatılıyor...';

  @override
  String get authSplashPleaseLogin =>
      'Lütfen Kullanıcı ID\'niz ile giriş yapın.';

  @override
  String get authSplashUserNotFound => 'Kullanıcı bulunamadı.';

  @override
  String get authTagline => 'Kutsal Yolculukta\nYanınızdaki Rehber';

  @override
  String get authTcLabel => 'TC Kimlik No';

  @override
  String get authTcLengthError => 'TC kimlik numarası 11 haneli olmalıdır';

  @override
  String get authTooManyRequests =>
      'Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin.';

  @override
  String get authUserDisabled => 'Bu hesap devre dışı bırakılmış.';

  @override
  String get authUserNotFound => 'Kullanıcı bulunamadı. Lütfen kayıt olun.';

  @override
  String get ayetAraCardSubtitle => 'Arapça metinle Kur\'an\'da ara';

  @override
  String ayetAraCount(int count) {
    return '$count ayet';
  }

  @override
  String ayetAraCountLimited(int total, int shown) {
    return '$total ayet bulundu, ilk $shown gösteriliyor';
  }

  @override
  String get ayetAraEmpty =>
      'Eşleşen ayet bulunamadı. Daha kısa ya da farklı bir kelime deneyin.';

  @override
  String get ayetAraHint => 'Arapça kelime yazın (ör. الرحمن)';

  @override
  String get ayetAraIntro =>
      'Ayetin içinden birkaç kelimeyi Arapça yazın; hareke koymanız gerekmez. Arama internetsiz çalışır, sonuca dokununca mushafta o ayet açılır.';

  @override
  String get ayetAraSource =>
      'Metin: Tanzil Quran Text (Uthmani), CC BY 3.0 — tanzil.net. Metin değiştirilmeden gösterilir.';

  @override
  String get ayetAraTitle => 'Ayet Ara';

  @override
  String get ayetDuvarApplied => 'Duvar kâğıdı güncellendi';

  @override
  String get ayetDuvarApplyFailed =>
      'Duvar kâğıdı ayarlanamadı. Telefonun buna izin vermiyor olabilir.';

  @override
  String get ayetDuvarApplyNow => 'Şimdi uygula';

  @override
  String get ayetDuvarBadgeOff => 'KAPALI';

  @override
  String get ayetDuvarBadgeOn => 'AÇIK';

  @override
  String get ayetDuvarBrand => 'RIHVEN · VAKİT AYETLERİ';

  @override
  String get ayetDuvarChange => 'Değiştir';

  @override
  String get ayetDuvarChoose => 'Konum seç';

  @override
  String get ayetDuvarEnable => 'Vakit ayetlerini aç';

  @override
  String get ayetDuvarEnableSub =>
      'Duvar kâğıdın vakit girince kendiliğinden değişir';

  @override
  String get ayetDuvarIntro =>
      'Her namaz vakti girdiğinde ana ekranına ve kilit ekranına o vakte uygun bir ayet ve görsel yerleşir. Uygulama kapalıyken de çalışır.';

  @override
  String get ayetDuvarIosNote =>
      'Bu cihazda uygulamalar duvar kâğıdını değiştiremediği için özellik kullanılamıyor.';

  @override
  String get ayetDuvarLocation => 'Vakitler';

  @override
  String get ayetDuvarLocationNone => 'Önce vakitler için konum seç';

  @override
  String get ayetDuvarNotifBody =>
      'Yeni ayetler hazırlansın diye Rıhven\'i bir kez aç.';

  @override
  String get ayetDuvarNotifTitle => 'Vakit ayetleri bitmek üzere';

  @override
  String get ayetDuvarNow => 'Şu an';

  @override
  String get ayetDuvarOff =>
      'Vakit ayetleri kapatıldı. Duvar kâğıdın şimdiki haliyle kalır.';

  @override
  String get ayetDuvarOn => 'Vakit ayetleri açıldı';

  @override
  String get ayetDuvarPermBattery => 'Pil kısıtlaması';

  @override
  String get ayetDuvarPermBatterySub =>
      'Bazı telefonlar arka plandaki işleri durdurur. Listede Rıhven\'i bulup \"Kısıtlama yok\" seç.';

  @override
  String get ayetDuvarPermExact => 'Alarm ve hatırlatıcı izni';

  @override
  String get ayetDuvarPermExactSub =>
      'Vakit girdiği dakika değişmesi için. Kapalıysa birkaç dakika gecikebilir.';

  @override
  String get ayetDuvarPermGrant => 'İzin ver';

  @override
  String get ayetDuvarPermGranted => 'Açık';

  @override
  String get ayetDuvarPermOpen => 'Ayarları aç';

  @override
  String get ayetDuvarPermTitle => 'Tam vaktinde değişsin';

  @override
  String get ayetDuvarPreparing => 'Ayetler hazırlanıyor…';

  @override
  String get ayetDuvarPreview => 'Sıradaki duvar kâğıdın';

  @override
  String get ayetDuvarShortcutSub => 'Her vakitte ekranında yeni bir ayet';

  @override
  String get ayetDuvarSlotAksam => 'Akşam vakti';

  @override
  String get ayetDuvarSlotIkindi => 'İkindi vakti';

  @override
  String get ayetDuvarSlotImsak => 'Sabah vakti';

  @override
  String get ayetDuvarSlotOgle => 'Öğle vakti';

  @override
  String get ayetDuvarSlotYatsi => 'Yatsı vakti';

  @override
  String get ayetDuvarSource =>
      'Meal: Diyanet İşleri Başkanlığı. Arapça metin ve meal quran.com\'dan alınmıştır.';

  @override
  String get ayetDuvarStyle => 'Görsel';

  @override
  String get ayetDuvarStyleMix => 'Karışık';

  @override
  String get ayetDuvarStyleMixSub => 'Gökyüzü ve fotoğraflar sırayla';

  @override
  String get ayetDuvarStylePhoto => 'Harem fotoğrafları';

  @override
  String get ayetDuvarStylePhotoSub =>
      'Mescid-i Haram, Mescid-i Nebevî, Kuba, Hira…';

  @override
  String get ayetDuvarStyleSky => 'Vakte uygun gökyüzü';

  @override
  String get ayetDuvarStyleSkySub =>
      'Sabahta tan yeri, akşamda gün batımı, yatsıda hilal';

  @override
  String get ayetDuvarTarget => 'Nerede görünsün?';

  @override
  String get ayetDuvarTargetBoth => 'İkisi de';

  @override
  String get ayetDuvarTargetHome => 'Ana ekran';

  @override
  String get ayetDuvarTargetLock => 'Kilit ekranı';

  @override
  String get ayetDuvarTitle => 'Vakit Ayetleri';

  @override
  String get ayetDuvarUpcoming => 'Sıradaki vakitler';

  @override
  String get bireyselAccountBadge => 'Bireysel hesap';

  @override
  String get bireyselAgencyOnlyBody =>
      'Bu özellik anlaşmalı acentelerle seyahat eden hacılara sunulur.';

  @override
  String get bireyselAgencyOnlyTitle => 'Acente hacılarına özel';

  @override
  String get bireyselAppleContinue => 'Apple ile Giriş Yap';

  @override
  String get bireyselAppleErrUnavailable =>
      'Apple ile giriş şu anda kullanılamıyor. Lütfen daha sonra tekrar deneyin.';

  @override
  String get bireyselConsentSaveFailed =>
      'Tercihiniz kaydedilemedi. Lütfen tekrar deneyin.';

  @override
  String get bireyselDeleteAccount => 'Hesabımı sil';

  @override
  String get bireyselDeleteAccountSub =>
      'Hesabınız ve bilgileriniz kalıcı olarak silinir';

  @override
  String get bireyselDeleteAuthPartial =>
      'Verileriniz silindi, hesap kaydı kapatılamadı; tekrar giriş yapıp vazgeçerseniz tamamen silinir.';

  @override
  String get bireyselDeleteConfirmBody =>
      'Hesabınız, profil bilgileriniz ve kurduğunuz Toplu Hatim grupları kalıcı olarak silinir; üyesi olduğunuz gruplardan ayrılırsınız. Bu işlem geri alınamaz.\n\nDevam etmek için Google hesabınızla yeniden doğrulama istenecek.';

  @override
  String get bireyselDeleteConfirmButton => 'Kalıcı olarak sil';

  @override
  String get bireyselDeleteConfirmTitle => 'Hesabınız silinsin mi?';

  @override
  String get bireyselDeleteFailed => 'Hesap silinemedi. Lütfen tekrar deneyin.';

  @override
  String get bireyselDeleteHatimFailed =>
      'Toplu Hatim gruplarınızdan çıkılamadı; hesabınız silinmedi. Lütfen tekrar deneyin.';

  @override
  String get bireyselDeleteOffline =>
      'Hesap silmek için internet bağlantısı gerekir. Lütfen bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get bireyselDeleteRecentLogin =>
      'Güvenlik için çıkış yapıp yeniden giriş yapın, sonra tekrar deneyin.';

  @override
  String get bireyselDeleteWrongAccount =>
      'Lütfen bu uygulamada kullandığınız Google hesabını seçin.';

  @override
  String get bireyselDeleted => 'Hesabınız silindi.';

  @override
  String get bireyselDeleting => 'Hesabınız siliniyor…';

  @override
  String get bireyselEmail => 'E-posta';

  @override
  String get bireyselErrAccountExists =>
      'Bu e-posta adresi başka bir giriş yöntemiyle kayıtlı.';

  @override
  String get bireyselErrEmailUnverified =>
      'Google hesabınızın e-posta adresi doğrulanmamış.';

  @override
  String get bireyselErrGeneric =>
      'Google ile giriş yapılamadı. Lütfen tekrar deneyin.';

  @override
  String get bireyselErrUnavailable =>
      'Google ile giriş şu anda kullanılamıyor. Lütfen daha sonra tekrar deneyin.';

  @override
  String get bireyselGoogleContinue => 'Google ile devam et';

  @override
  String get bireyselJoinAgency => 'Acenteme katıl';

  @override
  String get bireyselJoinAgencySnack =>
      'Bu özellik yakında kullanıma açılacak.';

  @override
  String get bireyselJoinAgencySub =>
      'Acentenizle eşleşin, sefer bilgileriniz uygulamaya gelsin';

  @override
  String get bireyselLocationConsentBody =>
      'İsteğe bağlı. Konum gerektiren özellikler için izin verirsiniz; dilediğiniz zaman profilden değiştirebilirsiniz.';

  @override
  String get bireyselLocationConsentTitle => 'Konum için açık rıza';

  @override
  String get bireyselNameError => 'Ad soyad 2 ile 60 karakter arasında olmalı';

  @override
  String get bireyselNameLabel => 'Ad Soyad';

  @override
  String get bireyselOrDivider => 'veya acentenizin verdiği bilgilerle girin';

  @override
  String get bireyselRegisterButton => 'Kaydı tamamla';

  @override
  String get bireyselRegisterFailed =>
      'Kayıt tamamlanamadı. Lütfen tekrar deneyin.';

  @override
  String get bireyselRegisterIntro =>
      'Hoş geldiniz! Hesabınızı oluşturmak için birkaç bilgi gerekiyor.';

  @override
  String get bireyselRegisterTitle => 'Kaydı Tamamla';

  @override
  String bireyselSignedInAs(String email) {
    return 'Google hesabı: $email';
  }

  @override
  String bireyselSignedInAsApple(String email) {
    return 'Apple hesabı: $email';
  }

  @override
  String get camiApprove => 'Onayla ve yayınla';

  @override
  String get camiArchitect => 'Mimar';

  @override
  String camiAway(String d) {
    return '$d';
  }

  @override
  String get camiBuilt => 'Yapım';

  @override
  String get camiCall => 'Ara';

  @override
  String get camiCapacity => 'Kapasite';

  @override
  String camiCapacityValue(String v) {
    return '$v kişi';
  }

  @override
  String get camiClosest => 'En yakın cami';

  @override
  String get camiDenomination => 'Mezhep';

  @override
  String get camiDirections => 'Yol tarifi';

  @override
  String get camiEditInfo => 'Bilgileri düzenle';

  @override
  String get camiFeatAblution => 'Abdesthane / WC';

  @override
  String get camiFeatAc => 'Klima / ısıtma';

  @override
  String get camiFeatAccessible => 'Engelli erişimi';

  @override
  String get camiFeatFuneral => 'Gasilhane / cenaze';

  @override
  String get camiFeatKids => 'Çocuk alanı';

  @override
  String get camiFeatLibrary => 'Kütüphane';

  @override
  String get camiFeatParking => 'Otopark';

  @override
  String get camiFeatQuranCourse => 'Kur\'an kursu';

  @override
  String get camiFeatWomen => 'Kadınlar bölümü';

  @override
  String get camiFeatYouth => 'Gençlik merkezi';

  @override
  String get camiFeatures => 'Cami Özellikleri';

  @override
  String get camiFoundation => 'Vakıf / Dernek';

  @override
  String get camiFoundationName => 'Vakıf / dernek adı';

  @override
  String get camiGo => 'Yol tarifi';

  @override
  String get camiHistory => 'Tarihçe';

  @override
  String get camiIbanCopied => 'IBAN kopyalandı';

  @override
  String get camiInfoPublished => 'Cami bilgileri yayınlandı';

  @override
  String get camiLibraryReading => 'Kütüphane / okuma salonu';

  @override
  String get camiLoadError =>
      'Camiler yüklenemedi. İnternet bağlantınızı kontrol edin.';

  @override
  String get camiLoginRequired => 'Bilgi eklemek için giriş yapın.';

  @override
  String get camiNearby => 'Çevredeki İmkanlar';

  @override
  String get camiNearbyFoundations => 'Yakındaki vakıf ve dernekler';

  @override
  String get camiNearestTitle => 'En Yakın Cami';

  @override
  String get camiNoFeatureInfo =>
      'Bu cami için henüz özellik bilgisi girilmemiş. Biliyorsanız aşağıdan ekleyebilirsiniz.';

  @override
  String get camiNoFoundationInfo => 'Vakıf veya dernek bilgisi girilmemiş.';

  @override
  String get camiNoNearbyRecord => 'Yakında kayıtlı bir yer bulunamadı.';

  @override
  String get camiNoneFound => 'Yakınlarda kayıtlı cami bulunamadı.';

  @override
  String get camiNotes => 'Ek Bilgiler';

  @override
  String get camiNotesHint => 'Cuma vaazı, cemaat, ulaşım vb.';

  @override
  String get camiOpenAppSettings => 'Uygulama ayarlarını aç';

  @override
  String get camiOpenLocationSettings => 'Konum ayarlarını aç';

  @override
  String get camiOperator => 'Yöneten kurum';

  @override
  String camiParkCapacity(int n) {
    return '$n araç';
  }

  @override
  String get camiParkFree => 'Ücretsiz';

  @override
  String get camiParkMulti => 'Katlı';

  @override
  String get camiParkPaid => 'Ücretli';

  @override
  String get camiParkPrivate => 'Özel';

  @override
  String get camiParkUnderground => 'Kapalı';

  @override
  String camiPendingSuggestions(int n) {
    return 'Bekleyen öneriler ($n)';
  }

  @override
  String get camiPhone => 'Telefon';

  @override
  String get camiPublish => 'Yayınla';

  @override
  String get camiReadMore => 'Devamını oku';

  @override
  String get camiReject => 'Reddet';

  @override
  String get camiSaveError => 'Kaydedilemedi, tekrar deneyin.';

  @override
  String get camiSearching => 'Çevrenizdeki camiler aranıyor…';

  @override
  String get camiSendSuggestion => 'Öneri gönder';

  @override
  String get camiShare => 'Paylaş';

  @override
  String get camiShortcutSub => 'Konumunuza göre';

  @override
  String get camiSourceNote =>
      'Veriler: OpenStreetMap katkıcıları, Vikipedi ve Rihven kullanıcıları. Eksik veya yanlış bilgiyi düzeltebilirsiniz.';

  @override
  String get camiSuggestInfo => 'Bilgi ekle / düzelt';

  @override
  String get camiSuggestNote =>
      'Gönderdiğiniz bilgiler yönetici onayından sonra yayınlanır.';

  @override
  String get camiSuggestionSent => 'Öneriniz gönderildi, teşekkürler!';

  @override
  String get camiToilets => 'Umumi tuvalet';

  @override
  String get camiUnnamed => 'Cami / Mescit';

  @override
  String camiWalkMinutes(int dk) {
    return '$dk dk yürüme';
  }

  @override
  String get camiWater => 'Çeşme / içme suyu';

  @override
  String get camiWebsite => 'Web sitesi';

  @override
  String get canliBadge => 'CANLI';

  @override
  String get canliCardSubtitle => 'Mekke ve Medine\'den 24 saat canlı yayın';

  @override
  String get canliChannelMecca => 'KSA Qur\'an TV — resmî kanal';

  @override
  String get canliChannelMedina =>
      'Sunnah TV — resmî kanal (Suudi Radyo ve TV Kurumu)';

  @override
  String get canliDataNote =>
      'Yayın YouTube\'da, resmî kanalda açılır ve internet gerektirir. Mobil veride yüksek kalitede saatte yüzlerce MB harcayabilir.';

  @override
  String get canliError => 'Yayın şu an açılamadı.';

  @override
  String get canliFullscreen => 'Tam ekran';

  @override
  String get canliOfficialNote =>
      'Rıhven yayını kendisi barındırmaz; yalnız resmî kanala yönlendirir.';

  @override
  String get canliPaused => 'KAPALI';

  @override
  String get canliPausedLong => 'Yayın geçici olarak kapalı';

  @override
  String get canliTitle => 'Haremeyn Canlı';

  @override
  String get canliWatch => 'Resmî kanalda canlı izle';

  @override
  String get ccActAgencyCreate => 'Acente eklendi';

  @override
  String get ccActAgencyDelete => 'Acente silindi';

  @override
  String get ccActAgencyUpdate => 'Acente güncellendi';

  @override
  String get ccActContentUpdate => 'İçerik güncelledi';

  @override
  String get ccActCouponCreate => 'Kupon oluşturuldu';

  @override
  String get ccActCouponDelete => 'Kupon silindi';

  @override
  String get ccActCouponUpdate => 'Kupon güncellendi';

  @override
  String get ccActEntitlementUpdate => 'Paket hakkı güncelledi';

  @override
  String get ccActFinanceSettings => 'Finans ayarları değişti';

  @override
  String get ccActHatimModerate => 'Toplu Hatim moderasyonu';

  @override
  String get ccActMerchantCreate => 'Esnaf hesabı açıldı';

  @override
  String get ccActMessageSend => 'Acenteye mesaj gönderildi';

  @override
  String get ccActPaymentsToggle => 'Demo ödeme anahtarını değiştirdi';

  @override
  String get ccActPlatformSettings => 'Platform ayarlarını güncelledi';

  @override
  String get ccActPointsBulk => 'Toplu puan yüklendi';

  @override
  String get ccActPointsGrant => 'Puan hareketi eklendi';

  @override
  String get ccActPointsRevert => 'Puan hareketi geri alındı';

  @override
  String get ccActReviewModerate => 'Değerlendirme moderasyonu';

  @override
  String get ccActRiskReview => 'Risk alarmı incelendi';

  @override
  String get ccActRoleChange => 'Rol değiştirildi';

  @override
  String get ccActSettlementPaid => 'Hak ediş ödendi';

  @override
  String get ccActSettlementUpdate => 'Hak ediş güncellendi';

  @override
  String get ccActShopCreate => 'Dükkan eklendi';

  @override
  String get ccActShopDelete => 'Dükkan silindi';

  @override
  String get ccActShopToggle => 'Dükkan aktifliği değişti';

  @override
  String get ccActShopUpdate => 'Dükkan güncellendi';

  @override
  String get ccActTxCancel => 'İşlem iptal edildi';

  @override
  String get ccActUserCreate => 'Kullanıcı oluşturuldu';

  @override
  String get ccActUserDelete => 'Kullanıcı silindi';

  @override
  String get ccActUserUpdate => 'Kullanıcı güncellendi';

  @override
  String ccAgoDays(int count) {
    return '$count gün önce';
  }

  @override
  String ccAgoHours(int count) {
    return '$count sa önce';
  }

  @override
  String ccAgoMinutes(int count) {
    return '$count dk önce';
  }

  @override
  String get ccAgoNow => 'az önce';

  @override
  String get ccAnAvgBasket => 'Ortalama sepet';

  @override
  String get ccAnAvgRating => 'Ortalama puan';

  @override
  String get ccAnBusyHours => 'Saatlere göre yoğunluk';

  @override
  String get ccAnCancelRate => 'İptal oranı';

  @override
  String get ccAnCommission => 'Komisyon';

  @override
  String get ccAnCommissionGenerated => 'Üretilen komisyon';

  @override
  String get ccAnComplaintBadge => 'Şikâyet';

  @override
  String get ccAnComplaints => 'Şikâyet';

  @override
  String get ccAnConversion => 'Dönüşüm (işlem / görüntülenme)';

  @override
  String get ccAnConversionShort => 'Dönüşüm';

  @override
  String get ccAnCouponDiscount => 'Kupon indirimi';

  @override
  String get ccAnDailySales => 'Günlük satış';

  @override
  String get ccAnDailyVolume => 'Günlük net hacim';

  @override
  String get ccAnDau => 'Günlük aktif (DAU)';

  @override
  String get ccAnDiscount => 'Esnaf indirimi';

  @override
  String get ccAnGross => 'Brüt ciro';

  @override
  String get ccAnGuest => 'Misafir';

  @override
  String get ccAnInactive => 'Pasif';

  @override
  String get ccAnLatestReviews => 'Son değerlendirmeler ve şikâyetler';

  @override
  String get ccAnLoadError => 'Veriler yüklenemedi. Aşağı çekerek yenileyin.';

  @override
  String get ccAnMau => 'Aylık aktif (MAU)';

  @override
  String get ccAnMonthlyNewUsers => 'Aylık yeni kullanıcı (son 12 ay)';

  @override
  String get ccAnMonthlyVolume => 'Aylık net hacim';

  @override
  String get ccAnMostViewed => 'En çok görüntülenen esnaf';

  @override
  String get ccAnMpAll => 'Tüm esnaf';

  @override
  String get ccAnMpPodium => 'En Popüler Esnaf';

  @override
  String get ccAnMpSubtitle => 'Satış, puan, şikâyet ve dönüşüm';

  @override
  String get ccAnMpTitle => 'Esnaf Performansı';

  @override
  String get ccAnNet => 'Net ciro';

  @override
  String get ccAnNewUsers => 'Dönemde yeni kullanıcı';

  @override
  String get ccAnNoAccess => 'Bu bölüme erişim yetkiniz yok.';

  @override
  String get ccAnNoAgency => 'Acentesiz';

  @override
  String get ccAnNoComment => '(yorum yazılmamış)';

  @override
  String get ccAnNoData => 'Bu dönemde veri yok.';

  @override
  String get ccAnNoReviews => 'Bu dönemde değerlendirme yok.';

  @override
  String get ccAnNoShops => 'Henüz anlaşmalı esnaf yok.';

  @override
  String get ccAnOpenMerchantPerf => 'Esnaf performansı';

  @override
  String get ccAnPayCard => 'Kart';

  @override
  String get ccAnPayCash => 'Nakit';

  @override
  String get ccAnPayPoints => 'Puan';

  @override
  String get ccAnPaymentSplit => 'Ödeme yöntemi dağılımı';

  @override
  String get ccAnPeriodAll => 'Tümü';

  @override
  String get ccAnPeriodMonth => '30 gün';

  @override
  String get ccAnPeriodQuarter => '90 gün';

  @override
  String get ccAnPeriodToday => 'Bugün';

  @override
  String get ccAnPeriodWeek => '7 gün';

  @override
  String get ccAnPeriodYear => '1 yıl';

  @override
  String get ccAnPointsEarned => 'Kazanılan puan';

  @override
  String get ccAnPointsFlow => 'Puan akışı';

  @override
  String get ccAnPointsNet => 'Net puan';

  @override
  String get ccAnPointsSpent => 'Harcanan puan';

  @override
  String get ccAnRatingDist => 'Puan dağılımı';

  @override
  String get ccAnRefresh => 'Yenile';

  @override
  String ccAnReviewCount(int count) {
    return '$count değerlendirme';
  }

  @override
  String get ccAnRoleAgencyAdmin => 'Acente Admini';

  @override
  String get ccAnRoleFinance => 'Muhasebe';

  @override
  String get ccAnRoleGuest => 'Misafir';

  @override
  String get ccAnRoleManager => 'Yönetici';

  @override
  String get ccAnRoleMerchant => 'Esnaf';

  @override
  String get ccAnRoleOther => 'Diğer';

  @override
  String get ccAnRoleSuperAdmin => 'Süper Admin';

  @override
  String get ccAnRoleSupport => 'Destek';

  @override
  String get ccAnSecTrends => 'Trendler';

  @override
  String get ccAnSecUsage => 'Kullanım';

  @override
  String get ccAnSecVolume => 'İşlem hacmi';

  @override
  String ccAnShopsCount(int count) {
    return '$count dükkan';
  }

  @override
  String get ccAnSortComplaints => 'Şikâyet';

  @override
  String get ccAnSortRating => 'Puan';

  @override
  String get ccAnSortRevenue => 'Ciro';

  @override
  String get ccAnSortTx => 'İşlem';

  @override
  String get ccAnSortViews => 'Görüntülenme';

  @override
  String get ccAnStickiness => 'Bağlılık (DAU/MAU)';

  @override
  String get ccAnSubtitle => 'Kullanım, işlem hacmi ve trendler';

  @override
  String get ccAnTitle => 'Analiz & BI';

  @override
  String get ccAnTopCategories => 'Kategorilere göre ciro';

  @override
  String get ccAnTopShopsByRevenue => 'En yüksek cirolu esnaf';

  @override
  String get ccAnTopShopsByTx => 'En çok işlem yapan esnaf';

  @override
  String get ccAnTotalUsers => 'Toplam kullanıcı';

  @override
  String get ccAnTxCount => 'İşlem sayısı';

  @override
  String ccAnTxCountShort(int count) {
    return '$count işlem';
  }

  @override
  String get ccAnUsersByAgency => 'Acentelere göre kullanıcılar';

  @override
  String get ccAnUsersByRole => 'Rollere göre kullanıcılar';

  @override
  String ccAnUsersCount(int count) {
    return '$count kullanıcı';
  }

  @override
  String get ccAnViews => 'Görüntülenme';

  @override
  String get ccAnViewsNote => 'Görüntülenme sayısı tüm zamanları kapsar.';

  @override
  String ccAnViewsShort(int count) {
    return '$count görüntülenme';
  }

  @override
  String get ccAnWau => 'Haftalık aktif (WAU)';

  @override
  String get ccAuditCatAgency => 'Acente';

  @override
  String get ccAuditCatAll => 'Tümü';

  @override
  String get ccAuditCatCoupon => 'Kupon';

  @override
  String get ccAuditCatFinance => 'Finans';

  @override
  String get ccAuditCatMessage => 'Mesaj';

  @override
  String get ccAuditCatPlatform => 'Platform';

  @override
  String get ccAuditCatPoints => 'Puan';

  @override
  String get ccAuditCatRisk => 'Risk';

  @override
  String get ccAuditCatShop => 'Esnaf/Dükkan';

  @override
  String get ccAuditCatUser => 'Kullanıcı';

  @override
  String get ccAuditDetails => 'Ayrıntılar';

  @override
  String get ccAuditEmpty => 'Bu filtrelerle kayıt bulunamadı';

  @override
  String get ccAuditLoadMore => 'Daha fazla yükle';

  @override
  String get ccAuditSearchActor => 'İşlemi yapan kişiyi ara';

  @override
  String ccAuditShown(int count) {
    return '$count kayıt';
  }

  @override
  String get ccAuditSubtitle => 'Kim, ne zaman, ne yaptı';

  @override
  String get ccAuditTarget => 'Hedef';

  @override
  String get ccAuditTitle => 'Denetim Kaydı';

  @override
  String get ccAuditUnknownActor => 'Bilinmeyen';

  @override
  String get ccCancel => 'Vazgeç';

  @override
  String ccCpnActivatedOk(String code) {
    return '$code aktif edildi.';
  }

  @override
  String get ccCpnActive => 'Aktif';

  @override
  String get ccCpnActiveHelp =>
      'Pasif kupon misafirlere görünmez ve kullanılamaz.';

  @override
  String get ccCpnAgency => 'Acente';

  @override
  String get ccCpnAllAgencies => 'Tüm acenteler';

  @override
  String get ccCpnAllShops => 'Tüm dükkanlar';

  @override
  String get ccCpnCode => 'Kupon kodu';

  @override
  String get ccCpnCodeHelp =>
      'Büyük harf ve rakam, 4–16 karakter. Sonradan değiştirilemez.';

  @override
  String get ccCpnCodeInvalid => '4–16 karakter, yalnız A–Z ve 0–9.';

  @override
  String get ccCpnCodeLocked => 'Kod kuponun kimliğidir; değiştirilemez.';

  @override
  String get ccCpnCodeSuggest => 'Kod öner';

  @override
  String get ccCpnCodeTaken =>
      'Bu kod zaten kullanılıyor. Başka bir kod seçin.';

  @override
  String get ccCpnCreate => 'Kuponu oluştur';

  @override
  String ccCpnCreatedOk(String code) {
    return '$code kuponu oluşturuldu.';
  }

  @override
  String get ccCpnDates => 'Geçerlilik tarihleri';

  @override
  String get ccCpnDeactivate => 'Pasife al';

  @override
  String ccCpnDeactivatedOk(String code) {
    return '$code pasife alındı.';
  }

  @override
  String get ccCpnDelete => 'Sil';

  @override
  String ccCpnDeleteBlockedBody(int count) {
    return 'Bu kupon $count kez kullanıldı. Raporlar bozulmasın diye silinmez; bunun yerine pasife alabilirsiniz.';
  }

  @override
  String get ccCpnDeleteBlockedTitle => 'Kullanılmış kupon silinemez';

  @override
  String ccCpnDeleteBody(String code) {
    return '$code kalıcı olarak silinecek.';
  }

  @override
  String get ccCpnDeleteTitle => 'Kupon silinsin mi?';

  @override
  String ccCpnDeletedOk(String code) {
    return '$code silindi.';
  }

  @override
  String get ccCpnDescription => 'Açıklama (isteğe bağlı)';

  @override
  String get ccCpnEdit => 'Düzenle';

  @override
  String get ccCpnEditTitle => 'Kuponu düzenle';

  @override
  String get ccCpnEmpty => 'Henüz kupon yok. İlk kampanyanı oluştur!';

  @override
  String get ccCpnFilterAll => 'Tümü';

  @override
  String ccCpnGiven(String amount) {
    return 'Verilen indirim: $amount';
  }

  @override
  String get ccCpnKpiActive => 'Aktif kupon';

  @override
  String get ccCpnKpiDiscount => 'Verilen toplam indirim';

  @override
  String get ccCpnKpiGuests => 'Kupon kullanan misafir';

  @override
  String get ccCpnKpiUses => 'Toplam kullanım';

  @override
  String get ccCpnLoadError => 'Kuponlar yüklenemedi.';

  @override
  String get ccCpnMaxDiscount => 'İndirim tavanı';

  @override
  String get ccCpnMaxUses => 'Toplam kullanım sınırı';

  @override
  String ccCpnMaxUsesBelowUsed(int used) {
    return 'Sınır, mevcut kullanımdan ($used) az olamaz.';
  }

  @override
  String get ccCpnMaxUsesHelp =>
      'Boş/0 = sınırsız. Her misafir kuponu bir kez kullanabilir.';

  @override
  String ccCpnMinShort(String amount) {
    return 'min. $amount';
  }

  @override
  String get ccCpnMinSpend => 'Alt limit';

  @override
  String get ccCpnNew => 'Yeni Kupon';

  @override
  String get ccCpnNewTitle => 'Yeni kupon';

  @override
  String get ccCpnNoMatch => 'Bu filtreye uyan kupon yok.';

  @override
  String get ccCpnNoRedemptions => 'Bu kupon henüz kullanılmadı.';

  @override
  String get ccCpnOncePerGuest =>
      'Kupon indirimi dükkan indiriminden sonra uygulanır; ödenecek tutar sıfırın altına inmez.';

  @override
  String get ccCpnPercentMax => 'Yüzde en fazla 100 olabilir.';

  @override
  String get ccCpnReadOnly => 'Salt okuma';

  @override
  String get ccCpnRedemptions => 'Kullanımlar';

  @override
  String get ccCpnRequired => 'Bu alan zorunlu.';

  @override
  String get ccCpnSave => 'Değişiklikleri kaydet';

  @override
  String get ccCpnSaveError => 'İşlem tamamlanamadı. Lütfen tekrar deneyin.';

  @override
  String get ccCpnSectionBasics => 'Kupon bilgileri';

  @override
  String get ccCpnSectionDiscount => 'İndirim';

  @override
  String get ccCpnSectionScope => 'Geçerlilik';

  @override
  String get ccCpnShop => 'Dükkan';

  @override
  String get ccCpnStatAvg => 'Ortalama indirim';

  @override
  String get ccCpnStatTotal => 'Toplam indirim';

  @override
  String get ccCpnStatUntil => 'Son geçerlilik';

  @override
  String get ccCpnStatUses => 'Kullanım';

  @override
  String get ccCpnStatusActive => 'Aktif';

  @override
  String get ccCpnStatusExhausted => 'Tükendi';

  @override
  String get ccCpnStatusExpired => 'Süresi doldu';

  @override
  String get ccCpnStatusInactive => 'Pasif';

  @override
  String get ccCpnStatusScheduled => 'Başlamadı';

  @override
  String get ccCpnSubtitle => 'Kampanya ve indirim kuponları';

  @override
  String get ccCpnTitle => 'Kuponlar';

  @override
  String get ccCpnTitleField => 'Başlık';

  @override
  String get ccCpnTitleHint => 'Örn. Hoş geldin indirimi';

  @override
  String get ccCpnTypeFixed => 'Sabit tutar';

  @override
  String get ccCpnTypePercent => 'Yüzde';

  @override
  String ccCpnUpTo(String amount) {
    return 'en fazla $amount';
  }

  @override
  String ccCpnUpdatedOk(String code) {
    return '$code kuponu güncellendi.';
  }

  @override
  String ccCpnUsesUnlimited(int count) {
    return '$count kullanım · sınırsız';
  }

  @override
  String get ccCpnValue => 'İndirim değeri';

  @override
  String get ccCpnValueInvalid => '0\'dan büyük bir değer girin.';

  @override
  String get ccCpnZeroNoCap => 'Boş/0 = tavan yok';

  @override
  String get ccCpnZeroNone => 'Boş/0 = alt limit yok';

  @override
  String get ccFinActionError => 'İşlem başarısız oldu';

  @override
  String get ccFinAgencyEmpty => 'Bu dönemde acente payı yok';

  @override
  String get ccFinAgencyExplain =>
      'Acente, kendi misafirlerinin yaptığı alışverişlerin komisyonundan pay alır.';

  @override
  String ccFinAgencySub(int count, String net) {
    return '$count işlem · net $net';
  }

  @override
  String get ccFinAllAgencies => 'Tüm acentelere açık';

  @override
  String get ccFinCancel => 'Vazgeç';

  @override
  String get ccFinColAgency => 'Acente';

  @override
  String get ccFinColCommission => 'Komisyon';

  @override
  String get ccFinColCoupon => 'Kupon';

  @override
  String get ccFinColDate => 'Tarih';

  @override
  String get ccFinColDiscount => 'İndirim';

  @override
  String get ccFinColGross => 'Brüt';

  @override
  String get ccFinColGuest => 'Misafir';

  @override
  String get ccFinColNet => 'Net';

  @override
  String get ccFinColPeriod => 'Dönem';

  @override
  String get ccFinColPlatform => 'Platform';

  @override
  String get ccFinColRate => 'Komisyon %';

  @override
  String get ccFinColStatus => 'Durum';

  @override
  String get ccFinColTx => 'İşlem';

  @override
  String get ccFinCopyAllCsv => 'Tüm dönemi CSV kopyala';

  @override
  String get ccFinCsvCopied => 'CSV panoya kopyalandı';

  @override
  String get ccFinDailyChart => 'Günlük komisyon';

  @override
  String get ccFinEmpty => 'Bu dönemde işlem yok';

  @override
  String get ccFinGenerate => 'Dönemi Oluştur/Güncelle';

  @override
  String ccFinGenerateConfirm(String month) {
    return '$month dönemi için hak ediş kayıtları oluşturulsun mu? Ödenmiş kayıtların tutarları değişmez.';
  }

  @override
  String ccFinGenerateDone(int count) {
    return '$count dükkanın hak edişi güncellendi';
  }

  @override
  String get ccFinGenerateFirst => 'Önce dönemi oluşturun';

  @override
  String get ccFinKpiAgency => 'Acente payı';

  @override
  String get ccFinKpiCommission => 'Toplam komisyon';

  @override
  String get ccFinKpiCoupon => 'Kupon indirimi';

  @override
  String get ccFinKpiDiscount => 'Esnaf indirimi';

  @override
  String get ccFinKpiGross => 'Brüt ciro';

  @override
  String get ccFinKpiNet => 'Net ciro';

  @override
  String get ccFinKpiPlatform => 'Platform payı';

  @override
  String get ccFinKpiTxCount => 'İşlem sayısı';

  @override
  String get ccFinLoadError => 'Finans verileri yüklenemedi';

  @override
  String get ccFinMarkPaid => 'Ödendi olarak işaretle';

  @override
  String get ccFinMarkPaidTitle => 'Ödeme kaydı';

  @override
  String get ccFinMarkedPaid => 'Ödendi olarak işaretlendi';

  @override
  String get ccFinNextMonth => 'Sonraki ay';

  @override
  String get ccFinNoteHint => 'Not (isteğe bağlı)';

  @override
  String ccFinPaidCount(int paid, int total) {
    return '$paid/$total ödendi';
  }

  @override
  String ccFinPaidDiff(String recorded, int count) {
    return 'Canlı tutarlar ödenmiş kayıttan farklı (kayıt: $recorded, $count işlem). Geç iptal veya geç kayıt olabilir.';
  }

  @override
  String ccFinPaidOn(String date) {
    return 'Ödendi: $date';
  }

  @override
  String get ccFinPrevMonth => 'Önceki ay';

  @override
  String get ccFinProNote =>
      'Ödeme dağıtımı ve e-fatura entegrasyonu Pro sunucu aşamasında';

  @override
  String get ccFinRefresh => 'Yenile';

  @override
  String get ccFinRevert => 'Bekliyor\'a geri al';

  @override
  String get ccFinRevertConfirm =>
      'Bu hak ediş tekrar \'Bekliyor\' durumuna alınsın mı?';

  @override
  String get ccFinReverted => 'Bekliyor durumuna alındı';

  @override
  String get ccFinSave => 'Kaydet';

  @override
  String get ccFinSettingsDefault =>
      'Ayar kaydı yok; varsayılan %50 kullanılıyor';

  @override
  String get ccFinSettingsDialogTitle => 'Platform payı (%)';

  @override
  String get ccFinSettingsEdit => 'Düzenle';

  @override
  String ccFinSettingsExplain(int platform, int agency) {
    return 'Esnaftan alınan komisyonun %$platform\'i platforma, kalan %$agency\'i acenteye aktarılır.';
  }

  @override
  String get ccFinSettingsInvalid => '0 ile 100 arasında bir sayı girin';

  @override
  String get ccFinSettingsSaved => 'Platform payı güncellendi';

  @override
  String get ccFinSettingsTitle => 'Platform payı';

  @override
  String get ccFinStatement => 'Dekont';

  @override
  String get ccFinStatusNone => 'Oluşturulmadı';

  @override
  String get ccFinStatusPaid => 'Ödendi';

  @override
  String get ccFinStatusPending => 'Bekliyor';

  @override
  String get ccFinStmtAgency => 'Acente';

  @override
  String get ccFinStmtCopyCsv => 'Kopyala (CSV)';

  @override
  String get ccFinStmtFooter =>
      'Bu belge bilgilendirme amaçlıdır; mali belge yerine geçmez.';

  @override
  String get ccFinStmtIssued => 'Düzenlenme';

  @override
  String get ccFinStmtLines => 'İşlem dökümü';

  @override
  String get ccFinStmtMerchantCode => 'Esnaf kodu';

  @override
  String get ccFinStmtNo => 'Dekont no';

  @override
  String get ccFinStmtNote => 'Not';

  @override
  String get ccFinStmtPayable => 'Esnafın ödeyeceği komisyon';

  @override
  String get ccFinStmtPeriod => 'Dönem';

  @override
  String get ccFinStmtPlatform => 'Rıhven · Anlaşmalı Esnaf Programı';

  @override
  String get ccFinStmtRate => 'Komisyon oranı';

  @override
  String get ccFinStmtShop => 'Dükkan';

  @override
  String get ccFinStmtStampPaid => 'ÖDENDİ';

  @override
  String get ccFinStmtStampPending => 'BEKLİYOR';

  @override
  String get ccFinStmtTitle => 'Hak Ediş Dekontu';

  @override
  String get ccFinStmtTotals => 'Toplamlar';

  @override
  String get ccFinSubtitle => 'Esnaf komisyonları ve dönem kapanışı';

  @override
  String get ccFinTabAgencies => 'Acente payları';

  @override
  String get ccFinTabShops => 'Esnaf hak edişleri';

  @override
  String get ccFinTitle => 'Finans ve Hak Ediş';

  @override
  String get ccFinTotalsTitle => 'Dönem toplamları';

  @override
  String get ccFinUnknownAgency => 'Acentesiz';

  @override
  String get ccGreetingDay => 'İyi günler';

  @override
  String get ccGreetingEvening => 'İyi akşamlar';

  @override
  String get ccGreetingMorning => 'Günaydın';

  @override
  String get ccKpiAgencies => 'Acente';

  @override
  String get ccKpiDau => 'Günlük aktif kullanıcı';

  @override
  String get ccKpiOpenMessages => 'Okunmamış acente mesajı';

  @override
  String get ccKpiShops => 'Aktif dükkan';

  @override
  String get ccKpiTx30 => 'Son 30 gün işlem';

  @override
  String get ccKpiUsers => 'Kullanıcı';

  @override
  String get ccKpiVolume30 => 'Son 30 gün işlem hacmi';

  @override
  String get ccLoadFailed => 'Veriler yüklenemedi';

  @override
  String get ccLogout => 'Çıkış yap';

  @override
  String get ccLogoutConfirm => 'Oturumu kapatmak istediğinize emin misiniz?';

  @override
  String get ccLoyActionError => 'İşlem tamamlanamadı. Lütfen tekrar deneyin.';

  @override
  String get ccLoyAllAgencies => 'Tüm acenteler';

  @override
  String get ccLoyBulkAction => 'Toplu Puan';

  @override
  String get ccLoyBulkAgency => 'Acente';

  @override
  String get ccLoyBulkAllTrips => 'Acentenin tüm misafirleri';

  @override
  String ccLoyBulkConfirm(int count) {
    return '$count misafire yükle';
  }

  @override
  String get ccLoyBulkNoTargets => 'Seçime uyan misafir yok.';

  @override
  String ccLoyBulkOk(int count, int points) {
    return '$count misafire $points puan yüklendi.';
  }

  @override
  String ccLoyBulkPartial(int done, int total) {
    return 'Yükleme yarıda kaldı: $done/$total misafire yüklendi. Geri kalanlar için tekrar deneyin.';
  }

  @override
  String get ccLoyBulkPickAgency => 'Önce bir acente seçin.';

  @override
  String get ccLoyBulkPointsEach => 'Misafir başına puan';

  @override
  String ccLoyBulkPreview(int count, String total) {
    return '$count misafire toplam $total puan yüklenecek.';
  }

  @override
  String get ccLoyBulkRunning => 'Puanlar yükleniyor…';

  @override
  String get ccLoyBulkTitle => 'Toplu puan yükle';

  @override
  String get ccLoyBulkTrip => 'Sefer (isteğe bağlı)';

  @override
  String get ccLoyDeduct => 'Puan Düş';

  @override
  String get ccLoyDeductTitle => 'Puan düş';

  @override
  String ccLoyDeductedOk(int points) {
    return '$points puan düşüldü.';
  }

  @override
  String get ccLoyEarned => 'Kazanılan';

  @override
  String get ccLoyFeedEmpty => 'Bu filtreye uyan hareket yok.';

  @override
  String get ccLoyFeedTitle => 'Son puan hareketleri';

  @override
  String get ccLoyFilterAll => 'Tümü';

  @override
  String get ccLoyFilterBulk => 'Toplu';

  @override
  String get ccLoyFilterDeducted => 'Düşülen';

  @override
  String get ccLoyFilterGranted => 'Verilen';

  @override
  String get ccLoyFilterReverted => 'Geri alınan';

  @override
  String get ccLoyGrant => 'Puan Ver';

  @override
  String get ccLoyGrantTitle => 'Hediye puan ver';

  @override
  String ccLoyGrantedOk(int points) {
    return '$points puan verildi.';
  }

  @override
  String ccLoyGuestCount(int count) {
    return '$count misafir';
  }

  @override
  String get ccLoyGuestsTitle => 'Misafirler';

  @override
  String get ccLoyHistory => 'Puan geçmişi';

  @override
  String get ccLoyHistoryEmpty => 'Henüz puan hareketi yok.';

  @override
  String get ccLoyKpiCirculation => 'Dolaşımdaki toplam puan';

  @override
  String get ccLoyKpiGrantedMonth => 'Bu ay elle verilen puan';

  @override
  String get ccLoyKpiRedeemed => 'Puanla ödenen tutar';

  @override
  String get ccLoyKpiSpent => 'Alışverişte harcanan puan';

  @override
  String get ccLoyLoadError => 'Sadakat verileri yüklenemedi.';

  @override
  String get ccLoyManual => 'Elle';

  @override
  String get ccLoyNoGuests => 'Eşleşen misafir yok.';

  @override
  String get ccLoyPointsInvalid => '1 ile 100.000 arasında bir puan girin.';

  @override
  String get ccLoyPointsUnit => 'puan';

  @override
  String get ccLoyReadOnly => 'Salt okuma';

  @override
  String get ccLoyReason => 'Sebep (zorunlu)';

  @override
  String get ccLoyReasonHintBulk => 'Örn. Ramazan kampanyası';

  @override
  String get ccLoyReasonHintDeduct => 'Örn. Hatalı yükleme düzeltmesi';

  @override
  String get ccLoyReasonHintGrant => 'Örn. Hoş geldin hediyesi';

  @override
  String get ccLoyReasonRequired =>
      'Lütfen bir sebep yazın (en az 3 karakter).';

  @override
  String get ccLoyRefresh => 'Yenile';

  @override
  String get ccLoyRevertAction => 'Geri al';

  @override
  String ccLoyRevertBody(String guest, String points, String opposite) {
    return '$guest için yapılan $points puanlık hareket, $opposite puanlık ters kayıtla geri alınacak. Asıl kayıt silinmez.';
  }

  @override
  String ccLoyRevertDefaultReason(String reason) {
    return 'Geri alma: $reason';
  }

  @override
  String get ccLoyRevertTitle => 'Puan hareketini geri al';

  @override
  String get ccLoyRevertedOk => 'Puan hareketi geri alındı.';

  @override
  String get ccLoySearchHint => 'Ad, TC kimlik no veya acente ara';

  @override
  String ccLoyShowMore(int count) {
    return '$count misafir daha göster';
  }

  @override
  String get ccLoySpentShort => 'Harcanan';

  @override
  String get ccLoySubtitle => 'Puan ver, düş, geri al';

  @override
  String get ccLoyTagBulk => 'Toplu';

  @override
  String get ccLoyTagCancelled => 'İptal';

  @override
  String get ccLoyTagRevert => 'Geri alma';

  @override
  String get ccLoyTagReverted => 'Geri alındı';

  @override
  String get ccLoyTitle => 'Sadakat Puanları';

  @override
  String ccLoyWorth(String value) {
    return '≈ $value değerinde';
  }

  @override
  String get ccModAgencies => 'Acenteler';

  @override
  String get ccModAgenciesDesc => 'Acente listesi, kişiler ve yönetim';

  @override
  String get ccModAgenciesReadDesc => 'Acenteleri ve kişileri görüntüle';

  @override
  String get ccModAnalytics => 'Analitik';

  @override
  String get ccModAnalyticsDesc => 'Büyüme, aktiflik ve trendler';

  @override
  String get ccModAudit => 'Denetim Kaydı';

  @override
  String get ccModAuditDesc => 'Kim, ne zaman, ne yaptı';

  @override
  String get ccModCoupons => 'Kampanya & Kupon';

  @override
  String get ccModCouponsDesc => 'Kupon oluştur, kullanımı izle';

  @override
  String get ccModFinance => 'Finans & Hak Ediş';

  @override
  String get ccModFinanceDesc => 'Komisyon, hak ediş ve ödemeler';

  @override
  String get ccModHatim => 'Toplu Hatim Moderasyonu';

  @override
  String get ccModHatimDesc =>
      'Grupları incele, sil, sahipsiz parçaları temizle';

  @override
  String get ccModLoyalty => 'Sadakat & Puan';

  @override
  String get ccModLoyaltyDesc => 'Puan bakiyeleri ve hareketleri';

  @override
  String get ccModMerchantPerf => 'Esnaf Performansı';

  @override
  String get ccModMerchantPerfDesc => 'Ciro, puan ve memnuniyet sıralaması';

  @override
  String get ccModMerchantReports => 'Esnaf Raporları';

  @override
  String get ccModMerchantReportsDesc => 'Alışveriş işlemleri ve iptaller';

  @override
  String get ccModMessages => 'Acente Mesajları';

  @override
  String get ccModMessagesDesc => 'Acentelerle yazışma ve duyuru';

  @override
  String get ccModPackages => 'Paket Onayları';

  @override
  String get ccModPackagesDesc =>
      'Bireysel paketler, Full onayı ve süre yönetimi';

  @override
  String get ccModPlatformSettings => 'Platform Ayarları';

  @override
  String get ccModPlatformSettingsDesc =>
      'Demo ödeme, bakım modu, güncelleme ve destek iletişimi';

  @override
  String get ccModPrayer => 'Ezan Vakitleri';

  @override
  String get ccModPrayerDesc => 'Mekke ve Medine vakitlerini düzenle';

  @override
  String get ccModReviews => 'Değerlendirme Moderasyonu';

  @override
  String get ccModReviewsDesc => 'Dükkan puan ve yorumlarını denetle';

  @override
  String get ccModRisk => 'Risk & Fraud';

  @override
  String get ccModRiskDesc => 'Şüpheli işlem alarmları';

  @override
  String get ccModShops => 'Anlaşmalı Dükkanlar';

  @override
  String get ccModShopsDesc => 'Dükkan, indirim ve esnaf hesapları';

  @override
  String get ccModStaff => 'Yetkili Personel';

  @override
  String get ccModStaffDesc => 'Destek ve muhasebe hesapları';

  @override
  String get ccModerActive => 'Devam ediyor';

  @override
  String get ccModerCompleted => 'Tamamlandı';

  @override
  String ccModerCreated(String date) {
    return 'Oluşturma: $date';
  }

  @override
  String get ccModerDelReqClose => 'Silindi, kapat';

  @override
  String get ccModerDelReqCloseBody =>
      'Kullanıcının hesabını ve verilerini Kullanıcılar ekranından sildiyseniz talebi kapatın.';

  @override
  String get ccModerDelReqCloseTitle => 'Talep kapatılsın mı?';

  @override
  String get ccModerDelReqClosed => 'Talep kapatıldı.';

  @override
  String get ccModerDelReqDelete => 'Hesabı sil ve kapat';

  @override
  String get ccModerDelReqEmpty => 'Bekleyen silme talebi yok.';

  @override
  String get ccModerDelReqSubtitle =>
      'Acente hesaplarının silme talepleri (30 gün içinde)';

  @override
  String get ccModerDelReqTitle => 'Hesap Silme Talepleri';

  @override
  String get ccModerDelete => 'Grubu sil';

  @override
  String ccModerDeleteBody(String name) {
    return '\"$name\" grubu ve tüm parçaları kalıcı olarak silinecek.';
  }

  @override
  String get ccModerDeleteError => 'Grup silinemedi';

  @override
  String get ccModerDeleteTitle => 'Grup silinsin mi?';

  @override
  String get ccModerDeletedOk => 'Grup silindi';

  @override
  String get ccModerDismissReports => 'Şikayeti kapat';

  @override
  String get ccModerEmpty => 'Grup bulunamadı';

  @override
  String get ccModerLoadError => 'Gruplar yüklenemedi';

  @override
  String ccModerMembers(int count) {
    return '$count üye';
  }

  @override
  String get ccModerOrphanBody =>
      'Silinmiş gruplara ait kalan parça kayıtları taranıp silinecek.';

  @override
  String get ccModerOrphanBtn => 'Sahipsiz parçaları temizle';

  @override
  String ccModerOrphanDone(int count, int groups) {
    return '$count parça silindi, $groups grup tarandı';
  }

  @override
  String get ccModerOrphanError => 'Temizlik tamamlanamadı';

  @override
  String get ccModerOrphanNoPerm =>
      'Tarama için sunucu kuralı gerekiyor (parts koleksiyon grubu okuma izni).';

  @override
  String get ccModerOrphanNone => 'Sahipsiz parça yok';

  @override
  String get ccModerOrphanTitle => 'Sahipsiz parçalar temizlensin mi?';

  @override
  String ccModerOwner(String name) {
    return 'Sahip: $name';
  }

  @override
  String get ccModerPrivate => 'Acenteye özel';

  @override
  String ccModerProgress(int done, int total) {
    return '$done/$total parça';
  }

  @override
  String get ccModerPublic => 'Herkese açık';

  @override
  String ccModerReportCount(int count) {
    return '$count şikayet';
  }

  @override
  String get ccModerReportsDismissed => 'Şikayetler kapatıldı.';

  @override
  String ccModerRound(int round) {
    return '$round. tur';
  }

  @override
  String get ccModerSearchHint => 'Grup adına göre ara';

  @override
  String get ccModerSubtitle => 'Tüm hatim grupları';

  @override
  String get ccModerTitle => 'Toplu Hatim Moderasyonu';

  @override
  String get ccMsgAddTitle => 'Başlık ekle';

  @override
  String get ccMsgAgencies => 'Acenteler';

  @override
  String get ccMsgAllAgencies => 'Tüm acenteler';

  @override
  String get ccMsgAllRead => 'Tümü okundu';

  @override
  String get ccMsgBodyHint => 'Mesaj yazın…';

  @override
  String get ccMsgBodyLabel => 'Mesaj metni';

  @override
  String get ccMsgBodyRequired => 'Mesaj metni boş olamaz.';

  @override
  String get ccMsgBroadcast => 'Toplu Mesaj';

  @override
  String ccMsgBroadcastConfirm(int count) {
    return 'Mesaj $count acenteye gönderilecek. Onaylıyor musunuz?';
  }

  @override
  String ccMsgBroadcastDone(int count) {
    return 'Mesaj $count acenteye gönderildi.';
  }

  @override
  String ccMsgBroadcastSend(int count) {
    return '$count acenteye gönder';
  }

  @override
  String get ccMsgBroadcastSub => 'Birden çok acenteye aynı anda gönderin';

  @override
  String get ccMsgBroadcastTag => 'Toplu';

  @override
  String get ccMsgCancel => 'Vazgeç';

  @override
  String get ccMsgClearSelection => 'Temizle';

  @override
  String get ccMsgEmptyThread => 'Henüz mesaj yok. İlk mesajı siz yazın.';

  @override
  String get ccMsgFilterAll => 'Tümü';

  @override
  String get ccMsgFilterUnread => 'Okunmamış';

  @override
  String get ccMsgHq => 'Merkez';

  @override
  String get ccMsgHqSub => 'Rıhven Merkez Ofis';

  @override
  String ccMsgInboxBannerBody(int count) {
    return '$count okunmamış mesajınız var';
  }

  @override
  String get ccMsgInboxBannerTitle => 'Merkezden yeni mesaj';

  @override
  String get ccMsgLoadFailed => 'Mesajlar yüklenemedi.';

  @override
  String get ccMsgMenu => 'Merkez Mesajları';

  @override
  String get ccMsgMenuSub => 'Merkezle yazışın';

  @override
  String get ccMsgMessage => 'Mesaj';

  @override
  String get ccMsgNoAgencies => 'Acente bulunamadı.';

  @override
  String get ccMsgNoAgency => 'Hesabınıza bağlı bir acente bulunamadı.';

  @override
  String get ccMsgNoMessagesYet => 'Henüz mesaj yok';

  @override
  String get ccMsgNoRecipients => 'En az bir acente seçin.';

  @override
  String get ccMsgPreview => 'Önizleme';

  @override
  String get ccMsgRecipients => 'Alıcılar';

  @override
  String get ccMsgSearch => 'Acente ara…';

  @override
  String get ccMsgSelectAll => 'Tümünü seç';

  @override
  String get ccMsgSelectedAgencies => 'Seçili acenteler';

  @override
  String ccMsgSelectedCount(int count) {
    return '$count acente seçildi';
  }

  @override
  String get ccMsgSend => 'Gönder';

  @override
  String get ccMsgSendFailed => 'Mesaj gönderilemedi.';

  @override
  String get ccMsgSent => 'Mesaj gönderildi.';

  @override
  String get ccMsgSubtitle => 'Merkez ↔ Acente iletişimi';

  @override
  String get ccMsgTemplates => 'Hazır şablonlar';

  @override
  String get ccMsgTitle => 'Acente Mesajları';

  @override
  String get ccMsgTitleHint => 'Başlık (isteğe bağlı)';

  @override
  String get ccMsgTitleLabel => 'Başlık';

  @override
  String get ccMsgToday => 'Bugün';

  @override
  String get ccMsgTplCampaign => 'Kampanya duyurusu';

  @override
  String get ccMsgTplCampaignBody =>
      'Değerli iş ortağımız, anlaşmalı esnaf ağımızda misafirlerinize özel yeni bir puan kampanyası başlattık. Ayrıntılar için panelinizi inceleyebilir, misafirlerinizi bilgilendirebilirsiniz.';

  @override
  String get ccMsgTplCampaignTitle => 'Yeni kampanya';

  @override
  String get ccMsgTplDocument => 'Belge talebi';

  @override
  String get ccMsgTplDocumentBody =>
      'Değerli iş ortağımız, kayıtlarınızın güncellenmesi için güncel TÜRSAB belgenizi ve vergi levhanızı en kısa sürede iletmenizi rica ederiz.';

  @override
  String get ccMsgTplDocumentTitle => 'Belge talebi';

  @override
  String get ccMsgTplMaintenance => 'Sistem bakımı';

  @override
  String get ccMsgTplMaintenanceBody =>
      'Değerli iş ortağımız, sistemimizde planlı bakım çalışması yapılacaktır. Bakım süresince uygulamada kısa süreli kesintiler yaşanabilir. Anlayışınız için teşekkür ederiz.';

  @override
  String get ccMsgTplMaintenanceTitle => 'Planlı sistem bakımı';

  @override
  String get ccMsgTplPayment => 'Ödeme hatırlatma';

  @override
  String get ccMsgTplPaymentBody =>
      'Değerli iş ortağımız, dönem hizmet bedelinizin son ödeme tarihi yaklaşmaktadır. Ödemenizi zamanında yapmanızı rica eder, ödeme yaptıysanız bu mesajı dikkate almamanızı rica ederiz.';

  @override
  String get ccMsgTplPaymentTitle => 'Ödeme hatırlatması';

  @override
  String get ccMsgTplWelcome => 'Hoş geldiniz';

  @override
  String get ccMsgTplWelcomeBody =>
      'Değerli iş ortağımız, Rıhven ailesine hoş geldiniz. Panelinizden misafirlerinizi, seferlerinizi ve otellerinizi yönetebilirsiniz. Her türlü sorunuz için bu kanaldan bize yazabilirsiniz.';

  @override
  String get ccMsgTplWelcomeTitle => 'Rıhven\'e hoş geldiniz';

  @override
  String ccMsgUnreadTotal(int count) {
    return '$count okunmamış';
  }

  @override
  String get ccMsgYesterday => 'Dün';

  @override
  String get ccMsgYou => 'Siz';

  @override
  String get ccNoRecent => 'Henüz kayıt yok';

  @override
  String get ccPeriodAll => 'Tümü';

  @override
  String get ccPeriodMonth => '30 gün';

  @override
  String get ccPeriodQuarter => '90 gün';

  @override
  String get ccPeriodToday => 'Bugün';

  @override
  String get ccPeriodWeek => '7 gün';

  @override
  String get ccPeriodYear => '1 yıl';

  @override
  String get ccPermAgencies => 'Acenteler ve kişiler';

  @override
  String get ccPermAgencyEdit => 'Acente ekle / düzenle';

  @override
  String get ccPermAudit => 'Denetim kaydı';

  @override
  String get ccPermCoupons => 'Kampanya ve kupon';

  @override
  String get ccPermFinance => 'Finans ve hak ediş';

  @override
  String get ccPermFull => 'Tam';

  @override
  String get ccPermLoyalty => 'Puan hareketleri';

  @override
  String get ccPermMessages => 'Acente mesajları';

  @override
  String get ccPermNone => 'Yok';

  @override
  String get ccPermRead => 'Okuma';

  @override
  String get ccPermReports => 'Esnaf raporları ve performans';

  @override
  String get ccPermRisk => 'Risk ve fraud';

  @override
  String get ccPermShops => 'Dükkan ve esnaf yönetimi';

  @override
  String get ccPermStaff => 'Personel yönetimi';

  @override
  String get ccPkgActionError => 'İşlem tamamlanamadı. Lütfen tekrar deneyin.';

  @override
  String get ccPkgApprove => 'Onayla';

  @override
  String get ccPkgApproveHint =>
      'Seyahat tarihlerini girin; kullanıcının ana sayfasında geri sayım bu tarihlerle çalışır.';

  @override
  String get ccPkgApproveTitle => 'Full paketi onayla';

  @override
  String get ccPkgApprovedOk => 'Paket onaylandı.';

  @override
  String get ccPkgApprovedSub =>
      'Tarihleriniz yönetici tarafından girildi · değişiklik için iletişime geçin';

  @override
  String get ccPkgCheckIn => 'Giriş';

  @override
  String get ccPkgCheckOut => 'Çıkış';

  @override
  String get ccPkgConfirm => 'Onayla';

  @override
  String get ccPkgDatesOrder => 'Çıkış tarihi girişten önce olamaz.';

  @override
  String get ccPkgDatesPast =>
      'Tarihler geçmişte; paket süresi bugünden sonra bitmeli.';

  @override
  String get ccPkgDatesRequired =>
      'En az bir şehir için giriş ve çıkış tarihi girin.';

  @override
  String get ccPkgEditDates => 'Tarihleri düzenle';

  @override
  String get ccPkgEmail => 'E-posta';

  @override
  String get ccPkgEmptyActive => 'Aktif paket yok.';

  @override
  String get ccPkgEmptyExpired => 'Süresi dolmuş paket yok.';

  @override
  String get ccPkgEmptyPending => 'Onay bekleyen paket yok.';

  @override
  String get ccPkgExtend => '+30 gün uzat';

  @override
  String ccPkgExtendBody(String name) {
    return '$name için paket süresi 30 gün uzatılacak.';
  }

  @override
  String get ccPkgExtendTitle => 'Süre uzatılsın mı?';

  @override
  String get ccPkgExtendedOk => 'Süre uzatıldı.';

  @override
  String get ccPkgFilterBireysel => 'Bireysel';

  @override
  String get ccPkgFullActiveNote =>
      'Full Umre Paketiniz sürüyor; değişiklik için bizimle iletişime geçin.';

  @override
  String get ccPkgGone => 'Kullanıcı paketi iptal etmiş; liste yenilendi.';

  @override
  String get ccPkgGrant => 'Paket ata';

  @override
  String ccPkgGrantBody(String name) {
    return '$name için seçilen paket ödeme alınmadan hemen açılır (test ve elle atama). Mevcut paketin yerine geçer.';
  }

  @override
  String ccPkgGrantDays(int count) {
    return '$count gün';
  }

  @override
  String get ccPkgGrantDuration => 'Süre';

  @override
  String get ccPkgGrantOk =>
      'Paket atandı. Kullanıcı uygulamayı yeniden açınca özellikler açılır.';

  @override
  String get ccPkgGrantOnlyIndividual =>
      'Paket yalnız Google/Apple ile kaydolan bireysel hesaplara atanır. Acente hacıları özellikleri acenteden alır.';

  @override
  String get ccPkgGrantPackage => 'Paket';

  @override
  String get ccPkgGrantTitle => 'Paket ata';

  @override
  String get ccPkgHotel => 'Otel (isteğe bağlı)';

  @override
  String get ccPkgKpiActive => 'Aktif';

  @override
  String get ccPkgKpiExpired => 'Süresi dolmuş';

  @override
  String get ccPkgKpiPending => 'Onay bekleyen';

  @override
  String get ccPkgKpiTotal => 'Toplam';

  @override
  String get ccPkgLoadError => 'Paketler yüklenemedi.';

  @override
  String get ccPkgMedine => 'Medine';

  @override
  String get ccPkgMekke => 'Mekke';

  @override
  String get ccPkgPickDate => 'Tarih seç';

  @override
  String get ccPkgRevoke => 'İptal et';

  @override
  String ccPkgRevokeBody(String name) {
    return '$name için paket hakkı silinir ve kullanıcı ücretsiz plana döner.';
  }

  @override
  String get ccPkgRevokeTitle => 'Paket iptal edilsin mi?';

  @override
  String get ccPkgRevokedOk => 'Paket iptal edildi.';

  @override
  String get ccPkgSearch => 'Ad veya e-posta ara';

  @override
  String get ccPkgStatusActive => 'Aktif';

  @override
  String get ccPkgStatusExpired => 'Süresi doldu';

  @override
  String get ccPkgStatusPending => 'Onay bekliyor';

  @override
  String get ccPkgSubtitle => 'Bireysel kullanıcı paketleri';

  @override
  String get ccPkgTitle => 'Paket Onayları';

  @override
  String get ccPkgUnknownUser => 'Bilinmeyen kullanıcı';

  @override
  String ccPkgUntil(String date) {
    return 'Bitiş: $date';
  }

  @override
  String get ccPkgUserNoPackage => 'Paket yok';

  @override
  String get ccPkgUserOpen => 'Paket Onayları\'nda aç';

  @override
  String get ccPkgUserPackage => 'Paket';

  @override
  String get ccPrayerAksam => 'Akşam';

  @override
  String get ccPrayerDate => 'Tarih';

  @override
  String get ccPrayerDay => 'Gün';

  @override
  String get ccPrayerGunes => 'Güneş';

  @override
  String get ccPrayerHicri => 'Hicri tarih';

  @override
  String get ccPrayerIkindi => 'İkindi';

  @override
  String get ccPrayerImsak => 'İmsak';

  @override
  String get ccPrayerInvalid => 'Vakitleri SS:DD biçiminde girin (ör. 05:12)';

  @override
  String get ccPrayerLoadError => 'Vakitler yüklenemedi';

  @override
  String get ccPrayerManual =>
      'Bu gün elle düzeltilmiş. Otomatik hesaba dönmek için aşağıdaki düğmeyi kullanın.';

  @override
  String get ccPrayerMedine => 'Medine';

  @override
  String get ccPrayerMekke => 'Mekke';

  @override
  String get ccPrayerNewDoc =>
      'Bu gün otomatik hesaplanıyor. Değiştirip kaydederseniz yalnız bu gün için düzeltme olarak kullanılır.';

  @override
  String get ccPrayerOgle => 'Öğle';

  @override
  String get ccPrayerReset => 'Otomatiğe dön';

  @override
  String get ccPrayerResetDone => 'Bu gün yeniden otomatik hesaplanıyor';

  @override
  String get ccPrayerSave => 'Kaydet';

  @override
  String get ccPrayerSaveError => 'Vakitler kaydedilemedi';

  @override
  String get ccPrayerSaved => 'Vakitler kaydedildi';

  @override
  String get ccPrayerSubtitle =>
      'Vakitler otomatik hesaplanır (Ümmü\'l-Kurâ); gerekirse bir günü düzeltin';

  @override
  String get ccPrayerTitle => 'Ezan Vakitleri';

  @override
  String get ccPrayerYatsi => 'Yatsı';

  @override
  String get ccReadOnly => 'Salt okuma';

  @override
  String get ccReviewComplaint => 'Şikâyet';

  @override
  String get ccReviewDelete => 'Sil';

  @override
  String ccReviewDeleteBody(String shop) {
    return '\"$shop\" dükkanına ait bu değerlendirme kalıcı olarak silinecek.';
  }

  @override
  String get ccReviewDeleteError => 'Değerlendirme silinemedi';

  @override
  String get ccReviewDeleteTitle => 'Değerlendirme silinsin mi?';

  @override
  String get ccReviewDeletedOk => 'Değerlendirme silindi';

  @override
  String get ccReviewEmpty => 'Değerlendirme bulunamadı';

  @override
  String get ccReviewFilterAll => 'Tümü';

  @override
  String get ccReviewFilterComment => 'Yorumlu';

  @override
  String get ccReviewFilterLow => 'Düşük puan';

  @override
  String get ccReviewLoadError => 'Değerlendirmeler yüklenemedi';

  @override
  String get ccReviewNoComment => 'Yorum yok';

  @override
  String get ccReviewSubtitle => 'Dükkan puan ve yorumları';

  @override
  String get ccReviewTitle => 'Değerlendirme Moderasyonu';

  @override
  String get ccReviewUnknownShop => 'Bilinmeyen dükkan';

  @override
  String get ccRiskActionError => 'İşlem başarısız oldu';

  @override
  String get ccRiskAlarmsTitle => 'Alarmlar';

  @override
  String get ccRiskAmount => 'Tutar';

  @override
  String get ccRiskCancel => 'Vazgeç';

  @override
  String get ccRiskCancelReasonDefault => 'Risk incelemesi';

  @override
  String get ccRiskCancelReasonHint => 'İptal nedeni';

  @override
  String get ccRiskCancelTitle => 'İşlem iptali';

  @override
  String get ccRiskCancelTx => 'İşlemi iptal et';

  @override
  String get ccRiskCancelled => 'İşlem iptal edildi';

  @override
  String get ccRiskCouponActive => 'Aktif';

  @override
  String ccRiskCouponInfo(String value, int used, String max) {
    return 'İndirim $value · $used/$max kullanım';
  }

  @override
  String get ccRiskCouponPassive => 'Pasif';

  @override
  String get ccRiskEmpty => 'Filtreye uyan alarm yok';

  @override
  String get ccRiskEntities => 'İlgili kayıtlar';

  @override
  String get ccRiskEntityAdmin => 'Yönetici';

  @override
  String get ccRiskEntityCoupon => 'Kupon';

  @override
  String get ccRiskEntityGuest => 'Misafir';

  @override
  String get ccRiskEntityShop => 'Dükkan';

  @override
  String get ccRiskEvidence => 'Kanıtlar';

  @override
  String ccRiskExpAdminGrants(String admin, String points) {
    return '$admin 7 gün içinde toplam $points puan yükledi.';
  }

  @override
  String ccRiskExpBasket(String amount, String avg) {
    return 'İşlem $amount; dükkanın ortalama sepeti $avg (5 katından fazla).';
  }

  @override
  String ccRiskExpBigAmount(String amount) {
    return 'Tek işlem $amount; azami tutarın (20.000 SAR) %80\'ine ulaşıyor.';
  }

  @override
  String ccRiskExpBigGrant(String guest, String points) {
    return '$guest misafirine tek seferde $points puan yüklendi.';
  }

  @override
  String ccRiskExpBigPoints(String points) {
    return 'Tek işlemde $points puan harcandı.';
  }

  @override
  String ccRiskExpCancelRate(String shop, int rate, int count) {
    return '$shop son 90 günde $count işlemin %$rate\'ini iptal etti.';
  }

  @override
  String ccRiskExpConcentration(String guest, String shop, int share) {
    return '$guest, $shop dükkanının cirosunun %$share\'ini tek başına oluşturuyor.';
  }

  @override
  String ccRiskExpCouponUnlimited(String code, int count) {
    return '$code kuponunun kullanım sınırı yok ve $count kez kullanıldı.';
  }

  @override
  String ccRiskExpCouponValue(String code, String value) {
    return '$code kuponu $value indirim veriyor.';
  }

  @override
  String ccRiskExpFrequentGrants(String guest, int count) {
    return '$guest misafirine 7 gün içinde $count kez puan yüklendi.';
  }

  @override
  String ccRiskExpNight(String time) {
    return 'İşlem gece saatinde ($time) yapıldı.';
  }

  @override
  String ccRiskExpPointsBurn(String guest, String spent, String earned) {
    return '$guest 90 günde $spent puan harcadı, aynı dönemde yalnız $earned puan kazandı.';
  }

  @override
  String ccRiskExpQuickCancel(int minutes) {
    return 'İşlem oluşturulduktan $minutes dakika sonra iptal edildi.';
  }

  @override
  String get ccRiskExpSameAgency => 'Misafir ve dükkan aynı acenteye bağlı.';

  @override
  String ccRiskExpVelocity(String guest, String shop, int count) {
    return '$guest, $shop dükkanında 24 saat içinde $count işlem yaptı.';
  }

  @override
  String get ccRiskFilterAll => 'Tümü';

  @override
  String get ccRiskFilterSeverity => 'Önem';

  @override
  String get ccRiskFilterStatus => 'Durum';

  @override
  String get ccRiskFilterType => 'Tür';

  @override
  String get ccRiskKpiOpen => 'İncelenmemiş';

  @override
  String get ccRiskLoadError => 'Risk verileri yüklenemedi';

  @override
  String get ccRiskNoteHint => 'İnceleme notu';

  @override
  String ccRiskPointsUnit(String points) {
    return '$points puan';
  }

  @override
  String get ccRiskRefresh => 'Yenile';

  @override
  String get ccRiskReview => 'İnceleme';

  @override
  String get ccRiskReviewSaved => 'İnceleme kaydedildi';

  @override
  String ccRiskReviewedBy(String name, String date) {
    return '$name · $date';
  }

  @override
  String get ccRiskReviewsEmpty => 'Henüz inceleme yok';

  @override
  String get ccRiskReviewsTitle => 'İnceleme kayıtları';

  @override
  String get ccRiskSaveReview => 'İncelemeyi kaydet';

  @override
  String get ccRiskSevHigh => 'Yüksek';

  @override
  String get ccRiskSevLow => 'Düşük';

  @override
  String get ccRiskSevMedium => 'Orta';

  @override
  String get ccRiskStatusConfirmed => 'Onaylandı';

  @override
  String get ccRiskStatusFalse => 'Yanlış alarm';

  @override
  String get ccRiskStatusNew => 'Yeni';

  @override
  String get ccRiskStatusReviewed => 'İncelendi';

  @override
  String get ccRiskSubtitle => 'Son 90 günün kural tabanlı alarmları';

  @override
  String get ccRiskSupportNote =>
      'İşlem tabanlı alarmlar (alışveriş, puan ve kupon verisi) yalnız süper admin tarafından hesaplanır. Aşağıda yapılan incelemeleri görebilirsiniz.';

  @override
  String get ccRiskTime => 'Zaman';

  @override
  String get ccRiskTitle => 'Risk ve Dolandırıcılık';

  @override
  String get ccRiskTxCancelledBadge => 'İptal';

  @override
  String get ccRiskTypeAdminGrants => 'Yönetici puan hacmi';

  @override
  String get ccRiskTypeBasket => 'Olağandışı sepet';

  @override
  String get ccRiskTypeBigAmount => 'Yüksek tutarlı işlem';

  @override
  String get ccRiskTypeBigGrant => 'Büyük puan yüklemesi';

  @override
  String get ccRiskTypeBigPoints => 'Yüksek puan harcaması';

  @override
  String get ccRiskTypeCancelRate => 'Yüksek iptal oranı';

  @override
  String get ccRiskTypeConcentration => 'Ciro yoğunlaşması';

  @override
  String get ccRiskTypeCouponUnlimited => 'Sınırsız kupon, yoğun kullanım';

  @override
  String get ccRiskTypeCouponValue => 'Yüksek değerli kupon';

  @override
  String get ccRiskTypeFrequentGrants => 'Sık puan yüklemesi';

  @override
  String get ccRiskTypeNight => 'Gece işlemi';

  @override
  String get ccRiskTypePointsBurn => 'Hızlı puan tüketimi';

  @override
  String get ccRiskTypeQuickCancel => 'Hızlı iptal';

  @override
  String get ccRiskTypeVelocity => 'Kısa sürede çok işlem';

  @override
  String get ccRoleFinanceDesc =>
      'Hak ediş, esnaf raporları, puan ve kupon (okuma)';

  @override
  String get ccRoleSuperDesc => 'Tüm modüller, tam yetki';

  @override
  String get ccRoleSupportDesc => 'Acenteler (okuma), mesajlar, risk';

  @override
  String get ccSectionModules => 'Modüller';

  @override
  String get ccSectionOverview => 'Genel Bakış';

  @override
  String get ccSectionRecent => 'Son İşlemler';

  @override
  String get ccSeeAll => 'Tümü';

  @override
  String get ccSetAppSection => 'Uygulama';

  @override
  String get ccSetCancel => 'Vazgeç';

  @override
  String get ccSetConfirm => 'Onayla';

  @override
  String get ccSetEmail1 => 'E-posta 1';

  @override
  String get ccSetEmail2 => 'E-posta 2';

  @override
  String get ccSetInvalidEmail => 'Geçerli bir e-posta girin.';

  @override
  String get ccSetInvalidPhone => 'Geçerli bir telefon numarası girin.';

  @override
  String get ccSetInvalidUrl =>
      'http/https ile başlayan geçerli bir bağlantı girin.';

  @override
  String get ccSetLoadError => 'Ayarlar yüklenemedi.';

  @override
  String get ccSetMaintConfirmBody =>
      'Kaydedince süper admin dışındaki tüm kullanıcılar bakım ekranını görecek.';

  @override
  String get ccSetMaintConfirmTitle => 'Bakım modu açılsın mı?';

  @override
  String get ccSetMaintenance => 'Bakım modu';

  @override
  String get ccSetMaintenanceDesc =>
      'Açıkken süper admin dışındaki herkes bakım ekranını görür.';

  @override
  String get ccSetMaintenanceMsg => 'Bakım mesajı (en çok 300 karakter)';

  @override
  String get ccSetMinBuild => 'Asgari derleme numarası';

  @override
  String ccSetMinBuildHint(int build) {
    return 'Mevcut derleme: $build. Bundan küçük sürümler güncellemeye zorlanır; boş/0 = kapalı.';
  }

  @override
  String get ccSetNoChange => 'Değişiklik yok.';

  @override
  String get ccSetPhone1 => 'Telefon 1';

  @override
  String get ccSetPhone2 => 'Telefon 2';

  @override
  String get ccSetSave => 'Kaydet';

  @override
  String get ccSetSaveError => 'Kaydedilemedi. Tekrar deneyin.';

  @override
  String get ccSetSaved => 'Ayarlar kaydedildi.';

  @override
  String get ccSetSubtitle => 'Ödeme, bakım ve iletişim';

  @override
  String get ccSetSupportHint =>
      'Boş bırakılan alanlarda uygulamadaki varsayılan bilgiler gösterilir.';

  @override
  String get ccSetSupportSection => 'Destek iletişimi';

  @override
  String get ccSetTitle => 'Platform Ayarları';

  @override
  String ccSetUpdateConfirmBody(int build) {
    return 'Asgari derleme $build olacak. Bu sürümü kullanan herkes güncelleme ekranında kalır (süper admin hariç).';
  }

  @override
  String get ccSetUpdateConfirmTitle => 'Zorunlu güncelleme açılsın mı?';

  @override
  String get ccSetUpdateUrl => 'Güncelleme bağlantısı (Play Store/APK)';

  @override
  String get ccSetWhatsapp => 'WhatsApp numarası';

  @override
  String get ccStaffActionFailed => 'İşlem tamamlanamadı';

  @override
  String get ccStaffAdd => 'Personel ekle';

  @override
  String get ccStaffChangeRole => 'Rolü değiştir';

  @override
  String ccStaffCount(int count) {
    return '$count kişi';
  }

  @override
  String get ccStaffCreate => 'Hesap aç';

  @override
  String get ccStaffCreateFailed => 'Hesap açılamadı';

  @override
  String get ccStaffCreated => 'Personel hesabı açıldı';

  @override
  String get ccStaffDelete => 'Personeli sil';

  @override
  String ccStaffDeleteConfirm(String name) {
    return '$name silinsin mi? Hesap paneli kullanamaz hale gelir.';
  }

  @override
  String get ccStaffDeleted => 'Personel silindi';

  @override
  String get ccStaffEmpty => 'Henüz destek veya muhasebe personeli yok';

  @override
  String get ccStaffList => 'Personel';

  @override
  String get ccStaffLoginHint =>
      'Personel, \"Yönetici\" girişinden TC kimlik numarasıyla girer.';

  @override
  String get ccStaffMatrix => 'Yetki Matrisi';

  @override
  String get ccStaffName => 'Ad Soyad';

  @override
  String get ccStaffNameMissing => 'Ad soyad girin';

  @override
  String get ccStaffPhone => 'Telefon';

  @override
  String get ccStaffRole => 'Rol';

  @override
  String get ccStaffRoleChanged => 'Rol güncellendi';

  @override
  String get ccStaffSubtitle => 'Platform rolleri ve yetkileri';

  @override
  String get ccStaffTc => 'TC kimlik no';

  @override
  String get ccStaffTcExists => 'Bu TC ile kayıtlı bir kullanıcı var';

  @override
  String get ccStaffTcInvalid => 'TC 11 haneli olmalı';

  @override
  String get ccStaffTitle => 'Yetkili Personel';

  @override
  String get ccStaffYou => 'Sen';

  @override
  String get ccSubtitle => 'Platformun nabzı tek ekranda';

  @override
  String get ccTitle => 'Kontrol Merkezi';

  @override
  String get ccUsrActive24 => 'Son 24 saat aktif';

  @override
  String get ccUsrActive30 => 'Son 30 gün aktif';

  @override
  String get ccUsrAgency => 'Acente';

  @override
  String get ccUsrAll => 'Tümü';

  @override
  String ccUsrCount(int count) {
    return '$count kullanıcı';
  }

  @override
  String get ccUsrCreated => 'Kayıt tarihi';

  @override
  String get ccUsrDau => 'Bugün aktif';

  @override
  String get ccUsrEmpty => 'Bu filtreye uyan kullanıcı yok';

  @override
  String get ccUsrLastActive => 'Son aktiflik';

  @override
  String get ccUsrLoadFailed => 'Kullanıcılar yüklenemedi';

  @override
  String get ccUsrMau => '30 gün aktif';

  @override
  String get ccUsrNeverActive => 'Henüz aktif olmadı';

  @override
  String get ccUsrNew30 => 'Son 30 gün yeni';

  @override
  String get ccUsrNoAgency => 'Acentesiz';

  @override
  String get ccUsrOpenAgency => 'Acentesini aç';

  @override
  String get ccUsrPhone => 'Telefon';

  @override
  String get ccUsrRole => 'Rol';

  @override
  String get ccUsrSearch => 'Ad, TC veya telefon ara';

  @override
  String get ccUsrSubtitle => 'Tüm platform';

  @override
  String get ccUsrTc => 'TC Kimlik No';

  @override
  String get ccUsrTitle => 'Kullanıcılar';

  @override
  String get ccUsrTotal => 'Toplam';

  @override
  String get commonCancel => 'Vazgeç';

  @override
  String get commonClose => 'Kapat';

  @override
  String get commonComingSoon => 'Çok yakında';

  @override
  String get commonDelete => 'Sil';

  @override
  String get commonEdit => 'Düzenle';

  @override
  String get commonError => 'Bir hata oluştu.';

  @override
  String get commonLanguage => 'Dil';

  @override
  String get commonLanguageChanged => 'Dil değiştirildi';

  @override
  String get commonLoading => 'Yükleniyor...';

  @override
  String get commonMecca => 'Mekke';

  @override
  String get commonMedina => 'Medine';

  @override
  String get commonNo => 'Hayır';

  @override
  String get commonOk => 'Tamam';

  @override
  String get commonRetry => 'Tekrar Dene';

  @override
  String get commonSave => 'Kaydet';

  @override
  String get commonSearch => 'Ara';

  @override
  String get commonSelectLanguage => 'Dil seçin';

  @override
  String get commonYes => 'Evet';

  @override
  String get coreAccountExists => 'Bu TC ile kayıtlı bir hesap zaten var.';

  @override
  String get coreAnnouncement => 'Duyuru';

  @override
  String get coreAudioLoadFailed =>
      'Ses yüklenemedi. İnternet bağlantınızı kontrol edin.';

  @override
  String coreAyahCount(int count) {
    return '$count ayet';
  }

  @override
  String get coreBackgroundLocationMessage =>
      'Rıhven, konum paylaşımını açtığınızda Aile Takibi, Arkadaş Takibi, kafile haritası ve SOS için konumunuzu uygulama kapalıyken veya kullanılmıyorken de toplar. Konumunuz yalnız seçtiğiniz kişilerle ve acentenizle paylaşılır; paylaşımı istediğiniz zaman kapatabilirsiniz. Devam etmek için açılacak ekranda \"Her zaman izin ver\"i seçin.';

  @override
  String get coreBackgroundLocationTitle => 'Arka Planda Konum';

  @override
  String get coreChannelAnnouncements => 'Duyurular';

  @override
  String get coreChannelAnnouncementsDesc => 'Acente ve rehber duyuruları';

  @override
  String get coreChannelLocation => 'Konum Paylaşımı';

  @override
  String get coreChannelLocationDesc =>
      'Konumunuz rehberinizle paylaşılırken gösterilir';

  @override
  String get coreChannelQuranDesc => 'Sesli Kur\'an okuma kontrolleri';

  @override
  String get coreChannelRadio => 'Telsiz';

  @override
  String get coreChannelRadioDesc => 'Telsiz yayını sürerken görünen bildirim.';

  @override
  String get coreContinue => 'Devam';

  @override
  String get coreCurrencyEur => 'Euro';

  @override
  String get coreCurrencyGbp => 'İngiliz Sterlini';

  @override
  String get coreCurrencySar => 'Suudi Riyali';

  @override
  String get coreCurrencyTry => 'Türk Lirası';

  @override
  String get coreCurrencyUsd => 'ABD Doları';

  @override
  String get coreGoToSettings => 'Ayarlara Git';

  @override
  String coreHoursAgo(int count) {
    return '$count saat önce';
  }

  @override
  String get coreInvalidTokenResponse => 'Geçersiz token yanıtı.';

  @override
  String get coreJustNow => 'Az önce';

  @override
  String get coreLocationPermissionMessage =>
      'Konumunuzun rehberinizle paylaşılabilmesi için konum iznine ihtiyaç var. Ayarlar sayfasından izin verebilirsiniz.';

  @override
  String get coreLocationPermissionRestart =>
      'Lütfen konum iznini açın ve uygulamayı yeniden başlatın.';

  @override
  String get coreLocationPermissionTitle => 'Konum İzni Gerekli';

  @override
  String get coreLocationServiceOffMessage =>
      'Rehberinizin sizi görebilmesi için telefonunuzun konum (GPS) özelliğini açmanız gerekiyor.';

  @override
  String get coreLocationServiceOffSnack =>
      'Konum servisi kapalı. Lütfen telefonunuzun konumunu (GPS) açın.';

  @override
  String get coreLocationServiceOffTitle => 'Konum Servisi Kapalı';

  @override
  String get coreLocationServiceOpen => 'Konumu Aç';

  @override
  String get coreLocationSharingNotification =>
      'Konumunuz rehberinizle paylaşılıyor';

  @override
  String coreMinutesAgo(int count) {
    return '$count dakika önce';
  }

  @override
  String get coreNavCalendar => 'Takvim';

  @override
  String get coreNavHome => 'Ana Sayfa';

  @override
  String get coreNavInfo => 'Keşfet';

  @override
  String get coreNavPrayers => 'İbadet';

  @override
  String get coreNavProfile => 'Profil';

  @override
  String get coreNotNow => 'Şimdi Değil';

  @override
  String get coreOsmContributors => 'OpenStreetMap katkıcıları';

  @override
  String get corePageNotFound => 'Sayfa bulunamadı';

  @override
  String get coreQuranBlockedByRadio => 'Telsiz açıkken Kur\'an dinlenemez.';

  @override
  String get coreQuranTitle => 'Kur\'an-ı Kerim';

  @override
  String get coreRatesCached => 'kayıtlı';

  @override
  String get coreRatesDaily => 'günlük';

  @override
  String get coreRatesFetchFailed =>
      'Döviz kurları alınamadı. İnternet bağlantınızı kontrol edin.';

  @override
  String get coreSessionNotFound => 'Oturum bulunamadı.';

  @override
  String get coreStartFailed => 'Uygulama başlatılamadı';

  @override
  String get coreStarting => 'Başlatılıyor...';

  @override
  String get coreUnknownPage => 'Bilinmeyen sayfa';

  @override
  String get cumaArchive => 'Önceki hutbeler';

  @override
  String cumaBackup(String name) {
    return 'Yedek: $name';
  }

  @override
  String cumaCardImam(String name) {
    return 'Bu Cuma: $name';
  }

  @override
  String get cumaCardSubtitle =>
      'Cumayı kıldıracak imam, haftanın hutbesi ve yakındaki camiler';

  @override
  String get cumaCrowdNote =>
      'Cuma günü Harem çok kalabalık olur. Ezandan en az 1-2 saat önce gidin ve buluşma için bir kapı numarası belirleyin.';

  @override
  String get cumaEditDate => 'Cuma tarihi';

  @override
  String cumaEditFailed(String error) {
    return 'Kaydedilemedi: $error';
  }

  @override
  String get cumaEditHint =>
      'Bilgiler tüm kullanıcılara görünür. Her hafta Cuma\'dan önce güncelleyin.';

  @override
  String get cumaEditImam => 'İmam adı';

  @override
  String get cumaEditImamAr => 'İmam adı (Arapça)';

  @override
  String get cumaEditSave => 'Kaydet';

  @override
  String get cumaEditSaved => 'Cuma bilgisi kaydedildi';

  @override
  String get cumaEditSermonSummary => 'Hutbe özeti';

  @override
  String get cumaEditSermonTitle => 'Hutbe başlığı';

  @override
  String get cumaEditSermonUrl => 'Hutbe bağlantısı (isteğe bağlı)';

  @override
  String get cumaEditTitle => 'Cuma bilgisini düzenle';

  @override
  String get cumaImamLabel => 'Cumayı kıldıracak imam';

  @override
  String get cumaImamNotYet =>
      'Cuma hatibi genellikle Perşembe günü açıklanır. Hutbe okunduktan sonra burada kendiliğinden görünür.';

  @override
  String get cumaImamUnknown => 'Bu haftanın imamı henüz açıklanmadı.';

  @override
  String cumaKhatib(String name) {
    return 'Hatip: $name';
  }

  @override
  String get cumaKhatibLabel => 'Bu Cuma hutbeyi okuyan';

  @override
  String cumaLastSermon(String date) {
    return 'Son Cuma hutbesi · $date';
  }

  @override
  String get cumaMosqueMecca => 'Mescid-i Haram';

  @override
  String get cumaMosqueMedina => 'Mescid-i Nebevi';

  @override
  String get cumaNearbyNoLocation =>
      'Mesafeleri görmek için konum iznini açın.';

  @override
  String get cumaNearbyTitle => 'Yakındaki önemli camiler';

  @override
  String get cumaPrayerAksam => 'Akşam';

  @override
  String get cumaPrayerIkindi => 'İkindi';

  @override
  String get cumaPrayerOgle => 'Öğle';

  @override
  String get cumaPrayerSabah => 'Sabah';

  @override
  String get cumaPrayerYatsi => 'Yatsı';

  @override
  String get cumaScheduleEmpty =>
      'İmam programı şu an alınamadı. İnternet bağlantınızı kontrol edip sayfayı aşağı çekerek yenileyin.';

  @override
  String cumaScheduleRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get cumaScheduleTitle => 'Haftalık imam programı';

  @override
  String get cumaSermonEmpty => 'Haftanın hutbesi henüz eklenmedi.';

  @override
  String get cumaSermonEnglish =>
      'Özet, İngilizce kaynaktan olduğu gibi alınmıştır.';

  @override
  String get cumaSermonLabel => 'Haftanın hutbesi';

  @override
  String get cumaSermonOpen => 'Hutbeyi oku';

  @override
  String cumaSource(String date) {
    return 'Kaynak: The Gate to Haramain (Haremeyn İşleri Başkanlığı duyurusu) · Güncelleme: $date';
  }

  @override
  String cumaStaleNote(String date) {
    return 'Bu haftanın bilgisi henüz girilmedi. Gösterilen bilgi $date Cuması\'na ait.';
  }

  @override
  String cumaThisFriday(String date) {
    return 'Bu Cuma · $date';
  }

  @override
  String get cumaTitle => 'Cuma Namazı';

  @override
  String get cuzdanAdjustmentReason => 'Açıklama';

  @override
  String get cuzdanAnalysisEmpty => 'Bu dönemde harcama yok.';

  @override
  String get cuzdanAnalysisTitle => 'Harcama analizi';

  @override
  String get cuzdanBalanceLabel => 'Puan bakiyem';

  @override
  String get cuzdanCancelReason => 'İptal sebebi';

  @override
  String get cuzdanCancelled => 'İptal edildi';

  @override
  String get cuzdanCancelledShort => 'İptal';

  @override
  String get cuzdanCardBrand => 'Rıhven';

  @override
  String get cuzdanCardHolder => 'KART SAHİBİ';

  @override
  String get cuzdanCardPoints => 'PUAN';

  @override
  String get cuzdanCardSubtitle => 'Sadakat Kartı';

  @override
  String get cuzdanClose => 'Kapat';

  @override
  String get cuzdanCodeCreating => 'Kod hazırlanıyor…';

  @override
  String get cuzdanCodeError =>
      'Kod oluşturulamadı. İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String cuzdanCodeOneTime(int minutes) {
    return 'Bu kod tek kullanımlıktır ve $minutes dakikada yenilenir.';
  }

  @override
  String get cuzdanCodeShowLive => 'Tek kullanımlık koda dön';

  @override
  String get cuzdanCodeShowStatic => 'Dükkanın kendi QR kodunu göster';

  @override
  String get cuzdanCodeTimeLeft => 'Kalan süre';

  @override
  String get cuzdanCodeWaiting => 'Kod okutuldu, işlem kaydediliyor…';

  @override
  String cuzdanCodeYourPoints(int points) {
    return 'Puanınız: $points';
  }

  @override
  String get cuzdanCouponAllShops => 'Tüm anlaşmalı dükkanlarda';

  @override
  String cuzdanCouponAtShop(String shop) {
    return 'Yalnız $shop';
  }

  @override
  String cuzdanCouponAvailable(int count) {
    return 'Bu dükkanda $count kupon kullanılabilir';
  }

  @override
  String get cuzdanCouponCode => 'Kupon kodu';

  @override
  String get cuzdanCouponDetails => 'Kupon ayrıntıları';

  @override
  String get cuzdanCouponHowTo =>
      'Kullanmak için dükkanda indirim kodunu açıp kuponu seç. Her kupon bir kez kullanılır.';

  @override
  String get cuzdanCouponNone => 'Kupon kullanma';

  @override
  String get cuzdanCouponOff => 'İNDİRİM';

  @override
  String get cuzdanCouponPickHint =>
      'Seçtiğin kupon koda eklenir; esnaf kodu okutunca indirim uygulanır.';

  @override
  String get cuzdanCouponPickTitle => 'Kupon seç';

  @override
  String cuzdanCouponSelected(String code) {
    return 'Kupon: $code';
  }

  @override
  String get cuzdanCouponTapHint => 'Ayrıntılar için dokun';

  @override
  String get cuzdanCouponUse => 'Kupon kullan';

  @override
  String cuzdanCouponUsed(String code) {
    return 'Kupon $code';
  }

  @override
  String cuzdanCouponValidUntil(String date) {
    return 'Son gün $date';
  }

  @override
  String get cuzdanCoupons => 'Kuponlar';

  @override
  String cuzdanDaysAgo(int days) {
    return '$days gün önce';
  }

  @override
  String get cuzdanDiscount => 'İndirim';

  @override
  String get cuzdanEmpty =>
      'Henüz alışveriş yok. Anlaşmalı dükkanlarda QR kodunuzu göstererek indirim ve puan kazanın.';

  @override
  String get cuzdanFilterAll => 'Tümü';

  @override
  String get cuzdanFilterEarned => 'Puan kazanılan';

  @override
  String get cuzdanFilterSpent => 'Puanla ödenen';

  @override
  String get cuzdanGiftPoints => 'Hediye puan';

  @override
  String get cuzdanGoShops => 'Anlaşmalı Dükkanlar';

  @override
  String get cuzdanGross => 'Tutar';

  @override
  String cuzdanHello(String name) {
    return 'Merhaba, $name';
  }

  @override
  String get cuzdanHideBalance => 'Bakiyeyi gizle';

  @override
  String get cuzdanHowEarn =>
      'Anlaşmalı dükkanlarda harcadığınız her 1 SAR için 1 puan kazanırsınız.';

  @override
  String get cuzdanHowPay =>
      'Puanla ödediğinizde dükkanın indirimi yine uygulanır.';

  @override
  String get cuzdanHowRecord =>
      'Uygulama ödeme almaz; yalnızca alışverişinizi kaydeder.';

  @override
  String get cuzdanHowShort => 'Nasıl?';

  @override
  String get cuzdanHowTitle => 'Puan nasıl çalışır?';

  @override
  String get cuzdanHowValue => '100 puan = 5 SAR değerindedir.';

  @override
  String get cuzdanLoadError =>
      'Harcamalar yüklenemedi. İnternet bağlantınızı kontrol edin.';

  @override
  String get cuzdanLoyaltyPoints => 'Sadakat Puanı';

  @override
  String get cuzdanMethodCard => 'Kredi kartı';

  @override
  String get cuzdanMethodCash => 'Nakit';

  @override
  String get cuzdanMethodPoints => 'Puan';

  @override
  String get cuzdanMonthEarned => 'Kazanılan puan';

  @override
  String get cuzdanMonthSpentPts => 'Puanla ödenen';

  @override
  String get cuzdanMonthTotal => 'Toplam harcama';

  @override
  String get cuzdanMyCoupons => 'Kuponlarım';

  @override
  String get cuzdanMyPurchases => 'Harcamalarım';

  @override
  String get cuzdanMyQr => 'QR\'ım';

  @override
  String get cuzdanNoCoupons => 'Şu an kullanılabilir kuponun yok.';

  @override
  String get cuzdanNoFilterMatch => 'Bu filtreye uygun işlem yok.';

  @override
  String get cuzdanNoShops => 'Anlaşmalı dükkân bulunamadı.';

  @override
  String cuzdanNotifEarned(String shop, String amount, int points) {
    return '$shop: $amount SAR ödendi, $points puan kazandınız.';
  }

  @override
  String cuzdanNotifSpent(String shop, String amount, int points) {
    return '$shop: $amount SAR tutarı $points puanla ödendi.';
  }

  @override
  String get cuzdanPaid => 'Ödenen';

  @override
  String get cuzdanPaidWithPoints => 'Puanla ödenen';

  @override
  String get cuzdanPaymentMethod => 'Ödeme türü';

  @override
  String get cuzdanPickShopHint =>
      'QR kodunuz seçtiğiniz dükkân için oluşturulur.';

  @override
  String get cuzdanPickShopTitle => 'Hangi dükkândasınız?';

  @override
  String cuzdanPointsAmount(String points) {
    return '$points puan';
  }

  @override
  String get cuzdanPointsCorrection => 'Puan düzeltmesi';

  @override
  String get cuzdanPointsEarned => 'Kazanılan puan';

  @override
  String cuzdanPointsMinus(int points) {
    return '−$points puan';
  }

  @override
  String cuzdanPointsPlus(int points) {
    return '+$points puan';
  }

  @override
  String get cuzdanPointsRevert => 'Puan hareketi geri alındı';

  @override
  String get cuzdanPointsReverted => 'Geri alındı';

  @override
  String get cuzdanPointsSpent => 'Harcanan puan';

  @override
  String cuzdanPointsWorth(String value) {
    return '≈ $value SAR değerinde';
  }

  @override
  String cuzdanProfileSubtitle(int points) {
    return '$points puan · alışveriş geçmişi';
  }

  @override
  String get cuzdanPurchaseCount => 'Alışveriş';

  @override
  String get cuzdanPurchaseCountLabel => 'Alışveriş sayısı';

  @override
  String get cuzdanRetry => 'Tekrar dene';

  @override
  String get cuzdanReviewAction => 'Değerlendir';

  @override
  String get cuzdanReviewComment => 'Yorumun (isteğe bağlı)';

  @override
  String get cuzdanReviewComplaint => 'Şikâyet olarak bildir';

  @override
  String get cuzdanReviewComplaintHint =>
      'Şikâyetin platform ekibine iletilir ve incelenir.';

  @override
  String get cuzdanReviewError =>
      'Değerlendirme gönderilemedi. Lütfen tekrar dene.';

  @override
  String get cuzdanReviewOnce =>
      'Değerlendirme bir kez gönderilir ve sonradan değiştirilemez.';

  @override
  String get cuzdanReviewPickStars => 'Lütfen 1–5 arası yıldız seç.';

  @override
  String get cuzdanReviewSend => 'Gönder';

  @override
  String get cuzdanReviewStar1 => 'Çok kötü';

  @override
  String get cuzdanReviewStar2 => 'Kötü';

  @override
  String get cuzdanReviewStar3 => 'İdare eder';

  @override
  String get cuzdanReviewStar4 => 'İyi';

  @override
  String get cuzdanReviewStar5 => 'Mükemmel';

  @override
  String get cuzdanReviewThanks => 'Değerlendirmen için teşekkürler!';

  @override
  String get cuzdanReviewThis => 'Bu alışverişi değerlendir';

  @override
  String get cuzdanReviewTitle => 'Alışverişi değerlendir';

  @override
  String get cuzdanReviewYours => 'Değerlendirmen';

  @override
  String cuzdanSar(String amount) {
    return '$amount SAR';
  }

  @override
  String get cuzdanShopDiscount => 'Dükkân indirimi';

  @override
  String cuzdanShopDiscountPct(int percent) {
    return 'Dükkân indirimi %$percent';
  }

  @override
  String get cuzdanShops => 'Dükkanlar';

  @override
  String get cuzdanShowBalance => 'Bakiyeyi göster';

  @override
  String get cuzdanSuccessTitle => 'Alışveriş kaydedildi';

  @override
  String get cuzdanThisMonth => 'Bu ay';

  @override
  String get cuzdanTitle => 'Harcamalarım ve Puanlarım';

  @override
  String get cuzdanToday => 'Bugün';

  @override
  String get cuzdanTotalDiscount => 'Kazanılan indirim';

  @override
  String get cuzdanTotalSpent => 'Toplam harcama';

  @override
  String cuzdanTxEarnedBig(int points) {
    return '+$points puan kazandınız';
  }

  @override
  String cuzdanTxSpentBig(int points) {
    return '$points puan kullandınız';
  }

  @override
  String cuzdanWorthRiyal(String value) {
    return '≈ $value riyal değerinde';
  }

  @override
  String get cuzdanYesterday => 'Dün';

  @override
  String get dinleAgain => 'Tekrar dinle';

  @override
  String get dinleCandidates => 'Olası ayetler';

  @override
  String get dinleCardSub =>
      'Telefonu okuyuşa doğru tutun; okunan ayet ekranda belirsin.';

  @override
  String get dinleCardTitle => 'İmamı dinlet, ayeti bul';

  @override
  String get dinleKeepListening =>
      'Dinlemeye devam ediyor; aday ayetler güncelleniyor.';

  @override
  String get dinleListening => 'Dinleniyor… Telefonu okuyuşa doğru tutun.';

  @override
  String get dinleNoArabic =>
      'Arapça tanıma için internet bağlantısı gerekiyor. İnternetsiz kullanmak için telefon ayarlarında Google konuşma tanıma bölümünden Arapça çevrimdışı paketi indirebilirsiniz.';

  @override
  String get dinleNoPermission =>
      'Mikrofon ya da konuşma tanıma izni verilmedi. Telefon ayarlarından izin verip tekrar deneyin.';

  @override
  String get dinleNothing =>
      'Ayet bulunamadı. Okuyuşa daha yakın durup tekrar deneyin.';

  @override
  String get dinlePossible => 'Olası';

  @override
  String get dinlePreparing => 'Mikrofon hazırlanıyor…';

  @override
  String get dinleStop => 'Durdur';

  @override
  String get dinleStopped => 'Bulunan olası ayetler aşağıda.';

  @override
  String get dinleStrong => 'Güçlü eşleşme';

  @override
  String get dualarAllFilesDownloaded => 'Tüm dosyalar başarıyla indirildi!';

  @override
  String get dualarArabicText => 'Arapça Metin';

  @override
  String get dualarBookPageView => 'Kitap sayfası görünümü';

  @override
  String get dualarChangeStartNumber => 'Başlangıç sayısını değiştir';

  @override
  String get dualarCompleted => 'Tamamlandı';

  @override
  String get dualarContentDownloadSuccess => 'İçerikler başarıyla indirildi!';

  @override
  String get dualarContentDownloadTitle => 'İçerik İndir';

  @override
  String get dualarContinue => 'Devam Et';

  @override
  String dualarContinueFrom(int count) {
    return '$count sayısından devam et';
  }

  @override
  String get dualarCustom => 'Özel';

  @override
  String dualarCustomValue(int value) {
    return 'Özel ($value)';
  }

  @override
  String dualarDeleteZikirConfirm(String name) {
    return '$name adlı zikri silmek istediğinize emin misiniz?';
  }

  @override
  String get dualarDeleteZikirTitle => 'Zikri Sil';

  @override
  String get dualarDlSay => 'Say Duaları';

  @override
  String get dualarDlTavaf => 'Tavaf Duaları';

  @override
  String get dualarDownload => 'İndir';

  @override
  String get dualarDownloadAll => 'Tümünü indir';

  @override
  String get dualarDownloadContent => 'İçerik indir';

  @override
  String get dualarDownloadDialogInfo =>
      'Kitap sayfası görsellerini indirerek internetsiz kullanabilirsiniz. Dua metinleri zaten cihazınızda.';

  @override
  String dualarDownloadErrorDetail(String error) {
    return 'İndirme sırasında bir hata oluştu: $error';
  }

  @override
  String dualarDownloadErrorGeneric(String error) {
    return 'İndirme hatası: $error';
  }

  @override
  String get dualarDownloadFailedShort => 'İndirme başarısız';

  @override
  String get dualarDownloadFailedTitle => 'İndirme başarısız!';

  @override
  String dualarDownloadItemFailed(String name, String error) {
    return '$name indirilemedi: $error';
  }

  @override
  String get dualarDownloaded => 'İndirildi ✓';

  @override
  String get dualarDownloading => 'İndiriliyor';

  @override
  String get dualarDownloadingTitle => 'İndiriliyor...';

  @override
  String get dualarEditZikirTitle => 'Zikri Düzenle';

  @override
  String get dualarEndShort => 'Bitiş';

  @override
  String get dualarEnterName => 'Lütfen bir isim giriniz!';

  @override
  String get dualarEnterNumber => 'Lütfen bir sayı giriniz!';

  @override
  String get dualarEnterTarget => 'Lütfen bir hedef belirleyin!';

  @override
  String dualarFileDownloadError(String error) {
    return 'Dosya indirme hatası: $error';
  }

  @override
  String get dualarFileDownloading => 'Dosya indiriliyor...';

  @override
  String dualarFileNotDownloaded(String name, String error) {
    return 'Dosya $name indirilemedi: $error';
  }

  @override
  String dualarFileProgress(int current, int total) {
    return 'Dosya $current/$total indiriliyor...';
  }

  @override
  String get dualarFillAllFields => 'Lütfen Boş Alan Bırakmayınız.';

  @override
  String dualarImageCount(int count) {
    return '$count resim';
  }

  @override
  String get dualarImageNotDownloaded => 'Resim henüz indirilmemiş';

  @override
  String get dualarMeaning => 'Anlamı';

  @override
  String get dualarNewZikir => 'Yeni zikir';

  @override
  String get dualarNoInternet => 'İnternet bağlantısı yok';

  @override
  String get dualarNoInternetCheck =>
      'İnternet bağlantısı yok. Lütfen bağlantınızı kontrol edin.';

  @override
  String get dualarNoLanguageOption =>
      'Bu sayfa için dil seçeneği mevcut değil';

  @override
  String get dualarNoSavedZikir => 'Henüz kayıtlı zikriniz yok';

  @override
  String get dualarNoSavedZikirHint =>
      'Zikirmatik\'te çektiğiniz zikri \"Kaydet\" ile bu listeye ekleyebilirsiniz.';

  @override
  String get dualarOptions => 'Seçenekler';

  @override
  String dualarOverallProgress(int percent) {
    return 'Genel: %$percent';
  }

  @override
  String get dualarReading => 'Okunuşu';

  @override
  String get dualarReset => 'Sıfırla';

  @override
  String get dualarResetConfirm => 'Sayaç sıfırlansın mı?';

  @override
  String dualarRoundsCompleted(int count) {
    return '$count tur tamamlandı';
  }

  @override
  String get dualarSaveAsTitle => 'Listeye hangi adla kaydedeceksiniz?';

  @override
  String get dualarSavedZikirs => 'Kayıtlı Zikirlerim';

  @override
  String dualarSavtCompletedReset(int count) {
    return '$count şavt tamamlandı. Sıfırlamak için sayaca uzun basın.';
  }

  @override
  String dualarSavtCongrats(int count) {
    return 'Tebrikler! $count şavtı tamamladınız.';
  }

  @override
  String get dualarSavtCounter => 'Şavt Sayacı';

  @override
  String get dualarSavtPlusOne => 'Şavt +1';

  @override
  String dualarSavtShort(int number) {
    return '$number. Şavt';
  }

  @override
  String get dualarSayDownloading => 'Say duaları indiriliyor...';

  @override
  String get dualarSayPageTitle => 'Sa\'y Duaları (Safa ve Merve)';

  @override
  String dualarServerError(int code) {
    return 'Sunucu hatası: $code';
  }

  @override
  String get dualarSetTargetTitle => 'Kendinize bir hedef belirleyin.';

  @override
  String get dualarSilent => 'Sessiz';

  @override
  String get dualarStartFromTitle => 'Nereden başlayıp çekmek istiyorsunuz?';

  @override
  String get dualarStartNumberHint => 'Başlangıç sayısı';

  @override
  String get dualarStartShort => 'Başlangıç';

  @override
  String get dualarTap => 'Dokun';

  @override
  String get dualarTargetHint => 'Örn. 500';

  @override
  String get dualarTargetReached => 'Hedefinize ulaştınız!';

  @override
  String dualarTargetSet(int target) {
    return 'Hedefiniz $target olarak belirlendi!';
  }

  @override
  String get dualarTargetTooBig => 'Hedefiniz 99999\'dan büyük olamaz!';

  @override
  String get dualarTargetZero => 'Hedefiniz 0 olamaz!';

  @override
  String get dualarTavafDownloading => 'Tavaf duaları indiriliyor...';

  @override
  String get dualarTavafPageTitle => 'Şavt Duaları (Tavaf)';

  @override
  String get dualarTextView => 'Metin görünümü';

  @override
  String get dualarTextViewOffline =>
      'Metin görünümü internetsiz de kullanılabilir.';

  @override
  String get dualarThemeColor => 'Tema rengi';

  @override
  String get dualarTimeout => 'Zaman aşımı';

  @override
  String get dualarTurkishTranslation => 'Türkçe Çeviri';

  @override
  String get dualarUndo => 'Geri al';

  @override
  String get dualarVibration => 'Titreşim';

  @override
  String get dualarVibrationOff => 'Titreşim kapatıldı';

  @override
  String get dualarVibrationOn => 'Titreşim açıldı';

  @override
  String get dualarViewList => 'Listeyi Gör';

  @override
  String dualarYourTarget(int target) {
    return 'Hedefiniz: $target';
  }

  @override
  String dualarZikirContinuing(String name) {
    return '$name adlı zikire devam ediyorsunuz.';
  }

  @override
  String get dualarZikirCount => 'Zikir Sayısı';

  @override
  String get dualarZikirMaxReached => 'Zikirmatik daha fazla artamaz!';

  @override
  String get dualarZikirName => 'Zikir Adı';

  @override
  String get dualarZikirNameHint => 'Örn. Sübhanallah';

  @override
  String get dualarZikirSaved => 'Zikriniz Başarıyla Kaydedildi!';

  @override
  String dualarZikirSavedCount(String name, int count) {
    return '\"$name\" kaydedildi ($count)';
  }

  @override
  String get dualarZikirmatik => 'Zikirmatik';

  @override
  String get esmaCardSubtitle => 'Allah\'ın 99 güzel ismi';

  @override
  String esmaCount(int count) {
    return '$count isim';
  }

  @override
  String get esmaDetailMissing => 'Bu ismin ayrıntılı açıklaması hazırlanıyor.';

  @override
  String get esmaDraftNote =>
      'Bu içerik din hizmetleri editörünün onayını bekliyor. Okunuş ve anlamlar kısa açıklamadır.';

  @override
  String get esmaEmpty => 'Eşleşen isim yok.';

  @override
  String get esmaFavorite => 'Favori';

  @override
  String esmaFavorites(int count) {
    return 'Favoriler ($count)';
  }

  @override
  String get esmaHikmet => 'Hikmeti ve bize dersi';

  @override
  String get esmaInQuran => 'Kur\'an\'da';

  @override
  String get esmaListen => 'Dinle';

  @override
  String get esmaMana => 'Manası';

  @override
  String get esmaMenkibeNote =>
      'Menkıbe: büyüklerimizden nakledilen ibretli hikâyedir; hadis veya ayet değildir.';

  @override
  String get esmaNoVoice =>
      'Bu cihazda bu dil için ses paketi yok. Telefon ayarlarında \"Metin okuma\" bölümünden eklenebilir.';

  @override
  String get esmaSearchHint => 'İsim, okunuş ya da anlam ara';

  @override
  String get esmaSourceNote =>
      'Başlıca kaynaklar: Gazzâlî, el-Maksadü\'l-esnâ; TDV İslâm Ansiklopedisi. Sıra: Tirmizî, Daavât 82.';

  @override
  String get esmaStoryHadis => 'Hadis';

  @override
  String get esmaStoryKissa => 'Kur\'an kıssası';

  @override
  String get esmaStoryMenkibe => 'Menkıbe';

  @override
  String get esmaStorySiyer => 'Siyer';

  @override
  String get esmaTitle => 'Esmaül Hüsna';

  @override
  String get esmaVoiceHint =>
      'Telefonunuzdaki seslerden birini dinleyip seçin. Seçiminiz hatırlanır.';

  @override
  String esmaVoiceN(int n) {
    return 'Ses $n';
  }

  @override
  String get esmaVoiceTitle => 'Ses seç';

  @override
  String get esmaZikir => 'Zikri şerifi';

  @override
  String esmaZikirLine(String ad, int sayi) {
    return 'Yâ $ad · $sayi defa';
  }

  @override
  String get esmaZikirNote =>
      'Sayı, ismin ebced değeridir; büyüklerimizin geleneğidir, dinî bir zorunluluk değildir.';

  @override
  String get esnafAllTransactions => 'Tüm işlemler';

  @override
  String get esnafAmountInvalid => 'Geçerli bir tutar girin.';

  @override
  String get esnafAmountLabel => 'Tutar (SAR)';

  @override
  String esnafAmountTooHigh(String max) {
    return 'Tek işlemde en fazla $max girilebilir.';
  }

  @override
  String get esnafBackHome => 'Ana sayfa';

  @override
  String get esnafByMethod => 'Ödeme türüne göre';

  @override
  String esnafCalcCoupon(String code) {
    return 'Kupon $code';
  }

  @override
  String esnafCalcDiscount(int percent) {
    return 'İndirim (%$percent)';
  }

  @override
  String get esnafCalcGross => 'Brüt tutar';

  @override
  String get esnafCalcPayable => 'Ödenecek';

  @override
  String get esnafCalcPointsBalance => 'Misafirin bakiyesi';

  @override
  String get esnafCalcPointsEarned => 'Kazanılan puan';

  @override
  String get esnafCalcPointsNeeded => 'Gereken puan';

  @override
  String get esnafCalcPointsSpent => 'Harcanan puan';

  @override
  String get esnafCancelAction => 'İptal et';

  @override
  String esnafCancelConfirmBody(String guest, String amount) {
    return '$guest adına $amount tutarındaki işlem iptal edilecek. Bu işlem geri alınamaz.';
  }

  @override
  String get esnafCancelConfirmTitle => 'Emin misiniz?';

  @override
  String get esnafCancelDenied =>
      'İptal edilemedi: 24 saatlik iptal süresi dolmuş olabilir.';

  @override
  String get esnafCancelDone => 'İşlem iptal edildi.';

  @override
  String get esnafCancelReason => 'İptal sebebi';

  @override
  String get esnafCancelReasonPrompt =>
      'İptal sebebini yazın. Acenteniz bu kaydı görür.';

  @override
  String get esnafCancelReasonRequired => 'Lütfen kısa bir sebep yazın.';

  @override
  String get esnafCancelTitle => 'İşlemi iptal et';

  @override
  String get esnafCancelWindowPassed =>
      'İşlemler yalnızca ilk 24 saat içinde iptal edilebilir.';

  @override
  String get esnafCancelledAt => 'İptal zamanı';

  @override
  String get esnafCancelledTag => 'İptal';

  @override
  String esnafCodeLabel(String code) {
    return 'Kod: $code';
  }

  @override
  String get esnafContinue => 'Devam';

  @override
  String get esnafCopied => 'Rapor panoya kopyalandı.';

  @override
  String get esnafCopy => 'Kopyala';

  @override
  String esnafCouponApplied(String amount) {
    return 'Uygulanan kupon indirimi: $amount';
  }

  @override
  String get esnafCouponEnterAmount =>
      'Tutarı girince kupon indirimi hesaplanır.';

  @override
  String get esnafCouponErrAlreadyUsed =>
      'Misafir bu kuponu daha önce kullanmış.';

  @override
  String get esnafCouponErrExhausted => 'Kupon kullanım sınırına ulaştı.';

  @override
  String get esnafCouponErrExpired => 'Kuponun süresi dolmuş.';

  @override
  String get esnafCouponErrInactive => 'Kupon pasif.';

  @override
  String esnafCouponErrMinSpend(String amount) {
    return 'Bu kupon en az $amount alışverişte geçerli.';
  }

  @override
  String get esnafCouponErrNotFound => 'Kupon bulunamadı.';

  @override
  String get esnafCouponErrNotStarted => 'Kupon henüz başlamadı.';

  @override
  String get esnafCouponErrOtherAgency =>
      'Kupon bu misafirin acentesi için geçerli değil.';

  @override
  String get esnafCouponErrOtherShop => 'Kupon bu dükkanda geçerli değil.';

  @override
  String get esnafCouponErrSave =>
      'Kupon kullanılamadı: misafir bu kuponu daha önce kullanmış ya da kupon az önce tükenmiş olabilir. Misafirden kuponsuz yeni bir kod üretmesini isteyin.';

  @override
  String get esnafCouponErrZero => 'Bu tutarda kupon indirimi uygulanamıyor.';

  @override
  String esnafCouponFixed(String amount) {
    return '$amount indirim';
  }

  @override
  String get esnafCouponInvalidHint =>
      'Bu kodla işlem kaydedilemez. Misafirden kuponsuz yeni bir kod üretmesini isteyin.';

  @override
  String get esnafCouponLoading => 'Kupon kontrol ediliyor…';

  @override
  String esnafCouponMax(String amount) {
    return 'en fazla $amount';
  }

  @override
  String esnafCouponMin(String amount) {
    return 'en az $amount alışverişte';
  }

  @override
  String esnafCouponPercent(String value) {
    return '%$value indirim';
  }

  @override
  String esnafCouponTitle(String code) {
    return 'Kupon: $code';
  }

  @override
  String get esnafDayReport => 'Gün sonu raporu';

  @override
  String esnafDiscountBadge(int percent) {
    return '%$percent indirim';
  }

  @override
  String esnafDiscountShort(String amount) {
    return 'indirim $amount';
  }

  @override
  String get esnafErrExpired => 'Kodun süresi doldu';

  @override
  String get esnafErrExpiredBody =>
      'Kodun süresi doldu. Misafirden yeni kod isteyip tekrar okutun.';

  @override
  String get esnafErrInvalidCode =>
      'Bu kod geçersiz, süresi dolmuş ya da daha önce kullanılmış.';

  @override
  String get esnafErrNetwork =>
      'Bağlantı sorunu. İnternetinizi kontrol edip tekrar deneyin.';

  @override
  String get esnafErrNotFound => 'Kod bulunamadı';

  @override
  String get esnafErrNotOurs => 'Bu bir Rıhven kodu değil';

  @override
  String get esnafErrNotOursBody =>
      'Misafirden uygulamadaki esnaf kodunu açmasını isteyin.';

  @override
  String get esnafErrOtherAgency => 'Anlaşmalı acente değil';

  @override
  String get esnafErrOtherAgencyBody =>
      'Bu misafirin acentesiyle dükkanınızın indirim anlaşması yok.';

  @override
  String get esnafErrSave => 'Kaydedilemedi. Lütfen tekrar deneyin.';

  @override
  String get esnafErrTitle => 'İşlem kaydedilemedi';

  @override
  String get esnafErrUsed => 'Kod daha önce kullanılmış';

  @override
  String esnafErrUsedAt(String shop) {
    return 'Bu kod \"$shop\" dükkanında kullanıldı. Misafirden yeni kod isteyin.';
  }

  @override
  String get esnafErrUsedBody =>
      'Misafirden yeni bir kod oluşturmasını isteyin.';

  @override
  String get esnafGuest => 'Misafir';

  @override
  String get esnafGuestPoints => 'Puan bakiyesi';

  @override
  String get esnafGuestTrip => 'Sefer';

  @override
  String get esnafHistoryTitle => 'İşlem geçmişi';

  @override
  String get esnafLoadFailed => 'Veriler yüklenemedi';

  @override
  String get esnafLoadFailedBody =>
      'İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get esnafLoginCodeError => 'Esnaf kodu 6 karakter olmalı (A-Z, 2-9).';

  @override
  String get esnafLoginCodeLabel => 'Esnaf kodu';

  @override
  String get esnafLoginHint => 'Kod ve PIN size acenteniz tarafından verilir.';

  @override
  String get esnafLoginNotMerchant => 'Bu hesap bir esnaf hesabı değil.';

  @override
  String get esnafLoginPinError => 'PIN 6 haneli olmalı.';

  @override
  String get esnafLoginPinLabel => 'PIN';

  @override
  String get esnafLoginType => 'Esnaf';

  @override
  String get esnafLoginUseMerchant =>
      'Bu bir esnaf hesabı. Lütfen \"Esnaf\" girişini seçin.';

  @override
  String get esnafLoginWrong => 'Esnaf kodu ya da PIN hatalı.';

  @override
  String get esnafLogoCamera => 'Fotoğraf çek';

  @override
  String get esnafLogoGallery => 'Galeriden seç';

  @override
  String get esnafLogoRemove => 'Logoyu kaldır';

  @override
  String get esnafLogout => 'Çıkış yap';

  @override
  String get esnafLogoutConfirm => 'Oturumu kapatmak istiyor musunuz?';

  @override
  String get esnafMenuShopInfo => 'Dükkan bilgilerim';

  @override
  String get esnafMethodAll => 'Tümü';

  @override
  String get esnafMethodCard => 'Kredi kartı';

  @override
  String get esnafMethodCash => 'Nakit';

  @override
  String get esnafMethodLabel => 'Ödeme türü';

  @override
  String get esnafMethodPoints => 'Puan';

  @override
  String get esnafNewTx => 'Yeni işlem';

  @override
  String get esnafNoCollectNote =>
      'Uygulama ödeme almaz; yalnızca kaydı tutar.';

  @override
  String get esnafNoTransactions => 'Bu filtreye uygun işlem yok.';

  @override
  String get esnafNoTransactionsToday => 'Bugün henüz işlem yok.';

  @override
  String get esnafNoteLabel => 'Not (isteğe bağlı)';

  @override
  String esnafPointsInsufficient(String need, String balance) {
    return 'Puan yetersiz: $need puan gerekli, bakiye $balance.';
  }

  @override
  String get esnafPointsNone =>
      'Misafirin puan bakiyesi yok; puanla ödeme yapılamaz.';

  @override
  String get esnafRange30 => '30 gün';

  @override
  String get esnafRange7 => '7 gün';

  @override
  String get esnafRangeCustom => 'Özel';

  @override
  String get esnafRangeToday => 'Bugün';

  @override
  String get esnafRecentTransactions => 'Son işlemler';

  @override
  String get esnafReportCancelled => 'İptal edilen işlem';

  @override
  String get esnafReportFooter => 'Rıhven – Esnaf Paneli';

  @override
  String esnafReportHeader(String shop) {
    return '$shop – Gün sonu raporu';
  }

  @override
  String get esnafReportPickDay => 'Rapor günü seçin';

  @override
  String get esnafReviewComplaint => 'Şikâyet';

  @override
  String get esnafReviewTitle => 'Misafir değerlendirmesi';

  @override
  String esnafSar(String amount) {
    return '$amount SAR';
  }

  @override
  String get esnafSaveTx => 'İşlemi kaydet';

  @override
  String get esnafScanAgain => 'Tekrar okut';

  @override
  String get esnafScanQr => 'QR Okut';

  @override
  String get esnafScanQrHint => 'Misafirin telefonundaki kodu okutun';

  @override
  String get esnafShopDescription => 'Açıklama';

  @override
  String get esnafShopHours => 'Çalışma saatleri';

  @override
  String get esnafShopInactive =>
      'Dükkanınız şu an pasif. İşlem yapılamaz; acentenizle görüşün.';

  @override
  String get esnafShopNotFound => 'Dükkan bulunamadı';

  @override
  String get esnafShopNotFoundBody =>
      'Hesabınıza bağlı bir dükkan yok. Lütfen acentenizle iletişime geçin.';

  @override
  String get esnafShopPhone => 'Telefon';

  @override
  String get esnafShopReadOnlyNote =>
      'Dükkan adı ve indirim oranını yalnızca acenteniz değiştirebilir.';

  @override
  String get esnafShopSaved => 'Dükkan bilgileri kaydedildi.';

  @override
  String get esnafShopWhatsapp => 'WhatsApp';

  @override
  String get esnafStatCount => 'İşlem';

  @override
  String get esnafStatDiscount => 'Verilen indirim';

  @override
  String get esnafStatNet => 'Net ciro';

  @override
  String get esnafSuccessBody =>
      'Ödemeyi kendi kasanızda ya da POS cihazınızda alın.';

  @override
  String get esnafSuccessTitle => 'İşlem kaydedildi';

  @override
  String get esnafTime => 'Zaman';

  @override
  String get esnafTitle => 'Esnaf Paneli';

  @override
  String get esnafTodaySummary => 'Bugünün özeti';

  @override
  String get esnafTxTitle => 'Yeni işlem';

  @override
  String get ezanAlarmAddOwn => 'Telefonumdan ezan sesi ekle';

  @override
  String get ezanAlarmAddOwnSub =>
      'Sevdiğiniz bir hafızın ezan kaydını (MP3) seçin.';

  @override
  String get ezanAlarmAdhan => 'Ezan sesi';

  @override
  String get ezanAlarmAksam => 'Akşam';

  @override
  String get ezanAlarmAppliedAll => 'Ses tüm vakitlere uygulandı.';

  @override
  String get ezanAlarmApplyAll => 'Bu sesi tüm vakitlere uygula';

  @override
  String get ezanAlarmBadgeOff => 'KAPALI';

  @override
  String get ezanAlarmBadgeOn => 'AÇIK';

  @override
  String get ezanAlarmBefore => 'Vakitten önce';

  @override
  String get ezanAlarmBuiltIn => 'Uygulamada';

  @override
  String get ezanAlarmCardSub =>
      'Beş vakitte ezan sesi ya da bildirim; vakitten önce ve vakit çıkmadan hatırlatma';

  @override
  String get ezanAlarmChange => 'Değiştir';

  @override
  String get ezanAlarmChannelAdhan => 'Ezan';

  @override
  String get ezanAlarmChannelNotif => 'Vakit bildirimleri';

  @override
  String get ezanAlarmDelete => 'Sesi sil';

  @override
  String get ezanAlarmDownloadFailed =>
      'Ses indirilemedi. İnternet bağlantınızı kontrol edin.';

  @override
  String get ezanAlarmDownloaded => 'İndirildi';

  @override
  String get ezanAlarmEnable => 'Ezan vakti hatırlatıcısı';

  @override
  String get ezanAlarmEnableSub =>
      'Vakit girince seçtiğiniz müezzinin sesiyle ezan ya da normal bildirim. İnternet ve uygulamanın açık olması gerekmez.';

  @override
  String get ezanAlarmEnding => 'Vakit çıkmadan';

  @override
  String get ezanAlarmEndingHint =>
      'Vaktin sonu: sabah için güneşin doğuşu, öğle için ikindi, ikindi için akşam, akşam için yatsı, yatsı için ertesi günün imsakı.';

  @override
  String get ezanAlarmFajrBadge => 'Sabah ezanı';

  @override
  String get ezanAlarmFajrHint =>
      'Sabah ezanında \"es-salâtu hayrun mine\'n-nevm\" bulunur; yalnız sabah vakti için seçin.';

  @override
  String get ezanAlarmGroupKudus => 'Kudüs · Mescid-i Aksâ';

  @override
  String get ezanAlarmGroupKuveyt => 'Kuveyt';

  @override
  String get ezanAlarmGroupMedine => 'Medine · Mescid-i Nebevî';

  @override
  String get ezanAlarmGroupMekke => 'Mekke · Mescid-i Haram';

  @override
  String get ezanAlarmGroupMisir => 'Mısır';

  @override
  String get ezanAlarmGroupOwn => 'Benim eklediklerim';

  @override
  String get ezanAlarmGroupSuudi => 'Suudi Arabistan';

  @override
  String get ezanAlarmGroupTurkiye => 'Türkiye';

  @override
  String get ezanAlarmGroupYemen => 'Yemen';

  @override
  String get ezanAlarmIkindi => 'İkindi';

  @override
  String get ezanAlarmIosNote =>
      'iPhone\'da vaktinde Mescid-i Nebevî ya da Türkiye ezanının ilk 28 saniyesi bildirim sesi olarak çalar. Seçtiğiniz müezzinin tam ezanını dinlemek için bildirime dokunun. Telefon sessizdeyken ses çıkmaz. Hatırlatmaların sürmesi için uygulamayı birkaç günde bir açın.';

  @override
  String get ezanAlarmLocation => 'Vakitler';

  @override
  String get ezanAlarmMedine => 'Medine-i Münevvere';

  @override
  String get ezanAlarmMedineShort => 'Medine';

  @override
  String get ezanAlarmMekke => 'Mekke-i Mükerreme';

  @override
  String get ezanAlarmMekkeShort => 'Mekke';

  @override
  String ezanAlarmMinutes(int count) {
    return '$count dk';
  }

  @override
  String ezanAlarmMinutesBefore(int count) {
    return '$count dk önce';
  }

  @override
  String ezanAlarmMinutesLeft(int count) {
    return 'çıkmasına $count dk';
  }

  @override
  String get ezanAlarmNoTimes =>
      'Vakitler alınamadı. İnternete bağlanıp bu ekranı bir kez açın; vakitler bir ay için saklanır.';

  @override
  String get ezanAlarmNone => 'Kurulu uyarı yok.';

  @override
  String get ezanAlarmNotif => 'Bildirim';

  @override
  String ezanAlarmNotifAdhan(String vakit) {
    return '$vakit ezanı';
  }

  @override
  String ezanAlarmNotifBefore(String vakit, int count) {
    return '$vakit vaktine $count dakika kaldı';
  }

  @override
  String ezanAlarmNotifBody(String yer, String saat) {
    return '$yer · $saat';
  }

  @override
  String ezanAlarmNotifEnding(String vakit, int count) {
    return '$vakit vaktinin çıkmasına $count dakika kaldı';
  }

  @override
  String ezanAlarmNotifEndingBody(String yer, String saat) {
    return '$yer · vakit $saat itibarıyla çıkar';
  }

  @override
  String ezanAlarmNotifEntered(String vakit) {
    return '$vakit vakti girdi';
  }

  @override
  String get ezanAlarmOff => 'Kapalı';

  @override
  String get ezanAlarmOgle => 'Öğle';

  @override
  String get ezanAlarmOnTime => 'Vaktinde';

  @override
  String get ezanAlarmPermBattery => 'Pil kısıtlamasından muaf';

  @override
  String get ezanAlarmPermBatterySub =>
      'Bazı telefonlar arka plandaki alarmları geciktirir; Rıhven\'i kısıtlamasız yapın.';

  @override
  String get ezanAlarmPermExact => 'Tam zamanlı alarm';

  @override
  String get ezanAlarmPermExactSub =>
      'Ezanın dakikası dakikasına okunması için gerekli. İzin yoksa birkaç dakika sapabilir ve ezan yerine bildirim gelebilir.';

  @override
  String get ezanAlarmPermNotif => 'Bildirim izni';

  @override
  String get ezanAlarmPermNotifSub =>
      'Bildirimler ve ezan sırasındaki \"Durdur\" düğmesi için.';

  @override
  String get ezanAlarmPermTitle => 'Zamanında çalması için';

  @override
  String get ezanAlarmPickTurkiye => 'Türkiye için il ve ilçe seçin';

  @override
  String get ezanAlarmPickVoice => 'Müezzin seçin';

  @override
  String ezanAlarmPickVoiceFor(String vakit) {
    return '$vakit için ezan sesi';
  }

  @override
  String get ezanAlarmPreviewFailed => 'Ses çalınamadı.';

  @override
  String get ezanAlarmRefreshBody =>
      'Kurulu vakitler bitmek üzere. Devam etmesi için Rıhven\'i bir kez açın.';

  @override
  String get ezanAlarmRefreshTitle => 'Ezan hatırlatıcısı';

  @override
  String get ezanAlarmSabah => 'Sabah';

  @override
  String get ezanAlarmShortNote =>
      'Vakit girmeden önceki ve vakit çıkmadan önceki hatırlatmada ezanın yalnız başı (ilk tekbirler) çalar; tam ezan vakit girince okunur.';

  @override
  String get ezanAlarmSilentMode => 'Telefon sessizdeyken ezan okunmasın';

  @override
  String get ezanAlarmSilentModeSub =>
      'Sessiz ya da titreşim modunda yalnız bildirim gelir. Telefonla görüşürken ezan hiç okunmaz.';

  @override
  String ezanAlarmSize(String mb) {
    return '$mb MB';
  }

  @override
  String get ezanAlarmSound => 'Ses ayarları';

  @override
  String get ezanAlarmSourceSa =>
      'Ümmü\'l-Kurâ takvimi; cihazda, internetsiz hesaplanır';

  @override
  String get ezanAlarmSourceTr => 'Diyanet İşleri Başkanlığı vakitleri';

  @override
  String get ezanAlarmStop => 'Durdur';

  @override
  String get ezanAlarmStopNow => 'Ezanı durdur';

  @override
  String get ezanAlarmTest => 'Dene';

  @override
  String get ezanAlarmTestBody =>
      'Deneme: hatırlatıcı bu sesle ve bu ses seviyesiyle çalacak.';

  @override
  String get ezanAlarmTitle => 'Ezan Vakti Hatırlatıcısı';

  @override
  String get ezanAlarmToday => 'Bugün';

  @override
  String get ezanAlarmTomorrow => 'Yarın';

  @override
  String get ezanAlarmTurkiye => 'Türkiye';

  @override
  String get ezanAlarmUpcoming => 'Sıradaki uyarılar';

  @override
  String get ezanAlarmVibrate => 'Ezanla birlikte titret';

  @override
  String get ezanAlarmVoice => 'Ezan sesi';

  @override
  String get ezanAlarmVoiceNote =>
      '\"Uygulamada\" işaretli sesler hazır gelir. Diğerleri seçince bir kez indirilir ve sonra internetsiz çalar. Dinlemek için ▶ düğmesine basın.';

  @override
  String get ezanAlarmVoiceSource =>
      'Ezan kayıtları: Kiwifu/adhan-mp3 açık ezan arşivi (GitHub).';

  @override
  String get ezanAlarmVolume => 'Ezan ses seviyesi';

  @override
  String get ezanAlarmVolumeSub => 'Telefonun alarm sesi seviyesine göre';

  @override
  String get ezanAlarmYatsi => 'Yatsı';

  @override
  String get genelBildirimAudienceNote =>
      'Acenteli, bireysel ve girişsiz bütün kullanıcıların Bildirimler sayfasına düşer. Uygulaması açık olanlara bildirim olarak da görünür.';

  @override
  String get genelBildirimConfirmBody =>
      'Bu bildirim uygulamayı kullanan bütün kullanıcılara gider.';

  @override
  String get genelBildirimConfirmTitle => 'Herkese gönderilsin mi?';

  @override
  String get genelBildirimDeleteTitle => 'Bildirim silinsin mi?';

  @override
  String get genelBildirimFieldBody => 'Mesaj';

  @override
  String get genelBildirimFieldTitle => 'Başlık';

  @override
  String get genelBildirimHistory => 'Gönderilenler';

  @override
  String get genelBildirimKaynak => 'Rıhven';

  @override
  String get genelBildirimModuleDesc =>
      'Güncelleme, değişiklik, bakım duyurusu';

  @override
  String get genelBildirimNew => 'Yeni bildirim';

  @override
  String get genelBildirimSend => 'Herkese gönder';

  @override
  String get genelBildirimSendError =>
      'İşlem yapılamadı. Bağlantınızı kontrol edin.';

  @override
  String get genelBildirimSent => 'Bildirim gönderildi.';

  @override
  String get genelBildirimSentNoPush =>
      'Gönderildi. Push sunucusuna ulaşılamadığı için şimdilik yalnız uygulaması açık olanlara anında gider; diğerleri uygulamayı açınca görür.';

  @override
  String get genelBildirimSubtitle => 'Uygulamayı kullanan herkese';

  @override
  String get genelBildirimTitle => 'Genel Bildirim';

  @override
  String get genelBildirimTplBakimBody =>
      'Sistemimiz kısa bir süre bakımda olacak. Bu sırada bazı bölümler çalışmayabilir. Anlayışınız için teşekkür ederiz.';

  @override
  String get genelBildirimTplBakimTitle => 'Planlı bakım';

  @override
  String get genelBildirimTplDegisiklikBody =>
      'Uygulamada bazı bölümleri yeniledik: ';

  @override
  String get genelBildirimTplDegisiklikTitle => 'Uygulamada yenilikler';

  @override
  String get genelBildirimTplGuncellemeBody =>
      'Uygulamanın yeni sürümü yayınlandı. Mağazadan güncelleyerek yeni özellikleri kullanabilirsiniz.';

  @override
  String get genelBildirimTplGuncellemeTitle => 'Yeni sürüm yayında';

  @override
  String get genelBildirimTurBakim => 'Bakım';

  @override
  String get genelBildirimTurDegisiklik => 'Yenilik';

  @override
  String get genelBildirimTurDuyuru => 'Duyuru';

  @override
  String get genelBildirimTurGuncelleme => 'Güncelleme';

  @override
  String get guestAgencyBody =>
      'Rehberiniz size bir Kullanıcı ID ve şifre verir. Giriş ekranında \"Misafir\" seçip bu bilgilerle girin.';

  @override
  String get guestAgencyTitle => 'Acenteyle mi geliyorsunuz?';

  @override
  String get guestContinue => 'Giriş yapmadan devam et';

  @override
  String get guestIndividualBody =>
      'Apple ya da Google hesabınızla birkaç saniyede hesap açın; paketleri satın alıp kendi yolculuk planınızı oluşturun.';

  @override
  String get guestIndividualBodyNotr =>
      'Apple ya da Google hesabınızla birkaç saniyede hesap açın ve kendi yolculuk planınızı oluşturun.';

  @override
  String get guestIndividualTitle => 'Bireysel mi gidiyorsunuz?';

  @override
  String get guestLoginButton => 'Giriş Yap';

  @override
  String get guestLoginRequiredBody =>
      'Acentenizle geldiyseniz rehberinizin verdiği Kullanıcı ID ile, bireysel kullanıcıysanız hesabınızla giriş yapın.';

  @override
  String get guestLoginRequiredTitle => 'Bu özellik için giriş yapın';

  @override
  String get guestProfileBody =>
      'Dualar, Kur\'an, zikirmatik, kıble ve bilgi ekranlarını giriş yapmadan kullanabilirsiniz. Yolculuk bilgileri, telsiz, Toplu Hatim ve paketler için giriş yapın.';

  @override
  String get guestProfileBodyNotr =>
      'Dualar, Kur\'an, zikirmatik, kıble ve bilgi ekranlarını giriş yapmadan kullanabilirsiniz. Yolculuk bilgileri, telsiz ve Toplu Hatim için giriş yapın.';

  @override
  String get guestProfileTitle => 'Hoş geldiniz';

  @override
  String get guestSupport => 'Teknik destek';

  @override
  String hacArafahDate(String date) {
    return 'Arefe: $date';
  }

  @override
  String get hacBasics => 'Temel Bilgiler';

  @override
  String get hacCardSub =>
      'Gün gün aşamalar, dualar, dikkat edilecekler ve hazırlık listesi';

  @override
  String get hacChecklist => 'Hazırlık Listesi';

  @override
  String hacChecklistProgress(int done, int total) {
    return '$done/$total tamamlandı';
  }

  @override
  String get hacChecklistReset => 'Listeyi sıfırla';

  @override
  String get hacDateNote =>
      'Tarihler Ümmü\'l-Kurâ takvimine göre her yıl otomatik hesaplanır; Suudi Arabistan\'ın hilal ilanına göre bir gün değişebilir.';

  @override
  String get hacDay10 => 'Bayramın 1. Günü';

  @override
  String get hacDay10Sub => 'Cemre, kurban, tıraş, ziyaret tavafı';

  @override
  String get hacDay11 => 'Teşrik Günleri';

  @override
  String get hacDay11Sub => 'Mina\'da kalış, üç cemreye taş atma';

  @override
  String get hacDay8 => 'Terviye Günü';

  @override
  String get hacDay8Sub => 'Hac ihramı, Mina\'ya hareket';

  @override
  String get hacDay9 => 'Arefe Günü';

  @override
  String get hacDay9Sub => 'Arafat vakfesi, haccın en büyük farzı';

  @override
  String hacDaysLeft(int count) {
    return 'Arefe gününe $count gün kaldı';
  }

  @override
  String get hacIntro =>
      'İhramdan veda tavafına kadar haccın bütün aşamaları. Hükümler Hanefî mezhebine göredir; Şâfiî mezhebinde farklı olan yerler mavi kutuda belirtilmiştir.';

  @override
  String get hacNight => 'Bayram Gecesi';

  @override
  String get hacNightSub => 'Müzdelife vakfesi, cemre taşları';

  @override
  String get hacRelated => 'İlgili Ekranlar';

  @override
  String get hacSeasonCardSub =>
      'Hac mevsimi: aşamalar, dualar ve hazırlık listesi';

  @override
  String get hacSection => 'Hacı Adayları İçin';

  @override
  String get hacTimeline => 'Gün Gün Hac';

  @override
  String get hacTitle => 'Hac Rehberi';

  @override
  String get hacTodayBadge => 'Bugün';

  @override
  String hacTodayIs(String day) {
    return 'Bugün: $day';
  }

  @override
  String get hacVeda => 'Ayrılış';

  @override
  String get hacVedaSub => 'Veda tavafı';

  @override
  String get hacVedaWhen => 'Mekke\'den ayrılırken';

  @override
  String hacYear(String year) {
    return '$year Hac Dönemi';
  }

  @override
  String get haritaAttribution =>
      '© OpenStreetMap katkıda bulunanlar. Harita verisi ODbL lisansıyla sunulur.';

  @override
  String get haritaCancel => 'İptal';

  @override
  String get haritaDelete => 'Sil';

  @override
  String haritaDeleteBody(String name) {
    return '$name haritası cihazdan silinecek. İstediğiniz zaman tekrar indirebilirsiniz.';
  }

  @override
  String get haritaDeleteTitle => 'Harita silinsin mi?';

  @override
  String get haritaDeleted => 'Harita silindi';

  @override
  String get haritaDownload => 'İndir';

  @override
  String get haritaEmpty => 'Henüz harita paketi yok.';

  @override
  String get haritaErrChecksum =>
      'İndirilen dosya doğrulanamadı. Lütfen tekrar deneyin.';

  @override
  String get haritaErrDisk => 'Cihazda yeterli alan yok veya dosya yazılamadı.';

  @override
  String get haritaErrNetwork => 'İndirme sırasında bağlantı hatası oluştu.';

  @override
  String get haritaErrUnsafe => 'Harita paketi geçersiz, kurulmadı.';

  @override
  String get haritaInstalledOk => 'Harita indirildi ve kuruldu';

  @override
  String get haritaIntro =>
      'Haritalar internet yokken de açılsın diye önceden indirilir. Dosyalar büyük olduğundan Wi-Fi ile indirmeniz önerilir.';

  @override
  String get haritaManifestError =>
      'Harita listesi alınamadı. Yalnızca cihazda kurulu haritalar gösteriliyor.';

  @override
  String get haritaQuickSub => 'Mekke ve Medine haritalarını önceden indir';

  @override
  String get haritaRetry => 'Tekrar dene';

  @override
  String haritaSize(String mb) {
    return '$mb MB';
  }

  @override
  String haritaStatusDownloading(int percent) {
    return 'İndiriliyor %$percent';
  }

  @override
  String get haritaStatusInstalled => 'Kurulu';

  @override
  String get haritaStatusInstalling => 'Kuruluyor...';

  @override
  String get haritaStatusNone => 'İndirilmedi';

  @override
  String get haritaStatusUpdate => 'Güncelleme var';

  @override
  String get haritaTitle => 'Çevrimdışı Haritalar';

  @override
  String haritaTotalUsed(String size) {
    return 'Kullanılan alan: $size';
  }

  @override
  String get haritaUpdate => 'Güncelle';

  @override
  String haritaVersionBoth(int installed, int latest) {
    return 'Kurulu sürüm: $installed · Güncel sürüm: $latest';
  }

  @override
  String haritaVersionInstalledOnly(int installed) {
    return 'Kurulu sürüm: $installed';
  }

  @override
  String haritaVersionLatest(int latest) {
    return 'Sürüm: $latest';
  }

  @override
  String get hatimBlock => 'Bu kişiyi engelle';

  @override
  String hatimBlockConfirm(String name) {
    return '$name adlı kişinin grupları artık size gösterilmeyecek. Devam edilsin mi?';
  }

  @override
  String get hatimBlocked => 'Kişi engellendi.';

  @override
  String get hatimCancel => 'Vazgeç';

  @override
  String get hatimCardSubtitle => 'Birlikte hatim indirin, cüz cüz paylaşın';

  @override
  String get hatimCompletedBadge => 'Tamamlandı';

  @override
  String get hatimCompletedBanner => 'Hatim tamamlandı, Allah kabul etsin';

  @override
  String get hatimConfirm => 'Evet';

  @override
  String get hatimContentRules =>
      'Herkese açık gruplarda uygunsuz ad, niyet ya da hakaret yasaktır; şikayet edilen içerik incelenip kaldırılır.';

  @override
  String get hatimCreateButton => 'Grubu oluştur';

  @override
  String get hatimCreateTitle => 'Yeni hatim grubu';

  @override
  String get hatimCreated => 'Hatim grubu oluşturuldu';

  @override
  String hatimDeadline(String date) {
    return 'Hedef: $date';
  }

  @override
  String get hatimDeadlineClear => 'Kaldır';

  @override
  String get hatimDeadlineLabel => 'Hedef tarih (isteğe bağlı)';

  @override
  String get hatimDeadlineNone => 'Tarih seçilmedi';

  @override
  String get hatimDelete => 'Grubu sil';

  @override
  String get hatimDeleteConfirm =>
      'Grup ve tüm ilerlemesi silinecek. Emin misiniz?';

  @override
  String hatimDoneBy(String name) {
    return 'Okuyan: $name';
  }

  @override
  String get hatimDoneToast => 'Allah kabul etsin!';

  @override
  String get hatimEdit => 'Düzenle';

  @override
  String get hatimEditTitle => 'Grubu düzenle';

  @override
  String get hatimEmptyDiscover => 'Şu an katılabileceğiniz başka grup yok.';

  @override
  String get hatimEmptyMine =>
      'Henüz bir hatim grubunuz yok. Yeni bir grup kurun ya da Keşfet sekmesinden bir gruba katılın.';

  @override
  String get hatimErrAlreadyDone => 'Bu parça zaten okunmuş';

  @override
  String get hatimErrCreateTooSoon =>
      'Yeni bir grup kurmak için 1 dakika bekleyin.';

  @override
  String get hatimErrFull => 'Grup dolu (en fazla 200 üye)';

  @override
  String get hatimErrGeneric => 'İşlem tamamlanamadı. Lütfen tekrar deneyin.';

  @override
  String get hatimErrNetwork => 'Bağlantı sorunu. Lütfen tekrar deneyin.';

  @override
  String get hatimErrNotActive =>
      'Bu hatim tamamlandı. Yeni hatim başlatılmasını bekleyin.';

  @override
  String get hatimErrNotSignedIn =>
      'Oturum bulunamadı. Lütfen tekrar giriş yapın.';

  @override
  String get hatimErrNotYours => 'Bu parça artık sizde değil';

  @override
  String get hatimErrPermission => 'Bu işlem için yetkiniz yok';

  @override
  String get hatimErrQuotaCuz =>
      'En fazla 3 cüz alabilirsiniz. Önce aldıklarınızı bitirin.';

  @override
  String get hatimErrQuotaSayfa =>
      'En fazla 20 sayfa alabilirsiniz. Önce aldıklarınızı bitirin.';

  @override
  String get hatimErrRejoinTooSoon =>
      'Gruba tekrar katılmak için biraz bekleyin.';

  @override
  String get hatimErrTakenCuz => 'Bu cüz az önce başkası tarafından alındı';

  @override
  String get hatimErrTakenSayfa => 'Bu sayfa az önce başkası tarafından alındı';

  @override
  String get hatimErrTooSoon =>
      'Okumak için biraz zaman tanıyın. Parçayı aldıktan en az 1 dakika sonra bitirebilirsiniz.';

  @override
  String get hatimEvCompleted => 'Hatim tamamlandı! Allah kabul etsin';

  @override
  String hatimEvCreate(String name) {
    return '$name grubu kurdu';
  }

  @override
  String hatimEvDoneCuz(String name, int n, int done, int total) {
    return '$name $n. cüzü bitirdi ($done/$total)';
  }

  @override
  String hatimEvDoneSayfa(String name, int n, int done, int total) {
    return '$name $n. sayfayı bitirdi ($done/$total)';
  }

  @override
  String hatimEvJoin(String name) {
    return '$name gruba katıldı';
  }

  @override
  String hatimEvKick(String name) {
    return '$name bir üyeyi gruptan çıkardı';
  }

  @override
  String hatimEvLeave(String name) {
    return '$name gruptan ayrıldı';
  }

  @override
  String hatimEvNewRound(int round) {
    return '$round. hatim başladı';
  }

  @override
  String hatimEvRelease(String name) {
    return '$name bir parçayı bıraktı';
  }

  @override
  String hatimEvTakeCuz(String name, int n) {
    return '$name $n. cüzü aldı';
  }

  @override
  String hatimEvTakeSayfa(String name, int n) {
    return '$name $n. sayfayı aldı';
  }

  @override
  String get hatimFieldName => 'Grup adı';

  @override
  String get hatimFieldNameHint => 'Örn: Annem için hatim';

  @override
  String get hatimFieldNiyet => 'Niyet / dua (isteğe bağlı)';

  @override
  String get hatimFieldNiyetHint => 'Hatim kimin için, hangi niyetle okunuyor?';

  @override
  String get hatimGroupNotFound => 'Grup bulunamadı ya da silinmiş.';

  @override
  String get hatimInviteCopied => 'Davet metni panoya kopyalandı';

  @override
  String hatimInviteText(String name) {
    return '\"$name\" hatim grubuna sen de katıl! Rıhven uygulamasında Dualar > Toplu Hatim bölümünden gruba ulaşabilirsin.';
  }

  @override
  String get hatimJoin => 'Gruba katıl';

  @override
  String get hatimJoined => 'Gruba katıldınız';

  @override
  String get hatimKick => 'Üyeyi çıkar';

  @override
  String hatimKickConfirm(String name) {
    return '$name gruptan çıkarılsın mı? Aldığı ve bitirmediği parçalar boşa çıkarılır.';
  }

  @override
  String get hatimKicked => 'Üye gruptan çıkarıldı';

  @override
  String get hatimLastEvent => 'Son hareketler';

  @override
  String get hatimLeave => 'Gruptan ayrıl';

  @override
  String get hatimLeaveConfirm => 'Bu gruptan ayrılmak istiyor musunuz?';

  @override
  String get hatimLegendDone => 'Bitti';

  @override
  String get hatimLegendFree => 'Boş';

  @override
  String get hatimLegendMine => 'Benim';

  @override
  String get hatimLegendTaken => 'Alındı';

  @override
  String get hatimLoadError => 'Gruplar yüklenemedi';

  @override
  String get hatimMarkDone => 'Bitirdim';

  @override
  String hatimMembers(int count) {
    return '$count üye';
  }

  @override
  String get hatimNameInvalid => 'Grup adı 3 ile 60 karakter arasında olmalı';

  @override
  String get hatimNewGroup => 'Yeni hatim grubu';

  @override
  String get hatimNewRound => 'Yeni hatim başlat';

  @override
  String get hatimNewRoundConfirm =>
      'Aynı grupla yeni bir hatme başlansın mı? İlerleme sıfırlanır.';

  @override
  String get hatimNiyetInvalid => 'Niyet en fazla 300 karakter olabilir';

  @override
  String get hatimNotMember => 'Parça almak için önce gruba katılın.';

  @override
  String hatimOwner(String name) {
    return 'Grubu kuran: $name';
  }

  @override
  String hatimPartCuz(int n) {
    return '$n. cüz';
  }

  @override
  String hatimPartSayfa(int n) {
    return '$n. sayfa';
  }

  @override
  String get hatimPrivateBadge => 'Acenteye özel';

  @override
  String get hatimPrivateDesc =>
      'Grubu yalnızca sizinle aynı acentedeki kişiler görür ve katılabilir.';

  @override
  String get hatimPrivateTitle => 'Yalnız acentem';

  @override
  String hatimProgress(int done, int total) {
    return '$done/$total';
  }

  @override
  String get hatimPublicBadge => 'Herkese açık';

  @override
  String get hatimPublicDesc =>
      'Uygulamayı kullanan herkes grubu Keşfet sekmesinde görür ve katılabilir.';

  @override
  String get hatimPublicTitle => 'Herkese açık';

  @override
  String hatimQuotaInfo(int held, int max) {
    return 'Sizde $held/$max';
  }

  @override
  String get hatimRelease => 'Bırak';

  @override
  String get hatimReleaseOther => 'Parçayı boşa çıkar';

  @override
  String hatimReleaseOtherConfirm(String name) {
    return '$name adlı kişinin aldığı parça boşa çıkarılsın mı?';
  }

  @override
  String get hatimReport => 'Şikayet et';

  @override
  String get hatimReportAbuse => 'Taciz, hakaret ya da nefret söylemi';

  @override
  String get hatimReportBody =>
      'Şikayetiniz ekibimize iletilir ve 24 saat içinde incelenir. Uygunsuz içerik kaldırılır.';

  @override
  String get hatimReportInappropriate => 'Uygunsuz ad ya da niyet';

  @override
  String get hatimReportMisleading => 'Yanıltıcı ya da dolandırıcılık';

  @override
  String get hatimReportNoteHint => 'Açıklama (isteğe bağlı)';

  @override
  String get hatimReportOther => 'Diğer';

  @override
  String get hatimReportSend => 'Gönder';

  @override
  String get hatimReportSent => 'Şikayetiniz alındı. Teşekkür ederiz.';

  @override
  String get hatimReportTitle => 'Grubu şikayet et';

  @override
  String hatimRound(int round) {
    return '$round. hatim';
  }

  @override
  String get hatimSave => 'Kaydet';

  @override
  String get hatimShare => 'Davet et';

  @override
  String get hatimStartReading => 'Okumaya başla';

  @override
  String get hatimTabDiscover => 'Keşfet';

  @override
  String get hatimTabMine => 'Gruplarım';

  @override
  String get hatimTake => 'Al';

  @override
  String hatimTakeConfirmCuz(int n) {
    return '$n. cüzü almak istiyor musunuz?';
  }

  @override
  String hatimTakeConfirmSayfa(int n) {
    return '$n. sayfayı almak istiyor musunuz?';
  }

  @override
  String hatimTakenBy(String name) {
    return 'Alan: $name';
  }

  @override
  String get hatimTakenToast => 'Parça size ayrıldı. Hayırlı okumalar!';

  @override
  String get hatimTitle => 'Toplu Hatim';

  @override
  String get hatimUnitCuz => 'Cüz';

  @override
  String get hatimUnitCuzDesc => '30 cüz. Her üye bir veya birkaç cüz alır.';

  @override
  String get hatimUnitLabel => 'Nasıl paylaşılsın?';

  @override
  String get hatimUnitLocked =>
      'Paylaşım birimi grup kurulduktan sonra değiştirilemez.';

  @override
  String get hatimUnitSayfa => 'Sayfa';

  @override
  String get hatimUnitSayfaDesc =>
      '604 sayfa. Kalabalık gruplarla kısa sürede biter.';

  @override
  String get hatimVisibilityLabel => 'Kimler görebilir?';

  @override
  String get hicriCardSubtitle => 'Bugünün hicri tarihi ve dini günler';

  @override
  String hicriDaysLeft(int days) {
    return '$days gün';
  }

  @override
  String get hicriEveBefore => 'önceki akşam';

  @override
  String get hicriMethodNote =>
      'Tarihler Ümmü\'l-Kurâ takvimine göre hesaplanmıştır. Resmî hilal ilanıyla ±1 gün fark olabilir; Ramazan ve bayram tarihleri için resmî duyuruyu esas alın.';

  @override
  String get hicriTitle => 'Hicri Takvim';

  @override
  String get hicriToday => 'Bugün';

  @override
  String get hicriTodayShort => 'Bugün';

  @override
  String get hicriUpcoming => 'Yaklaşan dini günler';

  @override
  String get homeAnnouncement => 'Duyuru';

  @override
  String get homeBirthDate => 'Doğum Tarihi';

  @override
  String get homeCalendarNoAgency =>
      'Acente bilginiz tanımlandığında program burada görünecek.';

  @override
  String get homeCalendarNotFound => 'Takvim bilgisi bulunamadı';

  @override
  String get homeCallAgency => 'Acenteyi Ara';

  @override
  String get homeChecking => 'Kontrol ediliyor...';

  @override
  String get homeContactAgencyHint => 'Lütfen acente ile iletişime geçin.';

  @override
  String get homeContactGuide => 'Rehberle İletişim';

  @override
  String get homeContactGuideSubtitle => 'Rehberinizle iletişim kurun';

  @override
  String get homeCountdownDays => 'Gün';

  @override
  String get homeCountdownHours => 'Saat';

  @override
  String get homeCountdownMinutes => 'Dakika';

  @override
  String get homeCountdownSeconds => 'Saniye';

  @override
  String get homeCurrencySar => 'Suudi Riyali';

  @override
  String get homeCurrencyTry => 'Türk Lirası';

  @override
  String homeDayN(int day) {
    return '$day. Gün';
  }

  @override
  String get homeDaysLeftLabel => 'gün kaldı';

  @override
  String get homeDeletionRequest => 'Hesabımın silinmesini talep et';

  @override
  String get homeDeletionRequestBody =>
      'Hesabınız acenteniz tarafından açıldığı için silme işlemini ekibimiz yapar. Talebinizden sonra en geç 30 gün içinde hesabınız ve kişisel verileriniz (ad, konum, yolculuk ve oda bilgileri) silinir ve uygulamaya bu hesapla giremezsiniz.';

  @override
  String get homeDeletionRequestFailed =>
      'Talep gönderilemedi. İnternetinizi kontrol edip tekrar deneyin.';

  @override
  String get homeDeletionRequestPending =>
      'Hesap silme talebiniz alındı; en geç 30 gün içinde işlenecek.';

  @override
  String homeDeletionRequestPendingDate(String date) {
    return 'Hesap silme talebiniz $date tarihinde alındı. Ekibimiz hesabınızı ve verilerinizi en geç 30 gün içinde siler.';
  }

  @override
  String get homeDeletionRequestSend => 'Talep gönder';

  @override
  String get homeDeletionRequestSent =>
      'Talebiniz alındı. Hesabınız en geç 30 gün içinde silinecek.';

  @override
  String get homeDeletionRequestTitle => 'Hesap silme talebi';

  @override
  String get homeDhikrSection => 'Zikir';

  @override
  String get homeDownloadContent => 'İçerik indir';

  @override
  String get homeDuaQuoteCallUpon =>
      'Rabbiniz şöyle dedi: Bana dua edin, size karşılık vereyim.';

  @override
  String get homeDuaQuoteHearts =>
      'Bilesiniz ki kalpler ancak Allah\'ı anmakla huzur bulur.';

  @override
  String get homeDuaQuoteNear =>
      'Kullarım sana beni sorarlarsa, bilsinler ki ben onlara çok yakınım. Bana dua edince, dua edenin duasına cevap veririm.';

  @override
  String get homeDuaQuoteRemember =>
      'Öyleyse yalnız beni anın ki ben de sizi anayım.';

  @override
  String get homeDuasQuranSubtitle => 'Okumak ve dinlemek için tıklayın';

  @override
  String get homeDuasSai => 'Sa\'y Duaları';

  @override
  String get homeDuasSaiSubtitle => 'Safa ile Merve arası okumak için tıklayın';

  @override
  String get homeDuasTawaf => 'Tavaf Duaları';

  @override
  String get homeDuasTitle => 'Dualar ve Kuran-ı Kerim';

  @override
  String get homeDuasUmrahSection => 'Umre Duaları';

  @override
  String homeDurationH(int hours) {
    return '$hours sa';
  }

  @override
  String homeDurationHM(int hours, int minutes) {
    return '$hours sa $minutes dk';
  }

  @override
  String homeDurationM(int minutes) {
    return '$minutes dk';
  }

  @override
  String get homeEventDone => 'Gerçekleşti';

  @override
  String get homeEventUpcoming => 'Yaklaşan';

  @override
  String get homeEventsLoadError =>
      'Etkinlikler yüklenemedi. İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get homeFixPermission => 'İzni Düzelt';

  @override
  String get homeGender => 'Cinsiyet';

  @override
  String get homeGenderFemale => 'Kadın';

  @override
  String get homeGenderMale => 'Erkek';

  @override
  String get homeGreeting => 'Selamün Aleyküm';

  @override
  String get homeGuest => 'Misafir';

  @override
  String get homeGuide => 'Rehber';

  @override
  String get homeGuideLocation => 'Rehberin Konumu';

  @override
  String get homeHotelInfo => 'Otel Bilgileri';

  @override
  String homeHoursAgo(int count) {
    return '$count sa önce';
  }

  @override
  String get homeJustNow => 'Az önce';

  @override
  String homeLastSent(String when) {
    return 'Son gönderim: $when';
  }

  @override
  String homeLastUpdate(String date) {
    return 'Son güncelleme: $date';
  }

  @override
  String get homeLocationAllow => 'Konum İznine İzin Ver';

  @override
  String get homeLocationBackgroundWarning =>
      'Arka plan konum izni yok: ekran kapalıyken konum seyrek ve yanlış güncellenir. Ayarlar > İzinler > Konum bölümünden \"Her zaman izin ver\"i seçin.';

  @override
  String get homeLocationBeingShared => 'Konumunuz paylaşılıyor';

  @override
  String get homeLocationGpsOff => 'Telefonun konum servisi (GPS) kapalı';

  @override
  String get homeLocationPermissionDenied => 'Konum izni verilmedi';

  @override
  String get homeLocationReceived => 'Konum alındı';

  @override
  String get homeLocationReducedWarning =>
      '\"Yaklaşık konum\" açık: konumunuz birkaç yüz metre ile birkaç km arasında sapabilir. Ayarlar > İzinler > Konum bölümünden \"Tam konum kullan\"ı açın.';

  @override
  String get homeLocationServiceStarting =>
      'Paylaşım açık, servis başlatılıyor...';

  @override
  String get homeLocationSharing => 'Konum Paylaşımı';

  @override
  String get homeLocationSharingDesc =>
      'Açıkken konumunuz uygulama kapalıyken de rehberinizle paylaşılır.';

  @override
  String get homeLocationSharingDisabled => 'Paylaşım kapalı';

  @override
  String get homeLocationSharingOff => 'Konum paylaşımı kapatıldı';

  @override
  String get homeLocationSharingOn => 'Konum paylaşımı açıldı';

  @override
  String get homeLocationStart => 'Konum Takibini Başlat';

  @override
  String get homeLocationStartHint => 'Rehberiniz konumunuzu görebilsin';

  @override
  String get homeLocationStop => 'Konum Takibini Durdur';

  @override
  String get homeLocationTracking => 'Konum Takibi';

  @override
  String get homeLogout => 'Çıkış Yap';

  @override
  String get homeLogoutConfirm =>
      'Hesabınızdan çıkış yapmak istediğinize emin misiniz?';

  @override
  String get homeLogoutFailed => 'Çıkış yapılamadı. Lütfen tekrar deneyin.';

  @override
  String homeMinutesAgo(int count) {
    return '$count dk önce';
  }

  @override
  String get homeNext => 'Sonraki';

  @override
  String get homeNoActiveTrip => 'Aktif bir seferiniz bulunmuyor';

  @override
  String get homeNoEventsHint =>
      'Başka bir gün seçerek etkinlikleri görüntüleyin';

  @override
  String get homeNoEventsToday => 'Bu gün için etkinlik yok';

  @override
  String get homeNoManagerForTrip => 'Bu sefere henüz yönetici atanmamış';

  @override
  String get homeNoName => 'İsim bilgisi yok';

  @override
  String get homeNoNotifications => 'Henüz bildirim yok.';

  @override
  String get homeNoNotificationsHint =>
      'Rıhven ve rehberinizin duyuruları burada görünecek.';

  @override
  String get homeNoPhone => 'Telefon bilgisi yok';

  @override
  String get homeNotYet => 'henüz yok';

  @override
  String get homeNotificationsLoadError => 'Bildirimler yüklenemedi.';

  @override
  String get homeNotificationsTitle => 'Bildirimler';

  @override
  String get homeOfflineMode => 'Çevrimdışı mod';

  @override
  String get homeOpenBigMap => 'Büyük haritada aç ve yol tarifi al';

  @override
  String get homePersonal => 'Size özel';

  @override
  String get homePersonalInfo => 'Kişisel Bilgiler';

  @override
  String get homePhaseDone => 'Tamamlandı';

  @override
  String get homePhaseNone => 'Planlanmadı';

  @override
  String get homePhaseOngoing => 'Devam ediyor';

  @override
  String get homePhaseUpcoming => 'Yaklaşıyor';

  @override
  String get homePhone => 'Telefon';

  @override
  String get homePhoneOpenFailed => 'Telefon açılamadı';

  @override
  String get homePickDay => 'Gün Seç';

  @override
  String get homePrayerAsr => 'İkindi';

  @override
  String get homePrayerDhuhr => 'Öğle';

  @override
  String get homePrayerFajr => 'İmsak';

  @override
  String get homePrayerIsha => 'Yatsı';

  @override
  String get homePrayerMaghrib => 'Akşam';

  @override
  String get homePrayerSunrise => 'Güneş';

  @override
  String get homePrevious => 'Önceki';

  @override
  String get homeProfileTitle => 'Profil';

  @override
  String get homeProgramCalendar => 'Program Takvimi';

  @override
  String homeProgramDay(int day, int total) {
    return 'Programın $day. günü • toplam $total gün';
  }

  @override
  String get homeQuickDuas => 'Dualar';

  @override
  String get homeQuickPlaces => 'Gezilecek Yerler';

  @override
  String get homeQuickQibla => 'Kıble';

  @override
  String get homeQuickQuran => 'Kur\'an-ı Kerim';

  @override
  String get homeQuickShops => 'Anlaşmalı Dükkanlar';

  @override
  String get homeQuoteAcceptFromUs =>
      'Rabbimiz! Bizden kabul buyur. Şüphesiz sen hakkıyla işitensin, hakkıyla bilensin.';

  @override
  String get homeQuoteCompleteHajj => 'Haccı ve umreyi Allah için tamamlayın.';

  @override
  String get homeQuoteRamadanUmrah =>
      'Ramazan ayında yapılan umre, bir hacca denktir.';

  @override
  String get homeQuoteSafaMarwah =>
      'Şüphesiz Safa ile Merve Allah\'ın nişanelerindendir.';

  @override
  String get homeQuoteUmrahExpiation =>
      'Bir umre, diğer umreye kadar arada işlenen günahlara kefarettir.';

  @override
  String get homeRatesAttribution => 'Rates By Exchange Rate API';

  @override
  String get homeRatesError =>
      'Döviz kurları alınamadı. İnternet bağlantınızı kontrol edin.';

  @override
  String get homeRatesLive => 'Günlük kur';

  @override
  String get homeRefresh => 'Yenile';

  @override
  String get homeRegistrationDate => 'Kayıt Tarihi';

  @override
  String homeRoom(String room) {
    return 'Oda $room';
  }

  @override
  String homeRoomCapacity(int count) {
    return '($count kişilik)';
  }

  @override
  String get homeRoomInfo => 'Oda Bilgileri';

  @override
  String get homeSavedDhikrs => 'Kayıtlı Zikirlerim';

  @override
  String get homeSavedDhikrsSubtitle => 'Kaldığınız yerden devam edin';

  @override
  String get homeSectionCurrency => 'Döviz';

  @override
  String get homeSectionJourney => 'Kutsal Yolculuk Vakti';

  @override
  String get homeSectionPrayerTimes => 'Ezan Vakitleri';

  @override
  String get homeSectionQuickAccess => 'Hızlı Erişim';

  @override
  String get homeSendMessage => 'Mesaj gönder';

  @override
  String get homeSomethingWrong => 'Bir sorun oluştu';

  @override
  String get homeSourceBaqarah127 => 'Bakara Suresi, 127';

  @override
  String get homeSourceBaqarah152Short => 'Bakara 2/152';

  @override
  String get homeSourceBaqarah158 => 'Bakara Suresi, 158';

  @override
  String get homeSourceBaqarah186Short => 'Bakara 2/186';

  @override
  String get homeSourceBaqarah196 => 'Bakara Suresi, 196';

  @override
  String get homeSourceBaqarah196Short => 'Bakara 2/196';

  @override
  String get homeSourceBukhari => 'Hadis-i Şerif (Buhârî)';

  @override
  String get homeSourceGhafir60Short => 'Mü\'min 40/60';

  @override
  String get homeSourceRad28Short => 'Ra\'d 13/28';

  @override
  String get homeTapToRead => 'Okumak için tıklayın';

  @override
  String get homeTasbihCounter => 'Zikirmatik';

  @override
  String get homeTasbihSubtitle => 'Zikir çekmek için tıklayın';

  @override
  String get homeTcNo => 'T.C. Kimlik No';

  @override
  String get homeTechSupportInfo => 'Teknik Servis Bilgileri';

  @override
  String get homeToday => 'Bugün';

  @override
  String get homeTripAccepted => 'Allah teâlâ kabul eylesin!';

  @override
  String get homeTripNotDefined => 'Sefer bilgisi henüz tanımlanmadı.';

  @override
  String homeTripOf(String city) {
    return '$city Seferi';
  }

  @override
  String get homeUmrahInfo => 'Umre Bilgileri';

  @override
  String get homeUnknown => 'Bilinmeyen';

  @override
  String homeUpdatedDaysAgo(int count) {
    return '$count gün önce güncellendi';
  }

  @override
  String homeUpdatedHoursAgo(int count) {
    return '$count saat önce güncellendi';
  }

  @override
  String get homeUpdatedJustNow => 'Az önce güncellendi';

  @override
  String homeUpdatedMinutesAgo(int count) {
    return '$count dk önce güncellendi';
  }

  @override
  String get homeUserNotFound => 'Kullanıcı bilgisi bulunamadı';

  @override
  String get homeUserTypeAdmin => 'Yönetici';

  @override
  String get homeUserTypePilgrim => 'Umre Ziyaretçisi';

  @override
  String get homeUserTypeSuperAdmin => 'Süper Yönetici';

  @override
  String get homeWaitingGuideLocation => 'Rehber konumu bekleniyor...';

  @override
  String get homeWhatsAppOpenFailed => 'WhatsApp açılamadı';

  @override
  String get homeYourGuide => 'Rehberiniz';

  @override
  String get hutbeAutoTranslated =>
      'Otomatik çeviri; anlamı kontrol ederek okuyun.';

  @override
  String get hutbeDownloading => 'İnternet yok: çeviri paketi hazırlanıyor…';

  @override
  String get hutbeLarger => 'Yazıyı büyüt';

  @override
  String get hutbeShowOriginal => 'Orijinal';

  @override
  String get hutbeShowTranslation => 'Çeviri';

  @override
  String get hutbeShowingOriginal => 'Orijinal metin gösteriliyor';

  @override
  String get hutbeShowingTranslation => 'Türkçe gösteriliyor';

  @override
  String get hutbeSmaller => 'Yazıyı küçült';

  @override
  String get hutbeSource => 'Kaynak: The Gate to Haramain (hutbe özeti).';

  @override
  String get hutbeTranslateFailed =>
      'Çeviri için internet bağlantısı gerekiyor.';

  @override
  String hutbeTranslating(int done, int total) {
    return 'Çevriliyor… $done/$total';
  }

  @override
  String get ibadetEnterIhram => 'İhrama Girme';

  @override
  String get ibadetEnterIhramSub => 'Aşama aşama, konuma göre';

  @override
  String get ibadetIhramRulesSub => 'İhramlıyken yapılmayanlar';

  @override
  String get ibadetSection => 'İbadet';

  @override
  String get ibadetTabTitle => 'İbadet';

  @override
  String get ibadetUmrahGuideSection => 'Umre İbadeti';

  @override
  String get ihramCancel => 'Vazgeç';

  @override
  String get ihramCompleted => 'Tamamlandı';

  @override
  String get ihramDemoLocation => 'Demo konumu';

  @override
  String get ihramDoneHeader => 'Hayırlı umreler!';

  @override
  String get ihramGettingLocation => 'Konum alınıyor…';

  @override
  String get ihramGrantLocation => 'Konum iznini ver';

  @override
  String ihramKaabaDistance(String distance) {
    return 'Uzaklık kuş uçuşudur, yön kuzeye göredir. Kâbe\'ye uzaklık: $distance.';
  }

  @override
  String get ihramLabbayk => 'Lebbeyk';

  @override
  String get ihramLiveLocation => 'Canlı konum';

  @override
  String get ihramMarkDone => 'Tamamlandım';

  @override
  String get ihramMiqatDirection => 'Mikatın yönü';

  @override
  String get ihramNearestMiqat => 'En yakın mikat';

  @override
  String get ihramNextStop => 'Sonraki durak';

  @override
  String get ihramNotifySub => 'Yaklaşık 50 km kala ve mikatta hatırlatır.';

  @override
  String get ihramNotifyTitle => 'Mikata yaklaşınca bildir';

  @override
  String get ihramNow => 'Şimdi';

  @override
  String get ihramOpenTawafSim => 'Tavaf simülasyonunu aç';

  @override
  String ihramProgress(int done, int total) {
    return '$done / $total aşama tamamlandı';
  }

  @override
  String get ihramReset => 'Sıfırla';

  @override
  String get ihramResetBody => 'Tüm \"Tamamlandım\" işaretleri kaldırılacak.';

  @override
  String get ihramResetTitle => 'İlerlemeyi sıfırla';

  @override
  String get ihramSeeProhibitions => 'Tüm ihram yasaklarını gör';

  @override
  String get ihramSourceNote =>
      'Bilgiler Diyanet İşleri Başkanlığı Hac ve Umre rehberi esas alınarak hazırlanmıştır. Tereddüt ettiğiniz konuda kafile rehberinize danışın.';

  @override
  String get ihramStages => 'Aşamalar';

  @override
  String get ihramStepHeader => 'Adım adım ihrama girin';

  @override
  String get ihramTalbiyahCounter => 'Telbiye sayacı';

  @override
  String ihramTalbiyahDone(int count) {
    return 'Telbiyeyi $count kez söylediniz. Salavat getirip dua edebilirsiniz.';
  }

  @override
  String ihramTalbiyahTap(int count, int total) {
    return 'Her söyleyişte dokunun ($count / $total).';
  }

  @override
  String get ihramTitle => 'İhrama Girme';

  @override
  String get ihramUnmark => 'İşareti kaldır';

  @override
  String ihramYourMiqat(String name) {
    return 'Bulunduğunuz yönün mikatı: $name. Uzaklık kuş uçuşudur, yön kuzeye göredir.';
  }

  @override
  String get ilkSifreCopied => 'Kullanıcı ID ve şifre kopyalandı';

  @override
  String get ilkSifreCopy => 'Kopyala';

  @override
  String ilkSifreCopyText(String loginId, String secret) {
    return 'Rıhven giriş bilgileriniz\nKullanıcı ID: $loginId\nŞifre: $secret\nİlk girişte şifrenizi değiştirmeniz istenecek.';
  }

  @override
  String get ilkSifreDone => 'İletildi';

  @override
  String get ilkSifreDoneBody =>
      'Kişiye ilettiyseniz kaldırın. Kaldırılan şifre bir daha gösterilemez; gerekirse kişinin şifresini yenileyin.';

  @override
  String get ilkSifreDoneTitle => 'Listeden kaldırılsın mı?';

  @override
  String get ilkSifreEmpty => 'Dağıtılmayı bekleyen şifre yok.';

  @override
  String get ilkSifreInfo =>
      'Yeni hesap, taşıma ya da yenileme sonrası üretilen PIN ve şifreler. Kişiye ilettikten sonra listeden kaldırın; 30 gün sonra kendiliğinden silinir. İlk girişte değiştirmek zorunludur.';

  @override
  String get ilkSifreLoadError => 'Liste yüklenemedi.';

  @override
  String get ilkSifreMenu => 'İlk Şifreler';

  @override
  String get ilkSifreMenuSub => 'Yeni PIN\'leri kişilere ilet';

  @override
  String get ilkSifreRemoveError => 'Kaldırılamadı. Tekrar deneyin.';

  @override
  String get ilkSifreRemoved => 'Listeden kaldırıldı';

  @override
  String get ilmihalMeaning => 'ANLAMI';

  @override
  String get ilmihalMezhepIntro =>
      'Mezhepler, Kur\'an ve sünneti anlamada ortaya çıkan ilmî yorum ekolleridir. Dördü de Ehl-i sünnettir; inanç esaslarında birdir, ayrıntıdaki farklar rahmettir. Herkes kendi mezhebine göre amel eder.';

  @override
  String get ilmihalMezhepIntroTab => 'Mezhepler';

  @override
  String get ilmihalMezhepSub =>
      'Hanefî, Mâlikî, Şâfiî ve Hanbelî görüşleri yan yana';

  @override
  String get ilmihalMezhepTitle => '4 Mezhep Fıkhı';

  @override
  String get ilmihalNamazIntro =>
      'Namaza hazırlıktan selam vermeye kadar adım adım. Hükümler Hanefî mezhebine göredir; Şâfiî mezhebinde farklı olan yerler mavi kutuda belirtilmiştir.';

  @override
  String get ilmihalNamazSub => 'Abdest, gusül, namazın kılınışı ve duaları';

  @override
  String get ilmihalNamazTitle => 'Namaz Rehberi';

  @override
  String get ilmihalNext => 'Sonraki konu';

  @override
  String get ilmihalPrev => 'Önceki';

  @override
  String get ilmihalReading => 'OKUNUŞU';

  @override
  String get ilmihalSection => 'Namaz ve İlmihal';

  @override
  String get ilmihalShafiiNote => 'Şâfiî mezhebinde';

  @override
  String get ilmihalTurkishOnly => 'Bu bölümün içeriği şimdilik Türkçedir.';

  @override
  String get infoAudioGuideLocked => 'Sesli rehber abonelere özel';

  @override
  String get infoAudioGuideLockedBody =>
      'Bu yerin anlatımını dinlemek için Umre ya da Aile paketi alın.';

  @override
  String get infoBadgeSoon => 'Yakında';

  @override
  String get infoCardContactGuide => 'Rehberle İletişime Geç';

  @override
  String get infoCardHotels => 'Otel ve Restoranlar';

  @override
  String get infoCardHotelsSub =>
      'Harem çevresindeki oteller ve yeme-içme yerleri.';

  @override
  String get infoCardIhram => 'İhram Yasakları';

  @override
  String get infoCardMiqat => 'Mikat Mahalleri';

  @override
  String get infoCardMiqatSub => 'Beş mikat, uzaklıkları ve harita konumları.';

  @override
  String get infoCardNeedList => 'İhtiyaç Listesi';

  @override
  String get infoCardNeedListSub => 'Bavulunuzu hazırlarken işaretleyin.';

  @override
  String get infoCardPedometer => 'Adım Sayar';

  @override
  String get infoCardPedometerSub => 'Günlük adım sayınızı takip edin.';

  @override
  String get infoCardPlaces => 'Gezilecek Yerler';

  @override
  String get infoCardRouteSim => 'Rota Simülasyonu';

  @override
  String get infoCardRouteSimSub => 'Mikattan tıraşa umre adımları haritada.';

  @override
  String get infoCardTawafSim => 'Tavaf Simülasyonu';

  @override
  String get infoCardTawafSimSub =>
      'Kâbe çevresinde 7 şavt, istilam ve dualar.';

  @override
  String get infoCardTechSupport => 'Teknik Servis Bilgileri';

  @override
  String get infoCardTravelGuide => 'Seyahat Rehberi';

  @override
  String get infoCardTravelGuideSub =>
      'Vize, sağlık, para, ulaşım ve önemli telefonlar.';

  @override
  String get infoCheckBeforeTravel =>
      'Yola çıkmadan önce güncelliğini kontrol edin.';

  @override
  String get infoCouldNotOpen => 'Açılamadı.';

  @override
  String get infoDirections => 'Yol tarifi';

  @override
  String infoDistanceKm(String km) {
    return '~$km km';
  }

  @override
  String infoDistanceM(int meters) {
    return '~$meters m';
  }

  @override
  String get infoEmail => 'E-posta';

  @override
  String get infoFilterAll => 'Tümü';

  @override
  String get infoFilterFood => 'Yeme-içme';

  @override
  String get infoFilterHotels => 'Oteller';

  @override
  String get infoGeneralTitle => 'Genel Bilgiler';

  @override
  String get infoGuide911Note =>
      '911, Mekke dahil bazı bölgelerde birleşik acil çağrı hattı olarak çalışır.';

  @override
  String get infoGuideJeddahConsulate => 'T.C. Cidde Başkonsolosluğu';

  @override
  String get infoGuideMfa => 'Dışişleri Bakanlığı';

  @override
  String get infoGuidePhonesSub => 'Suudi acil hatları, Türk temsilcilikleri';

  @override
  String get infoGuidePhonesTitle => 'Önemli Telefonlar';

  @override
  String get infoGuideRiyadhEmbassy => 'T.C. Riyad Büyükelçiliği';

  @override
  String get infoGuideRulesWarning =>
      'Suudi Arabistan vize, izin ve sağlık kurallarını sık günceller. Bu sayfadaki kurallar Kasım 2026 itibarıyla resmî kaynaklardan derlenmiştir. Kafilenizin ve Diyanet\'in duyurularını esas alın.';

  @override
  String get infoGuideSaudiEmergency => 'Suudi Arabistan acil';

  @override
  String get infoGuideSources =>
      'Kaynaklar: Suudi Sağlık Bakanlığı (moh.gov.sa), visa.visitsaudi.com, Nusuk, Diyanet İşleri Başkanlığı, Haremeyn Hızlı Treni (sar.hhr.sa), T.C. Dışişleri Bakanlığı (mfa.gov.tr).';

  @override
  String get infoHotelsFootnoteMecca =>
      'Mesafeler Kâbe\'ye kuş uçuşudur; yürüme süresi kalabalığa ve girilen kapıya göre değişir. Konumlar OpenStreetMap\'ten alınmıştır. Fiyat ve müsaitlik için otelle iletişime geçin.';

  @override
  String get infoHotelsFootnoteMedina =>
      'Mesafeler Mescid-i Nebevî\'ye kuş uçuşudur; yürüme süresi kalabalığa ve girilen kapıya göre değişir. Konumlar OpenStreetMap\'ten alınmıştır. Fiyat ve müsaitlik için otelle iletişime geçin.';

  @override
  String get infoIhramHeader =>
      'İhrama girdikten sonra ihramdan çıkıncaya kadar aşağıdaki davranışlar yasaktır.';

  @override
  String get infoKaaba => 'Kâbe';

  @override
  String get infoMapCouldNotOpen => 'Harita açılamadı.';

  @override
  String get infoMapOpenFailed => 'Harita uygulaması açılamadı.';

  @override
  String get infoMeccaKaaba => 'Mekke (Kâbe)';

  @override
  String get infoMiqatAlignNote =>
      'Mikat noktasının kendisinde değil, hizasında da ihrama girilebilir. Mesafeler yola göre değiştiği için kaynaklarda farklı rakamlar geçebilir.';

  @override
  String infoMiqatAsCrowFlies(String distance) {
    return 'Kuş uçuşu $distance';
  }

  @override
  String get infoMiqatFive => 'Beş mikat';

  @override
  String get infoMiqatFlightNote =>
      'Türkiye\'den uçakla doğrudan Cidde\'ye gidenler, uçakta mikat hizasına gelmeden ihrama girer. Erkekler ihram örtülerini uçağa binmeden giyebilir; niyet ve telbiye, rehberin/kabin ekibinin duyurusuyla mikat hizasından önce yapılır.';

  @override
  String get infoMiqatForWhom => 'Kimler için:';

  @override
  String infoMiqatRoad(String distance) {
    return 'Yol: $distance';
  }

  @override
  String get infoMiqatSource =>
      'Kaynak: TDV İslâm Ansiklopedisi, \"Mîkāt\" maddesi. Konumlar: OpenStreetMap.';

  @override
  String get infoNeedAdd => 'Ekle';

  @override
  String get infoNeedAddItem => 'Madde ekle';

  @override
  String get infoNeedAddYourOwn => 'Kendi maddenizi ekleyin';

  @override
  String get infoNeedAllReady => 'Bavulunuz hazır. Hayırlı yolculuklar!';

  @override
  String get infoNeedCategory => 'Kategori';

  @override
  String get infoNeedDisclaimer =>
      'Bu liste genel bir öneridir; kafilenizin ve Diyanet\'in güncel duyurularını da kontrol edin.';

  @override
  String get infoNeedEmpty =>
      'Henüz madde yok. \"Madde ekle\" ile ekleyebilirsiniz.';

  @override
  String infoNeedItemDeleted(String item) {
    return '\"$item\" silindi.';
  }

  @override
  String get infoNeedItemExample => 'Ör. Yedek gözlük';

  @override
  String get infoNeedItemName => 'Madde adı';

  @override
  String get infoNeedListTitle => 'İhtiyaç Listesi';

  @override
  String get infoNeedMyItem => 'Benim maddem';

  @override
  String get infoNeedOther => 'Diğer';

  @override
  String infoNeedPercent(int percent) {
    return '%$percent';
  }

  @override
  String infoNeedReadyCount(int done, int total) {
    return '$done/$total hazır';
  }

  @override
  String get infoNeedReset => 'Sıfırla';

  @override
  String get infoNeedResetAll => 'Hepsini sıfırla';

  @override
  String get infoNeedResetBody =>
      'Tüm işaretler kaldırılacak. Eklediğiniz maddeler de silinsin mi?';

  @override
  String get infoNeedResetChecksOnly => 'Yalnız işaretler';

  @override
  String get infoNeedResetTitle => 'Listeyi sıfırla';

  @override
  String get infoOpenInGoogleMaps => 'Google Maps\'te aç';

  @override
  String get infoPedometerNextVersion =>
      'Adım sayar bir sonraki sürümde eklenecek.';

  @override
  String get infoPlacesMeccaTitle => 'Mekke Gezilecek Yerler';

  @override
  String get infoPlacesMedinaTitle => 'Medine Gezilecek Yerler';

  @override
  String get infoProphetsMosque => 'Mescid-i Nebevî';

  @override
  String get infoShowAll => 'Hepsini göster';

  @override
  String get infoShowOnMap => 'Haritada göster';

  @override
  String get infoTapForDetails => 'Detaylar için tıklayınız.';

  @override
  String get infoTechContactUs => 'Bize Ulaşın';

  @override
  String get infoTechContactUsBody =>
      'Uygulamayla ilgili her türlü sorun ve öneriniz için bize ulaşabilirsiniz.';

  @override
  String get infoTechEmail1 => 'Birinci E-Posta';

  @override
  String get infoTechEmail2 => 'İkinci E-Posta';

  @override
  String get infoTechEmailFailed => 'Email açılamadı';

  @override
  String get infoTechEmails => 'E-Posta Adresleri';

  @override
  String get infoTechPhone1 => 'Birinci Telefon';

  @override
  String get infoTechPhone2 => 'İkinci Telefon';

  @override
  String get infoTechPhoneFailed => 'Telefon açılamadı';

  @override
  String get infoTechPhones => 'Telefon Numaraları';

  @override
  String get infoTechTitle => 'Teknik Servis';

  @override
  String get infoTechWhatsAppFailed => 'WhatsApp açılamadı';

  @override
  String infoWalkHours(String hours) {
    return '$hours saat yürüme';
  }

  @override
  String infoWalkMinutes(int minutes) {
    return '$minutes dk yürüme';
  }

  @override
  String get katilimActiveCodes => 'Açık kodlar';

  @override
  String get katilimAdminBody =>
      'Kendi hesabını açmış umrecilere tek kullanımlık kod verin. Her kod yalnız bir kişi içindir ve seçtiğiniz süre dolunca geçersiz olur. Talepleri buradan onaylayın, sonra Kullanıcılar ekranından sefer ve oda atayın.';

  @override
  String get katilimAdminRemove => 'Acenteden çıkar';

  @override
  String katilimAdminRemoveBody(String name) {
    return '\"$name\" acenteden çıkarılacak; sefer, otel ve oda bilgileri kaldırılır. Kişinin kendi hesabı silinmez.';
  }

  @override
  String get katilimAdminRemoved => 'Kişi acenteden çıkarıldı';

  @override
  String get katilimAdminTitle => 'Uygulamadan katılanlar';

  @override
  String get katilimApprove => 'Onayla';

  @override
  String get katilimApproved => 'Acenteniz katılımınızı onayladı.';

  @override
  String katilimApprovedAdmin(String name) {
    return '$name acentenize katıldı';
  }

  @override
  String get katilimCancelCode => 'Kodu iptal et';

  @override
  String get katilimCodeCanceled => 'Kod iptal edildi';

  @override
  String get katilimCodeInvalid => 'Kod 6 karakter olmalı (harf ve rakam).';

  @override
  String get katilimCodeLabel => 'Katılım kodu';

  @override
  String get katilimCodeNotFound =>
      'Kod geçersiz, daha önce kullanılmış ya da süresi dolmuş. Acentenizden yeni bir kod isteyin.';

  @override
  String get katilimCopied => 'Kod kopyalandı';

  @override
  String get katilimCopy => 'Kopyala';

  @override
  String katilimCopyCodeText(String code) {
    return 'Rıhven acente katılım kodunuz: $code\nUygulamada Profil → Acenteme katıl ekranına girin. Kod tek kullanımlıktır.';
  }

  @override
  String get katilimCreateCode => 'Kod oluştur';

  @override
  String get katilimDetailAccount => 'Hesap açılışı';

  @override
  String get katilimDetailBirth => 'Doğum tarihi';

  @override
  String get katilimDetailCheck =>
      'Onaylamadan önce kişinin sizin umreciniz olduğundan emin olun; gerekirse arayın. Onaydan sonra sefer ve odayı Kullanıcılar ekranından atayın.';

  @override
  String get katilimDetailCode => 'Kullandığı kod';

  @override
  String get katilimDetailEmail => 'E-posta';

  @override
  String get katilimDetailGender => 'Cinsiyet';

  @override
  String get katilimDetailLang => 'Uygulama dili';

  @override
  String get katilimDetailNote => 'Kod kimin içindi';

  @override
  String get katilimDetailPhone => 'Telefon';

  @override
  String get katilimDetailProvider => 'Giriş yöntemi';

  @override
  String get katilimDetailRequested => 'Başvuru zamanı';

  @override
  String get katilimDetailTitle => 'Başvuru ayrıntıları';

  @override
  String get katilimDur1h => '1 saat';

  @override
  String get katilimDur24h => '24 saat';

  @override
  String get katilimDur3d => '3 gün';

  @override
  String get katilimDur7d => '7 gün';

  @override
  String get katilimDuration => 'Geçerlilik süresi';

  @override
  String get katilimFailed =>
      'İşlem tamamlanamadı. İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get katilimFind => 'Acenteyi bul';

  @override
  String get katilimIntro =>
      'Acentenizin size verdiği 6 haneli katılım kodunu girin. Acente adını görüp talep gönderirsiniz; acenteniz onaylayınca seferiniz, oteliniz, duyurular ve telsiz hesabınıza açılır.';

  @override
  String get katilimLeave => 'Acenteden ayrıl';

  @override
  String get katilimLeaveBody =>
      'Sefer, otel ve oda bilgileriniz hesabınızdan kaldırılır. Paketiniz kişisel hesabınızda kalır.';

  @override
  String get katilimLeaveTitle => 'Acenteden ayrılmak istiyor musunuz?';

  @override
  String katilimLeftDays(int n) {
    return '$n gün kaldı';
  }

  @override
  String katilimLeftHours(int n) {
    return '$n saat kaldı';
  }

  @override
  String katilimLeftMinutes(int n) {
    return '$n dakika kaldı';
  }

  @override
  String get katilimLinkedBody =>
      'Sefer, otel, duyuru ve telsiz acentenizden gelir.';

  @override
  String get katilimLinkedTitle => 'Acentenize bağlısınız';

  @override
  String get katilimNewCode => 'Yeni kod';

  @override
  String get katilimNewCodeBody =>
      'Kod tek kullanımlıktır: bir kişi kullanınca biter. Seçtiğiniz süre dolunca da geçersiz olur.';

  @override
  String get katilimNewCodeTitle => 'Yeni katılım kodu';

  @override
  String get katilimNoCode => 'Açık kod yok';

  @override
  String get katilimNoRequests => 'Bekleyen talep yok.';

  @override
  String get katilimNote =>
      'Paketiniz ve ödemeleriniz kişisel hesabınızda kalır. Acenteden istediğiniz zaman ayrılabilirsiniz.';

  @override
  String get katilimNoteHint => 'Örn. Ahmet Yılmaz';

  @override
  String get katilimNoteLabel => 'Kimin için? (isteğe bağlı)';

  @override
  String get katilimPendingBody =>
      'Acenteniz talebinizi onaylayınca hesabınız otomatik bağlanır.';

  @override
  String katilimPendingTitle(String agency) {
    return '$agency onayı bekleniyor';
  }

  @override
  String get katilimReject => 'Reddet';

  @override
  String get katilimRequestsTitle => 'Bekleyen talepler';

  @override
  String get katilimSend => 'Katılım talebi gönder';

  @override
  String get katilimSent => 'Talebiniz acentenize iletildi.';

  @override
  String get katilimTapHint => 'Ayrıntılar için kişiye dokunun.';

  @override
  String get katilimWithdraw => 'Talebi geri çek';

  @override
  String get kesfetContactGuideSub => 'Rehberine ulaş';

  @override
  String get kesfetHotelsSub => 'Harem çevresi';

  @override
  String get kesfetNeedListSub => 'Bavul kontrol listesi';

  @override
  String get kesfetNew => 'YENİ';

  @override
  String get kesfetPedometerSub => 'Günlük adımların';

  @override
  String get kesfetPlacesSub => 'Tarihî ve kutsal mekânlar';

  @override
  String get kesfetSectionHaremeyn => 'Mekke ve Medine';

  @override
  String get kesfetSectionHelp => 'Yardım ve Destek';

  @override
  String get kesfetSectionTrip => 'Yolculuk';

  @override
  String get kesfetTechSupportSub => 'Sorun bildir';

  @override
  String get kesfetTitle => 'Keşfet';

  @override
  String get kesfetTravelGuideSub => 'Hazırlık ve ipuçları';

  @override
  String get kibleArMode => 'AR Modu';

  @override
  String get kibleArSoon => 'AR modu yakında eklenecek';

  @override
  String get kibleCalibrate => 'Kalibre Et';

  @override
  String get kibleCalibrateStep1 =>
      'Telefonunuzu elinize alın, metal eşyalardan ve mıknatıslardan uzaklaşın.';

  @override
  String get kibleCalibrateStep2 =>
      'Telefonu havada yan yatmış bir 8 çizerek birkaç kez hareket ettirin.';

  @override
  String get kibleCalibrateStep3 =>
      'Hareket ederken telefonu bileğinizden de çevirin.';

  @override
  String get kibleCalibrateTitle => 'Pusulayı Kalibre Et';

  @override
  String get kibleCalibrationHint =>
      'telefonunuzu havada 8 çizerek hareket ettirin';

  @override
  String get kibleCalibrationNeeded => 'Pusula kalibrasyonu gerekli: ';

  @override
  String get kibleCompassE => 'D';

  @override
  String get kibleCompassN => 'K';

  @override
  String get kibleCompassS => 'G';

  @override
  String get kibleCompassW => 'B';

  @override
  String get kibleDirE => 'Doğu';

  @override
  String get kibleDirN => 'Kuzey';

  @override
  String get kibleDirNE => 'Kuzey Doğu';

  @override
  String get kibleDirNW => 'Kuzey Batı';

  @override
  String get kibleDirS => 'Güney';

  @override
  String get kibleDirSE => 'Güney Doğu';

  @override
  String get kibleDirSW => 'Güney Batı';

  @override
  String get kibleDirW => 'Batı';

  @override
  String kibleDistanceKm(String value) {
    return '$value km';
  }

  @override
  String kibleDistanceM(String value) {
    return '$value m';
  }

  @override
  String get kibleDistanceTitle => 'Kıbleye Uzaklığınız';

  @override
  String get kibleDistanceToKaaba => 'Kâbe\'ye uzaklık';

  @override
  String get kibleFacingQibla => 'Kıble yönündesiniz';

  @override
  String get kibleGettingLocation => 'Konum alınıyor…';

  @override
  String get kibleHelp => 'Yardım';

  @override
  String get kibleHelpText =>
      'Telefonunuzu yere paralel tutun ve kendi etrafınızda yavaşça dönün. İbre tam yukarıyı gösterdiğinde ve Kâbe rozeti üstteki işaretle hizalandığında kıbleye dönmüş olursunuz; telefon hafifçe titrer.\n\nMetal eşyalar, mıknatıslı kılıflar ve elektronik cihazlar pusulayı etkileyebilir. Sapma görürseniz \"Kalibre Et\" adımlarını uygulayın.\n\nKıble açısı gerçek kuzeye göre hesaplanır.';

  @override
  String get kibleLocationFailedText =>
      'Konumunuz alınamadı. Lütfen tekrar deneyin.';

  @override
  String get kibleLocationFailedTitle => 'Konum alınamadı';

  @override
  String get kibleLocationNotYet => 'Konum henüz alınamadı';

  @override
  String get kibleMeccaSaudi => 'Mekke, Suudi Arabistan';

  @override
  String get kibleNoCompass => 'Cihazınızda pusula sensörü bulunamadı';

  @override
  String get kibleOpenSettings => 'Ayarları aç';

  @override
  String get kiblePermissionDeniedForeverText =>
      'Kıble yönü ve Kâbe\'ye uzaklık, bulunduğunuz konuma göre hesaplanır. Konum izni kalıcı olarak reddedildi; lütfen ayarlardan izin verin.';

  @override
  String get kiblePermissionDeniedText =>
      'Kıble yönü ve Kâbe\'ye uzaklık, bulunduğunuz konuma göre hesaplanır. Konumunuz yalnızca bu hesap için kullanılır.';

  @override
  String get kiblePermissionTitle => 'Konum izni gerekli';

  @override
  String get kiblePreparingCompass => 'Pusula hazırlanıyor…';

  @override
  String kibleQiblaDegrees(int degrees) {
    return 'Kıble $degrees°';
  }

  @override
  String get kibleQiblaUnknown => 'Kıble —';

  @override
  String get kibleRefreshLocation => 'Konumu yenile';

  @override
  String get kibleRouteTitle => 'Kıble Rotası';

  @override
  String get kibleServiceOffText =>
      'Kıble yönünü hesaplayabilmek için cihazınızın konum servisini açın.';

  @override
  String get kibleServiceOffTitle => 'Konum servisi kapalı';

  @override
  String get kibleShowMyLocation => 'Konumumu Göster';

  @override
  String get kibleSoon => 'Yakında';

  @override
  String get kibleSubtitle => 'Kıbleye yönelin ve kalbinizi huzura çevirin.';

  @override
  String get kibleTipLabel => 'İpucu: ';

  @override
  String get kibleTipText =>
      'Cihazınızı düz bir zemine yerleştirerek daha doğru sonuçlar alabilirsiniz.';

  @override
  String get kibleTitle => 'Kıble Yönü';

  @override
  String get kibleTrueNorthNote => '(gerçek kuzeye göre, saat yönünde)';

  @override
  String get kibleTryAgain => 'Tekrar dene';

  @override
  String kibleTurnLeft(int degrees) {
    return 'Telefonu $degrees° sola çevirin';
  }

  @override
  String kibleTurnRight(int degrees) {
    return 'Telefonu $degrees° sağa çevirin';
  }

  @override
  String get konaklamaAddHotelSubtitle =>
      'Kaybolursan tek dokunuşla otelinin yolunu bul.';

  @override
  String get konaklamaAddHotelTitle => 'Otel bilgini ekle';

  @override
  String get konaklamaAddress => 'Otel adresi (isteğe bağlı)';

  @override
  String get konaklamaCcEmergency => 'Acil kişi';

  @override
  String get konaklamaCcEmpty => 'Kullanıcı henüz bilgi girmemiş.';

  @override
  String get konaklamaCcResidence => 'Şehir / ülke';

  @override
  String get konaklamaCcTitle => 'Konaklama ve profil';

  @override
  String get konaklamaCcTravel => 'Seyahat';

  @override
  String get konaklamaCity => 'Yaşadığınız şehir';

  @override
  String get konaklamaContactHint => 'Bilgisini yazdığınız kişiye haber verin.';

  @override
  String get konaklamaContactName => 'Ad soyad';

  @override
  String get konaklamaContactPhone => 'Telefonu';

  @override
  String get konaklamaCountry => 'Ülke';

  @override
  String get konaklamaEmergencySection => 'Acil durum kişisi';

  @override
  String get konaklamaHotelPhone => 'Otel telefonu (isteğe bağlı)';

  @override
  String get konaklamaImHere => 'Şu an buradayım, burası otelim';

  @override
  String get konaklamaIntro =>
      'Otelinizi girin; \"Otelime Götür\" sizi doğru otele yönlendirsin. Hiçbir alan zorunlu değil.';

  @override
  String get konaklamaLocationFailed =>
      'Konum alınamadı. Konum servisini ve iznini kontrol edin.';

  @override
  String get konaklamaLocationNone =>
      'Konum eklenmedi (haritada otel adıyla aranır)';

  @override
  String get konaklamaLocationRemove => 'Kaldır';

  @override
  String get konaklamaLocationSet => 'Otel konumu kayıtlı';

  @override
  String get konaklamaNameRequired =>
      'Otel bilgisi girdiğiniz şehir için otel adını da yazın.';

  @override
  String get konaklamaPickConfirm => 'Otelim burada';

  @override
  String get konaklamaPickHint =>
      'Haritayı kaydırıp iğneyi otelin üzerine getirin.';

  @override
  String get konaklamaPickOnMap => 'Haritada işaretle';

  @override
  String get konaklamaPrivacy =>
      'Bu bilgiler hesabınıza kaydedilir; yalnız siz ve Rıhven yetkili destek ekibi görebilir. Kimlik ya da pasaport numarası istemiyoruz. Hesabınızı sildiğinizde bu bilgiler de silinir.';

  @override
  String get konaklamaProfileSection => 'Profil bilgileri';

  @override
  String get konaklamaRoom => 'Oda numarası (isteğe bağlı)';

  @override
  String get konaklamaSave => 'Bilgilerimi kaydet';

  @override
  String get konaklamaSaveFailed =>
      'Cihaza kaydedildi ama sunucuya gönderilemedi. Tekrar deneyin.';

  @override
  String get konaklamaSaved => 'Bilgileriniz kaydedildi.';

  @override
  String get konaklamaSavedOffline =>
      'Cihaza kaydedildi; internet gelince gönderilecek.';

  @override
  String get konaklamaStayDates => 'Giriş ve çıkış tarihini seçin';

  @override
  String get konaklamaSubtitle =>
      'Otelim, seyahat tarihlerim, acil durum kişim';

  @override
  String get konaklamaTitle => 'Konaklama ve Profil Bilgilerim';

  @override
  String get konaklamaTravelDates => 'Gidiş ve dönüş tarihini seçin';

  @override
  String get konaklamaTravelSection => 'Seyahat tarihleri';

  @override
  String get konusmaListening => 'Dinleniyor…';

  @override
  String get konusmaTapToSpeak => 'Bas ve konuş';

  @override
  String get konusmaTitle => 'Sesli konuşma';

  @override
  String get magazaAddTripDates => 'Yolculuk tarihlerinizi ekleyin';

  @override
  String get magazaContentLoadFailed => 'İçerik yüklenemedi.';

  @override
  String magazaHotelCheckIn(String city) {
    return '$city otel girişi';
  }

  @override
  String magazaHotelCheckOut(String city) {
    return '$city otel çıkışı';
  }

  @override
  String get magazaMyTripDates => 'Yolculuk Tarihlerim';

  @override
  String get magazaStartFailedBody =>
      'Uygulama açılırken bir sorun oluştu. İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get magazaTripDeparture => 'Gidiş';

  @override
  String get magazaTripReturn => 'Dönüş';

  @override
  String get mesajAccept => 'Kabul et';

  @override
  String get mesajActionFailed =>
      'İşlem yapılamadı. İnternet bağlantını kontrol et.';

  @override
  String get mesajAddFriend => 'Kodla arkadaş ekle';

  @override
  String get mesajAlreadyFriends => 'Bu kişiyle zaten arkadaşsın.';

  @override
  String get mesajCancel => 'İptal et';

  @override
  String get mesajCodeFailed =>
      'Kod alınamadı. İnternet bağlantını kontrol et.';

  @override
  String get mesajCodeInput => 'Arkadaşının kodu (8 karakter)';

  @override
  String get mesajCodeNotFound =>
      'Bu koda ait kimse bulunamadı. Kodu kontrol et.';

  @override
  String get mesajCopied => 'Kod kopyalandı.';

  @override
  String get mesajCopy => 'Kopyala';

  @override
  String get mesajDelete => 'Mesajı sil';

  @override
  String get mesajDeleteFailed => 'Mesaj silinemedi.';

  @override
  String get mesajDirect => 'Birebir sohbetler';

  @override
  String get mesajEmpty => 'Henüz mesaj yok. Selam ver!';

  @override
  String get mesajFind => 'Kişiyi bul';

  @override
  String mesajFriendRequestBody(String ad) {
    return '$ad seni arkadaş olarak eklemek istiyor.';
  }

  @override
  String get mesajFriendRequestTitle => 'Arkadaşlık isteği';

  @override
  String get mesajFriends => 'Arkadaşlarım';

  @override
  String get mesajGiveUp => 'Vazgeç';

  @override
  String get mesajGroupEmpty => 'Grupta henüz mesaj yok. İlk selamı sen ver!';

  @override
  String get mesajGroupName => 'Acente Grubu';

  @override
  String get mesajGroupSub => 'Acentendeki herkesle tek yerde konuş';

  @override
  String get mesajHint => 'Mesaj yaz';

  @override
  String get mesajIncoming => 'Gelen istekler';

  @override
  String get mesajLoadError =>
      'Mesajlar yüklenemedi. İnternet bağlantını kontrol et.';

  @override
  String get mesajLocationDenied => 'Konum izni verilmedi.';

  @override
  String get mesajLocationFailed => 'Konum alınamadı.';

  @override
  String get mesajLocationText => 'Konumum';

  @override
  String get mesajMyCode => 'Arkadaş kodum';

  @override
  String get mesajMyCodeHint =>
      'Bu kodu verdiğin kişi sana arkadaşlık isteği gönderebilir.';

  @override
  String get mesajNameMissing => 'Önce profiline adını yazman gerekiyor.';

  @override
  String get mesajNew => 'Yeni sohbet';

  @override
  String get mesajNewCode => 'Yeni kod al';

  @override
  String get mesajNewCodeConfirm =>
      'Eski kodun artık çalışmaz. Mevcut arkadaşların silinmez.';

  @override
  String get mesajNoAgency =>
      'Mesajlaşma, bir acenteye bağlı umreciler ve acente ekibi içindir.';

  @override
  String get mesajNoContacts =>
      'Listede kimse yok. Diğer umrecilere grupta adlarına dokunarak yazabilirsin.';

  @override
  String get mesajNoDirect =>
      'Henüz birebir sohbetin yok. Gruptaki bir mesaja basılı tutup \"Özel yanıtla\" diyebilir ya da yeni sohbet başlatabilirsin.';

  @override
  String get mesajNoFriends =>
      'Henüz arkadaşın yok. Kodunu paylaş ya da arkadaşının kodunu ekle.';

  @override
  String get mesajNotFriends =>
      'Bu kişi arkadaş listende değil. Yeni mesaj gönderilemez.';

  @override
  String get mesajNowFriends => 'Artık arkadaşsınız.';

  @override
  String get mesajOfflineBanner =>
      'İnternet yok. Mesajınız yakındaki telefonlar üzerinden şifreli gider, internet gelince sunucuya da yazılır. En çok 140 harf.';

  @override
  String get mesajOfflineGroupNoKey =>
      'İnternet yok. Grup internetsiz kullanılmaya henüz hazır değil (uygulamayı bir kez internetle açın). Mesajınız internet gelince gider.';

  @override
  String get mesajOfflineNoKey =>
      'İnternet yok. Bu sohbet internetsiz kullanılmaya henüz hazır değil (ikinizin de uygulamayı bir kez internetle açması gerekir). Mesajınız internet gelince gider.';

  @override
  String get mesajOpenFailed => 'Sohbet açılamadı.';

  @override
  String get mesajOpenMap => 'Haritada aç';

  @override
  String get mesajOutgoing => 'Gönderdiğim istekler';

  @override
  String get mesajOwnCode => 'Bu senin kendi kodun.';

  @override
  String get mesajPending => 'Sunucuya henüz ulaşmadı';

  @override
  String get mesajPickPerson => 'Kime yazmak istersin?';

  @override
  String get mesajReject => 'Reddet';

  @override
  String get mesajRemoveFriend => 'Arkadaşlıktan çıkar';

  @override
  String mesajRemoveFriendConfirm(String ad) {
    return '$ad arkadaş listenden çıkarılsın mı? Birbirinize yeni mesaj yazamazsınız.';
  }

  @override
  String get mesajReplyPrivately => 'Özel yanıtla';

  @override
  String get mesajRequestAlready => 'Bu kişiye zaten istek gönderdin.';

  @override
  String get mesajRequestSent => 'Arkadaşlık isteği gönderildi.';

  @override
  String get mesajRetry => 'Tekrar dene';

  @override
  String get mesajRoleAgency => 'Acente yetkilisi';

  @override
  String get mesajRoleGuide => 'Rehber';

  @override
  String get mesajRolePilgrim => 'Umreci';

  @override
  String get mesajSearch => 'Ara';

  @override
  String get mesajSeen => 'Görüldü';

  @override
  String get mesajSendFailed => 'Mesaj gönderilemedi.';

  @override
  String get mesajSendRequest => 'İstek gönder';

  @override
  String get mesajSent => 'Gönderildi';

  @override
  String get mesajShare => 'Paylaş';

  @override
  String get mesajShareLocation => 'Konum paylaş';

  @override
  String mesajShareText(String kod) {
    return 'Rıhven\'de beni arkadaş olarak ekle. Arkadaş kodum: $kod';
  }

  @override
  String get mesajStartHint => 'Sohbeti başlat';

  @override
  String get mesajTabAgency => 'Acente';

  @override
  String get mesajTabFriends => 'Arkadaşlar';

  @override
  String get mesajTitle => 'Mesajlar';

  @override
  String get mesajToday => 'Bugün';

  @override
  String get mesajUnverified =>
      'Gönderen henüz doğrulanamadı (internet gelince doğrulanır)';

  @override
  String get mesajViaMesh => 'İnternetsiz geldi';

  @override
  String get mesajWaiting => 'Yanıt bekleniyor';

  @override
  String get mesajYesterday => 'Dün';

  @override
  String get mesajYou => 'Sen';

  @override
  String get odemeRowPackage => 'Paket';

  @override
  String get odemeRowPeriod => 'Süre';

  @override
  String get odemeRowTotal => 'Toplam';

  @override
  String get odemeSuccess => 'Ödeme başarılı';

  @override
  String get odemeSuccessBody =>
      'Paketiniz etkinleştirildi. Şimdi yolculuk bilgilerinizi girebilirsiniz.';

  @override
  String get odemeSuccessFull =>
      'Talebiniz alındı. Yöneticimiz onay ve tarih belirleme için sizinle iletişime geçecek.';

  @override
  String get offlineBuiltIn => 'Uygulamayla gelenler';

  @override
  String get offlineDelete => 'Sil';

  @override
  String get offlineReady => 'Hazır';

  @override
  String get offlineTitle => 'Offline Merkezi';

  @override
  String get offlineTranslation => 'Çeviri paketleri';

  @override
  String get olusturucuTitle => 'Cümle kur';

  @override
  String get onemliAmbulance => 'Ambulans';

  @override
  String get onemliCardSubtitle => 'Hastane, sağlık ocağı, eczane, konsolosluk';

  @override
  String get onemliCivilDefence => 'Sivil savunma';

  @override
  String get onemliClinic => 'Sağlık ocağı';

  @override
  String get onemliEmergency911 => 'Birleşik acil';

  @override
  String get onemliEmergencyTitle => 'Acil numaralar';

  @override
  String get onemliHospital => 'Hastane';

  @override
  String get onemliHospitalsTitle => 'Harem\'e yakın büyük hastaneler';

  @override
  String get onemliLostNote =>
      'Kaybolursanız sakin olun: Harem görevlilerine bulunduğunuz kapı numarasını söyleyin, rehberinizi arayın ya da \"Otelime Götür\"ü kullanın.';

  @override
  String get onemliMissionsTitle => 'Türk temsilcilikleri';

  @override
  String get onemliNearestHint =>
      'Google Haritalar bulunduğunuz yerin çevresinde arar.';

  @override
  String get onemliNearestTitle => 'En yakını bul';

  @override
  String get onemliPharmacy => 'Eczane';

  @override
  String get onemliPolice => 'Polis';

  @override
  String get onemliPoliceStation => 'Karakol';

  @override
  String get onemliTitle => 'Acil ve Önemli Yerler';

  @override
  String get otelAddressCopied => 'Otel adı ve adresi kopyalandı';

  @override
  String get otelCall => 'Oteli ara';

  @override
  String get otelChooseTitle => 'Hangi otelinize gitmek istiyorsunuz?';

  @override
  String get otelCopyAddress => 'Adresi kopyala';

  @override
  String get otelCurrentBadge => 'Şu an';

  @override
  String get otelDriverHint => 'Bu ekranı taksi şoförüne gösterin.';

  @override
  String get otelGoSubtitle => 'Yol tarifi Google Haritalar\'da açılır';

  @override
  String get otelGoTitle => 'Otelime Götür';

  @override
  String get otelInfoTitle => 'Otel Bilgilerim';

  @override
  String get otelLocationHelp =>
      'Google Haritalar\'daki uzun bağlantıyı yapıştırın ya da \"21.4189, 39.8256\" biçiminde yazın. Boş kalırsa \"Otelime götür\" otel adı ve adresiyle arar.';

  @override
  String get otelLocationInvalid =>
      'Konum okunamadı. \"enlem, boylam\" yazın ya da uzun Google Haritalar bağlantısını yapıştırın (kısa bağlantı koordinat içermez).';

  @override
  String get otelLocationLabel => 'Otel konumu (isteğe bağlı)';

  @override
  String get otelNone =>
      'Kayıtlı otel bilginiz yok. Otel atandığında burada görünecek.';

  @override
  String get otelPhoneLabel => 'Otel telefonu (isteğe bağlı)';

  @override
  String get otelShowDriver => 'Taksiciye göster';

  @override
  String get otelTakeMe => 'Götür';

  @override
  String get paketlerAgencyNote =>
      'Anlaşmalı bir acenteyle seyahat ediyorsanız bu özellikler acenteniz tarafından ücretsiz sunulur.';

  @override
  String get paketlerAileF1 => 'Umre Paketi\'ndeki her şey, 6 kişi için';

  @override
  String get paketlerAileF2 => 'Grubunuza özel canlı harita';

  @override
  String get paketlerAileF3 => 'Grup içi internet telsizi';

  @override
  String get paketlerAileName => 'Aile / Arkadaş Paketi';

  @override
  String get paketlerAilePeriod => '30 gün · 6 kişiye kadar';

  @override
  String get paketlerAilePrice => '1.039,99 TL';

  @override
  String get paketlerBestValue => 'Kişi başı en uygun';

  @override
  String get paketlerBrowse => 'Paketleri incele';

  @override
  String get paketlerBuy => 'Satın al';

  @override
  String get paketlerCancel => 'Vazgeç';

  @override
  String get paketlerCancelFullBody =>
      'Full Umre Paketi talebiniz silinir. İsterseniz daha sonra yeniden talep oluşturabilirsiniz.';

  @override
  String get paketlerCancelFullRequest => 'Full talebini geri çek';

  @override
  String get paketlerCancelFullTitle => 'Talep geri çekilsin mi?';

  @override
  String get paketlerChooseSub =>
      'Mekke ve Medine geri sayımı, sesli rehber ve daha fazlası';

  @override
  String get paketlerChooseTitle => 'Paketinizi seçin';

  @override
  String get paketlerConfirm => 'Evet, dön';

  @override
  String get paketlerContactUs => 'Bizimle iletişime geçin';

  @override
  String get paketlerCurrent => 'Mevcut planınız';

  @override
  String get paketlerDiscountLocked =>
      'Esnaf indirimi ücretli paketlerde kullanılabilir.';

  @override
  String get paketlerEditPlan => 'Tarih ve otel bilgilerimi düzenle';

  @override
  String get paketlerExtend => 'Süreyi uzat (+30 gün)';

  @override
  String get paketlerFootnote =>
      'Paketler otomatik yenilenmez. Süre, satın aldığınız andan itibaren başlar.';

  @override
  String get paketlerFreeBadge => 'Herkese açık';

  @override
  String get paketlerFreeF1 => 'Dualar, Kur\'an-ı Kerim ve zikirmatik';

  @override
  String get paketlerFreeF2 => 'Ezan vakitleri ve kıble';

  @override
  String get paketlerFreeF3 =>
      'Gezilecek yerler, Harem kapıları ve ulaşım bilgileri';

  @override
  String get paketlerFreeF4 => 'Toplu Hatim grupları';

  @override
  String get paketlerFreeName => 'Ücretsiz';

  @override
  String get paketlerFreePrice => '0 TL';

  @override
  String get paketlerFullBadge => 'Her şey dahil';

  @override
  String get paketlerFullCta => 'Satın al';

  @override
  String get paketlerFullF1 => 'Gidiş-dönüş uçak bileti';

  @override
  String get paketlerFullF2 => 'Umre vizesi';

  @override
  String get paketlerFullF3 => 'Mekke ve Medine\'de otel konaklaması';

  @override
  String get paketlerFullF4 => 'Yemek ve içecek';

  @override
  String get paketlerFullF5 => 'Havalimanı transferi ve şehirler arası ulaşım';

  @override
  String get paketlerFullF6 => 'Suudi Arabistan eSIM (internet)';

  @override
  String get paketlerFullF7 => 'Umre Paketi\'nin tüm uygulama özellikleri';

  @override
  String get paketlerFullName => 'Full Umre Paketi';

  @override
  String get paketlerFullPeriod => '10 gün · kişi başı';

  @override
  String get paketlerFullPrice => '1.500 \$';

  @override
  String get paketlerFullRequestCancelled =>
      'Full Umre talebiniz geri çekildi.';

  @override
  String get paketlerGiveUp => 'Vazgeç';

  @override
  String get paketlerIntro =>
      'Umrenizi kendi başınıza planlıyorsanız size uygun paketi seçin. Temel özellikler her zaman ücretsiz.';

  @override
  String get paketlerKurNot => '';

  @override
  String get paketlerOnlyBody =>
      'Esnaf indirimleri, puanlar ve harcama geçmişi Umre, Aile ve Full paketlerde açılır.';

  @override
  String get paketlerOnlyTitle => 'Ücretli paketlere özel';

  @override
  String get paketlerPendingBadge => 'Onay bekleniyor';

  @override
  String get paketlerPendingBody =>
      'Full Umre Paketi talebiniz alındı. Yöneticimiz onayladıktan sonra yolculuk tarihlerinizi belirlemek için sizinle iletişime geçecek.';

  @override
  String get paketlerPendingShort =>
      'Onay bekleniyor · bizimle iletişime geçin';

  @override
  String get paketlerPendingTitle => 'Onay bekleniyor';

  @override
  String get paketlerPlanHotel => 'Otel adı';

  @override
  String get paketlerPlanIntro =>
      'Mekke ve Medine\'deki konaklama tarihlerinizi ve otelinizi girin. Ana sayfada geri sayım kartlarınız bu bilgilerle gösterilir.';

  @override
  String get paketlerPlanMedine => 'Medine';

  @override
  String get paketlerPlanMekke => 'Mekke';

  @override
  String get paketlerPlanPickDates => 'Giriş ve çıkış tarihi seçin';

  @override
  String get paketlerPlanSave => 'Kaydet';

  @override
  String get paketlerPlanSaved => 'Yolculuk bilgileriniz kaydedildi.';

  @override
  String get paketlerPlanTitle => 'Yolculuk Bilgilerim';

  @override
  String get paketlerQuickSub => 'Umre ve Aile paketleri';

  @override
  String get paketlerRecommended => 'Önerilen';

  @override
  String get paketlerRestore => 'Satın alımları geri yükle';

  @override
  String get paketlerRestoreDone => 'Paket bilgileriniz güncellendi.';

  @override
  String get paketlerTitle => 'Paketler';

  @override
  String get paketlerUmreF1 => 'Profesyonel sesli rehber';

  @override
  String get paketlerUmreF2 => 'İnternetsiz tam kullanım';

  @override
  String get paketlerUmreF3 => 'Kişisel umre planı';

  @override
  String get paketlerUmreF4 =>
      'Aile Takibi: evdekiler konumunuzu bir bağlantıyla görür';

  @override
  String get paketlerUmreF5 => 'Esnaf indirimleri';

  @override
  String get paketlerUmreName => 'Umre Paketi';

  @override
  String get paketlerUmrePeriod => '30 gün · tek kişi';

  @override
  String get paketlerUmrePrice => '454,99 TL';

  @override
  String paketlerYourPackage(String name) {
    return 'Paketiniz: $name';
  }

  @override
  String get platformAdminLogin => 'Yönetici girişi';

  @override
  String get platformAgencyInactive =>
      'Acenteniz şu an pasif. Lütfen acentenizle iletişime geçin.';

  @override
  String get platformMaintenanceDefault =>
      'Uygulama kısa süreliğine bakımda. Lütfen daha sonra tekrar deneyin.';

  @override
  String get platformMaintenanceTitle => 'Bakımdayız';

  @override
  String get platformRetryFailed => 'Bağlantı kurulamadı.';

  @override
  String get platformUpdateBody =>
      'Uygulamayı kullanmaya devam etmek için lütfen yeni sürüme güncelleyin.';

  @override
  String get platformUpdateButton => 'Güncelle';

  @override
  String get platformUpdateOpenFailed => 'Bağlantı açılamadı.';

  @override
  String get platformUpdateTitle => 'Güncelleme gerekli';

  @override
  String get profilRolePilgrimHajj => 'Hacı';

  @override
  String get profilRolePilgrimUmrah => 'Umreci';

  @override
  String get profilSectionSettings => 'Ayarlar';

  @override
  String get profilSectionShortcuts => 'Kısayollar';

  @override
  String get profilWalletTitle => 'Harcamalarım ve Puanlarım';

  @override
  String get quranAddBookmark => 'Yer işareti ekle';

  @override
  String quranAgoDays(int count) {
    return '$count gün önce';
  }

  @override
  String quranAgoHours(int count) {
    return '$count saat önce';
  }

  @override
  String get quranAgoJustNow => 'Az önce';

  @override
  String quranAgoMinutes(int count) {
    return '$count dk önce';
  }

  @override
  String get quranArabicFontSize => 'Arapça yazı boyutu';

  @override
  String get quranAyahActions => 'Ayet seçenekleri';

  @override
  String quranAyahBookmarkAdded(String ref) {
    return '$ref yer işaretlerine eklendi';
  }

  @override
  String quranAyahBookmarkRemoved(String ref) {
    return '$ref yer işaretlerinden çıkarıldı';
  }

  @override
  String quranAyahCount(int count) {
    return '$count ayet';
  }

  @override
  String get quranAyahsLabel => 'Ayetler';

  @override
  String get quranBack => 'Geri';

  @override
  String get quranBookmarkAyah => 'Ayeti işaretle';

  @override
  String get quranBookmarkPage => 'Sayfaya yer işareti koy';

  @override
  String get quranClear => 'Temizle';

  @override
  String get quranContinueReading => 'Okumaya Devam Et';

  @override
  String get quranCopied => 'Ayet panoya kopyalandı';

  @override
  String get quranCopy => 'Kopyala';

  @override
  String get quranDayMode => 'Gündüz modu';

  @override
  String get quranFilter => 'Filtrele';

  @override
  String get quranFilterAll => 'Tüm sureler';

  @override
  String get quranFilterMeccan => 'Mekki sureler';

  @override
  String get quranFilterMedinan => 'Medeni sureler';

  @override
  String get quranGo => 'Git';

  @override
  String get quranGoToPage => 'Sayfaya git';

  @override
  String quranJuz(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return '$numberString. Cüz';
  }

  @override
  String quranJuzSubtitle(String surah, int ayah, int page) {
    return '$surah, $ayah. ayet • Sayfa $page';
  }

  @override
  String get quranLast10 => 'Son 10 kayıt';

  @override
  String get quranListen => 'Dinle';

  @override
  String get quranListenAyah => 'Bu ayeti dinle';

  @override
  String get quranListened => 'Dinlendi';

  @override
  String get quranMeal => 'Meal';

  @override
  String get quranMealFailed => 'Meal alınamadı. Daha sonra tekrar deneyin.';

  @override
  String get quranMealOffline =>
      'Meal için internet bağlantısı gerekli. Bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String quranMealSource(String source) {
    return 'Kaynak: $source';
  }

  @override
  String get quranMeccanAdj => 'Mekki';

  @override
  String get quranMedinanAdj => 'Medeni';

  @override
  String get quranNextSurah => 'Sonraki sure';

  @override
  String get quranNightMode => 'Gece modu';

  @override
  String get quranNoAyahAudio => 'Bu imamın ayet kaydı yok';

  @override
  String get quranNoBookmarks => 'Yer işareti yok';

  @override
  String get quranNoBookmarksHint =>
      'Sure listesindeki ya da okuyucudaki yer işareti simgesine dokunarak ekleyebilirsiniz.';

  @override
  String get quranNoHistory => 'Henüz kayıt yok';

  @override
  String get quranNoHistoryHint =>
      'Okuduğunuz ve dinlediğiniz sureler burada görünecek.';

  @override
  String get quranNoResults => 'Sonuç bulunamadı';

  @override
  String get quranNoResultsHint =>
      'Sure adını (ör. Yasin) ya da numarasını (ör. 36 veya 2:255) yazmayı deneyin.';

  @override
  String quranPage(int page) {
    return 'Sayfa $page';
  }

  @override
  String quranPageBookmarkAdded(int page) {
    return 'Sayfa $page yer işaretlerine eklendi';
  }

  @override
  String quranPageBookmarkRemoved(int page) {
    return 'Sayfa $page yer işaretlerinden çıkarıldı';
  }

  @override
  String quranPageJuz(int page, int juz) {
    final intl.NumberFormat juzNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String juzString = juzNumberFormat.format(juz);

    return 'Sayfa $page • $juzString. Cüz';
  }

  @override
  String quranPageOfTotalJuz(int page, int total, int juz) {
    final intl.NumberFormat juzNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String juzString = juzNumberFormat.format(juz);

    return 'Sayfa $page / $total • $juzString. Cüz';
  }

  @override
  String get quranPagesLabel => 'Sayfalar';

  @override
  String quranPercent(int value) {
    return '%$value';
  }

  @override
  String get quranPlaceMeccan => 'Mekke';

  @override
  String get quranPlaceMedinan => 'Medine';

  @override
  String get quranPlayFailed => 'Ses çalınamadı. Lütfen tekrar deneyin.';

  @override
  String get quranPreparing => 'Mushaf hazırlanıyor…';

  @override
  String get quranPrevSurah => 'Önceki sure';

  @override
  String get quranReciterSelection => 'İmam seçimi';

  @override
  String get quranReciterStyleHafsMurattal => 'Hafs • Murattal';

  @override
  String get quranRemoveBookmark => 'Yer işaretini kaldır';

  @override
  String get quranSearchHint => 'Sure veya ayet ara';

  @override
  String get quranSettings => 'Ayarlar';

  @override
  String get quranStartReading => 'Okumaya Başla';

  @override
  String get quranStop => 'Durdur';

  @override
  String get quranStopAyah => 'Durdur';

  @override
  String get quranStreamingNote =>
      'Sesli okumalar internetten akış olarak çalınır.';

  @override
  String get quranSubtitle => 'Huzur bulmak için oku, anlamak için yaşa.';

  @override
  String quranSurahBookmarkAdded(String surah) {
    return '$surah yer işaretlerine eklendi';
  }

  @override
  String quranSurahBookmarkRemoved(String surah) {
    return '$surah yer işaretlerinden çıkarıldı';
  }

  @override
  String quranSurahCount(int count) {
    return '$count sure';
  }

  @override
  String quranSurahTitle(String name) {
    return '$name Suresi';
  }

  @override
  String get quranTabBookmarks => 'Yer İşaretleri';

  @override
  String get quranTabJuz => 'Cüzler';

  @override
  String get quranTabRecents => 'Son Okunanlar';

  @override
  String get quranTabSurahs => 'Sureler';

  @override
  String get quranTextLoadFailed => 'Kur\'an metni yüklenemedi.';

  @override
  String get quranTextSource => 'Metin kaynağı';

  @override
  String get quranTextSourceBody =>
      'Kur\'an metni: Tanzil Projesi (tanzil.net), Hafs rivayeti, Osmanlı hattı. Sayfa düzeni: 604 sayfalık Medine Mushafı. Yazı tipi: Amiri Quran (SIL Open Font License). Mealler: quran.com.';

  @override
  String get quranTitle => 'Kur\'an-ı Kerim';

  @override
  String get rolesAgencyAdmin => 'Acente Admini';

  @override
  String get rolesFinance => 'Muhasebe';

  @override
  String get rolesGuest => 'Misafir';

  @override
  String get rolesManager => 'Yönetici';

  @override
  String get rolesManagerDesc => 'Tüm acenteler';

  @override
  String get rolesMerchant => 'Esnaf';

  @override
  String get rolesNoAccess => 'Bu bölüme erişim yetkiniz yok';

  @override
  String get rolesSelectAgencyFirst => 'Önce bir acente seçin';

  @override
  String get rolesStaff => 'Yetkililer';

  @override
  String get rolesSuperAdmin => 'Süper Admin';

  @override
  String get rolesSupport => 'Destek';

  @override
  String get sahabeBorn => 'Doğum';

  @override
  String sahabeCount(int count) {
    return '$count sahabe';
  }

  @override
  String get sahabeDied => 'Vefat';

  @override
  String get sahabeGrave => 'Kabri';

  @override
  String get sahabeHadisNote =>
      'Rivayet sayıları Bakî b. Mahled\'in Müsned\'ine göre yaklaşık sayılardır; tekrarlanan rivayetleri de içerir.';

  @override
  String get sahabeHadiths => 'Rivayet Ettiği Hadisler';

  @override
  String get sahabeIntro =>
      'Sahabe, Peygamberimizi mü\'min olarak görüp mü\'min olarak vefat eden kimsedir. Burada her sahabenin hayatı, öne çıkan ahlakı, Peygamberimizle yaşadığı hatıralar ve kaynakları yer alır.';

  @override
  String get sahabeKesfetSub =>
      'Dört Halife, erkek ve kadın sahabeler, hadis râvileri';

  @override
  String get sahabeKesfetTitle => 'Sahabeler';

  @override
  String get sahabeLife => 'Hayatı';

  @override
  String get sahabeMemories => 'Peygamberimizle Hatıraları';

  @override
  String sahabeNarrations(int count) {
    return '≈ $count hadis';
  }

  @override
  String get sahabeNoResult => 'Aramanıza uygun sahabe bulunamadı.';

  @override
  String get sahabeSearchHint => 'Sahabe ara (ör. Bilâl, Hatice)';

  @override
  String get sahabeSectionErkek => 'Erkek Sahabeler';

  @override
  String get sahabeSectionErkekSub =>
      'Hz. Hamza\'dan Ebû Eyyûb el-Ensârî\'ye, İslam\'ın yiğitleri';

  @override
  String get sahabeSectionHadis => 'Hadis Rivayet Eden Sahabeler';

  @override
  String get sahabeSectionHadisSub =>
      'En çok hadis rivayet edenler (müksirûn) ve rivayet ettikleri hadisler';

  @override
  String get sahabeSectionHulefa => 'Dört Büyük Sahabe';

  @override
  String get sahabeSectionHulefaSub =>
      'Hulefâ-yi Râşidîn: Hz. Ebû Bekir, Hz. Ömer, Hz. Osman, Hz. Ali';

  @override
  String get sahabeSectionKadin => 'Kadın Sahabeler';

  @override
  String get sahabeSectionKadinSub =>
      'Hz. Hatice, Hz. Âişe, Hz. Fâtıma ve hanım sahabiler';

  @override
  String get sahabeSources => 'Kaynaklar';

  @override
  String get sahabeSubtitle =>
      'Peygamber Efendimizin (s.a.s.) güzide ashabı: hayatları, ahlakları ve onunla yaşadıkları';

  @override
  String get sahabeTitle => 'Sahabeler';

  @override
  String get sahabeTraits => 'Dikkat Ettikleri ve Ahlakı';

  @override
  String get sayacCardSubtitle => 'Şavtları dokunarak sayın';

  @override
  String get sayacDone => '7 şavt tamamlandı';

  @override
  String get sayacMerveSafa => 'Merve → Safa';

  @override
  String sayacNext(int n, String yon) {
    return '$n. şavt: $yon';
  }

  @override
  String sayacNextTawaf(int n) {
    return '$n. şavt';
  }

  @override
  String get sayacReset => 'Sıfırla';

  @override
  String get sayacResetBody => 'Bu sayımdaki şavtlar silinecek.';

  @override
  String get sayacResetTitle => 'Sayaç sıfırlansın mı?';

  @override
  String get sayacSafaMerve => 'Safa → Merve';

  @override
  String get sayacSai => 'Sa\'y';

  @override
  String get sayacTap => 'Şavtı tamamlayınca dokunun';

  @override
  String get sayacTawaf => 'Tavaf';

  @override
  String get sayacTitle => 'Tavaf ve Sa\'y Sayacı';

  @override
  String get sayacUndo => 'Geri al';

  @override
  String sepetBuy(String price) {
    return 'Satın Al · $price';
  }

  @override
  String get sepetErrFull => 'Full Umre talebiniz varken başka paket alınamaz.';

  @override
  String get sepetErrGeneric => 'İşlem tamamlanamadı. Lütfen tekrar deneyin.';

  @override
  String get sepetErrNetwork =>
      'Sunucuya ulaşılamadı. Ödeme alındıysa, internet gelince paketiniz kendiliğinden açılır.';

  @override
  String get sepetErrUsed =>
      'Bu satın alma başka bir hesaba ait. Satın alırken kullandığınız hesapla giriş yapın.';

  @override
  String get sepetExtendNote =>
      'Mevcut paketinizin kalan süresinin üstüne 30 gün eklenir.';

  @override
  String get sepetFullNote =>
      'Full Umre Paketi\'nde ödeme uygulamada alınmaz. Talebinizden sonra yöneticimiz sizi arar; uçuş, vize ve otel planını birlikte yapar, ödemeyi görüşmede belirlersiniz.';

  @override
  String get sepetFullRequest => 'Talep Oluştur';

  @override
  String get sepetFullRequested => 'Talebiniz alındı';

  @override
  String get sepetIndividualOnly =>
      'Paketler bireysel kullanıcılar içindir. Acenteyle gelen hacılarımız tüm özellikleri acenteleri üzerinden kullanır.';

  @override
  String get sepetNoWithdrawal =>
      'Paket satın aldığınız anda etkinleşir. Anında ifa edilen dijital bir hizmet olduğundan, satın alarak cayma hakkının bulunmadığını kabul etmiş olursunuz (Mesafeli Sözleşmeler Yönetmeliği md. 15).';

  @override
  String get sepetPending => 'Ödemeniz onay bekliyor';

  @override
  String get sepetPendingBody =>
      'Mağaza ödemeyi onaylayınca paketiniz kendiliğinden açılır. Bu ekrandan çıkabilirsiniz.';

  @override
  String get sepetRetry => 'Tekrar dene';

  @override
  String get sepetRowUsage => 'Kullanım';

  @override
  String get sepetStoreNoteAndroid =>
      'Ödeme Google Play hesabınızdaki ödeme yönteminden alınır. Kart bilgileriniz uygulamaya gelmez.';

  @override
  String get sepetStoreNoteIos =>
      'Ödeme Apple Kimliğinize bağlı ödeme yönteminden App Store üzerinden alınır. Kart bilgileriniz uygulamaya gelmez.';

  @override
  String get sepetStoreUnavailable =>
      'Mağaza bağlantısı kurulamadı. İnternetinizi kontrol edip tekrar deneyin.';

  @override
  String get sepetTitle => 'Sepetim';

  @override
  String get sepetUsageValue => 'Tek seferlik, otomatik yenilenmez';

  @override
  String get sepetVerifying => 'Ödemeniz doğrulanıyor';

  @override
  String get sepetVerifyingBody =>
      'Birkaç saniye sürebilir. Lütfen bu ekranı kapatmayın.';

  @override
  String get shopsAbout => 'Hakkında';

  @override
  String shopsActivated(String name) {
    return '$name aktif edildi.';
  }

  @override
  String get shopsActive => 'Aktif';

  @override
  String get shopsActiveSub => 'Pasif dükkanlar misafirlere görünmez.';

  @override
  String get shopsAdd => 'Dükkan Ekle';

  @override
  String get shopsAdded => 'Dükkan eklendi.';

  @override
  String get shopsAddress => 'Adres';

  @override
  String get shopsAdminLoadFailed => 'Dükkanlar yüklenemedi.';

  @override
  String get shopsAgency => 'Acente';

  @override
  String get shopsAll => 'Tümü';

  @override
  String get shopsAllAgencies => 'Tüm acenteler';

  @override
  String get shopsCall => 'Ara';

  @override
  String get shopsCamera => 'Kamera';

  @override
  String shopsCameraFailed(String code) {
    return 'Kamera açılamadı. Kamera iznini kontrol edin.\n($code)';
  }

  @override
  String get shopsCatBooks => 'Kitap & Tesbih';

  @override
  String get shopsCatDatesFood => 'Hurma & Gıda';

  @override
  String get shopsCatGifts => 'Hediyelik';

  @override
  String get shopsCatJeweler => 'Kuyumcu';

  @override
  String get shopsCatOther => 'Diğer';

  @override
  String get shopsCatPerfume => 'Parfüm & Misk';

  @override
  String get shopsCatRestaurant => 'Restoran & Kafe';

  @override
  String get shopsCatTextile => 'Tekstil & İhram';

  @override
  String get shopsCategory => 'Kategori';

  @override
  String get shopsCity => 'Şehir';

  @override
  String get shopsCityJeddah => 'Cidde';

  @override
  String get shopsCityOther => 'Diğer';

  @override
  String get shopsCodeGuestTitle => 'Rıhven Misafiri';

  @override
  String get shopsCodeShowAtCheckout =>
      'Lütfen bu ekranı kasada esnafa gösterin.';

  @override
  String get shopsCodeVerifyLater =>
      'Esnaf paneli hazır olduğunda doğrulanacak.';

  @override
  String get shopsContactSection => 'İletişim';

  @override
  String shopsDeactivated(String name) {
    return '$name pasif yapıldı.';
  }

  @override
  String shopsDeleteConfirm(String name) {
    return '\"$name\" silinsin mi? Bu işlem geri alınamaz.';
  }

  @override
  String shopsDeleteFailed(String error) {
    return 'Silinemedi: $error';
  }

  @override
  String get shopsDeleteTitle => 'Dükkanı sil';

  @override
  String get shopsDeleted => 'Dükkan silindi.';

  @override
  String get shopsDescription => 'Açıklama';

  @override
  String get shopsDetailsSection => 'Dükkan Bilgileri';

  @override
  String get shopsDirections => 'Yol Tarifi';

  @override
  String get shopsDiscountBadge => 'İNDİRİM';

  @override
  String get shopsDiscountNotNumber => 'Bir sayı girin (0-100)';

  @override
  String get shopsDiscountNote => 'İndirim notu';

  @override
  String get shopsDiscountNoteHint => 'ör. Nakit alışverişte geçerli';

  @override
  String shopsDiscountPercent(int percent) {
    return '%$percent İNDİRİM';
  }

  @override
  String get shopsDiscountPercentHint => 'ör. 15';

  @override
  String shopsDiscountPercentLower(int percent) {
    return '%$percent indirim';
  }

  @override
  String get shopsDiscountPercentRequired => 'İndirim yüzdesi *';

  @override
  String get shopsDiscountRange => '0 ile 100 arasında olmalı';

  @override
  String get shopsDiscountSection => 'İndirim';

  @override
  String get shopsEdit => 'Dükkanı Düzenle';

  @override
  String get shopsEmpty => 'Henüz anlaşmalı dükkan eklenmedi.';

  @override
  String get shopsEmptyAdminHint => 'Sağ alttaki \"Dükkan Ekle\" ile başlayın.';

  @override
  String get shopsFixFields => 'Lütfen işaretli alanları düzeltin.';

  @override
  String get shopsForAllAgencies => 'Tüm acentelere açık';

  @override
  String get shopsForAllAgenciesSub =>
      'Bütün acentelerin misafirleri bu dükkanı görür.';

  @override
  String get shopsGallery => 'Galeri';

  @override
  String get shopsGuest => 'Misafir';

  @override
  String shopsImagePickFailed(String error) {
    return 'Görsel seçilemedi: $error';
  }

  @override
  String get shopsInfo => 'Bilgiler';

  @override
  String get shopsInfoBanner =>
      'Bu dükkanlarda Rıhven misafiri olduğunuzu QR kodla gösterip indirim alabilirsiniz.';

  @override
  String get shopsInvalid => 'Geçersiz';

  @override
  String get shopsLatLngBoth =>
      'Enlem ve boylamın ikisini de girin ya da ikisini de boş bırakın.';

  @override
  String get shopsLatitude => 'Enlem';

  @override
  String get shopsLinkOpenFailed => 'Bağlantı açılamadı.';

  @override
  String get shopsListView => 'Liste';

  @override
  String get shopsLoadFailed =>
      'Dükkanlar yüklenemedi. İnternet bağlantınızı kontrol edin.';

  @override
  String get shopsLocFailed => 'Konum alınamadı.';

  @override
  String get shopsLocPermissionDenied => 'Konum izni verilmedi.';

  @override
  String get shopsLocServiceOff => 'Konum servisi kapalı.';

  @override
  String get shopsLocation => 'Konum';

  @override
  String get shopsLogo => 'Logo';

  @override
  String shopsLogoAdded(int size) {
    return 'Logo eklendi ($size KB).';
  }

  @override
  String shopsLogoTooLarge(int size) {
    return 'Logo çok büyük ($size KB). Daha küçük bir görsel seçin.';
  }

  @override
  String get shopsLongitude => 'Boylam';

  @override
  String get shopsMapView => 'Harita';

  @override
  String shopsMerchantCode(String code) {
    return 'Esnaf kodu: $code  (esnaf paneli için)';
  }

  @override
  String shopsMissingLocation(int count) {
    return '$count dükkanın konumu girilmemiş, haritada görünmüyor.';
  }

  @override
  String get shopsNameMissing => 'Ad gerekli';

  @override
  String get shopsNameRequired => 'Dükkan adı *';

  @override
  String get shopsNoMatch => 'Bu filtreye uygun dükkan yok.';

  @override
  String shopsOrderSaveFailed(String error) {
    return 'Sıralama kaydedilemedi: $error';
  }

  @override
  String shopsPercent(int percent) {
    return '%$percent';
  }

  @override
  String get shopsPhone => 'Telefon';

  @override
  String get shopsPickerHint =>
      'Haritada dükkanın yerine dokunarak iğne bırakın.';

  @override
  String get shopsPublishSection => 'Yayın';

  @override
  String get shopsQrExplain =>
      'Dükkanın \"bizden geldi\" kodu. Misafir indirim ekranında bu QR\'ı gösterir. Boş bırakılırsa misafire özel doğrulama kodu üretilir.';

  @override
  String get shopsQrManual => 'Elle gir (metin ya da bağlantı)';

  @override
  String get shopsQrScanHint => 'Dükkanın QR kodunu çerçevenin içine getirin.';

  @override
  String get shopsQrScanTitle => 'QR Kodu Okut';

  @override
  String get shopsQrScanWithCamera => 'Kameradan okut';

  @override
  String get shopsQrScanned => 'QR kodu okundu.';

  @override
  String get shopsQrSection => 'QR Kodu';

  @override
  String get shopsRemove => 'Kaldır';

  @override
  String get shopsRemoveLocation => 'Konumu kaldır';

  @override
  String get shopsReorderHint =>
      'Sıralamak için sağdaki tutamaçtan sürükleyin.';

  @override
  String shopsSaveFailed(String error) {
    return 'Kaydedilemedi: $error';
  }

  @override
  String get shopsSaving => 'Kaydediliyor...';

  @override
  String get shopsSearchHint => 'Dükkan ara';

  @override
  String get shopsSelectAgency =>
      'Bir acente seçin ya da \"Tüm acentelere açık\" seçeneğini açın.';

  @override
  String get shopsSharedSection => 'Tüm acentelere açık (süper admin yönetir)';

  @override
  String get shopsShowMyCode => 'İndirim Kodumu Göster';

  @override
  String get shopsSpecialPrice => 'ÖZEL FİYAT';

  @override
  String get shopsSpecialPriceLower => 'Özel fiyat';

  @override
  String get shopsTitle => 'Anlaşmalı Dükkanlar';

  @override
  String get shopsTorch => 'Fener';

  @override
  String shopsUpdateFailed(String error) {
    return 'Güncellenemedi: $error';
  }

  @override
  String get shopsUpdated => 'Dükkan güncellendi.';

  @override
  String get shopsUseMyLocation => 'Şu anki konumumu kullan';

  @override
  String get shopsWhatsappHint => 'Ülke koduyla, ör. 9665xxxxxxxx';

  @override
  String get shopsWorkingHours => 'Çalışma saatleri';

  @override
  String get shopsWorkingHoursHint => 'ör. 09:00 - 23:00';

  @override
  String simApproximate(String place) {
    return '$place (yaklaşık)';
  }

  @override
  String get simAutoPlay => 'Otomatik oynat';

  @override
  String get simCircuit => 'Şavt';

  @override
  String get simContinue => 'Devam et';

  @override
  String get simFirstThreeRaml => 'İlk 3 şavt: erkekler remel yapar';

  @override
  String get simIstilam => 'İstilam';

  @override
  String get simNext => 'Sonraki';

  @override
  String get simNormalWalk => 'Normal yürüyüş';

  @override
  String get simPause => 'Duraklat';

  @override
  String get simPrayBehindMaqam =>
      'Makam-ı İbrahim arkasında 2 rekât tavaf namazı kılınır.';

  @override
  String get simPrevious => 'Önceki';

  @override
  String get simReplay => 'Baştan oynat';

  @override
  String get simReset => 'Sıfırla';

  @override
  String get simRouteTitle => 'Umre Rota Simülasyonu';

  @override
  String get simSaiDuas => 'Sa\'y Duaları';

  @override
  String simSaiLap(int lap) {
    return 'Sa\'y: $lap. şavt';
  }

  @override
  String get simSevenCircuitsDone => '7 şavt tamamlandı';

  @override
  String simSpeed(String speed) {
    return '${speed}x';
  }

  @override
  String get simStart => 'Başlat';

  @override
  String get simStartOver => 'Baştan başlat';

  @override
  String simStepOf(int step, int total) {
    return 'Adım $step/$total';
  }

  @override
  String get simStop => 'Durdur';

  @override
  String get simSupplicationToRecite => 'Okunacak dua';

  @override
  String get simTawafCompleted => 'Tavaf tamamlandı';

  @override
  String get simTawafDuas => 'Tavaf Duaları';

  @override
  String get simTawafEssentials => 'Tavafta bilinmesi gerekenler';

  @override
  String get simTawafSource =>
      'Kaynak: Diyanet İşleri Başkanlığı hac ve umre yayınları; Bakara 2/201.';

  @override
  String get simThingsToNote => 'Dikkat edilecekler';

  @override
  String get simWhatToDo => 'Ne yapılır?';

  @override
  String get siyerBackToMap => 'Haritaya dön';

  @override
  String get siyerCardSub =>
      'Peygamberimizin hayatı: sesli ve görsel bir yolculuk';

  @override
  String get siyerComplete => 'Tamamladım';

  @override
  String get siyerCompleted => 'Durak tamamlandı';

  @override
  String get siyerContinue => 'DEVAM';

  @override
  String get siyerEndTitle => 'Yolun sonunda bir salavat';

  @override
  String get siyerFinishTitle => 'Yolculuğu tamamladın';

  @override
  String get siyerLanguage => 'Anlatım dili';

  @override
  String get siyerLesson => 'Bu duraktan';

  @override
  String get siyerListen => 'Sesli anlatımı dinle';

  @override
  String get siyerListening => 'Dinleniyor…';

  @override
  String get siyerNext => 'Sonraki durak';

  @override
  String siyerProgress(int done, int total) {
    return '$done / $total durak';
  }

  @override
  String get siyerReset => 'İlerlemeyi sıfırla';

  @override
  String get siyerRestart => 'Baştan';

  @override
  String get siyerSalavat => 'Allah\'ım, Muhammed\'e ve âline salât eyle.';

  @override
  String get siyerSource =>
      'Kaynaklar: İbn Hişâm, es-Sîre; Diyanet İşleri Başkanlığı, Hz. Muhammed\'in Hayatı; TDV İslâm Ansiklopedisi. Ayet mealleri: Diyanet İşleri Başkanlığı (quran.com). Peygamberimiz ve sahâbîler tasvir edilmemiştir; görseller mekânlara aittir.';

  @override
  String get siyerStart => 'BAŞLA';

  @override
  String siyerStation(int n, int total) {
    return 'Durak $n / $total';
  }

  @override
  String get siyerSubtitle => 'Peygamber Efendimizin hayatı, durak durak';

  @override
  String get siyerTitle => 'Siyer Atlası';

  @override
  String get siyerVerse => 'Kur\'an\'dan';

  @override
  String get siyerVoiceDevice => 'Cihazın Türkçe sesiyle okunuyor';

  @override
  String get siyerVoiceRecorded => 'Seslendirme';

  @override
  String get siyerVoiceUnavailable => 'Bu cihazda Türkçe ses yok';

  @override
  String get sozAyet => 'Ayet';

  @override
  String get sozBgColors => 'Renkler';

  @override
  String get sozBgPhotos => 'Fotoğraflar';

  @override
  String get sozBgScenes => 'Manzaralar';

  @override
  String get sozCardSub => 'Ayet, hadis ve güzel sözleri kart olarak paylaş';

  @override
  String get sozEsma => 'Esma';

  @override
  String get sozHadis => 'Hadis';

  @override
  String get sozLabelAyet => 'AYET-İ KERİME';

  @override
  String get sozLabelEsma => 'ESMÂÜ\'L-HÜSNÂ';

  @override
  String get sozLabelHadis => 'HADİS-İ ŞERİF';

  @override
  String get sozLabelSoz => 'GÜZEL SÖZ';

  @override
  String get sozMealOffline => 'Meal için bir kez internet bağlantısı gerekir.';

  @override
  String get sozPickAdd => 'Karta koy';

  @override
  String get sozPickFrom => 'Başlangıç ayeti';

  @override
  String get sozPickSurah => 'Sure';

  @override
  String get sozPickTo => 'Bitiş ayeti';

  @override
  String get sozPickVerse => 'Sure ve ayet seç';

  @override
  String get sozPost => 'Gönderi';

  @override
  String get sozShare => 'Kartı Paylaş';

  @override
  String get sozShareFailed => 'Kart paylaşılamadı.';

  @override
  String get sozSoz => 'Güzel Söz';

  @override
  String get sozStory => 'Hikâye';

  @override
  String get sozTitle => 'Paylaşım Kartları';

  @override
  String get telsizAllAgency => 'Tüm acente';

  @override
  String get telsizBroadcastGroup => 'Yayın yapılacak grup';

  @override
  String get telsizCancelRequest => 'İsteği Geri Al';

  @override
  String get telsizCheckInternet => 'İnternet bağlantınızı kontrol edin.';

  @override
  String get telsizConnectFailed =>
      'Bağlantı kurulamadı. Lütfen tekrar deneyin.';

  @override
  String get telsizConnecting => 'Bağlanıyor…';

  @override
  String get telsizConnectionLost => 'Bağlantı koptu, yeniden bağlanıyor…';

  @override
  String get telsizDuplicateIdentity =>
      'Bu hesapla başka bir cihazdan bağlanıldı.';

  @override
  String get telsizDuration => 'Süre';

  @override
  String get telsizEnd => 'Bitir';

  @override
  String get telsizEndBroadcast => 'Yayını Bitir';

  @override
  String get telsizEndBroadcastConfirm =>
      'Canlı yayın sona erecek. Emin misiniz?';

  @override
  String get telsizEndBroadcastTitle => 'Yayını bitir';

  @override
  String get telsizEnded => 'Yayın sona erdi';

  @override
  String get telsizGrant => 'İzin Ver';

  @override
  String get telsizGuest => 'Misafir';

  @override
  String get telsizGuide => 'Rehber';

  @override
  String get telsizGuideHint =>
      'Ekranı kapatsanız da yayın sürer. Yayını bitirmeyi unutmayın; misafirleriniz yalnızca dinler, konuşamaz.';

  @override
  String get telsizGuideNotLive => 'Rehberiniz şu an yayında değil';

  @override
  String get telsizGuideNotLiveBody =>
      'Rehberiniz telsiz yayını başlattığında burada görünecek. Gezilerde ve kalabalık alanlarda rehberinizi buradan canlı dinleyebilirsiniz.';

  @override
  String get telsizGuideVoice => 'Rehberin sesi';

  @override
  String get telsizHotspotFailed => 'Hotspot açılamadı. Lütfen tekrar deneyin.';

  @override
  String get telsizHotspotHint =>
      'İnternet yokken kullanın. Telefonunuz yalnız telsiz için bir Wi-Fi ağı açar (internet paylaşmaz). Misafirler ekrandaki QR kodu okutup bu ağa bağlanır.';

  @override
  String get telsizHotspotIncompatible =>
      'Hotspot açılamadı: telefonun kendi hotspot\'u ya da Wi-Fi paylaşımı açık olabilir. Kapatıp tekrar deneyin.';

  @override
  String get telsizHotspotLocationOff =>
      'Hotspot için telefonun konumunu açın.';

  @override
  String get telsizHotspotManualBody =>
      'Ayarlar › Kişisel Erişim Noktası\'nı açın. Ağ adı ve şifreyi aşağıya bir kez yazın; uygulama saklar ve misafirler için QR üretir.';

  @override
  String get telsizHotspotManualHint =>
      'iPhone\'da hotspot\'u uygulama açamaz (Apple kuralı). Kişisel Erişim Noktası açıkken \"Yayına Başla\"ya basın.';

  @override
  String telsizHotspotManualReminder(String ssid) {
    return 'Kişisel Erişim Noktası\'nın açık olduğundan emin olun ($ssid).';
  }

  @override
  String get telsizHotspotManualTitle => 'iPhone: Kişisel Erişim Noktası';

  @override
  String get telsizHotspotNetwork => 'Ağ';

  @override
  String get telsizHotspotPassword => 'Şifre';

  @override
  String get telsizHotspotPermission =>
      'Hotspot için \"Yakındaki cihazlar\" (eski sürümlerde konum) izni gerekli.';

  @override
  String get telsizHotspotScanBody =>
      'Telefon kamerasıyla okutunca Wi-Fi ağına bağlanırlar. Ya da ağ adı ve şifreyi elle girebilirler.';

  @override
  String get telsizHotspotScanTitle => 'Misafirler bu kodu okutsun';

  @override
  String get telsizHotspotStart => 'Hotspot\'u Aç';

  @override
  String get telsizHotspotStop => 'Hotspot\'u Kapat';

  @override
  String get telsizHotspotStoppedBySystem =>
      'Hotspot telefon tarafından kapatıldı.';

  @override
  String get telsizHotspotUnsupported =>
      'Bu cihaz uygulama içinden hotspot açmayı desteklemiyor. Hotspot modunu rehberin telefonu başlatmalıdır.';

  @override
  String telsizIsTalking(String name) {
    return '$name konuşuyor';
  }

  @override
  String get telsizKick => 'Çıkar';

  @override
  String get telsizListen => 'Dinle';

  @override
  String get telsizListenerHint =>
      'Kulaklık takmanız önerilir. Ekran kapalıyken de dinlemeye devam edebilirsiniz.';

  @override
  String get telsizListeners => 'Dinleyici';

  @override
  String get telsizListening => 'Dinleniyor';

  @override
  String get telsizLiveBadge => 'CANLI';

  @override
  String get telsizLiveNow => 'Canlı yayında';

  @override
  String telsizLocalAddress(String ip) {
    return 'Yayın adresi: $ip';
  }

  @override
  String get telsizLocalBadQr => 'Bu bir telsiz Wi-Fi kodu değil.';

  @override
  String get telsizLocalBusyCloud => 'Önce internetli yayını bitirin.';

  @override
  String get telsizLocalConnectFailed =>
      'Rehbere bağlanılamadı. Tekrar deneyin.';

  @override
  String get telsizLocalGuestHint =>
      'İnternet yoksa rehberin gösterdiği QR kodu okutun. Rehberin Wi-Fi\'ına bağlıysanız yayın kendiliğinden açılır.';

  @override
  String get telsizLocalGuestTitle => 'İnternetsiz yayın';

  @override
  String telsizLocalJoinFailed(String ssid) {
    return '\"$ssid\" ağına bağlanılamadı.';
  }

  @override
  String telsizLocalJoinManualBody(String ssid, String password) {
    return 'Telefonun Wi-Fi ayarlarından şu ağa bağlanın, sonra bu ekrana dönün; yayın kendiliğinden açılır.\n\nAğ: $ssid\nŞifre: $password';
  }

  @override
  String get telsizLocalJoinManualTitle => 'Wi-Fi\'a bağlanın';

  @override
  String get telsizLocalKicked => 'Rehber sizi yayından çıkardı.';

  @override
  String get telsizLocalListen => 'Wi-Fi\'da Rehberi Ara';

  @override
  String get telsizLocalLost =>
      'Rehberle bağlantı koptu. Wi-Fi menzilinde olduğunuzdan emin olun.';

  @override
  String get telsizLocalNoPeers =>
      'Henüz bağlanan yok. Misafirler QR kodu okutsun.';

  @override
  String get telsizLocalNotFound =>
      'Rehberin yayını bulunamadı. Rehberin Wi-Fi ağına bağlı olduğunuzdan ve yayının açık olduğundan emin olun.';

  @override
  String get telsizLocalNotifGuide =>
      'Hotspot yayını sürüyor. Misafirler Wi-Fi ile dinliyor.';

  @override
  String get telsizLocalPeers => 'Bağlı misafirler';

  @override
  String get telsizLocalScanHint =>
      'Rehberin telefonundaki Wi-Fi QR kodunu çerçevenin içine getirin.';

  @override
  String get telsizLocalScanQr => 'Rehberin QR Kodunu Okut';

  @override
  String get telsizLocalSearching => 'Rehber aranıyor…';

  @override
  String get telsizLoginRequired => 'Telsiz için giriş yapmalısınız.';

  @override
  String get telsizMicLevel => 'Mikrofon seviyesi';

  @override
  String get telsizMicOpenTalk => 'Mikrofonunuz açık, konuşun';

  @override
  String get telsizMicPermanentlyDenied =>
      'Mikrofon izni kapalı. Ayarlardan mikrofon iznini açın.';

  @override
  String get telsizMicRequired => 'Yayın için mikrofon izni gerekli.';

  @override
  String get telsizModeHotspot => 'Hotspot (internetsiz)';

  @override
  String get telsizModeInternet => 'İnternetli';

  @override
  String get telsizMute => 'Sesi Kapat';

  @override
  String get telsizNoAgency => 'Acente bilgisi bulunamadı.';

  @override
  String get telsizNoAgencyHint =>
      'Telsiz, acentenize bağlı hesaplarda kullanılabilir.';

  @override
  String get telsizNoInternet =>
      'İnternet bağlantısı yok veya sunucuya ulaşılamıyor.';

  @override
  String get telsizNoPermission => 'Telsiz için yetkiniz yok.';

  @override
  String get telsizNoTalkRequests => 'Şu an söz isteyen yok.';

  @override
  String get telsizNotConfiguredBody =>
      'Canlı ses sunucusu bilgileri henüz girilmedi. Lütfen teknik destek ile iletişime geçin.';

  @override
  String get telsizNotConfiguredError => 'Telsiz yapılandırılmadı.';

  @override
  String get telsizNotConfiguredTitle => 'Telsiz yapılandırılmadı';

  @override
  String get telsizNotConnected => 'Bağlı değil';

  @override
  String get telsizNotifBroadcastText =>
      'Misafirleriniz sizi dinliyor. Bitirmek için uygulamaya dönün.';

  @override
  String get telsizNotifBroadcastTitle => 'Telsiz yayında – Rehber';

  @override
  String get telsizNotifGuestsListening => 'Misafirleriniz sizi dinliyor.';

  @override
  String telsizNotifListeningText(String name) {
    return '$name yayını. Kapatmak için uygulamaya dönün.';
  }

  @override
  String get telsizNotifListeningTitle => 'Telsiz dinleniyor';

  @override
  String get telsizNotifMicOff => 'Mikrofon kapalı.';

  @override
  String get telsizOffAir => 'Yayında değilsiniz';

  @override
  String get telsizOnAir => 'Yayındasınız';

  @override
  String get telsizOnAirMuted => 'Yayında – mikrofon kapalı';

  @override
  String get telsizOpenSettings => 'Ayarlar';

  @override
  String get telsizReconnecting => 'Bağlantı yeniden kuruluyor…';

  @override
  String get telsizReject => 'Reddet';

  @override
  String get telsizReleaseTalk => 'Sözü Bırak';

  @override
  String get telsizRequestTalk => 'Söz İste';

  @override
  String get telsizRevoke => 'Sözü Al';

  @override
  String telsizServerDenied(int code) {
    return 'Telsiz sunucusundan izin alınamadı ($code).';
  }

  @override
  String get telsizSpeakerLabel => 'Söz verilen';

  @override
  String get telsizSpeakerSilent => 'Mikrofonu kapalı';

  @override
  String get telsizSpeakerTalking => 'Konuşuyor';

  @override
  String get telsizStartBroadcast => 'Yayını Başlat';

  @override
  String get telsizStatusError => 'Yayın bilgisi alınamadı.';

  @override
  String get telsizStatusSaveDenied => 'Yayın durumu kaydedilemedi: yetki yok.';

  @override
  String get telsizStop => 'Durdur';

  @override
  String get telsizTalkGranted =>
      'Rehber size söz verdi. Mikrofonunuz açık, konuşabilirsiniz.';

  @override
  String get telsizTalkGuideHint =>
      'Misafirler \"Söz İste\" ile izin ister. İzin verdiğiniz misafirin mikrofonu kendiliğinden açılır; \"Sözü Al\" diyene kadar konuşur. Aynı anda tek misafire söz verilir.';

  @override
  String get telsizTalkRequestFailed => 'Söz isteği gönderilemedi.';

  @override
  String get telsizTalkRequests => 'Söz İstekleri';

  @override
  String get telsizTalkRevoked => 'Söz hakkınız sona erdi.';

  @override
  String get telsizTalkingNow => 'Konuşuyorsunuz…';

  @override
  String get telsizTitle => 'Telsiz';

  @override
  String get telsizToAllAgency => 'Tüm acenteye yayın';

  @override
  String get telsizToYourTrip => 'Seferinize yayın';

  @override
  String get telsizTrip => 'Sefer';

  @override
  String get telsizUnmute => 'Sesi Aç';

  @override
  String get telsizVolumeKeysHint =>
      'Telefonunuzun ses tuşlarını da kullanabilirsiniz.';

  @override
  String get telsizWaitingApproval => 'Rehberin onayı bekleniyor…';

  @override
  String get telsizWaitingGuide => 'Bağlandı, rehberin sesi bekleniyor…';

  @override
  String get tercumanAutoNote =>
      'Otomatik çeviri, telefonunuzda yapılır (Google ML Kit); metniniz hiçbir yere gönderilmez. Sağlık, dini ve resmî konularda hazır cümleleri tercih edin.';

  @override
  String get tercumanCardSubtitle => 'Türkçe ↔ Arapça, internet olmadan';

  @override
  String get tercumanCopied => 'Çeviri kopyalandı';

  @override
  String get tercumanCopy => 'Kopyala';

  @override
  String get tercumanDownload => 'İndir';

  @override
  String get tercumanDownloadFailed =>
      'Paket indirilemedi. İnternet bağlantınızı kontrol edin.';

  @override
  String get tercumanFailed =>
      'Çeviri yapılamadı. Hazır cümleleri kullanabilirsiniz.';

  @override
  String get tercumanFullscreen => 'Büyük göster';

  @override
  String get tercumanGenderBadge => 'Cinsiyete göre değişir';

  @override
  String get tercumanGenderFemale => 'Kadın';

  @override
  String get tercumanGenderFreeNote =>
      'Serbest çeviride Türkçede cinsiyet ayrımı olmadığı için Arapça sonuç çoğunlukla eril kalıpla çıkar. Kadın kalıbı gereken yerlerde aşağıdaki hazır cümleleri kullanın.';

  @override
  String get tercumanGenderMale => 'Erkek';

  @override
  String get tercumanGenderMe => 'Ben';

  @override
  String get tercumanGenderOther => 'Karşımdaki';

  @override
  String get tercumanGenderSub =>
      'Arapçada cümle, konuşanın ve konuştuğunuz kişinin cinsiyetine göre değişir. Hazır cümleler seçiminize göre müzekker (eril) ya da müennes (dişil) kalıpla gösterilir.';

  @override
  String get tercumanGenderTitle => 'Arapça hitap şekli';

  @override
  String get tercumanGoogleCredit => 'Google ile çevrildi (cihaz içi)';

  @override
  String get tercumanHint => 'Çevrilecek metni yazın ya da mikrofona konuşun';

  @override
  String get tercumanLangAr => 'Arapça';

  @override
  String get tercumanLangEn => 'İngilizce';

  @override
  String get tercumanLangTr => 'Türkçe';

  @override
  String get tercumanNoInternet =>
      'Çeviri için önce çeviri paketini indirin ya da hazır cümleleri kullanın.';

  @override
  String get tercumanNoSpeech =>
      'Bu dilde konuşma tanıma için internet bağlantısı gerekiyor.';

  @override
  String tercumanPackNeeded(String a, String b) {
    return 'Çeviri için $a ve $b paketlerini bir kez indirin (dil başına ~30 MB). Sonra internetsiz çalışır.';
  }

  @override
  String get tercumanPhraseSearch => 'Hazır cümlelerde ara';

  @override
  String get tercumanPhrases => 'Hazır cümleler';

  @override
  String get tercumanPhrasesDraft =>
      'Hazır cümleler Arapça editör onayını bekliyor. Dokununca büyük yazıyla gösterilir.';

  @override
  String get tercumanResultHint => 'Çeviri burada görünecek';

  @override
  String get tercumanSpeak => 'Konuşarak yaz';

  @override
  String get tercumanTitle => 'İnternetsiz Tercüman';

  @override
  String get vakitCardChoose => 'Konum seç';

  @override
  String get vakitCardEmptyBody =>
      'Türkiye\'deki il ve ilçenizi seçin, ezan vakitleri burada görünsün.';

  @override
  String get vakitCardEmptyTitle => 'Şehrinizin vakitleri';

  @override
  String get vakitChange => 'Konumu değiştir';

  @override
  String get vakitDate => 'Tarih';

  @override
  String get vakitDistrictNote =>
      'Diyanet, merkez ilçeleri il adıyla tek vakitte birleştirir. İlçeniz listede yoksa il adını seçin.';

  @override
  String vakitDistrictsOf(String il) {
    return '$il İlçeleri';
  }

  @override
  String get vakitErrAbroad =>
      'Türkiye dışındasınız; listeden bir il seçebilirsiniz.';

  @override
  String get vakitErrNoFix => 'Konum alınamadı. Açık alanda tekrar deneyin.';

  @override
  String get vakitErrNotFound =>
      'Bulunduğunuz il/ilçe eşleştirilemedi, lütfen listeden seçin.';

  @override
  String get vakitErrPermission => 'Konum izni verilmedi.';

  @override
  String get vakitErrServiceOff => 'Konum servisi kapalı. Açıp tekrar deneyin.';

  @override
  String get vakitFinding => 'Konum aranıyor…';

  @override
  String get vakitLoadError =>
      'Vakitler yüklenemedi. İnternet bağlantınızı kontrol edin.';

  @override
  String get vakitRetry => 'Yenile';

  @override
  String vakitSaved(String yer) {
    return '$yer için vakitler ayarlandı';
  }

  @override
  String get vakitSearchDistrict => 'İlçe ara';

  @override
  String get vakitSearchProvince => 'İl ara';

  @override
  String get vakitSelectTitle => 'Konum Seç';

  @override
  String get vakitShortcutSub => 'İl ve ilçenize göre';

  @override
  String get vakitSource => 'Kaynak: Diyanet İşleri Başkanlığı';

  @override
  String get vakitTitle => 'Namaz Vakitleri';

  @override
  String get vakitUseMyLocation => 'Konumumu kullan';

  @override
  String get vakitUseMyLocationSub => 'GPS ile il ve ilçenizi otomatik bulur';

  @override
  String get weatherClear => 'Açık';

  @override
  String get weatherCloudy => 'Bulutlu';

  @override
  String get weatherColdTip =>
      'Geceler serin geçiyor: yanınıza ince bir hırka ya da şal alın.';

  @override
  String get weatherDrizzle => 'Çisenti';

  @override
  String weatherFeels(String temp) {
    return 'Hissedilen $temp°';
  }

  @override
  String get weatherFog => 'Sisli';

  @override
  String get weatherForecast => '5 günlük tahmin';

  @override
  String get weatherHeatTip =>
      'Çok sıcak: bol su için, şemsiye ve açık renkli kıyafet kullanın, öğle saatlerinde gölgede kalın.';

  @override
  String weatherHumidity(String value) {
    return 'Nem %$value';
  }

  @override
  String get weatherPartlyCloudy => 'Parçalı bulutlu';

  @override
  String get weatherRain => 'Yağmurlu';

  @override
  String get weatherSnow => 'Karlı';

  @override
  String get weatherSource => 'Veri: MET Norway';

  @override
  String get weatherThunder => 'Gök gürültülü fırtına';

  @override
  String get weatherTitle => 'Hava Durumu';

  @override
  String get weatherToday => 'Bugün';

  @override
  String get weatherUnavailable => 'Hava durumu şu an alınamadı.';

  @override
  String weatherUpdated(String time) {
    return 'Son güncelleme $time';
  }

  @override
  String weatherUv(String value) {
    return 'UV $value';
  }

  @override
  String get weatherUvTip =>
      'UV çok yüksek: güneş kremi ve şemsiye kullanın, şapka takın.';

  @override
  String weatherWind(String value) {
    return 'Rüzgâr $value km/sa';
  }

  @override
  String get yasalAcikRiza => 'Açık Rıza Metni';

  @override
  String get yasalGizlilik => 'Gizlilik Politikası';

  @override
  String get yasalKosullar => 'Kullanım Koşulları';

  @override
  String get yasalKvkk => 'KVKK Aydınlatma Metni';

  @override
  String get yasalOpenError =>
      'Sayfa açılamadı. İnternet bağlantınızı kontrol edin.';

  @override
  String get yasalSubtitle => 'KVKK, gizlilik, açık rıza, kullanım koşulları';

  @override
  String get yasalTitle => 'Gizlilik ve yasal metinler';
}
