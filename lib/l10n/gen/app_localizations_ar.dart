// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get acilKartAllergy => 'الحساسية';

  @override
  String get acilKartBlood => 'فصيلة الدم';

  @override
  String get acilKartCardSubtitle =>
      'فصيلة الدم والحساسية وجهة الاتصال — بعناوين عربية';

  @override
  String get acilKartContact => 'جهة الاتصال للطوارئ';

  @override
  String get acilKartContactPhone => 'هاتف جهة الاتصال';

  @override
  String get acilKartEdit => 'تعديل';

  @override
  String get acilKartGuidePhone => 'هاتف المرشد';

  @override
  String get acilKartHealth => 'الأمراض والأدوية';

  @override
  String get acilKartName => 'الاسم الكامل';

  @override
  String get acilKartPrivacy =>
      'تُحفظ هذه المعلومات على هاتفك فقط ولا تُرسل إلى أي مكان. في الطوارئ اعرض البطاقة على المسعفين أو الشرطة.';

  @override
  String get acilKartTitle => 'بطاقة الطوارئ';

  @override
  String get adimCalories => 'السعرات';

  @override
  String get adimDailyAvg => 'المتوسط اليومي';

  @override
  String get adimDistance => 'المسافة';

  @override
  String get adimDuration => 'المدة';

  @override
  String adimGoalOf(String goal) {
    return 'الهدف: $goal';
  }

  @override
  String get adimGoalTitle => 'الهدف اليومي';

  @override
  String adimHourMin(int h, int m) {
    return '$h س $m د';
  }

  @override
  String get adimLast7 => 'آخر 7 أيام';

  @override
  String adimMin(int m) {
    return '$m د';
  }

  @override
  String get adimNoPermission => 'يلزم إذن \"النشاط البدني\" لحساب خطواتك.';

  @override
  String get adimNoSensor => 'لم يُعثر على مستشعر خطوات في هذا الهاتف.';

  @override
  String get adimNote =>
      'تُحسب الخطوات بمستشعر الهاتف، وتُقدَّر المسافة والسعرات بمتوسط طول الخطوة. تبقى البيانات على هاتفك فقط.';

  @override
  String get adimOpenSettings => 'السماح';

  @override
  String adimSteps(String count) {
    return '$count خطوة';
  }

  @override
  String get adimStepsWord => 'خطوة';

  @override
  String get adminActive => 'نشط';

  @override
  String get adminAdd => 'إضافة';

  @override
  String get adminAddress => 'العنوان';

  @override
  String get adminAgencies => 'الوكالات';

  @override
  String get adminAgencyActive => 'الوكالات النشطة';

  @override
  String get adminAgencyAddTitle => 'إضافة وكالة جديدة';

  @override
  String get adminAgencyCreateFailed => 'تعذّر إنشاء الوكالة';

  @override
  String get adminAgencyCreated => 'تم إنشاء الوكالة';

  @override
  String get adminAgencyDelete => 'حذف الوكالة';

  @override
  String adminAgencyDeleteConfirm(String name) {
    return 'هل أنت متأكد أنك تريد حذف الوكالة \"$name\"؟\n\nلا يمكن التراجع عن هذا الإجراء وقد تتأثر البيانات المرتبطة بالوكالة.';
  }

  @override
  String get adminAgencyDeleteFailed => 'تعذّر حذف الوكالة';

  @override
  String get adminAgencyDeleted => 'تم حذف الوكالة';

  @override
  String get adminAgencyDetail => 'تفاصيل الوكالة';

  @override
  String get adminAgencyEdit => 'تعديل الوكالة';

  @override
  String get adminAgencyEmpty => 'لم تتم إضافة أي وكالة بعد';

  @override
  String adminAgencyLabel(String name) {
    return 'الوكالة: $name';
  }

  @override
  String get adminAgencyLoadFailed => 'تعذّر تحميل الوكالات';

  @override
  String get adminAgencyNameMissing => 'اسم الوكالة مطلوب';

  @override
  String get adminAgencyNameRequired => 'اسم الوكالة *';

  @override
  String get adminAgencyNew => 'وكالة جديدة';

  @override
  String get adminAgencyNotFound => 'لم يتم العثور على الوكالة';

  @override
  String get adminAgencyRequired => 'الوكالة *';

  @override
  String adminAgencySummary(int users, int trips, int hotels, int currencies) {
    return '$users أشخاص • $trips رحلات • $hotels فنادق • $currencies عملات';
  }

  @override
  String get adminAgencyTotal => 'إجمالي الوكالات';

  @override
  String get adminAgencyUpdateFailed => 'تعذّر تحديث الوكالة';

  @override
  String get adminAgencyUpdated => 'تم تحديث الوكالة';

  @override
  String get adminAllTrips => 'جميع الرحلات';

  @override
  String adminAnalyticsAssignedGuests(int assigned, int total) {
    return '$assigned / $total من الضيوف معيّنون لرحلة';
  }

  @override
  String get adminAnalyticsAssignment => 'حالة التعيين';

  @override
  String get adminAnalyticsGender => 'توزيع الضيوف حسب الجنس';

  @override
  String get adminAnalyticsOverview => 'نظرة عامة';

  @override
  String get adminAreYouSure => 'هل أنت متأكد؟';

  @override
  String get adminAssignFailed => 'تعذّر حفظ التعيين';

  @override
  String adminAssignGenderMismatch(String gender) {
    return 'هذه الغرفة مخصصة لـ$gender! الجنس غير متوافق.';
  }

  @override
  String adminAssignHotel(String city) {
    return 'فندق $city';
  }

  @override
  String adminAssignRoom(String city) {
    return 'غرفة $city';
  }

  @override
  String get adminAssignRoomFull => 'الغرفة ممتلئة! اختر غرفة أخرى.';

  @override
  String get adminAssignRoomRequired => 'يجب اختيار غرفة عند اختيار فندق.';

  @override
  String adminAssignTitle(String city) {
    return 'التعيين في $city';
  }

  @override
  String adminAssignTrip(String city) {
    return 'رحلة $city';
  }

  @override
  String get adminAssignUpdated => 'تم تحديث التعيين';

  @override
  String get adminBirthDate => 'تاريخ الميلاد';

  @override
  String get adminCapacityInvalid => 'أدخل سعة صالحة';

  @override
  String get adminCapacityRequired => 'السعة *';

  @override
  String get adminCityJeddah => 'جدة';

  @override
  String get adminCityOther => 'أخرى';

  @override
  String get adminCurrencyAdd => 'إضافة عملة';

  @override
  String get adminCurrencyAddFailed => 'تعذّرت إضافة العملة';

  @override
  String get adminCurrencyAddTitle => 'إضافة عملة جديدة';

  @override
  String get adminCurrencyAdded => 'تمت إضافة العملة';

  @override
  String get adminCurrencyDelete => 'حذف العملة';

  @override
  String adminCurrencyDeleteConfirm(String name) {
    return 'هل أنت متأكد أنك تريد حذف $name؟';
  }

  @override
  String get adminCurrencyDeleteFailed => 'تعذّر حذف العملة';

  @override
  String get adminCurrencyDeleted => 'تم حذف العملة';

  @override
  String get adminCurrencyEdit => 'تعديل العملة';

  @override
  String get adminCurrencyEmpty => 'لم تتم إضافة أي عملة بعد.';

  @override
  String get adminCurrencyFlag => 'العلم';

  @override
  String get adminCurrencyLoadFailed => 'تعذّر تحميل أسعار الصرف';

  @override
  String get adminCurrencyName => 'الرمز (USD، EUR...)';

  @override
  String get adminCurrencyQuickAdd => 'إضافة سريعة';

  @override
  String get adminCurrencyTab => 'العملات';

  @override
  String get adminCurrencyUpdateFailed => 'تعذّر تحديث العملة';

  @override
  String get adminCurrencyUpdated => 'تم تحديث العملة';

  @override
  String get adminCurrencyValue => 'القيمة (₺)';

  @override
  String get adminCurrencyValueInvalid => 'أدخل قيمة صالحة';

  @override
  String get adminDataLoadFailed => 'حدث خطأ أثناء تحميل البيانات';

  @override
  String get adminDateHint => 'يوم/شهر/سنة';

  @override
  String get adminDateInvalid => 'أدخل تاريخًا صالحًا (يوم/شهر/سنة)';

  @override
  String get adminDescription => 'الوصف';

  @override
  String get adminDetail => 'التفاصيل';

  @override
  String get adminDurationMin => 'المدة (دقيقة)';

  @override
  String get adminEmail => 'البريد الإلكتروني';

  @override
  String get adminEndDate => 'النهاية';

  @override
  String get adminEsnafAccountActive => 'حساب التاجر مفعل';

  @override
  String get adminEsnafAccountNone =>
      'لا يوجد حساب تاجر لهذا المتجر. بعد فتح الحساب يدخل التاجر بالرمز والرقم السري، ويسجل البيع المخفض بمسح رمز QR الخاص بالضيف.';

  @override
  String get adminEsnafAccountSection => 'حساب التاجر';

  @override
  String adminEsnafAlertBigTx(String guest, String shop, String amount) {
    return '$guest – $shop: $amount في عملية واحدة';
  }

  @override
  String adminEsnafAlertManyTx(
    String guest,
    String shop,
    String date,
    int count,
  ) {
    return '$guest – $shop: $count عمليات بتاريخ $date';
  }

  @override
  String adminEsnafAlertQuickCancel(String guest, String shop, String amount) {
    return '$guest – $shop: أُلغيت عملية بقيمة $amount خلال 24 ساعة';
  }

  @override
  String get adminEsnafAlerts => 'تنبيهات';

  @override
  String get adminEsnafBadgeNo => 'لا يوجد حساب تاجر';

  @override
  String get adminEsnafBadgeYes => 'حساب تاجر مفعل';

  @override
  String get adminEsnafByShop => 'حسب المتجر';

  @override
  String get adminEsnafCancelDone => 'تم إلغاء العملية';

  @override
  String get adminEsnafCancelReason => 'سبب الإلغاء';

  @override
  String adminEsnafCancelReasonLabel(String reason) {
    return 'السبب: $reason';
  }

  @override
  String get adminEsnafCancelReasonRequired => 'أدخل السبب';

  @override
  String get adminEsnafCancelTx => 'إلغاء العملية';

  @override
  String get adminEsnafCancelled => 'ملغاة';

  @override
  String get adminEsnafClose => 'إغلاق الحساب';

  @override
  String adminEsnafCloseConfirm(String name) {
    return 'هل تريد إغلاق حساب التاجر لـ $name؟ لن يتمكن التاجر من الدخول بعد ذلك.';
  }

  @override
  String get adminEsnafClosed => 'تم إغلاق حساب التاجر';

  @override
  String get adminEsnafCode => 'الرمز';

  @override
  String get adminEsnafCodeExists =>
      'هذا الرمز مستخدم في حساب آخر. حاول مرة أخرى.';

  @override
  String adminEsnafCodeLabel(String code) {
    return 'رمز التاجر: $code';
  }

  @override
  String get adminEsnafCommission => 'نسبة العمولة (%)';

  @override
  String get adminEsnafCommissionHint => 'من 0 إلى 30، الفارغ = 0';

  @override
  String get adminEsnafCommissionRange => 'يجب أن تكون العمولة بين 0 و30';

  @override
  String adminEsnafCommissionShort(int percent) {
    return 'عمولة $percent%';
  }

  @override
  String get adminEsnafContinue => 'متابعة';

  @override
  String get adminEsnafCopied => 'تم النسخ';

  @override
  String get adminEsnafCopy => 'نسخ';

  @override
  String get adminEsnafCreate => 'إنشاء حساب تاجر';

  @override
  String get adminEsnafCreated => 'تم إنشاء حساب التاجر';

  @override
  String get adminEsnafCredsTitle => 'بيانات دخول التاجر';

  @override
  String get adminEsnafCredsWarning =>
      'أرسل هذه البيانات إلى التاجر. لن يظهر الرقم السري مرة أخرى.';

  @override
  String get adminEsnafDailyChart => 'صافي المبيعات اليومية (ريال)';

  @override
  String get adminEsnafDone => 'تم';

  @override
  String get adminEsnafEmpty =>
      'لا توجد مشتريات من المتاجر المتعاقدة في هذه الفترة.';

  @override
  String adminEsnafFailed(String error) {
    return 'فشلت العملية: $error';
  }

  @override
  String get adminEsnafLoadFailed => 'تعذر تحميل التقرير. اسحب للأسفل للتحديث.';

  @override
  String adminEsnafLoyaltyInfo(int points, String sar) {
    return 'نقاط الولاء: 1 ريال = $points نقطة، 100 نقطة = $sar ريال';
  }

  @override
  String get adminEsnafMenu => 'تقارير التجار';

  @override
  String get adminEsnafMenuSub => 'مبيعات المتاجر المتعاقدة والعمولة';

  @override
  String get adminEsnafMethodCard => 'بطاقة';

  @override
  String get adminEsnafMethodCash => 'نقداً';

  @override
  String get adminEsnafMethodChart => 'توزيع طرق الدفع';

  @override
  String get adminEsnafMethodPoints => 'نقاط';

  @override
  String get adminEsnafNoAgencyHint =>
      'اختر وكالة لإدارتها من لوحة المشرف العام لعرض التقرير.';

  @override
  String get adminEsnafNoAlerts => 'لا توجد عمليات مشبوهة.';

  @override
  String get adminEsnafPeriod30 => 'آخر 30 يوماً';

  @override
  String get adminEsnafPeriodCustom => 'فترة مخصصة';

  @override
  String get adminEsnafPeriodLastMonth => 'الشهر الماضي';

  @override
  String get adminEsnafPeriodThisMonth => 'هذا الشهر';

  @override
  String get adminEsnafPin => 'الرقم السري';

  @override
  String get adminEsnafPinField => 'رقم سري من 6 أرقام';

  @override
  String get adminEsnafPinInvalid => 'يجب أن يتكون الرقم السري من 6 أرقام';

  @override
  String get adminEsnafPinManual => 'سأدخل الرقم السري بنفسي';

  @override
  String get adminEsnafPinRandom => 'إنشاء رقم سري عشوائي';

  @override
  String adminEsnafRange(String from, String to) {
    return '$from – $to';
  }

  @override
  String get adminEsnafResetConfirm =>
      'سيتم إنشاء رمز ورقم سري جديدين، ولن يعمل الرمز والرقم السري القديمان بعد ذلك. هل تريد المتابعة؟';

  @override
  String get adminEsnafResetPin => 'إعادة تعيين الرقم السري';

  @override
  String get adminEsnafSaveFirst => 'احفظ المتجر أولاً لفتح حساب تاجر.';

  @override
  String get adminEsnafShare => 'مشاركة كشف العمولة';

  @override
  String get adminEsnafShareByShop => 'حسب المتجر:';

  @override
  String get adminEsnafShareCopied => 'تم نسخ كشف العمولة';

  @override
  String get adminEsnafShareHeader => 'كشف عمولة التجار';

  @override
  String adminEsnafShareMessage(String shop, String code, String pin) {
    return 'السلام عليكم\nتم إنشاء حساب التاجر لمتجر $shop في تطبيق Rıhven.\n1) ثبّت تطبيق Rıhven على هاتفك.\n2) افتح التطبيق واختر «تاجر».\n3) الرمز: $code\n4) الرقم السري (PIN): $pin\nلا تشارك الرقم السري مع أحد.\n\nSelamün aleyküm\n$shop için Rıhven esnaf hesabınız açıldı.\n1) Rıhven uygulamasını telefonunuza yükleyin.\n2) Uygulamayı açıp giriş tipi olarak \"Esnaf\"ı seçin.\n3) Kod: $code\n4) PIN: $pin\nPIN\'inizi kimseyle paylaşmayın.';
  }

  @override
  String adminEsnafSharePeriod(String range) {
    return 'الفترة: $range';
  }

  @override
  String adminEsnafShareTotals(int count, String net, String commission) {
    return 'الإجمالي: $count عملية، الصافي $net، العمولة $commission';
  }

  @override
  String get adminEsnafShareWhatsapp => 'مشاركة عبر واتساب';

  @override
  String adminEsnafShopRow(
    int count,
    String net,
    int percent,
    String commission,
  ) {
    return '$count عملية · الصافي $net · $percent% ← $commission';
  }

  @override
  String adminEsnafShowAll(int count) {
    return 'عرض الكل ($count)';
  }

  @override
  String get adminEsnafSumCommission => 'العمولة المستحقة';

  @override
  String get adminEsnafSumCount => 'عدد المشتريات';

  @override
  String get adminEsnafSumDiscount => 'الخصم المقدم للضيوف';

  @override
  String get adminEsnafSumGross => 'إجمالي المبيعات';

  @override
  String get adminEsnafSumNet => 'صافي المبيعات';

  @override
  String get adminEsnafSumPointsEarned => 'النقاط الممنوحة';

  @override
  String get adminEsnafSumPointsSpent => 'النقاط المستخدمة';

  @override
  String get adminEsnafTransactions => 'العمليات';

  @override
  String get adminEsnafWhatsappFailed => 'تعذر فتح واتساب؛ تم نسخ البيانات';

  @override
  String get adminEventAdd => 'إضافة فعالية';

  @override
  String get adminEventAddFailed => 'تعذّرت إضافة الفعالية';

  @override
  String get adminEventAdded => 'تمت إضافة الفعالية';

  @override
  String get adminEventDelete => 'حذف الفعالية';

  @override
  String adminEventDeleteConfirm(String title) {
    return 'هل تريد حذف \"$title\"؟';
  }

  @override
  String get adminEventDeleteFailed => 'تعذّر حذف الفعالية';

  @override
  String get adminEventDeleted => 'تم حذف الفعالية';

  @override
  String get adminEventEdit => 'تعديل الفعالية';

  @override
  String get adminEventEmpty => 'لا توجد فعاليات في هذا اليوم';

  @override
  String get adminEventEmptySub => 'اختر يومًا آخر لعرض الفعاليات';

  @override
  String get adminEventLoadFailed => 'تعذّر تحميل الفعاليات';

  @override
  String get adminEventPast => 'انتهت';

  @override
  String get adminEventUpcoming => 'قادمة';

  @override
  String get adminEventUpdateFailed => 'تعذّر تحديث الفعالية';

  @override
  String get adminEventUpdated => 'تم تحديث الفعالية';

  @override
  String get adminFilterAll => 'الكل';

  @override
  String get adminGender => 'الجنس';

  @override
  String get adminGenderFemale => 'أنثى';

  @override
  String get adminGenderMale => 'ذكر';

  @override
  String get adminGenderMixed => 'مختلط';

  @override
  String get adminGenderRequired => 'الجنس *';

  @override
  String get adminGenderUnspecified => 'غير محدد';

  @override
  String get adminHotelAdd => 'إضافة فندق';

  @override
  String adminHotelCapacityShort(int count) {
    return 'السعة $count';
  }

  @override
  String get adminHotelCreateFailed => 'تعذّر إنشاء الفندق';

  @override
  String get adminHotelCreated => 'تم إنشاء الفندق';

  @override
  String get adminHotelDelete => 'حذف الفندق';

  @override
  String adminHotelDeleteConfirm(String name) {
    return 'هل أنت متأكد أنك تريد حذف الفندق \"$name\" وجميع غرفه؟ لا يمكن التراجع عن هذا الإجراء.';
  }

  @override
  String get adminHotelDeleteFailed => 'تعذّر حذف الفندق';

  @override
  String get adminHotelDeleted => 'تم حذف الفندق';

  @override
  String get adminHotelEdit => 'تعديل الفندق';

  @override
  String get adminHotelEmpty => 'لم تتم إضافة أي فندق بعد.';

  @override
  String get adminHotelNameRequired => 'اسم الفندق *';

  @override
  String get adminHotelUpdateFailed => 'تعذّر تحديث الفندق';

  @override
  String get adminHotelUpdated => 'تم تحديث الفندق';

  @override
  String get adminHotels => 'الفنادق';

  @override
  String get adminInactive => 'غير نشط';

  @override
  String get adminLiveMap => 'خريطة المواقع المباشرة';

  @override
  String get adminLiveMapSub => 'آخر موقع لجميع أفراد وكالتك';

  @override
  String get adminLogout => 'تسجيل الخروج';

  @override
  String get adminLogoutConfirm => 'هل أنت متأكد أنك تريد تسجيل الخروج؟';

  @override
  String get adminMakeActive => 'تفعيل';

  @override
  String get adminMakeInactive => 'إلغاء التفعيل';

  @override
  String get adminManage => 'إدارة';

  @override
  String get adminManagement => 'الإدارة';

  @override
  String get adminMapDirections => 'الاتجاهات في خرائط Google';

  @override
  String get adminMapEveryoneOnMap => 'الجميع على الخريطة';

  @override
  String adminMapLastUpdate(String time) {
    return 'آخر تحديث: $time';
  }

  @override
  String adminMapLatLng(String lat, String lng) {
    return 'خط العرض: $lat  خط الطول: $lng';
  }

  @override
  String get adminMapLoadFailed => 'تعذّر تحميل المواقع. قد لا تملك الصلاحية.';

  @override
  String get adminMapLoading => 'جارٍ تحميل الموقع...';

  @override
  String get adminMapLocation => 'الموقع';

  @override
  String get adminMapNoOneSharing => 'لا أحد يشارك موقعه بعد';

  @override
  String get adminMapNoSharedLocation => 'لا يوجد موقع مُشارك لهذا الشخص.';

  @override
  String get adminMapOpenFailed => 'تعذّر فتح الخريطة';

  @override
  String get adminMapPeopleList => 'قائمة الأشخاص';

  @override
  String get adminMapReadFailed => 'تعذّرت قراءة الموقع.';

  @override
  String get adminMapSelectAgencyHint =>
      'اختر وكالة أولًا لعرض المواقع.\nيمكنك فتح وكالة من صفحة الوكالات عبر زر \"إدارة\".';

  @override
  String get adminMapSelectPerson => 'اختر شخصًا';

  @override
  String get adminMapShowAll => 'عرض الجميع';

  @override
  String adminMapVisiblePeople(int count) {
    return 'الأشخاص الظاهرة مواقعهم ($count)';
  }

  @override
  String get adminMenuAnalytics => 'التحليلات';

  @override
  String get adminMenuAnalyticsSub => 'الإحصاءات والرسوم البيانية';

  @override
  String get adminMenuCalendar => 'التقويم';

  @override
  String get adminMenuCalendarSub => 'إدارة الفعاليات';

  @override
  String get adminMenuCurrency => 'أسعار الصرف';

  @override
  String get adminMenuCurrencySub => 'إدارة أسعار الصرف';

  @override
  String get adminMenuHome => 'الرئيسية';

  @override
  String get adminMenuHomeSub => 'العودة إلى لوحة الإدارة';

  @override
  String get adminMenuHotels => 'الفنادق والغرف';

  @override
  String get adminMenuHotelsSub => 'إدارة الفنادق والغرف';

  @override
  String get adminMenuLiveLocation => 'الموقع المباشر';

  @override
  String get adminMenuLiveLocationSub => 'عرض الضيوف على الخريطة';

  @override
  String get adminMenuNotify => 'إرسال إشعار';

  @override
  String get adminMenuNotifySub => 'إرسال إشعارات إلى المستخدمين';

  @override
  String get adminMenuPeople => 'الأشخاص';

  @override
  String get adminMenuPeopleSub => 'إدارة المستخدمين';

  @override
  String get adminMenuRadio => 'اللاسلكي';

  @override
  String get adminMenuRadioSub => 'بث صوتي مباشر للضيوف';

  @override
  String get adminMenuShops => 'المتاجر المتعاقدة';

  @override
  String get adminMenuShopsSub => 'إدارة المتاجر ذات الخصم';

  @override
  String get adminMenuTracking => 'تتبع الموقع';

  @override
  String get adminMenuTrackingSub => 'إدارة تتبع الموقع';

  @override
  String get adminMenuTrips => 'الرحلات';

  @override
  String get adminMenuTripsSub => 'إدارة الرحلات';

  @override
  String adminMinutes(int count) {
    return '$count د';
  }

  @override
  String get adminNext => 'التالي';

  @override
  String get adminNoAgencySelected => 'لم يتم اختيار وكالة.';

  @override
  String get adminNoDate => 'لا يوجد تاريخ';

  @override
  String get adminNoGuestsYet => 'لا يوجد ضيوف بعد.';

  @override
  String get adminNoResults => 'لا توجد نتائج.';

  @override
  String get adminNotAssigned => 'غير معيّن';

  @override
  String get adminNotSelected => 'غير محدد';

  @override
  String get adminNote => 'ملاحظة';

  @override
  String adminNoteValue(String note) {
    return 'ملاحظة: $note';
  }

  @override
  String get adminNotifyEmpty => 'لم يتم إرسال أي إشعار بعد.';

  @override
  String get adminNotifyHistoryLoadFailed => 'تعذّر تحميل سجل الإشعارات';

  @override
  String get adminNotifyMessage => 'الرسالة';

  @override
  String get adminNotifyNoAgencyHint =>
      'ابدأ بإدارة وكالة أولًا لإرسال الإشعارات.';

  @override
  String get adminNotifyRequired => 'العنوان والرسالة مطلوبان';

  @override
  String get adminNotifySendFailed => 'حدث خطأ أثناء إرسال الإشعار.';

  @override
  String get adminNotifySent => 'الإشعارات المرسلة';

  @override
  String get adminNotifySentOk => 'تم إرسال الإعلان';

  @override
  String get adminNotifyTarget => 'الجهة المستهدفة';

  @override
  String get adminNotifyTargetAll => 'كل الوكالة';

  @override
  String get adminNotifyTargetInvalid => 'يرجى اختيار جهة مستهدفة صالحة.';

  @override
  String get adminNotifyTitle => 'العنوان';

  @override
  String get adminPanelTitle => 'لوحة الإدارة';

  @override
  String adminPeopleRatio(int count, int capacity) {
    return '$count/$capacity أشخاص';
  }

  @override
  String adminPersonCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخص',
      many: '$count شخصًا',
      few: '$count أشخاص',
      two: 'شخصان',
      one: 'شخص واحد',
      zero: 'لا أحد',
    );
    return '$_temp0';
  }

  @override
  String get adminPhone => 'الهاتف';

  @override
  String get adminPickDate => 'اختر التاريخ';

  @override
  String get adminPickDay => 'اختر اليوم';

  @override
  String get adminPrevious => 'السابق';

  @override
  String get adminRemove => 'إزالة';

  @override
  String get adminRequired => 'مطلوب';

  @override
  String get adminRequiredField => 'حقل مطلوب';

  @override
  String get adminRoleGuest => 'ضيف';

  @override
  String get adminRoleManager => 'مشرف';

  @override
  String get adminRoleSuperAdmin => 'المشرف العام';

  @override
  String get adminRoomAdd => 'إضافة غرفة';

  @override
  String adminRoomCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count غرفة',
      many: '$count غرفة',
      few: '$count غرف',
      two: 'غرفتان',
      one: 'غرفة واحدة',
      zero: 'لا غرف',
    );
    return '$_temp0';
  }

  @override
  String get adminRoomCreateFailed => 'تعذّر إنشاء الغرفة';

  @override
  String get adminRoomCreated => 'تم إنشاء الغرفة';

  @override
  String get adminRoomDelete => 'حذف الغرفة';

  @override
  String adminRoomDeleteConfirm(String number) {
    return 'سيتم حذف الغرفة رقم $number. هل أنت متأكد؟';
  }

  @override
  String get adminRoomDeleteFailed => 'تعذّر حذف الغرفة';

  @override
  String get adminRoomDeleted => 'تم حذف الغرفة';

  @override
  String get adminRoomEdit => 'تعديل الغرفة';

  @override
  String get adminRoomEmpty => 'لم تتم إضافة غرف لهذا الفندق';

  @override
  String get adminRoomGenderMissing => 'اختر نوع الجنس';

  @override
  String get adminRoomNoOccupants => 'لا يوجد أحد في هذه الغرفة.';

  @override
  String adminRoomNumber(String number) {
    return 'غرفة $number';
  }

  @override
  String get adminRoomNumberMissing => 'أدخل رقم الغرفة';

  @override
  String get adminRoomNumberRequired => 'رقم الغرفة *';

  @override
  String adminRoomOccupancy(int count, int capacity) {
    return '$count/$capacity مشغولة';
  }

  @override
  String adminRoomOccupantsTitle(String number) {
    return 'غرفة $number - النزلاء';
  }

  @override
  String get adminRoomRemoveUser => 'إزالة من الغرفة';

  @override
  String adminRoomRemoveUserConfirm(String name) {
    return 'هل أنت متأكد أنك تريد إزالة $name من هذه الغرفة؟';
  }

  @override
  String get adminRoomUpdateFailed => 'تعذّر تحديث الغرفة';

  @override
  String get adminRoomUpdated => 'تم تحديث الغرفة';

  @override
  String get adminRoomUserRemoveFailed => 'تعذّرت إزالة المستخدم من الغرفة';

  @override
  String adminRoomUserRemoved(String name) {
    return 'تمت إزالة $name من الغرفة';
  }

  @override
  String get adminRooms => 'الغرف';

  @override
  String adminRoomsOfHotel(String name) {
    return '$name - الغرف';
  }

  @override
  String get adminSaving => 'جارٍ الحفظ...';

  @override
  String get adminSearchUser => 'ابحث عن مستخدم...';

  @override
  String get adminSend => 'إرسال';

  @override
  String get adminSending => 'جارٍ الإرسال...';

  @override
  String get adminStartDate => 'البداية';

  @override
  String get adminStatHotel => 'الفنادق';

  @override
  String get adminStatPeople => 'المسجلون';

  @override
  String get adminStatRoom => 'الغرف';

  @override
  String get adminStatTrip => 'الرحلات';

  @override
  String get adminTc => 'رقم الهوية التركية';

  @override
  String get adminTcUnspecified => 'رقم الهوية التركية غير محدد';

  @override
  String adminTcValue(String tc) {
    return 'الهوية: $tc';
  }

  @override
  String get adminTime => 'الوقت';

  @override
  String get adminTitleRequired => 'العنوان *';

  @override
  String get adminTrackingDescription =>
      'عند تفعيل تتبع الموقع، يمكن لضيوفك رؤية موقعك على الخريطة. هذه الميزة مفيدة عندما تعمل مرشدًا لهم.';

  @override
  String get adminTrip => 'الرحلة';

  @override
  String adminTripAssignedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخص معيّن',
      many: '$count شخصًا معيّنًا',
      few: '$count أشخاص معيّنون',
      two: 'شخصان معيّنان',
      one: 'شخص واحد معيّن',
      zero: 'لا أحد معيّن',
    );
    return '$_temp0';
  }

  @override
  String get adminTripCreate => 'إنشاء رحلة';

  @override
  String get adminTripCreateFailed => 'تعذّر إنشاء الرحلة';

  @override
  String get adminTripCreated => 'تم إنشاء الرحلة';

  @override
  String get adminTripDelete => 'حذف الرحلة';

  @override
  String adminTripDeleteConfirm(String name) {
    return 'هل أنت متأكد أنك تريد حذف الرحلة \"$name\"؟ لا يمكن التراجع عن هذا الإجراء.';
  }

  @override
  String get adminTripDeleteFailed => 'تعذّر حذف الرحلة';

  @override
  String get adminTripDeleted => 'تم حذف الرحلة';

  @override
  String get adminTripEdit => 'تعديل الرحلة';

  @override
  String get adminTripEmpty => 'لم يتم إنشاء أي رحلة بعد.';

  @override
  String get adminTripEmptySub => 'أنشئ الرحلات وعدّلها واعرضها.';

  @override
  String get adminTripEndBeforeStart =>
      'لا يمكن أن يكون تاريخ النهاية قبل تاريخ البداية';

  @override
  String adminTripManagerLabel(String names) {
    return 'المدير: $names';
  }

  @override
  String adminTripManagersSelected(int count) {
    return 'مديرو الرحلة ($count محدد)';
  }

  @override
  String get adminTripNameRequired => 'اسم الرحلة *';

  @override
  String get adminTripNoLocation => 'لم يُحدد المكان';

  @override
  String get adminTripNoManagers => 'لم يتم العثور على مستخدمين بدور المدير.';

  @override
  String get adminTripUpdateFailed => 'تعذّر تحديث الرحلة';

  @override
  String get adminTripUpdated => 'تم تحديث الرحلة';

  @override
  String get adminUnknown => 'غير معروف';

  @override
  String get adminUnnamed => 'بدون اسم';

  @override
  String get adminUnnamedGuest => 'ضيف بدون اسم';

  @override
  String get adminUpdate => 'تحديث';

  @override
  String get adminUpdating => 'جارٍ التحديث...';

  @override
  String adminUserAccountCreateFailed(String code) {
    return 'تعذّر إنشاء الحساب ($code)';
  }

  @override
  String get adminUserAdd => 'إضافة شخص';

  @override
  String get adminUserAgencyRequired => 'اختيار الوكالة إلزامي';

  @override
  String get adminUserCreate => 'إنشاء شخص';

  @override
  String get adminUserCreateFailed => 'تعذّر إنشاء الشخص';

  @override
  String get adminUserCreateOffline =>
      'لا يوجد اتصال بالإنترنت. تعذّر إنشاء الشخص.';

  @override
  String get adminUserCreated => 'تم إنشاء الشخص';

  @override
  String get adminUserDelete => 'حذف الشخص';

  @override
  String adminUserDeleteConfirm(String name) {
    return 'هل أنت متأكد أنك تريد حذف \"$name\"؟ لا يمكن التراجع عن هذا الإجراء.';
  }

  @override
  String get adminUserDeleteFailed => 'تعذّر حذف الشخص';

  @override
  String get adminUserDeleted => 'تم حذف الشخص';

  @override
  String get adminUserDetail => 'تفاصيل الشخص';

  @override
  String get adminUserEdit => 'تعديل الشخص';

  @override
  String get adminUserEmpty => 'لا يوجد مستخدمون بعد.';

  @override
  String get adminUserNameMissing => 'الاسم الكامل مطلوب';

  @override
  String get adminUserNameRequired => 'الاسم الكامل *';

  @override
  String get adminUserNotFound => 'لم يتم العثور على الشخص.';

  @override
  String get adminUserRoleWriteFailed =>
      'تم الحفظ، لكن تعذر كتابة إذن الموقع. افتح الشخص واحفظ مرة أخرى.';

  @override
  String get adminUserSearchHint => 'ابحث بالاسم أو رقم الهوية';

  @override
  String get adminUserTcExists => 'يوجد حساب مسجل بهذا الرقم بالفعل.';

  @override
  String get adminUserTcLength => 'يجب أن يتكون رقم الهوية من 11 رقمًا';

  @override
  String get adminUserTcLocked => 'لا يمكن تغيير رقم الهوية';

  @override
  String get adminUserTcMissing => 'رقم الهوية مطلوب';

  @override
  String get adminUserTcRequired => 'رقم الهوية التركية *';

  @override
  String get adminUserType => 'نوع المستخدم';

  @override
  String get adminUserUpdateFailed => 'تعذّر حفظ بيانات المستخدم';

  @override
  String get adminUserUpdated => 'تم تحديث بيانات المستخدم';

  @override
  String get adminWelcome => 'أهلًا بك';

  @override
  String adminWelcomeName(String name) {
    return 'أهلًا بك، $name';
  }

  @override
  String get aileAgencyShareNote =>
      'تتم إدارة مشاركة الموقع من الملف الشخصي > تتبع الموقع. يمكنك إنشاء روابط لعائلتك أدناه.';

  @override
  String get aileApproxSub =>
      'يعرض منطقة بحجم 1 كم تقريبًا بدلًا من النقطة الدقيقة.';

  @override
  String get aileApproxTitle => 'موقع تقريبي';

  @override
  String get aileBadgeApprox => 'تقريبي';

  @override
  String get aileBadgeExpired => 'انتهت الصلاحية';

  @override
  String get aileBadgeHidden => 'مخفي';

  @override
  String get aileBadgeRevoked => 'تم الإلغاء';

  @override
  String get aileCancel => 'رجوع';

  @override
  String get aileCreateAndShare => 'إنشاء ومشاركة';

  @override
  String aileDaysLeft(int count) {
    return 'متبقي $count يوم';
  }

  @override
  String get aileDeviceDesktop => 'حاسوب';

  @override
  String get aileDeviceMobile => 'هاتف';

  @override
  String get aileEmpty => 'لا توجد روابط بعد';

  @override
  String get aileEmptyBody =>
      'أنشئ رابطًا جديدًا وأرسله إلى عائلتك عبر واتساب.';

  @override
  String get aileError =>
      'تعذر إكمال العملية. تحقق من اتصالك بالإنترنت وحاول مرة أخرى.';

  @override
  String get aileGateBody =>
      'اختر باقة العائلة/الأصدقاء أو باقة العمرة الكاملة لمشاركة موقعك مع عائلتك عبر رابط.';

  @override
  String get aileGateTitle => 'تتبع العائلة ضمن باقتي العائلة والكاملة';

  @override
  String aileHiddenUntil(String time) {
    return 'مخفي حتى $time';
  }

  @override
  String get aileHide2h => 'إخفاء لساعتين';

  @override
  String aileHoursLeft(int count) {
    return 'متبقي $count ساعة';
  }

  @override
  String get aileIntro =>
      'يرى أقاربك في المنزل آخر موقع لك في المتصفح عبر رابطك الخاص دون تثبيت أي تطبيق. لا يتم حفظ المواقع السابقة.';

  @override
  String get aileLabelField => 'لمن؟ (مثل: أمي)';

  @override
  String get aileLimitReached =>
      'يمكن أن يكون لديك 5 روابط نشطة كحد أقصى. ألغِ أحدها لإنشاء رابط جديد.';

  @override
  String get aileLinksTitle => 'الروابط';

  @override
  String get aileLocationDenied =>
      'لم يتم منح إذن الموقع، تعذر تفعيل المشاركة.';

  @override
  String get aileNewLink => 'رابط جديد';

  @override
  String get aileNoToken =>
      'تم إنشاء هذا الرابط على جهاز آخر ولا يمكن مشاركته من هنا. أنشئ رابطًا جديدًا.';

  @override
  String get aileQuickSub => 'شارك موقعك مع عائلتك عبر رابط';

  @override
  String get aileRevoke => 'إلغاء الرابط';

  @override
  String get aileRevokeBody =>
      'لن يتمكن أي شخص لديه هذا الرابط من رؤية موقعك بعد الآن. لا يمكن التراجع عن هذا الإجراء.';

  @override
  String get aileRevokeTitle => 'هل تريد إلغاء الرابط؟';

  @override
  String get aileShare => 'مشاركة';

  @override
  String aileShareMessage(String url) {
    return 'رفيق العمرة: يمكنك متابعة موقعي عبر هذا الرابط: $url';
  }

  @override
  String get aileShareSwitchSub =>
      'عند التفعيل يتم تحديث موقعك في الخلفية. كل من لديه الرابط يرى آخر موقع لك.';

  @override
  String get aileShareSwitchTitle => 'مشاركة موقعي';

  @override
  String get aileTitle => 'تتبع العائلة';

  @override
  String get aileUnavailableBody =>
      'تُقدَّم ميزة تتبع العائلة للحجاج المسافرين مع وكالة ولأصحاب باقتي العائلة والكاملة.';

  @override
  String get aileUnavailableTitle => 'هذه الميزة غير متاحة لحسابك';

  @override
  String get aileUnhide => 'إلغاء الإخفاء';

  @override
  String get aileViews => 'من شاهد';

  @override
  String aileViewsCount(int count) {
    return '$count مرة';
  }

  @override
  String get aileViewsEmpty => 'لم يشاهده أحد بعد';

  @override
  String get aileViewsTitle => 'من شاهد';

  @override
  String get appTitle => 'دليل العمرة';

  @override
  String get arkadasAccept => 'موافقة';

  @override
  String arkadasAcceptedNotif(String name) {
    return '$name وافق على طلبك. يمكنكم الآن رؤية بعضكم.';
  }

  @override
  String get arkadasAddFriend => 'إضافة صديق';

  @override
  String get arkadasAddIntro =>
      'دع الشخص بجانبك يمسح رمزك أو امسح رمزه. تبدأ المشاركة عند موافقة الطرفين. الرمز صالح 10 دقائق ولمرة واحدة.';

  @override
  String get arkadasAlertDistance => 'تنبيه الابتعاد';

  @override
  String arkadasAlertFarBody(String name, int meters) {
    return '$name على بعد $meters م تقريبًا.';
  }

  @override
  String arkadasAlertFarTitle(String name) {
    return '$name ابتعد';
  }

  @override
  String get arkadasAlertLost => 'تنبيه انقطاع الاتصال';

  @override
  String arkadasAlertLostBody(String name) {
    return 'لا تحديث من $name منذ 10 دقائق. آخر موقع معروف على الشاشة.';
  }

  @override
  String get arkadasAlertLostSub => 'عندما لا يرسل صديق موقعًا لمدة 10 دقائق';

  @override
  String arkadasAlertLostTitle(String name) {
    return 'انقطع الاتصال مع $name';
  }

  @override
  String get arkadasAlertOff => 'متوقف';

  @override
  String get arkadasAlertsNote => 'تُعطى التنبيهات فقط بناءً على مواقع حديثة.';

  @override
  String get arkadasAlertsTitle => 'التنبيهات';

  @override
  String get arkadasBleLimitedNote =>
      'هذا الهاتف لا يستطيع البث عبر البلوتوث: يجد الآخرين، لكن الآخرين يرونه فقط عند الاتصال.';

  @override
  String get arkadasBleNoPermission => 'لا إذن بلوتوث';

  @override
  String get arkadasBleNoPermissionNote =>
      'تم رفض إذن الأجهزة القريبة (بلوتوث). اسمح به من الإعدادات للتتبع دون إنترنت.';

  @override
  String get arkadasBleOff => 'البلوتوث متوقف';

  @override
  String get arkadasBleOffNote => 'شغّل البلوتوث للتتبع دون إنترنت.';

  @override
  String get arkadasBleUnsupported => 'البلوتوث غير مدعوم';

  @override
  String get arkadasBleUnsupportedNote =>
      'لا يوجد بلوتوث منخفض الطاقة في هذا الجهاز. يُستخدم الإنترنت والشبكة المحلية.';

  @override
  String get arkadasCancel => 'إلغاء';

  @override
  String get arkadasChipNoAccount => 'لا حساب: دون اتصال فقط';

  @override
  String get arkadasChipOffline => 'الخادم: غير متصل';

  @override
  String get arkadasChipOnline => 'الخادم: متصل';

  @override
  String get arkadasCodeLabel => 'كود الصداقة';

  @override
  String get arkadasCodeNeedsOnline =>
      'كود الصداقة يحتاج إنترنت وحسابًا مسجلًا.';

  @override
  String get arkadasCodeOfflineNote =>
      'الإضافة بالكود تحتاج إنترنت. استخدم الرمز دون إنترنت.';

  @override
  String get arkadasCompassNoGps =>
      'بانتظار موقعك. يعمل GPS أسرع في الأماكن المفتوحة.';

  @override
  String get arkadasCompassNoSensor =>
      'لا توجد بوصلة في هذا الهاتف: السهم بالنسبة للشمال.';

  @override
  String get arkadasCompassStale =>
      'هذا الموقع ليس مباشرًا. ربما تحرك صديقك منذ ذلك الحين.';

  @override
  String get arkadasCompassTip =>
      'أمسك الهاتف بشكل مستوٍ بعيدًا عن المعادن. إذا انحرف السهم، عايره برسم رقم 8.';

  @override
  String get arkadasDurationAlways => 'حتى أوقفها';

  @override
  String get arkadasDurationEndOfDay => 'حتى نهاية اليوم';

  @override
  String arkadasDurationHours(int hours) {
    return '$hours ساعة';
  }

  @override
  String get arkadasDurationTitle => 'ما مدة المشاركة؟';

  @override
  String get arkadasEmpty => 'لا يوجد أصدقاء بعد';

  @override
  String get arkadasEmptyBody =>
      'دع الشخص بجانبك يمسح رمزك أو امسح رمزه. لا حاجة للإنترنت.';

  @override
  String get arkadasErrCode => 'الكود غير موجود أو منتهي.';

  @override
  String get arkadasErrExists => 'هذا الشخص صديقك بالفعل.';

  @override
  String get arkadasErrExpired => 'انتهت صلاحية الرمز. اطلب رمزًا جديدًا.';

  @override
  String get arkadasErrInvalid => 'رمز أو كود غير صالح.';

  @override
  String get arkadasErrSelf => 'هذا رمزك أنت.';

  @override
  String get arkadasError => 'تعذر إتمام العملية. حاول مرة أخرى.';

  @override
  String arkadasFingerprint(String code) {
    return 'رمز الأمان: $code';
  }

  @override
  String get arkadasFriendsTitle => 'أصدقائي';

  @override
  String get arkadasGroupAll => 'الكل';

  @override
  String get arkadasGroupDelete => 'حذف المجموعة';

  @override
  String get arkadasGroupHint =>
      'مثل: العائلة، زملاء الغرفة. تُحفظ المجموعات على هذا الهاتف فقط.';

  @override
  String arkadasGroupMembers(int count) {
    return '$count أشخاص';
  }

  @override
  String get arkadasGroupNew => 'مجموعة جديدة';

  @override
  String arkadasGroupsFor(String name) {
    return 'مجموعات $name';
  }

  @override
  String get arkadasGroupsTitle => 'مجموعات العائلة والأصدقاء';

  @override
  String get arkadasHotspotBadQr => 'هذا ليس رمز Wi-Fi.';

  @override
  String get arkadasHotspotClose => 'إغلاق نقطة الاتصال';

  @override
  String get arkadasHotspotFailed =>
      'تعذر فتح نقطة الاتصال. أوقف Wi-Fi وحاول مرة أخرى.';

  @override
  String get arkadasHotspotIos =>
      'لا يستطيع iPhone فتح نقطة اتصال من التطبيق. استخدم الإعدادات > نقطة الاتصال الشخصية، أو انضم إلى نقطة شخص آخر.';

  @override
  String get arkadasHotspotJoin => 'امسح رمز نقطة الاتصال وانضم';

  @override
  String arkadasHotspotJoinManual(String ssid, String password) {
    return 'اتصل بـ $ssid من الإعدادات > Wi-Fi. كلمة المرور: $password';
  }

  @override
  String arkadasHotspotJoined(String ssid) {
    return 'تم الاتصال بـ $ssid.';
  }

  @override
  String get arkadasHotspotLocationOff => 'شغّل خدمة الموقع لنقطة الاتصال.';

  @override
  String get arkadasHotspotNote =>
      'أثناء الاتصال بنقطة الاتصال يمر الإنترنت عبرها؛ إذا لم يكن فيها إنترنت ينقطع الخادم ويستمر البلوتوث والشبكة المحلية.';

  @override
  String get arkadasHotspotOpen => 'فتح نقطة اتصال';

  @override
  String get arkadasHotspotPermission =>
      'نقطة الاتصال تحتاج إذن الموقع / الأجهزة القريبة.';

  @override
  String get arkadasHotspotScanHint => 'امسح رمز Wi-Fi على هاتف نقطة الاتصال';

  @override
  String get arkadasIntro =>
      'شارك موقعك مع من تضيفهم بشكل مستقل عن المرشد والمجموعة. يعمل عبر الإنترنت، أو عبر البلوتوث وشبكة Wi-Fi نفسها دون إنترنت. المواقع مشفرة.';

  @override
  String get arkadasIosNote =>
      'على iPhone أبقِ التطبيق مفتوحًا لأفضل نتيجة. في الخلفية قد لا ترى الهواتف الأخرى جهازك عبر البلوتوث؛ وتستمر المشاركة عبر الإنترنت.';

  @override
  String get arkadasLanBody =>
      'الهواتف على شبكة Wi-Fi نفسها تتشارك المواقع دون إنترنت: Wi-Fi الفندق أو نقطة اتصال المرشد أو صديق. مدى أطول من البلوتوث.';

  @override
  String get arkadasLanOff => 'الشبكة المحلية: متوقفة';

  @override
  String arkadasLanPeers(int count) {
    return 'الشبكة المحلية: $count';
  }

  @override
  String get arkadasLanTitle => 'الشبكة المحلية (نقطة اتصال)';

  @override
  String get arkadasLimitAndroid =>
      'يستمر بالعمل والشاشة مطفأة عبر إشعار دائم. إذا أوقفه موفر البطارية فاختر «غير مقيد» من إعدادات البطارية.';

  @override
  String get arkadasLimitBattery =>
      'عندما تكون ثابتًا يقل البحث والإرسال لتوفير البطارية.';

  @override
  String get arkadasLimitIos =>
      'iPhone: يستمر الموقع في الخلفية لكن تقل إمكانية الاكتشاف عبر البلوتوث. أبقِ التطبيق مفتوحًا.';

  @override
  String get arkadasLimitPrivacy =>
      'المواقع مشفرة من طرف إلى طرف (AES-256-GCM)؛ لا يمكن لأحد قراءتها بما في ذلك الخادم. لا يُحفظ سجل المواقع.';

  @override
  String get arkadasLimitRange =>
      'مدى البلوتوث 50-100 م في الأماكن المفتوحة و20-40 م في الزحام. تعمل الشبكة المحلية ضمن تغطية Wi-Fi.';

  @override
  String get arkadasLimitRelay =>
      'النقل عبر المجموعة: تمرر الهواتف القريبة المواقع المشفرة، فيصلك موقع صديق خارج المدى. لا يستطيع الناقلون قراءة المواقع.';

  @override
  String get arkadasLimitsTitle => 'معلومات مهمة';

  @override
  String get arkadasLinkInternet => 'متصل: تتبع مباشر';

  @override
  String get arkadasLinkNone => 'لا اتصال: يتم عرض آخر المواقع المعروفة';

  @override
  String get arkadasLinkOffline =>
      'لا إنترنت: يعمل عبر البلوتوث والشبكة المحلية';

  @override
  String get arkadasLinkStopped => 'التتبع متوقف';

  @override
  String get arkadasLive => 'مباشر';

  @override
  String get arkadasLocationDenied =>
      'لم يتم منح إذن الموقع، تعذر تفعيل المشاركة.';

  @override
  String get arkadasMakeCode => 'إنشاء كود';

  @override
  String get arkadasMapHint =>
      'العلامات الرمادية مواقع قديمة. اضغط مطولًا لتحديد نقطة لقاء.';

  @override
  String get arkadasMapsOpen => 'تنزيل خرائط مكة والمدينة';

  @override
  String get arkadasMapsSub => 'تفتح الخرائط دون إنترنت';

  @override
  String get arkadasMapsTitle => 'الخرائط دون اتصال';

  @override
  String get arkadasMeetingClear => 'إزالة';

  @override
  String get arkadasMeetingDuration => 'مدة الصلاحية';

  @override
  String arkadasMeetingFrom(String name) {
    return 'حددها $name';
  }

  @override
  String get arkadasMeetingHereSub =>
      'يصبح موقعك الحالي نقطة اللقاء. اضغط مطولًا على الخريطة لاختيار مكان آخر.';

  @override
  String get arkadasMeetingLabel => 'اسم المكان';

  @override
  String get arkadasMeetingLabelHint => 'مثل: باب الملك فهد';

  @override
  String get arkadasMeetingMapSub =>
      'يصبح المكان الذي اخترته على الخريطة نقطة اللقاء.';

  @override
  String get arkadasMeetingMine => 'حددتها أنت';

  @override
  String get arkadasMeetingNoFriends => 'أضف صديقًا أولًا.';

  @override
  String get arkadasMeetingNoPos =>
      'موقعك غير معروف بعد. اضغط مطولًا على الخريطة لاختيار مكان.';

  @override
  String arkadasMeetingNotifTitle(String name) {
    return '$name حدد نقطة لقاء';
  }

  @override
  String get arkadasMeetingSend => 'إرسال';

  @override
  String get arkadasMeetingSent => 'تم إرسال نقطة اللقاء.';

  @override
  String get arkadasMeetingSet => 'نقطة اللقاء';

  @override
  String get arkadasMeetingTitle => 'نقطة اللقاء';

  @override
  String get arkadasMeetingTo => 'إرسال إلى';

  @override
  String arkadasMeetingUntil(String time) {
    return 'حتى $time';
  }

  @override
  String get arkadasMenuAlertsOff => 'إيقاف التنبيهات';

  @override
  String get arkadasMenuAlertsOn => 'تفعيل التنبيهات';

  @override
  String get arkadasMenuCompass => 'البحث بالبوصلة';

  @override
  String get arkadasMenuGroups => 'المجموعات';

  @override
  String get arkadasMenuMap => 'عرض على الخريطة';

  @override
  String get arkadasMenuRemove => 'إزالة الصديق';

  @override
  String get arkadasMenuRename => 'إعادة التسمية';

  @override
  String get arkadasMyCode => 'كود لشخص بعيد';

  @override
  String get arkadasMyCodeSub =>
      'أعطِ الكود المكون من 8 أحرف عبر الهاتف أو رسالة. صالح 10 دقائق ولمرة واحدة. سيصلك طلب للموافقة.';

  @override
  String get arkadasMyQr => 'رمزي';

  @override
  String get arkadasNoLocation => 'لا موقع';

  @override
  String get arkadasNoLocationSub =>
      'لم يصل موقع بعد. قد تكون المشاركة متوقفة.';

  @override
  String get arkadasNotifText => 'يتم مشاركة موقعك مع أصدقائك';

  @override
  String get arkadasNotifTitle => 'تتبع الأصدقاء مفعل';

  @override
  String get arkadasPausedByThem => 'أوقف المشاركة';

  @override
  String arkadasPeers(int count) {
    return 'بلوتوث: $count قريب';
  }

  @override
  String get arkadasPending => 'بانتظار الموافقة';

  @override
  String get arkadasPendingSub => 'يظهر الموقع عند الموافقة.';

  @override
  String get arkadasQrNote => 'لا حاجة للإنترنت. اعرضه فقط لمن تثق به.';

  @override
  String get arkadasQrRenew => 'رمز جديد';

  @override
  String arkadasQrValid(String time) {
    return 'صالح لمدة $time';
  }

  @override
  String get arkadasQuickSub => 'اعثروا على بعضكم حتى بدون إنترنت';

  @override
  String get arkadasRecent => 'آخر موقع معروف';

  @override
  String get arkadasReject => 'رفض';

  @override
  String get arkadasRemoveBody =>
      'لن تروا مواقع بعضكم بعد الآن. يتم تجديد مفتاح موقعك للأمان؛ ولا يتأثر الأصدقاء الآخرون.';

  @override
  String arkadasRemoveTitle(String name) {
    return 'إزالة $name؟';
  }

  @override
  String get arkadasReqBody =>
      'إذا وافقت سترون مواقع بعضكم. وإلا فلن تتم مشاركة أي شيء.';

  @override
  String arkadasReqNotifBody(String name) {
    return '$name يريد مشاركة الموقع. افتح تتبع الأصدقاء للموافقة.';
  }

  @override
  String get arkadasReqNotifTitle => 'طلب صداقة';

  @override
  String arkadasReqTitle(String name) {
    return '$name يريد إضافتك';
  }

  @override
  String get arkadasReqVerifying =>
      'جارٍ التحقق من الطلب… يمكنك الموافقة عند وصول مفتاحه.';

  @override
  String get arkadasRequestSent => 'تم إرسال الطلب. سترون بعضكم عند الموافقة.';

  @override
  String get arkadasRequestsTitle => 'طلبات الصداقة';

  @override
  String get arkadasSave => 'حفظ';

  @override
  String get arkadasScanButton => 'امسح رمز الصديق';

  @override
  String get arkadasScanHint => 'وجّه الكاميرا إلى الرمز على شاشة صديقك';

  @override
  String get arkadasScanTitle => 'امسح الرمز أو أدخل الكود';

  @override
  String get arkadasSettings => 'الإعدادات';

  @override
  String get arkadasShareOff => 'المشاركة متوقفة';

  @override
  String get arkadasShareOffSub =>
      'لا يتم إرسال أو استقبال شيء. عند التفعيل يعمل أيضًا عبر البلوتوث دون إنترنت.';

  @override
  String get arkadasShareOn => 'يتم مشاركة موقعي';

  @override
  String get arkadasShareOnSub => 'مشاركة مستمرة. يراك أصدقاؤك.';

  @override
  String get arkadasSharePause => 'إيقاف مؤقت';

  @override
  String get arkadasSharePaused => 'المشاركة متوقفة مؤقتًا';

  @override
  String get arkadasSharePausedSub =>
      'لا يتم إرسال موقعك. ستستمر في رؤية أصدقائك.';

  @override
  String get arkadasShareStart => 'بدء المشاركة';

  @override
  String get arkadasShareStop => 'إيقاف';

  @override
  String arkadasShareUntil(String time) {
    return 'مشاركة مؤقتة حتى $time';
  }

  @override
  String get arkadasSosListen => 'استقبال ونقل نداءات الاستغاثة القريبة';

  @override
  String get arkadasSosListenSub =>
      'يبقى البلوتوث والشبكة المحلية مفعّلين حتى مع إيقاف المشاركة، فيصلك نداء استغاثة صديقك أو مجموعتك دون إنترنت ويمرره هاتفك. يزيد استهلاك البطارية.';

  @override
  String get arkadasSourceBluetooth => 'بلوتوث';

  @override
  String get arkadasSourceInternet => 'الإنترنت';

  @override
  String get arkadasSourceLan => 'الشبكة المحلية';

  @override
  String arkadasSourceRelay(int hops) {
    return 'عبر المجموعة ×$hops';
  }

  @override
  String get arkadasStale => 'موقع قديم';

  @override
  String get arkadasTabList => 'القائمة';

  @override
  String get arkadasTabMap => 'الخريطة';

  @override
  String get arkadasTempEnded => 'انتهت مشاركة الموقع المؤقتة وتم إيقافها.';

  @override
  String get arkadasTitle => 'تتبع الأصدقاء';

  @override
  String arkadasUpdated(String time) {
    return 'آخر تحديث: $time';
  }

  @override
  String get arkadasVeryClose => 'قريب جدًا';

  @override
  String get arkadasWipe => 'حذف كل بيانات الأصدقاء';

  @override
  String get arkadasWipeBody =>
      'تتم إزالة جميع الأصدقاء وحذف المفاتيح وآخر المواقع من هذا الهاتف.';

  @override
  String get arkadasWipeTitle => 'حذف كل شيء؟';

  @override
  String get arkadasWiped => 'تم حذف بيانات الأصدقاء.';

  @override
  String get arkadasWipedOffline =>
      'تم حذف البيانات من هذا الهاتف. تعذر إبلاغ الأصدقاء لعدم وجود إنترنت.';

  @override
  String get authAccountIsAdmin => 'هذا حساب مشرف.';

  @override
  String get authAccountIsGuest => 'هذا حساب معتمر.';

  @override
  String get authAdmin => 'مشرف';

  @override
  String get authApiActMigrate => 'تم نقل الحسابات إلى الدخول الجديد';

  @override
  String get authApiActSecretReset => 'تم تجديد الرمز السري/كلمة المرور';

  @override
  String get authApiCancel => 'إلغاء';

  @override
  String get authApiChangePassword => 'تغيير كلمة المرور';

  @override
  String get authApiChangePin => 'تغيير رمزي السري';

  @override
  String get authApiChangeSubtitle =>
      'جدّد البيانات السرية التي تستخدمها لتسجيل الدخول';

  @override
  String get authApiCopied => 'تم النسخ إلى الحافظة.';

  @override
  String get authApiCopy => 'نسخ';

  @override
  String get authApiCopyAllCsv => 'نسخ الكل (CSV)';

  @override
  String get authApiCreate => 'إنشاء';

  @override
  String get authApiCredName => 'الاسم الكامل';

  @override
  String get authApiCredTitle => 'بيانات الدخول';

  @override
  String get authApiCredWarningPassword =>
      'تظهر كلمة المرور هذه الآن فقط؛ بعد الإغلاق لا يمكن عرضها مرة أخرى.';

  @override
  String get authApiCredWarningPin =>
      'يظهر هذا الرمز السري الآن فقط؛ بعد الإغلاق لا يمكن عرضه مرة أخرى.';

  @override
  String get authApiDocWriteFailed =>
      'تم إنشاء الحساب لكن تعذّر حفظ سجل الشخص. دوّن البيانات أدناه واحفظ النموذج مرة أخرى؛ سيُستخدم الحساب نفسه.';

  @override
  String get authApiErrAccountDisabled =>
      'تم تعطيل هذا الحساب. يرجى التواصل مع مرشدك أو وكالتك.';

  @override
  String get authApiErrAccountNotReady =>
      'لم يكتمل إعداد حسابك بعد. يرجى التواصل مع مرشدك أو وكالتك.';

  @override
  String get authApiErrAgencyNotFound => 'لم يتم العثور على الوكالة.';

  @override
  String get authApiErrForbidden => 'ليست لديك صلاحية لهذا الإجراء.';

  @override
  String get authApiErrInvalidCredentials =>
      'معرّف المستخدم أو الرمز السري غير صحيح، أو تمت محاولات كثيرة جدًا؛ حاول مرة أخرى بعد قليل.';

  @override
  String get authApiErrInvalidSecret =>
      'الرمز السري/كلمة المرور الجديدة لا تستوفي الشروط.';

  @override
  String authApiErrLocked(int minutes) {
    return 'محاولات خاطئة كثيرة. تم قفل الحساب مؤقتًا؛ حاول مرة أخرى بعد $minutes دقيقة.';
  }

  @override
  String get authApiErrLockedShort =>
      'محاولات خاطئة كثيرة. تم قفل الحساب مؤقتًا؛ يرجى المحاولة لاحقًا.';

  @override
  String get authApiErrMigrationDone => 'اكتمل النقل؛ هذه العملية مغلقة الآن.';

  @override
  String get authApiErrNetwork =>
      'تعذّر الوصول إلى الخادم. تحقق من اتصالك بالإنترنت.';

  @override
  String get authApiErrNoSecret =>
      'لا يوجد رمز سري/كلمة مرور لهذا الحساب بعد. اطلب رمزًا جديدًا من مرشدك.';

  @override
  String get authApiErrNotFound => 'لم يتم العثور على المستخدم.';

  @override
  String get authApiErrRateLimited =>
      'محاولات كثيرة جدًا. يرجى المحاولة بعد بضع دقائق.';

  @override
  String authApiErrRateLimitedWait(int minutes) {
    return 'محاولات كثيرة جدًا. يرجى المحاولة بعد $minutes دقيقة.';
  }

  @override
  String get authApiErrReauth =>
      'لأسباب أمنية، يرجى تسجيل الخروج ثم تسجيل الدخول مرة أخرى.';

  @override
  String get authApiErrServer => 'حدث خطأ في الخادم. يرجى المحاولة لاحقًا.';

  @override
  String get authApiErrUnauthenticated =>
      'تعذّر التحقق من جلستك. يرجى تسجيل الخروج ثم الدخول مرة أخرى.';

  @override
  String get authApiErrUnknown => 'حدث خطأ غير متوقع.';

  @override
  String get authApiErrValidation => 'المعلومات المدخلة غير صالحة.';

  @override
  String get authApiErrWeakSecret =>
      'هذا الرمز السري سهل التخمين (مثل 123456 أو 111111). اختر رمزًا آخر.';

  @override
  String get authApiErrWrongOldSecret =>
      'الرمز السري/كلمة المرور الحالية غير صحيحة.';

  @override
  String get authApiFieldRequired => 'هذا الحقل مطلوب.';

  @override
  String get authApiForgot => 'نسيت معرّف المستخدم أو الرمز السري';

  @override
  String get authApiForgotBody =>
      'يقدّم لك مرشدك أو وكالتك معرّف المستخدم والرمز السري. إذا نسيتهما، يرجى التواصل مع مرشدك أو وكالتك؛ يمكنهم إنشاء رمز سري جديد لك.';

  @override
  String get authApiForgotTitle => 'هل نسيت بيانات الدخول؟';

  @override
  String get authApiHideSecret => 'إخفاء';

  @override
  String get authApiLeave => 'مغادرة';

  @override
  String get authApiLoginIdError =>
      'يجب أن يكون معرّف المستخدم رقمًا من 7 خانات.';

  @override
  String get authApiLoginIdLabel => 'معرّف المستخدم';

  @override
  String get authApiLoginIdNone => 'غير متوفر بعد';

  @override
  String authApiMigrateConfirm(int count) {
    return 'سيتم نقل $count حساب إلى الدخول الجديد وإغلاق الدخول برقم الهوية. لا يمكن التراجع عن ذلك. هل تريد المتابعة؟';
  }

  @override
  String authApiMigrateCount(int count) {
    return 'سيتم نقل $count حساب.';
  }

  @override
  String get authApiMigrateDesc =>
      'التحول إلى الدخول بمعرّف المستخدم والرمز السري/كلمة المرور';

  @override
  String authApiMigrateDone(int count) {
    return 'تم نقل $count حساب.';
  }

  @override
  String get authApiMigrateDryRun => 'معاينة (بدون تغييرات)';

  @override
  String get authApiMigrateIntro =>
      'يتم إنشاء معرّف مستخدم ورمز سري/كلمة مرور لكل حساب ليس له معرّف (باستثناء التجار)، ويُغلق الدخول برقم الهوية. تتم هذه العملية مرة واحدة. قم بالمعاينة أولًا.';

  @override
  String get authApiMigrateLeaveBody =>
      'لا يمكن عرض بيانات الدخول مرة أخرى. هل أنت متأكد من أنك نسختها؟';

  @override
  String get authApiMigrateLeaveTitle => 'هل تريد مغادرة الصفحة؟';

  @override
  String get authApiMigrateNone => 'لا توجد حسابات للنقل.';

  @override
  String get authApiMigrateOnceWarning =>
      'تنبيه: تُعرض بيانات الدخول هذه الآن فقط ولا يمكن عرضها مرة أخرى. قبل إغلاق الصفحة، انسخها عبر \"نسخ الكل (CSV)\" واحفظها في مكان آمن.';

  @override
  String authApiMigratePartial(int count, int failed) {
    return 'تم نقل $count حساب، وتعذّر نقل $failed. اقرأ التحذيرات وأعد بدء النقل.';
  }

  @override
  String get authApiMigrateRun => 'بدء النقل';

  @override
  String get authApiMigrateTitle => 'نقل الحسابات إلى الدخول الجديد';

  @override
  String get authApiMigrateWarnings => 'تنبيهات';

  @override
  String get authApiMismatch => 'القيمتان الجديدتان غير متطابقتين.';

  @override
  String get authApiMustChangePassword =>
      'لأمانك، يرجى تغيير كلمة المرور التي أُعطيت لك الآن.';

  @override
  String get authApiMustChangePin =>
      'لأمانك، يرجى تغيير الرمز السري الذي أُعطي لك الآن.';

  @override
  String get authApiNewPassword => 'كلمة المرور الجديدة';

  @override
  String get authApiNewPin => 'الرمز السري الجديد';

  @override
  String get authApiNotConnected => 'الخادم غير متصل بعد.';

  @override
  String get authApiOk => 'حسنًا';

  @override
  String get authApiOldPassword => 'كلمة المرور الحالية';

  @override
  String get authApiOldPin => 'الرمز السري الحالي';

  @override
  String get authApiPasswordChanged => 'تم تغيير كلمة المرور.';

  @override
  String get authApiPasswordError => 'يجب ألا تقل كلمة المرور عن 8 أحرف.';

  @override
  String get authApiPasswordLabel => 'كلمة المرور';

  @override
  String get authApiPinChanged => 'تم تغيير رمزك السري.';

  @override
  String get authApiPinError => 'يجب أن يتكون الرمز السري من 6 أرقام.';

  @override
  String get authApiPinLabel => 'الرمز السري';

  @override
  String get authApiReloginPassword =>
      'تم تغيير كلمة المرور. لأسباب أمنية أُغلقت جميع الجلسات؛ سجّل الدخول بكلمة المرور الجديدة.';

  @override
  String get authApiReloginPin =>
      'تم تغيير الرمز السري. لأسباب أمنية أُغلقت جميع الجلسات؛ سجّل الدخول بالرمز الجديد.';

  @override
  String get authApiRepeatPassword => 'كلمة المرور الجديدة (مرة أخرى)';

  @override
  String get authApiRepeatPin => 'الرمز السري الجديد (مرة أخرى)';

  @override
  String get authApiResetPassword => 'إصدار كلمة مرور جديدة';

  @override
  String authApiResetPasswordConfirm(String name) {
    return 'هل تريد إنشاء كلمة مرور جديدة لـ $name؟ ستصبح كلمة المرور القديمة غير صالحة.';
  }

  @override
  String get authApiResetPin => 'إصدار رمز سري جديد';

  @override
  String authApiResetPinConfirm(String name) {
    return 'هل تريد إنشاء رمز سري جديد لـ $name؟ سيصبح الرمز القديم غير صالح.';
  }

  @override
  String get authApiSameAsOld =>
      'لا يمكن أن تكون القيمة الجديدة مطابقة للحالية.';

  @override
  String get authApiSave => 'حفظ';

  @override
  String get authApiShareIntro => 'بيانات دخولك إلى Rıhven';

  @override
  String get authApiShareWhatsapp => 'مشاركة عبر واتساب';

  @override
  String get authApiShowSecret => 'إظهار';

  @override
  String get authApiSoon => 'قريبًا';

  @override
  String get authApiViewAs => 'العرض كمستخدم';

  @override
  String get authApiViewAsSoon => 'ستتوفر هذه الميزة قريبًا';

  @override
  String get authFbErrIdUnavailable =>
      'تعذّر إنشاء معرّف المستخدم. يرجى المحاولة مرة أخرى.';

  @override
  String get authFbErrInvalidCredentials =>
      'معرّف المستخدم أو كلمة المرور غير صحيحة.';

  @override
  String get authFbErrWeakPassword =>
      'كلمة المرور هذه سهلة التخمين (مثل 12345678 أو أرقام فقط أو أحرف متتابعة أو مكررة). اختر كلمة مرور أخرى تجمع بين الحروف والأرقام.';

  @override
  String get authFbErrWrongOldPassword => 'كلمة المرور الحالية غير صحيحة.';

  @override
  String get authFbForgot => 'نسيت معرّف المستخدم أو كلمة المرور';

  @override
  String get authFbForgotBody =>
      'يزوّدك مرشدك أو وكالتك بمعرّف المستخدم وكلمة المرور. إذا نسيتهما فيرجى التواصل مع مرشدك أو وكالتك.';

  @override
  String get authFbResetUnavailable =>
      'ستتوفر إعادة تعيين كلمة المرور بعد إعداد الخادم.';

  @override
  String get authFieldRequired => 'لا يمكن ترك هذا الحقل فارغًا';

  @override
  String get authGreeting => 'السلام عليكم!';

  @override
  String get authGuest => 'ضيف';

  @override
  String get authKvkkAbroadBody =>
      'تُنقل البيانات بالقدر اللازم للخدمة إلى مزوّدين في الخارج: Google (الدخول، الإشعارات، سجلات الأعطال، التعرف على الكلام)، Apple (الدخول، الإشعارات، التعرف على الكلام)، LiveKit (صوت اللاسلكي، لا يُسجَّل)، OpenStreetMap (البحث عن المساجد وعرض الخريطة: عنوان IP والمنطقة المعروضة)، خدمات أسعار الصرف والطقس (ExchangeRate-API وjsDelivr وCloudflare وMET Norway: عنوان IP فقط). يتم النقل وفق ضمانات المادة 9 من القانون.';

  @override
  String get authKvkkAbroadTitle => 'نقل البيانات إلى خارج البلاد:';

  @override
  String get authKvkkAccept => 'قرأته';

  @override
  String get authKvkkCheckbox => 'قرأت إشعار حماية البيانات الشخصية';

  @override
  String get authKvkkControllerBody =>
      'HEKZAPOT SOFTWARE، Bahçesaray Mah. Necmettin Erbakan Blv. No: 13/2, Merkez / Aksaray، تركيا';

  @override
  String get authKvkkControllerTitle => 'المسؤول عن البيانات:';

  @override
  String get authKvkkDataBody =>
      'الهوية (الاسم واللقب؛ رقم الهوية التركية والجنس وتاريخ الميلاد عند التسجيل عبر الوكالة)، الاتصال (البريد الإلكتروني، الهاتف)، الرحلة (الرحلة، الفندق، الغرفة)، وفي الحساب الفردي بيانات الإقامة التي تدخلها (اسم الفندق وعنوانه وهاتفه وموقعه والتواريخ)، ومدينتك ودولتك، واسم وهاتف جهة اتصال الطوارئ، الموقع (عند تفعيل المشاركة)، الرسائل والمحتوى الذي تشاركه، المشتريات ومعاملات التجار، سجلات الجهاز والأعطال.';

  @override
  String get authKvkkDataTitle => 'البيانات الشخصية التي تتم معالجتها:';

  @override
  String get authKvkkFullText => 'اقرأ النص الكامل';

  @override
  String get authKvkkLocationBody =>
      'لا يُعالَج موقعك إلا عندما تفعّل المشاركة، حتى والتطبيق مغلق (في الخلفية)، ولا يُشارَك إلا مع من تختارهم ومع وكالتك في رحلات الوكالات. تُطلب موافقتك الصريحة على ذلك بشكل منفصل، ويمكنك إيقاف المشاركة في أي وقت. لا يُحفظ الموقع اللحظي المستخدم للقبلة والمواقيت.';

  @override
  String get authKvkkLocationTitle => 'بيانات الموقع:';

  @override
  String get authKvkkMethodBody =>
      'تُجمع إلكترونيًا عبر التطبيق. يستند الحساب والخدمات إلى تنفيذ العقد (المادة 5/2-c)، والأمان إلى المصلحة المشروعة (المادة 5/2-f)، والسجلات المالية إلى الالتزام القانوني (المادة 5/2-ç)، ومشاركة الموقع والاستغاثة إلى موافقتك الصريحة (المادة 5/1).';

  @override
  String get authKvkkMethodTitle => 'طريقة الجمع والأساس القانوني:';

  @override
  String get authKvkkPurposeBody =>
      'إنشاء حسابك وإدارته، خدمات إرشاد العمرة، إرشادك إلى فندقك والوصول إلى قريبك في الطوارئ، تنظيم المجموعة والإعلانات في رحلات الوكالات، مشاركة الموقع والاستغاثة، المراسلة واللاسلكي، بيع الباقات، الإشعارات، الأمان وإصلاح الأعطال.';

  @override
  String get authKvkkPurposeTitle => 'أغراض المعالجة:';

  @override
  String get authKvkkReject => 'إغلاق';

  @override
  String get authKvkkRequired =>
      'يرجى قراءة إشعار حماية البيانات الشخصية للمتابعة.';

  @override
  String get authKvkkRightsBody =>
      'بموجب المادة 11 يحق لك معرفة ما إذا كانت بياناتك تُعالَج، وطلب المعلومات والتصحيح والحذف، ومعرفة من نُقلت إليهم، والاعتراض والمطالبة بالتعويض. للطلبات: info@rihven.com أو hekzapotsoftwaree@gmail.com';

  @override
  String get authKvkkRightsTitle => 'حقوقك بموجب قانون KVKK:';

  @override
  String get authKvkkTitle => 'إشعار الخصوصية (KVKK)';

  @override
  String get authKvkkTransferBody =>
      'تُحفظ بياناتك على خوادمنا في تركيا، وتُشارَك مع وكالتك ومرشدك، ومن تشاركهم موقعك، ومزوّدي خدماتنا، والجهات المختصة عند الطلب. لا تُباع بياناتك ولا تُستخدم للإعلانات.';

  @override
  String get authKvkkTransferTitle => 'نقل البيانات الشخصية:';

  @override
  String get authLoginButton => 'تسجيل الدخول';

  @override
  String get authLoginFailed => 'حدث خطأ أثناء تسجيل الدخول.';

  @override
  String get authLoginType => 'نوع الدخول';

  @override
  String get authNoInternet =>
      'لا يوجد اتصال بالإنترنت. يرجى التحقق من الاتصال والمحاولة مرة أخرى.';

  @override
  String get authOr => 'أو';

  @override
  String get authSplashCheckingInternet =>
      'جارٍ التحقق من الاتصال بالإنترنت...';

  @override
  String get authSplashDataLoadFailed =>
      'تعذّر تحميل البيانات. يرجى التحقق من اتصالك بالإنترنت.';

  @override
  String get authSplashDataNotFound =>
      'لم يتم العثور على بيانات. يرجى التحقق من اتصالك بالإنترنت.';

  @override
  String get authSplashDataStale =>
      'بياناتك غير محدّثة. يرجى التحقق من اتصالك بالإنترنت.';

  @override
  String get authSplashLoadingData => 'جارٍ تحميل البيانات...';

  @override
  String get authSplashLoadingLocal => 'جارٍ تحميل البيانات المحلية...';

  @override
  String get authSplashLoadingUser => 'جارٍ تحميل بيانات المستخدم...';

  @override
  String get authSplashNoInternetLogin =>
      'لا يوجد اتصال بالإنترنت. يرجى تسجيل الدخول بمعرّف المستخدم.';

  @override
  String get authSplashOfflineStart => 'جارٍ التشغيل في وضع عدم الاتصال...';

  @override
  String get authSplashPleaseLogin => 'يرجى تسجيل الدخول بمعرّف المستخدم.';

  @override
  String get authSplashUserNotFound => 'المستخدم غير موجود.';

  @override
  String get authTagline => 'دليلك المرافق\nفي رحلتك المباركة';

  @override
  String get authTcLabel => 'رقم الهوية التركية';

  @override
  String get authTcLengthError => 'يجب أن يتكون رقم الهوية من 11 رقمًا';

  @override
  String get authTooManyRequests => 'محاولات كثيرة جدًا. يرجى المحاولة لاحقًا.';

  @override
  String get authUserDisabled => 'تم تعطيل هذا الحساب.';

  @override
  String get authUserNotFound => 'المستخدم غير موجود. يرجى التسجيل.';

  @override
  String get ayetAraCardSubtitle => 'ابحث في القرآن بالنص العربي';

  @override
  String ayetAraCount(int count) {
    return '$count آية';
  }

  @override
  String ayetAraCountLimited(int total, int shown) {
    return 'وُجدت $total آية، تُعرض أول $shown';
  }

  @override
  String get ayetAraEmpty =>
      'لم يُعثر على آية مطابقة. جرّب كلمة أقصر أو مختلفة.';

  @override
  String get ayetAraHint => 'اكتب كلمة عربية (مثل الرحمن)';

  @override
  String get ayetAraIntro =>
      'اكتب بضع كلمات من الآية دون حاجة إلى التشكيل. يعمل البحث دون إنترنت، وبالضغط على النتيجة تُفتح الآية في المصحف.';

  @override
  String get ayetAraSource =>
      'النص: Tanzil Quran Text (عثماني)، CC BY 3.0 — tanzil.net. يُعرض دون تعديل.';

  @override
  String get ayetAraTitle => 'البحث في الآيات';

  @override
  String get ayetDuvarApplied => 'تم تحديث الخلفية';

  @override
  String get ayetDuvarApplyFailed =>
      'تعذّر تعيين الخلفية. قد لا يسمح هاتفك بذلك.';

  @override
  String get ayetDuvarApplyNow => 'طبّق الآن';

  @override
  String get ayetDuvarBadgeOff => 'متوقف';

  @override
  String get ayetDuvarBadgeOn => 'مفعّل';

  @override
  String get ayetDuvarBrand => 'RIHVEN · آيات الأوقات';

  @override
  String get ayetDuvarChange => 'تغيير';

  @override
  String get ayetDuvarChoose => 'اختر الموقع';

  @override
  String get ayetDuvarEnable => 'تفعيل آيات الأوقات';

  @override
  String get ayetDuvarEnableSub => 'تتغير خلفيتك تلقائيًا عند دخول الوقت';

  @override
  String get ayetDuvarIntro =>
      'عند دخول كل وقت صلاة تُوضع على شاشتك الرئيسية وشاشة القفل آيةٌ تناسب ذلك الوقت مع صورة. يعمل حتى والتطبيق مغلق.';

  @override
  String get ayetDuvarIosNote =>
      'هذه الميزة غير متاحة لأن التطبيقات لا تستطيع تغيير الخلفية على هذا الجهاز.';

  @override
  String get ayetDuvarLocation => 'المواقيت';

  @override
  String get ayetDuvarLocationNone => 'اختر موقعًا للمواقيت أولًا';

  @override
  String get ayetDuvarNotifBody => 'افتح Rıhven مرة واحدة لتجهيز آيات جديدة.';

  @override
  String get ayetDuvarNotifTitle => 'آيات الأوقات توشك على النفاد';

  @override
  String get ayetDuvarNow => 'الآن';

  @override
  String get ayetDuvarOff => 'تم إيقاف آيات الأوقات. تبقى خلفيتك كما هي الآن.';

  @override
  String get ayetDuvarOn => 'تم تفعيل آيات الأوقات';

  @override
  String get ayetDuvarPermBattery => 'قيود البطارية';

  @override
  String get ayetDuvarPermBatterySub =>
      'بعض الهواتف توقف الأعمال في الخلفية. ابحث عن Rıhven في القائمة واختر «غير مقيد».';

  @override
  String get ayetDuvarPermExact => 'إذن المنبهات والتذكيرات';

  @override
  String get ayetDuvarPermExactSub =>
      'ليتغير في دقيقة دخول الوقت. بدونه قد يتأخر بضع دقائق.';

  @override
  String get ayetDuvarPermGrant => 'اسمح';

  @override
  String get ayetDuvarPermGranted => 'مفعّل';

  @override
  String get ayetDuvarPermOpen => 'افتح الإعدادات';

  @override
  String get ayetDuvarPermTitle => 'ليتغير في وقته تمامًا';

  @override
  String get ayetDuvarPreparing => 'جارٍ تجهيز الآيات…';

  @override
  String get ayetDuvarPreview => 'خلفيتك القادمة';

  @override
  String get ayetDuvarShortcutSub => 'آية جديدة على شاشتك في كل وقت صلاة';

  @override
  String get ayetDuvarSlotAksam => 'وقت المغرب';

  @override
  String get ayetDuvarSlotIkindi => 'وقت العصر';

  @override
  String get ayetDuvarSlotImsak => 'وقت الفجر';

  @override
  String get ayetDuvarSlotOgle => 'وقت الظهر';

  @override
  String get ayetDuvarSlotYatsi => 'وقت العشاء';

  @override
  String get ayetDuvarSource => 'النص العربي من quran.com.';

  @override
  String get ayetDuvarStyle => 'الصورة';

  @override
  String get ayetDuvarStyleMix => 'مختلط';

  @override
  String get ayetDuvarStyleMixSub => 'السماء والصور بالتناوب';

  @override
  String get ayetDuvarStylePhoto => 'صور الأماكن المقدسة';

  @override
  String get ayetDuvarStylePhotoSub =>
      'المسجد الحرام، المسجد النبوي، قباء، حراء…';

  @override
  String get ayetDuvarStyleSky => 'سماء الوقت';

  @override
  String get ayetDuvarStyleSkySub =>
      'الفجر صباحًا، والغروب مغربًا، والهلال عشاءً';

  @override
  String get ayetDuvarTarget => 'أين تظهر؟';

  @override
  String get ayetDuvarTargetBoth => 'كلاهما';

  @override
  String get ayetDuvarTargetHome => 'الشاشة الرئيسية';

  @override
  String get ayetDuvarTargetLock => 'شاشة القفل';

  @override
  String get ayetDuvarTitle => 'آيات الأوقات';

  @override
  String get ayetDuvarUpcoming => 'الأوقات القادمة';

  @override
  String get bireyselAccountBadge => 'حساب فردي';

  @override
  String get bireyselAgencyOnlyBody =>
      'تُقدَّم هذه الميزة للحجاج المسافرين مع الوكالات المتعاقدة.';

  @override
  String get bireyselAgencyOnlyTitle => 'خاص بحجاج الوكالات';

  @override
  String get bireyselAppleContinue => 'تسجيل الدخول باستخدام Apple';

  @override
  String get bireyselAppleErrUnavailable =>
      'تسجيل الدخول باستخدام Apple غير متاح حاليًا. يرجى المحاولة لاحقًا.';

  @override
  String get bireyselConsentSaveFailed =>
      'تعذّر حفظ تفضيلك. يرجى المحاولة مرة أخرى.';

  @override
  String get bireyselDeleteAccount => 'حذف حسابي';

  @override
  String get bireyselDeleteAccountSub => 'يُحذف حسابك وبياناتك نهائيًا';

  @override
  String get bireyselDeleteAuthPartial =>
      'حُذفت بياناتك لكن تعذّر إغلاق سجل الحساب؛ سجّل الدخول مرة أخرى ثم ألغِ ليُحذف بالكامل.';

  @override
  String get bireyselDeleteConfirmBody =>
      'سيتم حذف حسابك وبيانات ملفك الشخصي ومجموعات الختمة الجماعية التي أنشأتها نهائيًا، وستغادر المجموعات التي انضممت إليها. لا يمكن التراجع عن ذلك.\n\nسيُطلب منك التحقق مرة أخرى بحساب Google للمتابعة.';

  @override
  String get bireyselDeleteConfirmButton => 'حذف نهائي';

  @override
  String get bireyselDeleteConfirmTitle => 'هل تريد حذف حسابك؟';

  @override
  String get bireyselDeleteFailed =>
      'تعذّر حذف الحساب. يرجى المحاولة مرة أخرى.';

  @override
  String get bireyselDeleteHatimFailed =>
      'تعذّر الخروج من مجموعات الختمة الجماعية؛ لم يُحذف حسابك. يرجى المحاولة مرة أخرى.';

  @override
  String get bireyselDeleteOffline =>
      'يلزم الاتصال بالإنترنت لحذف حسابك. يرجى التحقق من الاتصال والمحاولة مرة أخرى.';

  @override
  String get bireyselDeleteRecentLogin =>
      'لأسباب أمنية، سجّل الخروج ثم سجّل الدخول مجددًا وحاول مرة أخرى.';

  @override
  String get bireyselDeleteWrongAccount =>
      'يرجى اختيار حساب Google الذي تستخدمه في هذا التطبيق.';

  @override
  String get bireyselDeleted => 'تم حذف حسابك.';

  @override
  String get bireyselDeleting => 'جارٍ حذف حسابك…';

  @override
  String get bireyselEmail => 'البريد الإلكتروني';

  @override
  String get bireyselErrAccountExists =>
      'عنوان البريد الإلكتروني هذا مسجّل بطريقة دخول أخرى.';

  @override
  String get bireyselErrEmailUnverified =>
      'عنوان البريد الإلكتروني لحساب Google الخاص بك غير مُتحقَّق منه.';

  @override
  String get bireyselErrGeneric =>
      'تعذّر تسجيل الدخول باستخدام Google. يرجى المحاولة مرة أخرى.';

  @override
  String get bireyselErrUnavailable =>
      'تسجيل الدخول باستخدام Google غير متاح حاليًا. يرجى المحاولة لاحقًا.';

  @override
  String get bireyselGoogleContinue => 'المتابعة باستخدام Google';

  @override
  String get bireyselJoinAgency => 'الانضمام إلى وكالتي';

  @override
  String get bireyselJoinAgencySnack => 'ستتوفر هذه الميزة قريبًا.';

  @override
  String get bireyselJoinAgencySub =>
      'اربط حسابك بوكالتك لتظهر تفاصيل رحلتك في التطبيق';

  @override
  String get bireyselLocationConsentBody =>
      'اختياري. تسمح للميزات التي تحتاج إلى موقعك؛ ويمكنك تغيير ذلك في أي وقت من الملف الشخصي.';

  @override
  String get bireyselLocationConsentTitle => 'موافقة صريحة على استخدام الموقع';

  @override
  String get bireyselNameError => 'يجب أن يكون الاسم الكامل بين 2 و60 حرفًا';

  @override
  String get bireyselNameLabel => 'الاسم الكامل';

  @override
  String get bireyselOrDivider =>
      'أو سجّل الدخول بالبيانات التي قدّمتها وكالتك';

  @override
  String get bireyselRegisterButton => 'إكمال التسجيل';

  @override
  String get bireyselRegisterFailed =>
      'تعذّر إكمال التسجيل. يرجى المحاولة مرة أخرى.';

  @override
  String get bireyselRegisterIntro =>
      'مرحبًا بك! نحتاج إلى بعض المعلومات لإنشاء حسابك.';

  @override
  String get bireyselRegisterTitle => 'إكمال التسجيل';

  @override
  String bireyselSignedInAs(String email) {
    return 'حساب Google: $email';
  }

  @override
  String bireyselSignedInAsApple(String email) {
    return 'حساب Apple: $email';
  }

  @override
  String get camiApprove => 'موافقة ونشر';

  @override
  String get camiArchitect => 'المعماري';

  @override
  String camiAway(String d) {
    return '$d';
  }

  @override
  String get camiBuilt => 'سنة البناء';

  @override
  String get camiCall => 'اتصال';

  @override
  String get camiCapacity => 'السعة';

  @override
  String camiCapacityValue(String v) {
    return '$v شخص';
  }

  @override
  String get camiClosest => 'أقرب مسجد';

  @override
  String get camiDenomination => 'المذهب';

  @override
  String get camiDirections => 'الاتجاهات';

  @override
  String get camiEditInfo => 'تعديل المعلومات';

  @override
  String get camiFeatAblution => 'الوضوء / دورات المياه';

  @override
  String get camiFeatAc => 'تكييف / تدفئة';

  @override
  String get camiFeatAccessible => 'وصول ذوي الإعاقة';

  @override
  String get camiFeatFuneral => 'مغسلة الموتى';

  @override
  String get camiFeatKids => 'ركن الأطفال';

  @override
  String get camiFeatLibrary => 'مكتبة';

  @override
  String get camiFeatParking => 'موقف سيارات';

  @override
  String get camiFeatQuranCourse => 'دورة القرآن';

  @override
  String get camiFeatWomen => 'مصلى النساء';

  @override
  String get camiFeatYouth => 'مركز الشباب';

  @override
  String get camiFeatures => 'مرافق المسجد';

  @override
  String get camiFoundation => 'الوقف / الجمعية';

  @override
  String get camiFoundationName => 'اسم الوقف / الجمعية';

  @override
  String get camiGo => 'الاتجاهات';

  @override
  String get camiHistory => 'نبذة تاريخية';

  @override
  String get camiIbanCopied => 'تم نسخ رقم الآيبان';

  @override
  String get camiInfoPublished => 'تم نشر معلومات المسجد';

  @override
  String get camiLibraryReading => 'مكتبة / قاعة مطالعة';

  @override
  String get camiLoadError => 'تعذر تحميل المساجد. تحقق من اتصال الإنترنت.';

  @override
  String get camiLoginRequired => 'سجّل الدخول لإضافة معلومات.';

  @override
  String get camiNearby => 'المرافق القريبة';

  @override
  String get camiNearbyFoundations => 'أوقاف وجمعيات قريبة';

  @override
  String get camiNearestTitle => 'أقرب مسجد';

  @override
  String get camiNoFeatureInfo =>
      'لا توجد معلومات بعد عن هذا المسجد. يمكنك إضافتها أدناه.';

  @override
  String get camiNoFoundationInfo => 'لا توجد معلومات عن وقف أو جمعية.';

  @override
  String get camiNoNearbyRecord => 'لا يوجد مكان مسجل قريب.';

  @override
  String get camiNoneFound => 'لم يتم العثور على مساجد قريبة.';

  @override
  String get camiNotes => 'معلومات إضافية';

  @override
  String get camiNotesHint => 'خطبة الجمعة، الجماعة، المواصلات…';

  @override
  String get camiOpenAppSettings => 'فتح إعدادات التطبيق';

  @override
  String get camiOpenLocationSettings => 'فتح إعدادات الموقع';

  @override
  String get camiOperator => 'الجهة المشرفة';

  @override
  String camiParkCapacity(int n) {
    return '$n سيارة';
  }

  @override
  String get camiParkFree => 'مجاني';

  @override
  String get camiParkMulti => 'متعدد الطوابق';

  @override
  String get camiParkPaid => 'مدفوع';

  @override
  String get camiParkPrivate => 'خاص';

  @override
  String get camiParkUnderground => 'تحت الأرض';

  @override
  String camiPendingSuggestions(int n) {
    return 'اقتراحات معلقة ($n)';
  }

  @override
  String get camiPhone => 'الهاتف';

  @override
  String get camiPublish => 'نشر';

  @override
  String get camiReadMore => 'اقرأ المزيد';

  @override
  String get camiReject => 'رفض';

  @override
  String get camiSaveError => 'تعذر الحفظ، حاول مجددًا.';

  @override
  String get camiSearching => 'جارٍ البحث عن المساجد القريبة…';

  @override
  String get camiSendSuggestion => 'إرسال اقتراح';

  @override
  String get camiShare => 'مشاركة';

  @override
  String get camiShortcutSub => 'حسب موقعك';

  @override
  String get camiSourceNote =>
      'البيانات: مساهمو OpenStreetMap وويكيبيديا ومستخدمو Rihven. يمكنك تصحيح المعلومات.';

  @override
  String get camiSuggestInfo => 'إضافة / تصحيح معلومات';

  @override
  String get camiSuggestNote => 'تُنشر معلوماتك بعد موافقة المشرف.';

  @override
  String get camiSuggestionSent => 'تم إرسال اقتراحك، شكرًا!';

  @override
  String get camiToilets => 'دورات مياه عامة';

  @override
  String get camiUnnamed => 'مسجد';

  @override
  String camiWalkMinutes(int dk) {
    return '$dk د مشياً';
  }

  @override
  String get camiWater => 'نافورة / مياه شرب';

  @override
  String get camiWebsite => 'الموقع الإلكتروني';

  @override
  String get canliBadge => 'مباشر';

  @override
  String get canliCardSubtitle => 'بث مباشر على مدار الساعة من مكة والمدينة';

  @override
  String get canliChannelMecca => 'قناة القرآن الكريم — القناة الرسمية';

  @override
  String get canliChannelMedina =>
      'قناة السنة النبوية — القناة الرسمية (هيئة الإذاعة والتلفزيون)';

  @override
  String get canliDataNote =>
      'يُفتح البث على قناة YouTube الرسمية ويتطلب الإنترنت. قد يستهلك مئات الميغابايت في الساعة بالجودة العالية.';

  @override
  String get canliError => 'تعذّر فتح البث الآن.';

  @override
  String get canliFullscreen => 'ملء الشاشة';

  @override
  String get canliOfficialNote =>
      'لا تستضيف Rıhven البث، بل توجّه إلى القناة الرسمية فقط.';

  @override
  String get canliPaused => 'متوقف';

  @override
  String get canliPausedLong => 'البث متوقف مؤقتًا';

  @override
  String get canliTitle => 'الحرمين مباشر';

  @override
  String get canliWatch => 'شاهد البث على القناة الرسمية';

  @override
  String get ccActAgencyCreate => 'تمت إضافة وكالة';

  @override
  String get ccActAgencyDelete => 'تم حذف وكالة';

  @override
  String get ccActAgencyUpdate => 'تم تحديث وكالة';

  @override
  String get ccActContentUpdate => 'حدّث المحتوى';

  @override
  String get ccActCouponCreate => 'تم إنشاء قسيمة';

  @override
  String get ccActCouponDelete => 'تم حذف قسيمة';

  @override
  String get ccActCouponUpdate => 'تم تحديث قسيمة';

  @override
  String get ccActEntitlementUpdate => 'حدّث حق الباقة';

  @override
  String get ccActFinanceSettings => 'تم تغيير إعدادات المالية';

  @override
  String get ccActHatimModerate => 'إشراف على الختمة الجماعية';

  @override
  String get ccActMerchantCreate => 'تم إنشاء حساب تاجر';

  @override
  String get ccActMessageSend => 'تم إرسال رسالة إلى وكالة';

  @override
  String get ccActPaymentsToggle => 'غيّر مفتاح الدفع التجريبي';

  @override
  String get ccActPlatformSettings => 'حدّث إعدادات المنصة';

  @override
  String get ccActPointsBulk => 'تم تحميل نقاط بالجملة';

  @override
  String get ccActPointsGrant => 'تم تعديل النقاط';

  @override
  String get ccActPointsRevert => 'تم التراجع عن تعديل النقاط';

  @override
  String get ccActReviewModerate => 'إشراف على التقييمات';

  @override
  String get ccActRiskReview => 'تمت مراجعة تنبيه مخاطر';

  @override
  String get ccActRoleChange => 'تم تغيير الدور';

  @override
  String get ccActSettlementPaid => 'تم دفع المستحقات';

  @override
  String get ccActSettlementUpdate => 'تم تحديث المستحقات';

  @override
  String get ccActShopCreate => 'تمت إضافة متجر';

  @override
  String get ccActShopDelete => 'تم حذف متجر';

  @override
  String get ccActShopToggle => 'تغيرت حالة المتجر';

  @override
  String get ccActShopUpdate => 'تم تحديث متجر';

  @override
  String get ccActTxCancel => 'تم إلغاء معاملة';

  @override
  String get ccActUserCreate => 'تم إنشاء مستخدم';

  @override
  String get ccActUserDelete => 'تم حذف مستخدم';

  @override
  String get ccActUserUpdate => 'تم تحديث مستخدم';

  @override
  String ccAgoDays(int count) {
    return 'قبل $count يوم';
  }

  @override
  String ccAgoHours(int count) {
    return 'قبل $count ساعة';
  }

  @override
  String ccAgoMinutes(int count) {
    return 'قبل $count دقيقة';
  }

  @override
  String get ccAgoNow => 'الآن';

  @override
  String get ccAnAvgBasket => 'متوسط السلة';

  @override
  String get ccAnAvgRating => 'متوسط التقييم';

  @override
  String get ccAnBusyHours => 'أوقات الذروة خلال اليوم';

  @override
  String get ccAnCancelRate => 'نسبة الإلغاء';

  @override
  String get ccAnCommission => 'العمولة';

  @override
  String get ccAnCommissionGenerated => 'العمولة المحققة';

  @override
  String get ccAnComplaintBadge => 'شكوى';

  @override
  String get ccAnComplaints => 'الشكاوى';

  @override
  String get ccAnConversion => 'التحويل (المعاملات / المشاهدات)';

  @override
  String get ccAnConversionShort => 'التحويل';

  @override
  String get ccAnCouponDiscount => 'خصم القسيمة';

  @override
  String get ccAnDailySales => 'المبيعات اليومية';

  @override
  String get ccAnDailyVolume => 'صافي الحجم اليومي';

  @override
  String get ccAnDau => 'النشطون يوميًا (DAU)';

  @override
  String get ccAnDiscount => 'خصم التاجر';

  @override
  String get ccAnGross => 'إجمالي المبيعات';

  @override
  String get ccAnGuest => 'ضيف';

  @override
  String get ccAnInactive => 'غير نشط';

  @override
  String get ccAnLatestReviews => 'أحدث التقييمات والشكاوى';

  @override
  String get ccAnLoadError => 'تعذر تحميل البيانات. اسحب للأسفل للتحديث.';

  @override
  String get ccAnMau => 'النشطون شهريًا (MAU)';

  @override
  String get ccAnMonthlyNewUsers => 'المستخدمون الجدد شهريًا (آخر 12 شهرًا)';

  @override
  String get ccAnMonthlyVolume => 'صافي الحجم الشهري';

  @override
  String get ccAnMostViewed => 'أكثر التجار مشاهدة';

  @override
  String get ccAnMpAll => 'جميع التجار';

  @override
  String get ccAnMpPodium => 'التجار الأكثر شعبية';

  @override
  String get ccAnMpSubtitle => 'المبيعات والتقييمات والشكاوى والتحويل';

  @override
  String get ccAnMpTitle => 'أداء التجار';

  @override
  String get ccAnNet => 'صافي المبيعات';

  @override
  String get ccAnNewUsers => 'مستخدمون جدد في الفترة';

  @override
  String get ccAnNoAccess => 'ليس لديك صلاحية الوصول إلى هذا القسم.';

  @override
  String get ccAnNoAgency => 'بدون وكالة';

  @override
  String get ccAnNoComment => '(بدون تعليق)';

  @override
  String get ccAnNoData => 'لا توجد بيانات في هذه الفترة.';

  @override
  String get ccAnNoReviews => 'لا توجد تقييمات في هذه الفترة.';

  @override
  String get ccAnNoShops => 'لا يوجد تجار متعاقدون بعد.';

  @override
  String get ccAnOpenMerchantPerf => 'أداء التجار';

  @override
  String get ccAnPayCard => 'بطاقة';

  @override
  String get ccAnPayCash => 'نقدًا';

  @override
  String get ccAnPayPoints => 'نقاط';

  @override
  String get ccAnPaymentSplit => 'توزيع طرق الدفع';

  @override
  String get ccAnPeriodAll => 'الكل';

  @override
  String get ccAnPeriodMonth => '30 يومًا';

  @override
  String get ccAnPeriodQuarter => '90 يومًا';

  @override
  String get ccAnPeriodToday => 'اليوم';

  @override
  String get ccAnPeriodWeek => '7 أيام';

  @override
  String get ccAnPeriodYear => 'سنة';

  @override
  String get ccAnPointsEarned => 'النقاط المكتسبة';

  @override
  String get ccAnPointsFlow => 'تدفق النقاط';

  @override
  String get ccAnPointsNet => 'صافي النقاط';

  @override
  String get ccAnPointsSpent => 'النقاط المستخدمة';

  @override
  String get ccAnRatingDist => 'توزيع التقييمات';

  @override
  String get ccAnRefresh => 'تحديث';

  @override
  String ccAnReviewCount(int count) {
    return '$count تقييم';
  }

  @override
  String get ccAnRoleAgencyAdmin => 'مسؤول الوكالة';

  @override
  String get ccAnRoleFinance => 'المحاسبة';

  @override
  String get ccAnRoleGuest => 'ضيف';

  @override
  String get ccAnRoleManager => 'مشرف';

  @override
  String get ccAnRoleMerchant => 'تاجر';

  @override
  String get ccAnRoleOther => 'أخرى';

  @override
  String get ccAnRoleSuperAdmin => 'المشرف العام';

  @override
  String get ccAnRoleSupport => 'الدعم';

  @override
  String get ccAnSecTrends => 'الاتجاهات';

  @override
  String get ccAnSecUsage => 'الاستخدام';

  @override
  String get ccAnSecVolume => 'حجم المعاملات';

  @override
  String ccAnShopsCount(int count) {
    return '$count متجر';
  }

  @override
  String get ccAnSortComplaints => 'الشكاوى';

  @override
  String get ccAnSortRating => 'التقييم';

  @override
  String get ccAnSortRevenue => 'الإيرادات';

  @override
  String get ccAnSortTx => 'المعاملات';

  @override
  String get ccAnSortViews => 'المشاهدات';

  @override
  String get ccAnStickiness => 'الالتزام (DAU/MAU)';

  @override
  String get ccAnSubtitle => 'الاستخدام وحجم المعاملات والاتجاهات';

  @override
  String get ccAnTitle => 'التحليلات وذكاء الأعمال';

  @override
  String get ccAnTopCategories => 'الإيرادات حسب الفئة';

  @override
  String get ccAnTopShopsByRevenue => 'أعلى التجار إيرادًا';

  @override
  String get ccAnTopShopsByTx => 'أكثر التجار معاملات';

  @override
  String get ccAnTotalUsers => 'إجمالي المستخدمين';

  @override
  String get ccAnTxCount => 'عدد المعاملات';

  @override
  String ccAnTxCountShort(int count) {
    return '$count معاملة';
  }

  @override
  String get ccAnUsersByAgency => 'المستخدمون حسب الوكالة';

  @override
  String get ccAnUsersByRole => 'المستخدمون حسب الدور';

  @override
  String ccAnUsersCount(int count) {
    return '$count مستخدم';
  }

  @override
  String get ccAnViews => 'المشاهدات';

  @override
  String get ccAnViewsNote => 'عدد المشاهدات يشمل كل الأوقات.';

  @override
  String ccAnViewsShort(int count) {
    return '$count مشاهدة';
  }

  @override
  String get ccAnWau => 'النشطون أسبوعيًا (WAU)';

  @override
  String get ccAuditCatAgency => 'الوكالات';

  @override
  String get ccAuditCatAll => 'الكل';

  @override
  String get ccAuditCatCoupon => 'القسائم';

  @override
  String get ccAuditCatFinance => 'المالية';

  @override
  String get ccAuditCatMessage => 'الرسائل';

  @override
  String get ccAuditCatPlatform => 'المنصة';

  @override
  String get ccAuditCatPoints => 'النقاط';

  @override
  String get ccAuditCatRisk => 'المخاطر';

  @override
  String get ccAuditCatShop => 'التاجر/المتجر';

  @override
  String get ccAuditCatUser => 'المستخدمون';

  @override
  String get ccAuditDetails => 'التفاصيل';

  @override
  String get ccAuditEmpty => 'لا توجد سجلات مطابقة';

  @override
  String get ccAuditLoadMore => 'تحميل المزيد';

  @override
  String get ccAuditSearchActor => 'ابحث عن المنفذ';

  @override
  String ccAuditShown(int count) {
    return '$count سجل';
  }

  @override
  String get ccAuditSubtitle => 'من فعل ماذا ومتى';

  @override
  String get ccAuditTarget => 'الهدف';

  @override
  String get ccAuditTitle => 'سجل التدقيق';

  @override
  String get ccAuditUnknownActor => 'غير معروف';

  @override
  String get ccCancel => 'إلغاء';

  @override
  String ccCpnActivatedOk(String code) {
    return 'تم تفعيل $code.';
  }

  @override
  String get ccCpnActive => 'فعالة';

  @override
  String get ccCpnActiveHelp =>
      'القسائم غير المفعلة مخفية عن الضيوف ولا يمكن استخدامها.';

  @override
  String get ccCpnAgency => 'الوكالة';

  @override
  String get ccCpnAllAgencies => 'كل الوكالات';

  @override
  String get ccCpnAllShops => 'كل المتاجر';

  @override
  String get ccCpnCode => 'رمز القسيمة';

  @override
  String get ccCpnCodeHelp =>
      'أحرف كبيرة وأرقام، من 4 إلى 16 حرفًا. لا يمكن تغييره لاحقًا.';

  @override
  String get ccCpnCodeInvalid => 'من 4 إلى 16 حرفًا، A–Z و0–9 فقط.';

  @override
  String get ccCpnCodeLocked => 'الرمز هو معرّف القسيمة ولا يمكن تغييره.';

  @override
  String get ccCpnCodeSuggest => 'اقتراح رمز';

  @override
  String get ccCpnCodeTaken => 'هذا الرمز مستخدم بالفعل. اختر رمزًا آخر.';

  @override
  String get ccCpnCreate => 'إنشاء القسيمة';

  @override
  String ccCpnCreatedOk(String code) {
    return 'تم إنشاء القسيمة $code.';
  }

  @override
  String get ccCpnDates => 'تواريخ الصلاحية';

  @override
  String get ccCpnDeactivate => 'إلغاء التفعيل';

  @override
  String ccCpnDeactivatedOk(String code) {
    return 'تم إلغاء تفعيل $code.';
  }

  @override
  String get ccCpnDelete => 'حذف';

  @override
  String ccCpnDeleteBlockedBody(int count) {
    return 'استُخدمت هذه القسيمة $count مرة. تُحفظ لأغراض التقارير؛ يمكنك إلغاء تفعيلها بدلاً من ذلك.';
  }

  @override
  String get ccCpnDeleteBlockedTitle => 'لا يمكن حذف قسيمة مستخدمة';

  @override
  String ccCpnDeleteBody(String code) {
    return 'سيتم حذف $code نهائيًا.';
  }

  @override
  String get ccCpnDeleteTitle => 'حذف القسيمة؟';

  @override
  String ccCpnDeletedOk(String code) {
    return 'تم حذف $code.';
  }

  @override
  String get ccCpnDescription => 'الوصف (اختياري)';

  @override
  String get ccCpnEdit => 'تعديل';

  @override
  String get ccCpnEditTitle => 'تعديل القسيمة';

  @override
  String get ccCpnEmpty => 'لا توجد قسائم بعد. أنشئ حملتك الأولى!';

  @override
  String get ccCpnFilterAll => 'الكل';

  @override
  String ccCpnGiven(String amount) {
    return 'الخصم الممنوح: $amount';
  }

  @override
  String get ccCpnKpiActive => 'القسائم الفعالة';

  @override
  String get ccCpnKpiDiscount => 'إجمالي الخصم الممنوح';

  @override
  String get ccCpnKpiGuests => 'الضيوف المستخدمون';

  @override
  String get ccCpnKpiUses => 'إجمالي الاستخدام';

  @override
  String get ccCpnLoadError => 'تعذر تحميل القسائم.';

  @override
  String get ccCpnMaxDiscount => 'سقف الخصم';

  @override
  String get ccCpnMaxUses => 'حد الاستخدام الإجمالي';

  @override
  String ccCpnMaxUsesBelowUsed(int used) {
    return 'لا يمكن أن يقل الحد عن الاستخدام الحالي ($used).';
  }

  @override
  String get ccCpnMaxUsesHelp =>
      'فارغ/0 = غير محدود. يمكن لكل ضيف استخدام القسيمة مرة واحدة.';

  @override
  String ccCpnMinShort(String amount) {
    return 'الحد الأدنى $amount';
  }

  @override
  String get ccCpnMinSpend => 'الحد الأدنى للشراء';

  @override
  String get ccCpnNew => 'قسيمة جديدة';

  @override
  String get ccCpnNewTitle => 'قسيمة جديدة';

  @override
  String get ccCpnNoMatch => 'لا توجد قسائم مطابقة لهذا الفلتر.';

  @override
  String get ccCpnNoRedemptions => 'لم تُستخدم هذه القسيمة بعد.';

  @override
  String get ccCpnOncePerGuest =>
      'يُطبق خصم القسيمة بعد خصم المتجر؛ ولا ينخفض المبلغ المستحق عن الصفر.';

  @override
  String get ccCpnPercentMax => 'النسبة 100 كحد أقصى.';

  @override
  String get ccCpnReadOnly => 'للقراءة فقط';

  @override
  String get ccCpnRedemptions => 'الاستخدامات';

  @override
  String get ccCpnRequired => 'هذا الحقل إلزامي.';

  @override
  String get ccCpnSave => 'حفظ التغييرات';

  @override
  String get ccCpnSaveError => 'تعذر إتمام العملية. يرجى المحاولة مرة أخرى.';

  @override
  String get ccCpnSectionBasics => 'بيانات القسيمة';

  @override
  String get ccCpnSectionDiscount => 'الخصم';

  @override
  String get ccCpnSectionScope => 'الصلاحية';

  @override
  String get ccCpnShop => 'المتجر';

  @override
  String get ccCpnStatAvg => 'متوسط الخصم';

  @override
  String get ccCpnStatTotal => 'إجمالي الخصم';

  @override
  String get ccCpnStatUntil => 'صالحة حتى';

  @override
  String get ccCpnStatUses => 'الاستخدامات';

  @override
  String get ccCpnStatusActive => 'فعالة';

  @override
  String get ccCpnStatusExhausted => 'نفدت';

  @override
  String get ccCpnStatusExpired => 'منتهية';

  @override
  String get ccCpnStatusInactive => 'غير مفعلة';

  @override
  String get ccCpnStatusScheduled => 'لم تبدأ';

  @override
  String get ccCpnSubtitle => 'قسائم الحملات والخصومات';

  @override
  String get ccCpnTitle => 'القسائم';

  @override
  String get ccCpnTitleField => 'العنوان';

  @override
  String get ccCpnTitleHint => 'مثال: خصم الترحيب';

  @override
  String get ccCpnTypeFixed => 'مبلغ ثابت';

  @override
  String get ccCpnTypePercent => 'نسبة مئوية';

  @override
  String ccCpnUpTo(String amount) {
    return 'بحد أقصى $amount';
  }

  @override
  String ccCpnUpdatedOk(String code) {
    return 'تم تحديث القسيمة $code.';
  }

  @override
  String ccCpnUsesUnlimited(int count) {
    return '$count استخدام · غير محدود';
  }

  @override
  String get ccCpnValue => 'قيمة الخصم';

  @override
  String get ccCpnValueInvalid => 'أدخل قيمة أكبر من 0.';

  @override
  String get ccCpnZeroNoCap => 'فارغ/0 = بلا سقف';

  @override
  String get ccCpnZeroNone => 'فارغ/0 = بلا حد أدنى';

  @override
  String get ccFinActionError => 'فشلت العملية';

  @override
  String get ccFinAgencyEmpty => 'لا توجد حصة للوكالات في هذه الفترة';

  @override
  String get ccFinAgencyExplain =>
      'تحصل كل وكالة على حصتها من عمولة مشتريات ضيوفها.';

  @override
  String ccFinAgencySub(int count, String net) {
    return '$count معاملة · صافي $net';
  }

  @override
  String get ccFinAllAgencies => 'متاح لجميع الوكالات';

  @override
  String get ccFinCancel => 'إلغاء';

  @override
  String get ccFinColAgency => 'الوكالة';

  @override
  String get ccFinColCommission => 'العمولة';

  @override
  String get ccFinColCoupon => 'القسيمة';

  @override
  String get ccFinColDate => 'التاريخ';

  @override
  String get ccFinColDiscount => 'الخصم';

  @override
  String get ccFinColGross => 'الإجمالي';

  @override
  String get ccFinColGuest => 'الضيف';

  @override
  String get ccFinColNet => 'الصافي';

  @override
  String get ccFinColPeriod => 'الفترة';

  @override
  String get ccFinColPlatform => 'المنصة';

  @override
  String get ccFinColRate => 'العمولة %';

  @override
  String get ccFinColStatus => 'الحالة';

  @override
  String get ccFinColTx => 'المعاملات';

  @override
  String get ccFinCopyAllCsv => 'نسخ الفترة كاملة بصيغة CSV';

  @override
  String get ccFinCsvCopied => 'تم نسخ CSV إلى الحافظة';

  @override
  String get ccFinDailyChart => 'العمولة اليومية';

  @override
  String get ccFinEmpty => 'لا توجد معاملات في هذه الفترة';

  @override
  String get ccFinGenerate => 'إنشاء/تحديث الفترة';

  @override
  String ccFinGenerateConfirm(String month) {
    return 'هل تريد إنشاء سجلات المستحقات لفترة $month؟ لن تتغير مبالغ السجلات المدفوعة.';
  }

  @override
  String ccFinGenerateDone(int count) {
    return 'تم تحديث مستحقات $count متجر';
  }

  @override
  String get ccFinGenerateFirst => 'أنشئ الفترة أولًا';

  @override
  String get ccFinKpiAgency => 'حصة الوكالة';

  @override
  String get ccFinKpiCommission => 'إجمالي العمولة';

  @override
  String get ccFinKpiCoupon => 'خصم القسيمة';

  @override
  String get ccFinKpiDiscount => 'خصم التاجر';

  @override
  String get ccFinKpiGross => 'إجمالي المبيعات';

  @override
  String get ccFinKpiNet => 'صافي المبيعات';

  @override
  String get ccFinKpiPlatform => 'حصة المنصة';

  @override
  String get ccFinKpiTxCount => 'عدد المعاملات';

  @override
  String get ccFinLoadError => 'تعذر تحميل البيانات المالية';

  @override
  String get ccFinMarkPaid => 'تعيين كمدفوع';

  @override
  String get ccFinMarkPaidTitle => 'سجل الدفع';

  @override
  String get ccFinMarkedPaid => 'تم التعيين كمدفوع';

  @override
  String get ccFinNextMonth => 'الشهر التالي';

  @override
  String get ccFinNoteHint => 'ملاحظة (اختياري)';

  @override
  String ccFinPaidCount(int paid, int total) {
    return '$paid/$total مدفوع';
  }

  @override
  String ccFinPaidDiff(String recorded, int count) {
    return 'الإجماليات الحالية تختلف عن السجل المدفوع (السجل: $recorded، $count معاملة). قد يكون إلغاءً أو تسجيلًا متأخرًا.';
  }

  @override
  String ccFinPaidOn(String date) {
    return 'دُفع: $date';
  }

  @override
  String get ccFinPrevMonth => 'الشهر السابق';

  @override
  String get ccFinProNote =>
      'توزيع المدفوعات وتكامل الفاتورة الإلكترونية في مرحلة خادم Pro';

  @override
  String get ccFinRefresh => 'تحديث';

  @override
  String get ccFinRevert => 'إرجاع إلى قيد الانتظار';

  @override
  String get ccFinRevertConfirm =>
      'هل تريد إعادة هذا الاستحقاق إلى حالة \'قيد الانتظار\'؟';

  @override
  String get ccFinReverted => 'أُعيد إلى قيد الانتظار';

  @override
  String get ccFinSave => 'حفظ';

  @override
  String get ccFinSettingsDefault =>
      'لا يوجد إعداد محفوظ؛ تُستخدم القيمة الافتراضية 50%';

  @override
  String get ccFinSettingsDialogTitle => 'حصة المنصة (%)';

  @override
  String get ccFinSettingsEdit => 'تعديل';

  @override
  String ccFinSettingsExplain(int platform, int agency) {
    return 'يذهب $platform% من العمولة المحصلة من التجار إلى المنصة، والباقي $agency% إلى الوكالة.';
  }

  @override
  String get ccFinSettingsInvalid => 'أدخل رقمًا بين 0 و100';

  @override
  String get ccFinSettingsSaved => 'تم تحديث حصة المنصة';

  @override
  String get ccFinSettingsTitle => 'حصة المنصة';

  @override
  String get ccFinStatement => 'الكشف';

  @override
  String get ccFinStatusNone => 'لم يُنشأ';

  @override
  String get ccFinStatusPaid => 'مدفوع';

  @override
  String get ccFinStatusPending => 'قيد الانتظار';

  @override
  String get ccFinStmtAgency => 'الوكالة';

  @override
  String get ccFinStmtCopyCsv => 'نسخ (CSV)';

  @override
  String get ccFinStmtFooter =>
      'هذا المستند للعلم فقط ولا يُعد مستندًا ماليًا.';

  @override
  String get ccFinStmtIssued => 'تاريخ الإصدار';

  @override
  String get ccFinStmtLines => 'تفاصيل المعاملات';

  @override
  String get ccFinStmtMerchantCode => 'رمز التاجر';

  @override
  String get ccFinStmtNo => 'رقم الكشف';

  @override
  String get ccFinStmtNote => 'ملاحظة';

  @override
  String get ccFinStmtPayable => 'العمولة المستحقة على التاجر';

  @override
  String get ccFinStmtPeriod => 'الفترة';

  @override
  String get ccFinStmtPlatform => 'Rıhven · برنامج التجار المتعاقدين';

  @override
  String get ccFinStmtRate => 'نسبة العمولة';

  @override
  String get ccFinStmtShop => 'المتجر';

  @override
  String get ccFinStmtStampPaid => 'مدفوع';

  @override
  String get ccFinStmtStampPending => 'قيد الانتظار';

  @override
  String get ccFinStmtTitle => 'كشف المستحقات';

  @override
  String get ccFinStmtTotals => 'الإجماليات';

  @override
  String get ccFinSubtitle => 'عمولات التجار وإغلاق الفترة';

  @override
  String get ccFinTabAgencies => 'حصص الوكالات';

  @override
  String get ccFinTabShops => 'مستحقات التجار';

  @override
  String get ccFinTitle => 'المالية والمستحقات';

  @override
  String get ccFinTotalsTitle => 'إجماليات الفترة';

  @override
  String get ccFinUnknownAgency => 'بدون وكالة';

  @override
  String get ccGreetingDay => 'طاب يومك';

  @override
  String get ccGreetingEvening => 'مساء الخير';

  @override
  String get ccGreetingMorning => 'صباح الخير';

  @override
  String get ccKpiAgencies => 'الوكالات';

  @override
  String get ccKpiDau => 'المستخدمون النشطون يوميًا';

  @override
  String get ccKpiOpenMessages => 'رسائل وكالات غير مقروءة';

  @override
  String get ccKpiShops => 'المتاجر النشطة';

  @override
  String get ccKpiTx30 => 'المعاملات (30 يومًا)';

  @override
  String get ccKpiUsers => 'المستخدمون';

  @override
  String get ccKpiVolume30 => 'حجم المعاملات آخر 30 يومًا';

  @override
  String get ccLoadFailed => 'تعذر تحميل البيانات';

  @override
  String get ccLogout => 'تسجيل الخروج';

  @override
  String get ccLogoutConfirm => 'هل أنت متأكد من تسجيل الخروج؟';

  @override
  String get ccLoyActionError => 'تعذر إتمام العملية. يرجى المحاولة مرة أخرى.';

  @override
  String get ccLoyAllAgencies => 'كل الوكالات';

  @override
  String get ccLoyBulkAction => 'نقاط جماعية';

  @override
  String get ccLoyBulkAgency => 'الوكالة';

  @override
  String get ccLoyBulkAllTrips => 'جميع ضيوف الوكالة';

  @override
  String ccLoyBulkConfirm(int count) {
    return 'منح $count ضيف';
  }

  @override
  String get ccLoyBulkNoTargets => 'لا يوجد ضيوف مطابقون للاختيار.';

  @override
  String ccLoyBulkOk(int count, int points) {
    return 'تم منح $points نقطة لـ $count ضيف.';
  }

  @override
  String ccLoyBulkPartial(int done, int total) {
    return 'توقف المنح الجماعي: حصل $done/$total ضيف على النقاط. حاول مرة أخرى للباقين.';
  }

  @override
  String get ccLoyBulkPickAgency => 'اختر وكالة أولاً.';

  @override
  String get ccLoyBulkPointsEach => 'النقاط لكل ضيف';

  @override
  String ccLoyBulkPreview(int count, String total) {
    return 'سيتم منح $total نقطة إجمالًا لـ $count ضيف.';
  }

  @override
  String get ccLoyBulkRunning => 'جارٍ منح النقاط…';

  @override
  String get ccLoyBulkTitle => 'منح نقاط جماعية';

  @override
  String get ccLoyBulkTrip => 'الرحلة (اختياري)';

  @override
  String get ccLoyDeduct => 'خصم نقاط';

  @override
  String get ccLoyDeductTitle => 'خصم نقاط';

  @override
  String ccLoyDeductedOk(int points) {
    return 'تم خصم $points نقطة.';
  }

  @override
  String get ccLoyEarned => 'المكتسبة';

  @override
  String get ccLoyFeedEmpty => 'لا توجد حركات مطابقة لهذا الفلتر.';

  @override
  String get ccLoyFeedTitle => 'أحدث حركات النقاط';

  @override
  String get ccLoyFilterAll => 'الكل';

  @override
  String get ccLoyFilterBulk => 'جماعية';

  @override
  String get ccLoyFilterDeducted => 'المخصومة';

  @override
  String get ccLoyFilterGranted => 'الممنوحة';

  @override
  String get ccLoyFilterReverted => 'المعكوسة';

  @override
  String get ccLoyGrant => 'منح نقاط';

  @override
  String get ccLoyGrantTitle => 'منح نقاط هدية';

  @override
  String ccLoyGrantedOk(int points) {
    return 'تم منح $points نقطة.';
  }

  @override
  String ccLoyGuestCount(int count) {
    return '$count ضيف';
  }

  @override
  String get ccLoyGuestsTitle => 'الضيوف';

  @override
  String get ccLoyHistory => 'سجل النقاط';

  @override
  String get ccLoyHistoryEmpty => 'لا توجد حركات نقاط بعد.';

  @override
  String get ccLoyKpiCirculation => 'إجمالي النقاط المتداولة';

  @override
  String get ccLoyKpiGrantedMonth => 'نقاط ممنوحة يدويًا هذا الشهر';

  @override
  String get ccLoyKpiRedeemed => 'القيمة المدفوعة بالنقاط';

  @override
  String get ccLoyKpiSpent => 'نقاط مصروفة في المتاجر';

  @override
  String get ccLoyLoadError => 'تعذر تحميل بيانات الولاء.';

  @override
  String get ccLoyManual => 'يدوي';

  @override
  String get ccLoyNoGuests => 'لا يوجد ضيوف مطابقون.';

  @override
  String get ccLoyPointsInvalid => 'أدخل عدد نقاط بين 1 و100000.';

  @override
  String get ccLoyPointsUnit => 'نقطة';

  @override
  String get ccLoyReadOnly => 'للقراءة فقط';

  @override
  String get ccLoyReason => 'السبب (إلزامي)';

  @override
  String get ccLoyReasonHintBulk => 'مثال: حملة رمضان';

  @override
  String get ccLoyReasonHintDeduct => 'مثال: تصحيح إدخال خاطئ';

  @override
  String get ccLoyReasonHintGrant => 'مثال: هدية ترحيب';

  @override
  String get ccLoyReasonRequired => 'يرجى كتابة سبب (3 أحرف على الأقل).';

  @override
  String get ccLoyRefresh => 'تحديث';

  @override
  String get ccLoyRevertAction => 'عكس';

  @override
  String ccLoyRevertBody(String guest, String points, String opposite) {
    return 'سيتم عكس حركة $points نقطة للضيف $guest بقيد معاكس قدره $opposite. لا يُحذف القيد الأصلي.';
  }

  @override
  String ccLoyRevertDefaultReason(String reason) {
    return 'عكس: $reason';
  }

  @override
  String get ccLoyRevertTitle => 'عكس حركة النقاط';

  @override
  String get ccLoyRevertedOk => 'تم عكس حركة النقاط.';

  @override
  String get ccLoySearchHint => 'ابحث بالاسم أو رقم الهوية أو الوكالة';

  @override
  String ccLoyShowMore(int count) {
    return 'عرض $count آخرين';
  }

  @override
  String get ccLoySpentShort => 'المصروفة';

  @override
  String get ccLoySubtitle => 'منح وخصم وعكس النقاط';

  @override
  String get ccLoyTagBulk => 'جماعي';

  @override
  String get ccLoyTagCancelled => 'ملغاة';

  @override
  String get ccLoyTagRevert => 'عكس';

  @override
  String get ccLoyTagReverted => 'تم العكس';

  @override
  String get ccLoyTitle => 'نقاط الولاء';

  @override
  String ccLoyWorth(String value) {
    return '≈ بقيمة $value';
  }

  @override
  String get ccModAgencies => 'الوكالات';

  @override
  String get ccModAgenciesDesc => 'قائمة الوكالات والأشخاص والإدارة';

  @override
  String get ccModAgenciesReadDesc => 'عرض الوكالات والأشخاص';

  @override
  String get ccModAnalytics => 'التحليلات';

  @override
  String get ccModAnalyticsDesc => 'النمو والنشاط والاتجاهات';

  @override
  String get ccModAudit => 'سجل التدقيق';

  @override
  String get ccModAuditDesc => 'من فعل ماذا ومتى';

  @override
  String get ccModCoupons => 'الحملات والقسائم';

  @override
  String get ccModCouponsDesc => 'إنشاء القسائم وتتبع استخدامها';

  @override
  String get ccModFinance => 'المالية والمستحقات';

  @override
  String get ccModFinanceDesc => 'العمولات والمستحقات والمدفوعات';

  @override
  String get ccModHatim => 'إشراف الختمة الجماعية';

  @override
  String get ccModHatimDesc => 'مراجعة المجموعات وحذفها وتنظيف الأجزاء اليتيمة';

  @override
  String get ccModLoyalty => 'الولاء والنقاط';

  @override
  String get ccModLoyaltyDesc => 'أرصدة النقاط وحركاتها';

  @override
  String get ccModMerchantPerf => 'أداء التجار';

  @override
  String get ccModMerchantPerfDesc => 'ترتيب الإيرادات والنقاط والرضا';

  @override
  String get ccModMerchantReports => 'تقارير التجار';

  @override
  String get ccModMerchantReportsDesc => 'عمليات الشراء والإلغاءات';

  @override
  String get ccModMessages => 'رسائل الوكالات';

  @override
  String get ccModMessagesDesc => 'المراسلة والإعلانات مع الوكالات';

  @override
  String get ccModPackages => 'موافقات الباقات';

  @override
  String get ccModPackagesDesc =>
      'الباقات الفردية وموافقات الباقة الكاملة والمدد';

  @override
  String get ccModPlatformSettings => 'إعدادات المنصة';

  @override
  String get ccModPlatformSettingsDesc =>
      'الدفع التجريبي والصيانة والتحديث وجهات الدعم';

  @override
  String get ccModPrayer => 'مواقيت الصلاة';

  @override
  String get ccModPrayerDesc => 'تعديل مواقيت مكة والمدينة';

  @override
  String get ccModReviews => 'إشراف التقييمات';

  @override
  String get ccModReviewsDesc => 'مراقبة تقييمات وتعليقات المتاجر';

  @override
  String get ccModRisk => 'المخاطر والاحتيال';

  @override
  String get ccModRiskDesc => 'تنبيهات العمليات المشبوهة';

  @override
  String get ccModShops => 'المتاجر المتعاقدة';

  @override
  String get ccModShopsDesc => 'المتاجر والخصومات وحسابات التجار';

  @override
  String get ccModStaff => 'الموظفون والصلاحيات';

  @override
  String get ccModStaffDesc => 'حسابات الدعم والمحاسبة';

  @override
  String get ccModerActive => 'جارية';

  @override
  String get ccModerCompleted => 'مكتملة';

  @override
  String ccModerCreated(String date) {
    return 'تاريخ الإنشاء: $date';
  }

  @override
  String get ccModerDelReqClose => 'تم الحذف، إغلاق';

  @override
  String get ccModerDelReqCloseBody =>
      'أغلق الطلب بعد حذف حساب المستخدم وبياناته من شاشة المستخدمين.';

  @override
  String get ccModerDelReqCloseTitle => 'هل تريد إغلاق الطلب؟';

  @override
  String get ccModerDelReqClosed => 'تم إغلاق الطلب.';

  @override
  String get ccModerDelReqDelete => 'احذف الحساب وأغلق الطلب';

  @override
  String get ccModerDelReqEmpty => 'لا توجد طلبات حذف معلقة.';

  @override
  String get ccModerDelReqSubtitle =>
      'طلبات حذف حسابات الوكالات (خلال 30 يومًا)';

  @override
  String get ccModerDelReqTitle => 'طلبات حذف الحساب';

  @override
  String get ccModerDelete => 'حذف المجموعة';

  @override
  String ccModerDeleteBody(String name) {
    return 'سيتم حذف المجموعة \"$name\" وجميع أجزائها نهائيًا.';
  }

  @override
  String get ccModerDeleteError => 'تعذر حذف المجموعة';

  @override
  String get ccModerDeleteTitle => 'هل تريد حذف المجموعة؟';

  @override
  String get ccModerDeletedOk => 'تم حذف المجموعة';

  @override
  String get ccModerDismissReports => 'إغلاق البلاغات';

  @override
  String get ccModerEmpty => 'لا توجد مجموعات';

  @override
  String get ccModerLoadError => 'تعذر تحميل المجموعات';

  @override
  String ccModerMembers(int count) {
    return '$count عضو';
  }

  @override
  String get ccModerOrphanBody =>
      'سيتم فحص وحذف سجلات الأجزاء المتبقية للمجموعات المحذوفة.';

  @override
  String get ccModerOrphanBtn => 'تنظيف الأجزاء اليتيمة';

  @override
  String ccModerOrphanDone(int count, int groups) {
    return 'تم حذف $count جزء، وفحص $groups مجموعة';
  }

  @override
  String get ccModerOrphanError => 'تعذر إكمال التنظيف';

  @override
  String get ccModerOrphanNoPerm =>
      'يلزم تعديل قواعد الخادم للفحص (إذن قراءة مجموعة parts).';

  @override
  String get ccModerOrphanNone => 'لا توجد أجزاء يتيمة';

  @override
  String get ccModerOrphanTitle => 'هل تريد تنظيف الأجزاء اليتيمة؟';

  @override
  String ccModerOwner(String name) {
    return 'المالك: $name';
  }

  @override
  String get ccModerPrivate => 'خاصة بالوكالة';

  @override
  String ccModerProgress(int done, int total) {
    return '$done/$total جزء';
  }

  @override
  String get ccModerPublic => 'عامة';

  @override
  String ccModerReportCount(int count) {
    return '$count بلاغات';
  }

  @override
  String get ccModerReportsDismissed => 'تم إغلاق البلاغات.';

  @override
  String ccModerRound(int round) {
    return 'الجولة $round';
  }

  @override
  String get ccModerSearchHint => 'ابحث باسم المجموعة';

  @override
  String get ccModerSubtitle => 'جميع مجموعات الختمة';

  @override
  String get ccModerTitle => 'إشراف الختمة الجماعية';

  @override
  String get ccMsgAddTitle => 'إضافة عنوان';

  @override
  String get ccMsgAgencies => 'الوكالات';

  @override
  String get ccMsgAllAgencies => 'جميع الوكالات';

  @override
  String get ccMsgAllRead => 'تمت قراءة الكل';

  @override
  String get ccMsgBodyHint => 'اكتب رسالة…';

  @override
  String get ccMsgBodyLabel => 'نص الرسالة';

  @override
  String get ccMsgBodyRequired => 'لا يمكن أن يكون نص الرسالة فارغًا.';

  @override
  String get ccMsgBroadcast => 'رسالة جماعية';

  @override
  String ccMsgBroadcastConfirm(int count) {
    return 'سيتم إرسال الرسالة إلى $count وكالة. هل تتابع؟';
  }

  @override
  String ccMsgBroadcastDone(int count) {
    return 'تم إرسال الرسالة إلى $count وكالة.';
  }

  @override
  String ccMsgBroadcastSend(int count) {
    return 'إرسال إلى $count وكالة';
  }

  @override
  String get ccMsgBroadcastSub => 'أرسل إلى عدة وكالات دفعة واحدة';

  @override
  String get ccMsgBroadcastTag => 'جماعية';

  @override
  String get ccMsgCancel => 'إلغاء';

  @override
  String get ccMsgClearSelection => 'مسح';

  @override
  String get ccMsgEmptyThread => 'لا توجد رسائل بعد. اكتب أول رسالة.';

  @override
  String get ccMsgFilterAll => 'الكل';

  @override
  String get ccMsgFilterUnread => 'غير مقروءة';

  @override
  String get ccMsgHq => 'المركز';

  @override
  String get ccMsgHqSub => 'المكتب الرئيسي لـ Rıhven';

  @override
  String ccMsgInboxBannerBody(int count) {
    return 'لديك $count رسائل غير مقروءة';
  }

  @override
  String get ccMsgInboxBannerTitle => 'رسالة جديدة من المركز';

  @override
  String get ccMsgLoadFailed => 'تعذر تحميل الرسائل.';

  @override
  String get ccMsgMenu => 'رسائل المركز';

  @override
  String get ccMsgMenuSub => 'تواصل مع المركز';

  @override
  String get ccMsgMessage => 'الرسالة';

  @override
  String get ccMsgNoAgencies => 'لم يتم العثور على وكالات.';

  @override
  String get ccMsgNoAgency => 'لا توجد وكالة مرتبطة بحسابك.';

  @override
  String get ccMsgNoMessagesYet => 'لا توجد رسائل بعد';

  @override
  String get ccMsgNoRecipients => 'اختر وكالة واحدة على الأقل.';

  @override
  String get ccMsgPreview => 'معاينة';

  @override
  String get ccMsgRecipients => 'المستلمون';

  @override
  String get ccMsgSearch => 'ابحث عن وكالة…';

  @override
  String get ccMsgSelectAll => 'تحديد الكل';

  @override
  String get ccMsgSelectedAgencies => 'وكالات محددة';

  @override
  String ccMsgSelectedCount(int count) {
    return 'تم اختيار $count وكالة';
  }

  @override
  String get ccMsgSend => 'إرسال';

  @override
  String get ccMsgSendFailed => 'تعذر إرسال الرسالة.';

  @override
  String get ccMsgSent => 'تم إرسال الرسالة.';

  @override
  String get ccMsgSubtitle => 'التواصل بين المركز والوكالات';

  @override
  String get ccMsgTemplates => 'قوالب جاهزة';

  @override
  String get ccMsgTitle => 'رسائل الوكالات';

  @override
  String get ccMsgTitleHint => 'العنوان (اختياري)';

  @override
  String get ccMsgTitleLabel => 'العنوان';

  @override
  String get ccMsgToday => 'اليوم';

  @override
  String get ccMsgTplCampaign => 'إعلان حملة';

  @override
  String get ccMsgTplCampaignBody =>
      'شريكنا العزيز، أطلقنا حملة نقاط جديدة لضيوفكم في شبكة التجار المتعاقدين. يمكنكم الاطلاع على التفاصيل في لوحتكم وإبلاغ ضيوفكم.';

  @override
  String get ccMsgTplCampaignTitle => 'حملة جديدة';

  @override
  String get ccMsgTplDocument => 'طلب مستندات';

  @override
  String get ccMsgTplDocumentBody =>
      'شريكنا العزيز، نرجو إرسال شهادة TÜRSAB الحالية والشهادة الضريبية في أقرب وقت لتحديث سجلاتكم.';

  @override
  String get ccMsgTplDocumentTitle => 'طلب مستندات';

  @override
  String get ccMsgTplMaintenance => 'صيانة النظام';

  @override
  String get ccMsgTplMaintenanceBody =>
      'شريكنا العزيز، ستُجرى صيانة مجدولة لنظامنا. قد تحدث انقطاعات قصيرة في التطبيق خلال هذه الفترة. شكرًا لتفهمكم.';

  @override
  String get ccMsgTplMaintenanceTitle => 'صيانة مجدولة';

  @override
  String get ccMsgTplPayment => 'تذكير بالدفع';

  @override
  String get ccMsgTplPaymentBody =>
      'شريكنا العزيز، يقترب موعد سداد رسوم الخدمة لهذه الفترة. نرجو إتمام الدفع في الوقت المحدد، وإن كنتم قد دفعتم فيرجى تجاهل هذه الرسالة.';

  @override
  String get ccMsgTplPaymentTitle => 'تذكير بالدفع';

  @override
  String get ccMsgTplWelcome => 'أهلاً بكم';

  @override
  String get ccMsgTplWelcomeBody =>
      'شريكنا العزيز، أهلاً بكم في عائلة Rıhven. يمكنكم إدارة الضيوف والرحلات والفنادق من لوحتكم. لا تترددوا في مراسلتنا هنا لأي استفسار.';

  @override
  String get ccMsgTplWelcomeTitle => 'مرحبًا بكم في Rıhven';

  @override
  String ccMsgUnreadTotal(int count) {
    return '$count غير مقروءة';
  }

  @override
  String get ccMsgYesterday => 'أمس';

  @override
  String get ccMsgYou => 'أنت';

  @override
  String get ccNoRecent => 'لا توجد سجلات بعد';

  @override
  String get ccPeriodAll => 'الكل';

  @override
  String get ccPeriodMonth => '30 يومًا';

  @override
  String get ccPeriodQuarter => '90 يومًا';

  @override
  String get ccPeriodToday => 'اليوم';

  @override
  String get ccPeriodWeek => '7 أيام';

  @override
  String get ccPeriodYear => 'سنة';

  @override
  String get ccPermAgencies => 'الوكالات والأشخاص';

  @override
  String get ccPermAgencyEdit => 'إضافة / تعديل الوكالات';

  @override
  String get ccPermAudit => 'سجل التدقيق';

  @override
  String get ccPermCoupons => 'الحملات والقسائم';

  @override
  String get ccPermFinance => 'المالية والمستحقات';

  @override
  String get ccPermFull => 'كامل';

  @override
  String get ccPermLoyalty => 'حركات النقاط';

  @override
  String get ccPermMessages => 'رسائل الوكالات';

  @override
  String get ccPermNone => 'لا يوجد';

  @override
  String get ccPermRead => 'قراءة';

  @override
  String get ccPermReports => 'تقارير التجار والأداء';

  @override
  String get ccPermRisk => 'المخاطر والاحتيال';

  @override
  String get ccPermShops => 'إدارة المتاجر والتجار';

  @override
  String get ccPermStaff => 'إدارة الموظفين';

  @override
  String get ccPkgActionError => 'تعذر إكمال العملية. حاول مرة أخرى.';

  @override
  String get ccPkgApprove => 'موافقة';

  @override
  String get ccPkgApproveHint =>
      'أدخل تواريخ السفر؛ سيعمل العد التنازلي للمستخدم بها.';

  @override
  String get ccPkgApproveTitle => 'الموافقة على الباقة الكاملة';

  @override
  String get ccPkgApprovedOk => 'تمت الموافقة على الباقة.';

  @override
  String get ccPkgApprovedSub => 'أدخل المسؤول تواريخك · تواصل معنا للتعديل';

  @override
  String get ccPkgCheckIn => 'الوصول';

  @override
  String get ccPkgCheckOut => 'المغادرة';

  @override
  String get ccPkgConfirm => 'تأكيد';

  @override
  String get ccPkgDatesOrder => 'لا يمكن أن تكون المغادرة قبل الوصول.';

  @override
  String get ccPkgDatesPast =>
      'التواريخ في الماضي؛ يجب أن تنتهي الباقة بعد اليوم.';

  @override
  String get ccPkgDatesRequired =>
      'أدخل تاريخ الوصول والمغادرة لمدينة واحدة على الأقل.';

  @override
  String get ccPkgEditDates => 'تعديل التواريخ';

  @override
  String get ccPkgEmail => 'البريد';

  @override
  String get ccPkgEmptyActive => 'لا توجد باقات نشطة.';

  @override
  String get ccPkgEmptyExpired => 'لا توجد باقات منتهية.';

  @override
  String get ccPkgEmptyPending => 'لا توجد باقات بانتظار الموافقة.';

  @override
  String get ccPkgExtend => 'تمديد 30 يومًا';

  @override
  String ccPkgExtendBody(String name) {
    return 'سيتم تمديد باقة $name لمدة 30 يومًا.';
  }

  @override
  String get ccPkgExtendTitle => 'تمديد المدة؟';

  @override
  String get ccPkgExtendedOk => 'تم تمديد المدة.';

  @override
  String get ccPkgFilterBireysel => 'فردي';

  @override
  String get ccPkgFullActiveNote =>
      'باقتك الكاملة سارية؛ تواصل معنا لأي تغيير.';

  @override
  String get ccPkgGone => 'ألغى المستخدم الباقة؛ تم تحديث القائمة.';

  @override
  String get ccPkgGrant => 'تعيين باقة';

  @override
  String ccPkgGrantBody(String name) {
    return 'تُفعَّل الباقة المختارة لـ $name فورًا دون دفع (للاختبار والتعيين اليدوي). وتحل محل الباقة الحالية.';
  }

  @override
  String ccPkgGrantDays(int count) {
    return '$count يومًا';
  }

  @override
  String get ccPkgGrantDuration => 'المدة';

  @override
  String get ccPkgGrantOk =>
      'تم تعيين الباقة. تُفتح الميزات عندما يعيد المستخدم فتح التطبيق.';

  @override
  String get ccPkgGrantOnlyIndividual =>
      'تُعيَّن الباقات فقط للحسابات الفردية عبر Google/Apple. يحصل حجاج الوكالات على الميزات من وكالتهم.';

  @override
  String get ccPkgGrantPackage => 'الباقة';

  @override
  String get ccPkgGrantTitle => 'تعيين باقة';

  @override
  String get ccPkgHotel => 'الفندق (اختياري)';

  @override
  String get ccPkgKpiActive => 'نشطة';

  @override
  String get ccPkgKpiExpired => 'منتهية';

  @override
  String get ccPkgKpiPending => 'بانتظار الموافقة';

  @override
  String get ccPkgKpiTotal => 'الإجمالي';

  @override
  String get ccPkgLoadError => 'تعذر تحميل الباقات.';

  @override
  String get ccPkgMedine => 'المدينة';

  @override
  String get ccPkgMekke => 'مكة';

  @override
  String get ccPkgPickDate => 'اختر التاريخ';

  @override
  String get ccPkgRevoke => 'إلغاء الباقة';

  @override
  String ccPkgRevokeBody(String name) {
    return 'ستُحذف باقة $name ويعود المستخدم إلى الخطة المجانية.';
  }

  @override
  String get ccPkgRevokeTitle => 'إلغاء هذه الباقة؟';

  @override
  String get ccPkgRevokedOk => 'تم إلغاء الباقة.';

  @override
  String get ccPkgSearch => 'ابحث بالاسم أو البريد';

  @override
  String get ccPkgStatusActive => 'نشطة';

  @override
  String get ccPkgStatusExpired => 'منتهية';

  @override
  String get ccPkgStatusPending => 'بانتظار الموافقة';

  @override
  String get ccPkgSubtitle => 'باقات المستخدمين الأفراد';

  @override
  String get ccPkgTitle => 'موافقات الباقات';

  @override
  String get ccPkgUnknownUser => 'مستخدم غير معروف';

  @override
  String ccPkgUntil(String date) {
    return 'حتى: $date';
  }

  @override
  String get ccPkgUserNoPackage => 'لا توجد باقة';

  @override
  String get ccPkgUserOpen => 'فتح في موافقات الباقات';

  @override
  String get ccPkgUserPackage => 'الباقة';

  @override
  String get ccPrayerAksam => 'المغرب';

  @override
  String get ccPrayerDate => 'التاريخ';

  @override
  String get ccPrayerDay => 'اليوم';

  @override
  String get ccPrayerGunes => 'الشروق';

  @override
  String get ccPrayerHicri => 'التاريخ الهجري';

  @override
  String get ccPrayerIkindi => 'العصر';

  @override
  String get ccPrayerImsak => 'الإمساك';

  @override
  String get ccPrayerInvalid => 'أدخل الأوقات بصيغة HH:mm (مثل 05:12)';

  @override
  String get ccPrayerLoadError => 'تعذر تحميل المواقيت';

  @override
  String get ccPrayerManual =>
      'هذا اليوم مصحَّح يدويًا. استخدم الزر أدناه للعودة إلى الحساب التلقائي.';

  @override
  String get ccPrayerMedine => 'المدينة';

  @override
  String get ccPrayerMekke => 'مكة';

  @override
  String get ccPrayerNewDoc =>
      'يُحسب هذا اليوم تلقائيًا. إذا عدّلت وحفظت فسيُستخدم تصحيحًا لهذا اليوم فقط.';

  @override
  String get ccPrayerOgle => 'الظهر';

  @override
  String get ccPrayerReset => 'العودة إلى التلقائي';

  @override
  String get ccPrayerResetDone => 'يُحسب هذا اليوم تلقائيًا من جديد';

  @override
  String get ccPrayerSave => 'حفظ';

  @override
  String get ccPrayerSaveError => 'تعذر حفظ المواقيت';

  @override
  String get ccPrayerSaved => 'تم حفظ المواقيت';

  @override
  String get ccPrayerSubtitle =>
      'تُحسب المواقيت تلقائيًا (أم القرى)؛ صحّح يومًا عند الحاجة';

  @override
  String get ccPrayerTitle => 'مواقيت الصلاة';

  @override
  String get ccPrayerYatsi => 'العشاء';

  @override
  String get ccReadOnly => 'قراءة فقط';

  @override
  String get ccReviewComplaint => 'شكوى';

  @override
  String get ccReviewDelete => 'حذف';

  @override
  String ccReviewDeleteBody(String shop) {
    return 'سيتم حذف هذا التقييم الخاص بـ \"$shop\" نهائيًا.';
  }

  @override
  String get ccReviewDeleteError => 'تعذر حذف التقييم';

  @override
  String get ccReviewDeleteTitle => 'هل تريد حذف التقييم؟';

  @override
  String get ccReviewDeletedOk => 'تم حذف التقييم';

  @override
  String get ccReviewEmpty => 'لا توجد تقييمات';

  @override
  String get ccReviewFilterAll => 'الكل';

  @override
  String get ccReviewFilterComment => 'مع تعليق';

  @override
  String get ccReviewFilterLow => 'تقييم منخفض';

  @override
  String get ccReviewLoadError => 'تعذر تحميل التقييمات';

  @override
  String get ccReviewNoComment => 'لا يوجد تعليق';

  @override
  String get ccReviewSubtitle => 'تقييمات وتعليقات المتاجر';

  @override
  String get ccReviewTitle => 'إشراف التقييمات';

  @override
  String get ccReviewUnknownShop => 'متجر غير معروف';

  @override
  String get ccRiskActionError => 'فشلت العملية';

  @override
  String get ccRiskAlarmsTitle => 'التنبيهات';

  @override
  String get ccRiskAmount => 'المبلغ';

  @override
  String get ccRiskCancel => 'رجوع';

  @override
  String get ccRiskCancelReasonDefault => 'مراجعة المخاطر';

  @override
  String get ccRiskCancelReasonHint => 'سبب الإلغاء';

  @override
  String get ccRiskCancelTitle => 'إلغاء المعاملة';

  @override
  String get ccRiskCancelTx => 'إلغاء المعاملة';

  @override
  String get ccRiskCancelled => 'أُلغيت المعاملة';

  @override
  String get ccRiskCouponActive => 'نشط';

  @override
  String ccRiskCouponInfo(String value, int used, String max) {
    return 'خصم $value · $used/$max استخدام';
  }

  @override
  String get ccRiskCouponPassive => 'غير نشط';

  @override
  String get ccRiskEmpty => 'لا توجد تنبيهات مطابقة';

  @override
  String get ccRiskEntities => 'الجهات المعنية';

  @override
  String get ccRiskEntityAdmin => 'المشرف';

  @override
  String get ccRiskEntityCoupon => 'القسيمة';

  @override
  String get ccRiskEntityGuest => 'الضيف';

  @override
  String get ccRiskEntityShop => 'المتجر';

  @override
  String get ccRiskEvidence => 'الأدلة';

  @override
  String ccRiskExpAdminGrants(String admin, String points) {
    return 'منح $admin ما مجموعه $points نقطة خلال 7 أيام.';
  }

  @override
  String ccRiskExpBasket(String amount, String avg) {
    return 'معاملة بقيمة $amount؛ متوسط سلة المتجر $avg (أكثر من 5 أضعاف).';
  }

  @override
  String ccRiskExpBigAmount(String amount) {
    return 'معاملة واحدة بقيمة $amount؛ تبلغ 80% من الحد الأقصى (20,000 ريال).';
  }

  @override
  String ccRiskExpBigGrant(String guest, String points) {
    return 'مُنح $guest عدد $points نقطة دفعة واحدة.';
  }

  @override
  String ccRiskExpBigPoints(String points) {
    return 'أُنفقت $points نقطة في معاملة واحدة.';
  }

  @override
  String ccRiskExpCancelRate(String shop, int rate, int count) {
    return 'ألغى $shop نسبة $rate% من $count معاملة خلال آخر 90 يومًا.';
  }

  @override
  String ccRiskExpConcentration(String guest, String shop, int share) {
    return 'يشكل $guest وحده $share% من إيرادات $shop.';
  }

  @override
  String ccRiskExpCouponUnlimited(String code, int count) {
    return 'القسيمة $code بلا حد للاستخدام واستُخدمت $count مرة.';
  }

  @override
  String ccRiskExpCouponValue(String code, String value) {
    return 'القسيمة $code تمنح خصمًا بقيمة $value.';
  }

  @override
  String ccRiskExpFrequentGrants(String guest, int count) {
    return 'مُنح $guest نقاطًا $count مرات خلال 7 أيام.';
  }

  @override
  String ccRiskExpNight(String time) {
    return 'تمت المعاملة ليلًا ($time).';
  }

  @override
  String ccRiskExpPointsBurn(String guest, String spent, String earned) {
    return 'أنفق $guest $spent نقطة خلال 90 يومًا بينما كسب $earned نقطة فقط في الفترة نفسها.';
  }

  @override
  String ccRiskExpQuickCancel(int minutes) {
    return 'أُلغيت المعاملة بعد $minutes دقيقة من إنشائها.';
  }

  @override
  String get ccRiskExpSameAgency => 'الضيف والمتجر يتبعان الوكالة نفسها.';

  @override
  String ccRiskExpVelocity(String guest, String shop, int count) {
    return 'أجرى $guest عدد $count معاملات في $shop خلال 24 ساعة.';
  }

  @override
  String get ccRiskFilterAll => 'الكل';

  @override
  String get ccRiskFilterSeverity => 'الخطورة';

  @override
  String get ccRiskFilterStatus => 'الحالة';

  @override
  String get ccRiskFilterType => 'النوع';

  @override
  String get ccRiskKpiOpen => 'غير مراجَع';

  @override
  String get ccRiskLoadError => 'تعذر تحميل بيانات المخاطر';

  @override
  String get ccRiskNoteHint => 'ملاحظة المراجعة';

  @override
  String ccRiskPointsUnit(String points) {
    return '$points نقطة';
  }

  @override
  String get ccRiskRefresh => 'تحديث';

  @override
  String get ccRiskReview => 'المراجعة';

  @override
  String get ccRiskReviewSaved => 'تم حفظ المراجعة';

  @override
  String ccRiskReviewedBy(String name, String date) {
    return '$name · $date';
  }

  @override
  String get ccRiskReviewsEmpty => 'لا توجد مراجعات بعد';

  @override
  String get ccRiskReviewsTitle => 'سجلات المراجعة';

  @override
  String get ccRiskSaveReview => 'حفظ المراجعة';

  @override
  String get ccRiskSevHigh => 'مرتفع';

  @override
  String get ccRiskSevLow => 'منخفض';

  @override
  String get ccRiskSevMedium => 'متوسط';

  @override
  String get ccRiskStatusConfirmed => 'مؤكد';

  @override
  String get ccRiskStatusFalse => 'إنذار كاذب';

  @override
  String get ccRiskStatusNew => 'جديد';

  @override
  String get ccRiskStatusReviewed => 'تمت المراجعة';

  @override
  String get ccRiskSubtitle => 'تنبيهات قائمة على القواعد لآخر 90 يومًا';

  @override
  String get ccRiskSupportNote =>
      'تُحسب التنبيهات القائمة على المعاملات (المشتريات والنقاط والقسائم) للمشرف العام فقط. يمكنك رؤية المراجعات أدناه.';

  @override
  String get ccRiskTime => 'الوقت';

  @override
  String get ccRiskTitle => 'المخاطر والاحتيال';

  @override
  String get ccRiskTxCancelledBadge => 'ملغاة';

  @override
  String get ccRiskTypeAdminGrants => 'حجم منح المشرف للنقاط';

  @override
  String get ccRiskTypeBasket => 'سلة غير معتادة';

  @override
  String get ccRiskTypeBigAmount => 'معاملة بمبلغ مرتفع';

  @override
  String get ccRiskTypeBigGrant => 'منح نقاط كبير';

  @override
  String get ccRiskTypeBigPoints => 'إنفاق نقاط كبير';

  @override
  String get ccRiskTypeCancelRate => 'نسبة إلغاء مرتفعة';

  @override
  String get ccRiskTypeConcentration => 'تركز الإيرادات';

  @override
  String get ccRiskTypeCouponUnlimited => 'قسيمة غير محدودة باستخدام كثيف';

  @override
  String get ccRiskTypeCouponValue => 'قسيمة عالية القيمة';

  @override
  String get ccRiskTypeFrequentGrants => 'منح نقاط متكرر';

  @override
  String get ccRiskTypeNight => 'معاملة ليلية';

  @override
  String get ccRiskTypePointsBurn => 'استهلاك سريع للنقاط';

  @override
  String get ccRiskTypeQuickCancel => 'إلغاء سريع';

  @override
  String get ccRiskTypeVelocity => 'معاملات كثيرة في وقت قصير';

  @override
  String get ccRoleFinanceDesc =>
      'المستحقات، تقارير التجار، النقاط والقسائم (قراءة)';

  @override
  String get ccRoleSuperDesc => 'جميع الوحدات، صلاحية كاملة';

  @override
  String get ccRoleSupportDesc => 'الوكالات (قراءة)، الرسائل، المخاطر';

  @override
  String get ccSectionModules => 'الوحدات';

  @override
  String get ccSectionOverview => 'نظرة عامة';

  @override
  String get ccSectionRecent => 'آخر العمليات';

  @override
  String get ccSeeAll => 'عرض الكل';

  @override
  String get ccSetAppSection => 'التطبيق';

  @override
  String get ccSetCancel => 'إلغاء';

  @override
  String get ccSetConfirm => 'تأكيد';

  @override
  String get ccSetEmail1 => 'البريد 1';

  @override
  String get ccSetEmail2 => 'البريد 2';

  @override
  String get ccSetInvalidEmail => 'أدخل بريدًا إلكترونيًا صالحًا.';

  @override
  String get ccSetInvalidPhone => 'أدخل رقم هاتف صالحًا.';

  @override
  String get ccSetInvalidUrl => 'أدخل رابط http/https صالحًا.';

  @override
  String get ccSetLoadError => 'تعذر تحميل الإعدادات.';

  @override
  String get ccSetMaintConfirmBody =>
      'بعد الحفظ سيرى جميع المستخدمين شاشة الصيانة عدا المشرف العام.';

  @override
  String get ccSetMaintConfirmTitle => 'تفعيل وضع الصيانة؟';

  @override
  String get ccSetMaintenance => 'وضع الصيانة';

  @override
  String get ccSetMaintenanceDesc =>
      'عند التفعيل يرى الجميع شاشة الصيانة عدا المشرف العام.';

  @override
  String get ccSetMaintenanceMsg => 'رسالة الصيانة (300 حرفًا كحد أقصى)';

  @override
  String get ccSetMinBuild => 'أدنى رقم إصدار';

  @override
  String ccSetMinBuildHint(int build) {
    return 'الإصدار الحالي: $build. الإصدارات الأقدم تُجبر على التحديث؛ فارغ/0 = معطّل.';
  }

  @override
  String get ccSetNoChange => 'لا توجد تغييرات.';

  @override
  String get ccSetPhone1 => 'الهاتف 1';

  @override
  String get ccSetPhone2 => 'الهاتف 2';

  @override
  String get ccSetSave => 'حفظ';

  @override
  String get ccSetSaveError => 'تعذر الحفظ. حاول مرة أخرى.';

  @override
  String get ccSetSaved => 'تم حفظ الإعدادات.';

  @override
  String get ccSetSubtitle => 'الدفع والصيانة والتواصل';

  @override
  String get ccSetSupportHint => 'تُعرض القيم الافتراضية للحقول الفارغة.';

  @override
  String get ccSetSupportSection => 'جهات الدعم';

  @override
  String get ccSetTitle => 'إعدادات المنصة';

  @override
  String ccSetUpdateConfirmBody(int build) {
    return 'سيكون أدنى إصدار $build. سيبقى كل من يستخدم إصدارًا أقدم على شاشة التحديث (عدا المشرف العام).';
  }

  @override
  String get ccSetUpdateConfirmTitle => 'فرض التحديث؟';

  @override
  String get ccSetUpdateUrl => 'رابط التحديث (Play Store/APK)';

  @override
  String get ccSetWhatsapp => 'رقم واتساب';

  @override
  String get ccStaffActionFailed => 'تعذر إكمال العملية';

  @override
  String get ccStaffAdd => 'إضافة موظف';

  @override
  String get ccStaffChangeRole => 'تغيير الدور';

  @override
  String ccStaffCount(int count) {
    return '$count أشخاص';
  }

  @override
  String get ccStaffCreate => 'إنشاء الحساب';

  @override
  String get ccStaffCreateFailed => 'تعذر إنشاء الحساب';

  @override
  String get ccStaffCreated => 'تم إنشاء حساب الموظف';

  @override
  String get ccStaffDelete => 'حذف الموظف';

  @override
  String ccStaffDeleteConfirm(String name) {
    return 'حذف $name؟ سيفقد الحساب الوصول إلى اللوحة.';
  }

  @override
  String get ccStaffDeleted => 'تم حذف الموظف';

  @override
  String get ccStaffEmpty => 'لا يوجد موظفو دعم أو محاسبة بعد';

  @override
  String get ccStaffList => 'الموظفون';

  @override
  String get ccStaffLoginHint =>
      'يسجل الموظف الدخول من تبويب \"المشرف\" برقم هويته.';

  @override
  String get ccStaffMatrix => 'مصفوفة الصلاحيات';

  @override
  String get ccStaffName => 'الاسم الكامل';

  @override
  String get ccStaffNameMissing => 'أدخل الاسم الكامل';

  @override
  String get ccStaffPhone => 'الهاتف';

  @override
  String get ccStaffRole => 'الدور';

  @override
  String get ccStaffRoleChanged => 'تم تحديث الدور';

  @override
  String get ccStaffSubtitle => 'أدوار المنصة وصلاحياتها';

  @override
  String get ccStaffTc => 'رقم الهوية';

  @override
  String get ccStaffTcExists => 'يوجد مستخدم مسجل بهذا الرقم';

  @override
  String get ccStaffTcInvalid => 'يجب أن يتكون رقم الهوية من 11 رقمًا';

  @override
  String get ccStaffTitle => 'الموظفون والصلاحيات';

  @override
  String get ccStaffYou => 'أنت';

  @override
  String get ccSubtitle => 'المنصة كاملة في شاشة واحدة';

  @override
  String get ccTitle => 'مركز التحكم';

  @override
  String get ccUsrActive24 => 'نشط خلال 24 ساعة';

  @override
  String get ccUsrActive30 => 'نشط خلال 30 يومًا';

  @override
  String get ccUsrAgency => 'الوكالة';

  @override
  String get ccUsrAll => 'الكل';

  @override
  String ccUsrCount(int count) {
    return '$count مستخدم';
  }

  @override
  String get ccUsrCreated => 'تاريخ التسجيل';

  @override
  String get ccUsrDau => 'نشط اليوم';

  @override
  String get ccUsrEmpty => 'لا يوجد مستخدمون مطابقون';

  @override
  String get ccUsrLastActive => 'آخر نشاط';

  @override
  String get ccUsrLoadFailed => 'تعذر تحميل المستخدمين';

  @override
  String get ccUsrMau => 'نشط 30 يومًا';

  @override
  String get ccUsrNeverActive => 'لم ينشط بعد';

  @override
  String get ccUsrNew30 => 'جديد خلال 30 يومًا';

  @override
  String get ccUsrNoAgency => 'بدون وكالة';

  @override
  String get ccUsrOpenAgency => 'فتح الوكالة';

  @override
  String get ccUsrPhone => 'الهاتف';

  @override
  String get ccUsrRole => 'الدور';

  @override
  String get ccUsrSearch => 'ابحث بالاسم أو الهوية أو الهاتف';

  @override
  String get ccUsrSubtitle => 'المنصة بأكملها';

  @override
  String get ccUsrTc => 'رقم الهوية';

  @override
  String get ccUsrTitle => 'المستخدمون';

  @override
  String get ccUsrTotal => 'الإجمالي';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonClose => 'إغلاق';

  @override
  String get commonComingSoon => 'قريبًا';

  @override
  String get commonDelete => 'حذف';

  @override
  String get commonEdit => 'تعديل';

  @override
  String get commonError => 'حدث خطأ.';

  @override
  String get commonLanguage => 'اللغة';

  @override
  String get commonLanguageChanged => 'تم تغيير اللغة';

  @override
  String get commonLoading => 'جارٍ التحميل...';

  @override
  String get commonMecca => 'مكة المكرمة';

  @override
  String get commonMedina => 'المدينة المنورة';

  @override
  String get commonNo => 'لا';

  @override
  String get commonOk => 'حسنًا';

  @override
  String get commonRetry => 'حاول مرة أخرى';

  @override
  String get commonSave => 'حفظ';

  @override
  String get commonSearch => 'بحث';

  @override
  String get commonSelectLanguage => 'اختر اللغة';

  @override
  String get commonYes => 'نعم';

  @override
  String get coreAccountExists => 'يوجد حساب مسجّل بهذا الرقم بالفعل.';

  @override
  String get coreAnnouncement => 'إعلان';

  @override
  String get coreAudioLoadFailed =>
      'تعذّر تحميل الصوت. تحقق من اتصالك بالإنترنت.';

  @override
  String coreAyahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count آية',
      few: '$count آيات',
      two: 'آيتان',
      one: 'آية واحدة',
    );
    return '$_temp0';
  }

  @override
  String get coreBackgroundLocationMessage =>
      'عندما تفعّل مشاركة الموقع، يجمع Rıhven موقعك حتى عندما يكون التطبيق مغلقًا أو غير مستخدم، وذلك لمتابعة العائلة ومتابعة الأصدقاء وخريطة المجموعة والاستغاثة. لا يُشارَك موقعك إلا مع من تختارهم ومع وكالتك، ويمكنك إيقاف المشاركة في أي وقت. للمتابعة اختر \"السماح طوال الوقت\" في الشاشة التالية.';

  @override
  String get coreBackgroundLocationTitle => 'الموقع في الخلفية';

  @override
  String get coreChannelAnnouncements => 'الإعلانات';

  @override
  String get coreChannelAnnouncementsDesc => 'إعلانات الوكالة والمرشد';

  @override
  String get coreChannelLocation => 'مشاركة الموقع';

  @override
  String get coreChannelLocationDesc => 'يظهر أثناء مشاركة موقعك مع مرشدك';

  @override
  String get coreChannelQuranDesc => 'أدوات التحكم في تلاوة القرآن الصوتية';

  @override
  String get coreChannelRadio => 'اللاسلكي';

  @override
  String get coreChannelRadioDesc => 'إشعار يظهر أثناء البث اللاسلكي.';

  @override
  String get coreContinue => 'متابعة';

  @override
  String get coreCurrencyEur => 'اليورو';

  @override
  String get coreCurrencyGbp => 'الجنيه الإسترليني';

  @override
  String get coreCurrencySar => 'الريال السعودي';

  @override
  String get coreCurrencyTry => 'الليرة التركية';

  @override
  String get coreCurrencyUsd => 'الدولار الأمريكي';

  @override
  String get coreGoToSettings => 'فتح الإعدادات';

  @override
  String coreHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'منذ $count ساعة',
      few: 'منذ $count ساعات',
      two: 'منذ ساعتين',
      one: 'منذ ساعة',
    );
    return '$_temp0';
  }

  @override
  String get coreInvalidTokenResponse => 'استجابة رمز غير صالحة.';

  @override
  String get coreJustNow => 'الآن';

  @override
  String get coreLocationPermissionMessage =>
      'يلزم إذن الموقع لمشاركة موقعك مع مرشدك. يمكنك منح الإذن من صفحة الإعدادات.';

  @override
  String get coreLocationPermissionRestart =>
      'يرجى تفعيل إذن الموقع ثم إعادة تشغيل التطبيق.';

  @override
  String get coreLocationPermissionTitle => 'إذن الموقع مطلوب';

  @override
  String get coreLocationServiceOffMessage =>
      'لكي يتمكن مرشدك من رؤيتك، عليك تشغيل خاصية الموقع (GPS) في هاتفك.';

  @override
  String get coreLocationServiceOffSnack =>
      'خدمة الموقع متوقفة. يرجى تشغيل الموقع (GPS) في هاتفك.';

  @override
  String get coreLocationServiceOffTitle => 'خدمة الموقع متوقفة';

  @override
  String get coreLocationServiceOpen => 'تشغيل الموقع';

  @override
  String get coreLocationSharingNotification => 'تتم مشاركة موقعك مع مرشدك';

  @override
  String coreMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'منذ $count دقيقة',
      few: 'منذ $count دقائق',
      two: 'منذ دقيقتين',
      one: 'منذ دقيقة',
    );
    return '$_temp0';
  }

  @override
  String get coreNavCalendar => 'التقويم';

  @override
  String get coreNavHome => 'الرئيسية';

  @override
  String get coreNavInfo => 'استكشف';

  @override
  String get coreNavPrayers => 'العبادة';

  @override
  String get coreNavProfile => 'الملف الشخصي';

  @override
  String get coreNotNow => 'ليس الآن';

  @override
  String get coreOsmContributors => 'مساهمو OpenStreetMap';

  @override
  String get corePageNotFound => 'الصفحة غير موجودة';

  @override
  String get coreQuranBlockedByRadio =>
      'لا يمكن الاستماع إلى القرآن أثناء تشغيل اللاسلكي.';

  @override
  String get coreQuranTitle => 'القرآن الكريم';

  @override
  String get coreRatesCached => 'محفوظ';

  @override
  String get coreRatesDaily => 'يومي';

  @override
  String get coreRatesFetchFailed =>
      'تعذّر جلب أسعار الصرف. تحقق من اتصالك بالإنترنت.';

  @override
  String get coreSessionNotFound => 'لم يتم العثور على جلسة نشطة.';

  @override
  String get coreStartFailed => 'تعذّر تشغيل التطبيق';

  @override
  String get coreStarting => 'جارٍ التشغيل...';

  @override
  String get coreUnknownPage => 'صفحة غير معروفة';

  @override
  String get cumaArchive => 'الخطب السابقة';

  @override
  String cumaBackup(String name) {
    return 'الاحتياطي: $name';
  }

  @override
  String cumaCardImam(String name) {
    return 'هذه الجمعة: $name';
  }

  @override
  String get cumaCardSubtitle => 'إمام الجمعة وخطبة الأسبوع والمساجد القريبة';

  @override
  String get cumaCrowdNote =>
      'يزدحم الحرم كثيرًا يوم الجمعة. احضر قبل الأذان بساعة أو ساعتين على الأقل، واتفق على رقم باب للالتقاء.';

  @override
  String get cumaEditDate => 'تاريخ الجمعة';

  @override
  String cumaEditFailed(String error) {
    return 'تعذّر الحفظ: $error';
  }

  @override
  String get cumaEditHint =>
      'هذه المعلومات تظهر لجميع المستخدمين. حدّثها كل أسبوع قبل الجمعة.';

  @override
  String get cumaEditImam => 'اسم الإمام';

  @override
  String get cumaEditImamAr => 'اسم الإمام (بالعربية)';

  @override
  String get cumaEditSave => 'حفظ';

  @override
  String get cumaEditSaved => 'تم حفظ معلومات الجمعة';

  @override
  String get cumaEditSermonSummary => 'ملخص الخطبة';

  @override
  String get cumaEditSermonTitle => 'عنوان الخطبة';

  @override
  String get cumaEditSermonUrl => 'رابط الخطبة (اختياري)';

  @override
  String get cumaEditTitle => 'تعديل معلومات الجمعة';

  @override
  String get cumaImamLabel => 'إمام صلاة الجمعة';

  @override
  String get cumaImamNotYet =>
      'يُعلن خطيب الجمعة عادةً يوم الخميس، ويظهر هنا تلقائيًا بعد إلقاء الخطبة.';

  @override
  String get cumaImamUnknown => 'لم يُعلن إمام هذا الأسبوع بعد.';

  @override
  String cumaKhatib(String name) {
    return 'الخطيب: $name';
  }

  @override
  String get cumaKhatibLabel => 'خطيب هذه الجمعة';

  @override
  String cumaLastSermon(String date) {
    return 'آخر خطبة جمعة · $date';
  }

  @override
  String get cumaMosqueMecca => 'المسجد الحرام';

  @override
  String get cumaMosqueMedina => 'المسجد النبوي';

  @override
  String get cumaNearbyNoLocation => 'فعّل إذن الموقع لعرض المسافات.';

  @override
  String get cumaNearbyTitle => 'مساجد مهمة قريبة';

  @override
  String get cumaPrayerAksam => 'المغرب';

  @override
  String get cumaPrayerIkindi => 'العصر';

  @override
  String get cumaPrayerOgle => 'الظهر';

  @override
  String get cumaPrayerSabah => 'الفجر';

  @override
  String get cumaPrayerYatsi => 'العشاء';

  @override
  String get cumaScheduleEmpty =>
      'تعذّر تحميل جدول الأئمة. تحقّق من الاتصال واسحب للأسفل للتحديث.';

  @override
  String cumaScheduleRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get cumaScheduleTitle => 'جدول الأئمة الأسبوعي';

  @override
  String get cumaSermonEmpty => 'لم تُضف خطبة هذا الأسبوع بعد.';

  @override
  String get cumaSermonEnglish => 'الملخص مأخوذ كما هو من المصدر الإنجليزي.';

  @override
  String get cumaSermonLabel => 'خطبة الأسبوع';

  @override
  String get cumaSermonOpen => 'اقرأ الخطبة';

  @override
  String cumaSource(String date) {
    return 'المصدر: The Gate to Haramain (إعلان رئاسة الشؤون الدينية بالحرمين) · آخر تحديث: $date';
  }

  @override
  String cumaStaleNote(String date) {
    return 'لم تُدخل معلومات هذا الأسبوع بعد. المعلومات المعروضة تخص جمعة $date.';
  }

  @override
  String cumaThisFriday(String date) {
    return 'هذه الجمعة · $date';
  }

  @override
  String get cumaTitle => 'صلاة الجمعة';

  @override
  String get cuzdanAdjustmentReason => 'ملاحظة';

  @override
  String get cuzdanAnalysisEmpty => 'لا يوجد إنفاق في هذه الفترة.';

  @override
  String get cuzdanAnalysisTitle => 'تحليل الإنفاق';

  @override
  String get cuzdanBalanceLabel => 'رصيد نقاطي';

  @override
  String get cuzdanCancelReason => 'سبب الإلغاء';

  @override
  String get cuzdanCancelled => 'أُلغيت';

  @override
  String get cuzdanCancelledShort => 'ملغى';

  @override
  String get cuzdanCardBrand => 'Rıhven';

  @override
  String get cuzdanCardHolder => 'حامل البطاقة';

  @override
  String get cuzdanCardPoints => 'النقاط';

  @override
  String get cuzdanCardSubtitle => 'بطاقة الولاء';

  @override
  String get cuzdanClose => 'إغلاق';

  @override
  String get cuzdanCodeCreating => 'جارٍ تجهيز الرمز…';

  @override
  String get cuzdanCodeError =>
      'تعذر إنشاء الرمز. تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.';

  @override
  String cuzdanCodeOneTime(int minutes) {
    return 'هذا الرمز للاستخدام مرة واحدة ويتجدد كل $minutes دقيقة.';
  }

  @override
  String get cuzdanCodeShowLive => 'العودة إلى الرمز لمرة واحدة';

  @override
  String get cuzdanCodeShowStatic => 'إظهار رمز QR الخاص بالمتجر';

  @override
  String get cuzdanCodeTimeLeft => 'الوقت المتبقي';

  @override
  String get cuzdanCodeWaiting => 'تمت قراءة الرمز، جارٍ حفظ العملية…';

  @override
  String cuzdanCodeYourPoints(int points) {
    return 'نقاطك: $points';
  }

  @override
  String get cuzdanCouponAllShops => 'في جميع المتاجر المتعاقدة';

  @override
  String cuzdanCouponAtShop(String shop) {
    return 'فقط في $shop';
  }

  @override
  String cuzdanCouponAvailable(int count) {
    return '$count قسيمة متاحة في هذا المتجر';
  }

  @override
  String get cuzdanCouponCode => 'رمز القسيمة';

  @override
  String get cuzdanCouponDetails => 'تفاصيل القسيمة';

  @override
  String get cuzdanCouponHowTo =>
      'لاستخدامها افتح رمز الخصم في المتجر واختر القسيمة. تُستخدم كل قسيمة مرة واحدة.';

  @override
  String get cuzdanCouponNone => 'بدون قسيمة';

  @override
  String get cuzdanCouponOff => 'خصم';

  @override
  String get cuzdanCouponPickHint =>
      'تُضاف القسيمة إلى رمزك ويُطبق الخصم عندما يمسحه المتجر.';

  @override
  String get cuzdanCouponPickTitle => 'اختر قسيمة';

  @override
  String cuzdanCouponSelected(String code) {
    return 'القسيمة: $code';
  }

  @override
  String get cuzdanCouponTapHint => 'اضغط للتفاصيل';

  @override
  String get cuzdanCouponUse => 'استخدم قسيمة';

  @override
  String cuzdanCouponUsed(String code) {
    return 'القسيمة $code';
  }

  @override
  String cuzdanCouponValidUntil(String date) {
    return 'حتى $date';
  }

  @override
  String get cuzdanCoupons => 'القسائم';

  @override
  String cuzdanDaysAgo(int days) {
    return 'قبل $days أيام';
  }

  @override
  String get cuzdanDiscount => 'الخصم';

  @override
  String get cuzdanEmpty =>
      'لا توجد مشتريات بعد. أظهر رمز QR في المتاجر المتعاقدة لتحصل على خصم وتكسب نقاطًا.';

  @override
  String get cuzdanFilterAll => 'الكل';

  @override
  String get cuzdanFilterEarned => 'نقاط مكتسبة';

  @override
  String get cuzdanFilterSpent => 'مدفوع بالنقاط';

  @override
  String get cuzdanGiftPoints => 'نقاط هدية';

  @override
  String get cuzdanGoShops => 'المتاجر المتعاقدة';

  @override
  String get cuzdanGross => 'المبلغ';

  @override
  String cuzdanHello(String name) {
    return 'مرحبًا، $name';
  }

  @override
  String get cuzdanHideBalance => 'إخفاء الرصيد';

  @override
  String get cuzdanHowEarn =>
      'تكسب نقطة واحدة مقابل كل ريال تنفقه في المتاجر المتعاقدة.';

  @override
  String get cuzdanHowPay => 'عند الدفع بالنقاط يظل خصم المتجر مطبقًا.';

  @override
  String get cuzdanHowRecord =>
      'التطبيق لا يستلم أي مدفوعات؛ إنه يسجل مشترياتك فقط.';

  @override
  String get cuzdanHowShort => 'كيف؟';

  @override
  String get cuzdanHowTitle => 'كيف تعمل النقاط؟';

  @override
  String get cuzdanHowValue => '100 نقطة = 5 ريال.';

  @override
  String get cuzdanLoadError =>
      'تعذر تحميل المشتريات. تحقق من اتصالك بالإنترنت.';

  @override
  String get cuzdanLoyaltyPoints => 'نقاط الولاء';

  @override
  String get cuzdanMethodCard => 'بطاقة ائتمان';

  @override
  String get cuzdanMethodCash => 'نقدًا';

  @override
  String get cuzdanMethodPoints => 'نقاط';

  @override
  String get cuzdanMonthEarned => 'النقاط المكتسبة';

  @override
  String get cuzdanMonthSpentPts => 'مدفوع بالنقاط';

  @override
  String get cuzdanMonthTotal => 'إجمالي الإنفاق';

  @override
  String get cuzdanMyCoupons => 'قسائمي';

  @override
  String get cuzdanMyPurchases => 'مشترياتي';

  @override
  String get cuzdanMyQr => 'رمزي';

  @override
  String get cuzdanNoCoupons => 'لا توجد لديك قسائم متاحة حاليًا.';

  @override
  String get cuzdanNoFilterMatch => 'لا توجد عمليات تطابق هذا الفلتر.';

  @override
  String get cuzdanNoShops => 'لم يتم العثور على متاجر شريكة.';

  @override
  String cuzdanNotifEarned(String shop, String amount, int points) {
    return '$shop: تم دفع $amount ريال، وكسبت $points نقطة.';
  }

  @override
  String cuzdanNotifSpent(String shop, String amount, int points) {
    return '$shop: تم دفع $amount ريال باستخدام $points نقطة.';
  }

  @override
  String get cuzdanPaid => 'المدفوع';

  @override
  String get cuzdanPaidWithPoints => 'المدفوع بالنقاط';

  @override
  String get cuzdanPaymentMethod => 'طريقة الدفع';

  @override
  String get cuzdanPickShopHint => 'يُنشأ رمزك للمتجر الذي تختاره.';

  @override
  String get cuzdanPickShopTitle => 'في أي متجر أنت؟';

  @override
  String cuzdanPointsAmount(String points) {
    return '$points نقطة';
  }

  @override
  String get cuzdanPointsCorrection => 'تعديل النقاط';

  @override
  String get cuzdanPointsEarned => 'النقاط المكتسبة';

  @override
  String cuzdanPointsMinus(int points) {
    return '−$points نقطة';
  }

  @override
  String cuzdanPointsPlus(int points) {
    return '+$points نقطة';
  }

  @override
  String get cuzdanPointsRevert => 'تم عكس حركة النقاط';

  @override
  String get cuzdanPointsReverted => 'تم العكس';

  @override
  String get cuzdanPointsSpent => 'النقاط المستخدمة';

  @override
  String cuzdanPointsWorth(String value) {
    return '≈ بقيمة $value ريال';
  }

  @override
  String cuzdanProfileSubtitle(int points) {
    return '$points نقطة · سجل المشتريات';
  }

  @override
  String get cuzdanPurchaseCount => 'المشتريات';

  @override
  String get cuzdanPurchaseCountLabel => 'عدد المشتريات';

  @override
  String get cuzdanRetry => 'حاول مرة أخرى';

  @override
  String get cuzdanReviewAction => 'قيّم';

  @override
  String get cuzdanReviewComment => 'تعليقك (اختياري)';

  @override
  String get cuzdanReviewComplaint => 'الإبلاغ كشكوى';

  @override
  String get cuzdanReviewComplaintHint =>
      'تُرسل شكواك إلى فريق المنصة لمراجعتها.';

  @override
  String get cuzdanReviewError => 'تعذر إرسال التقييم. يرجى المحاولة مرة أخرى.';

  @override
  String get cuzdanReviewOnce =>
      'يُرسل التقييم مرة واحدة ولا يمكن تغييره لاحقًا.';

  @override
  String get cuzdanReviewPickStars => 'يرجى اختيار من 1 إلى 5 نجوم.';

  @override
  String get cuzdanReviewSend => 'إرسال';

  @override
  String get cuzdanReviewStar1 => 'سيئ جدًا';

  @override
  String get cuzdanReviewStar2 => 'سيئ';

  @override
  String get cuzdanReviewStar3 => 'مقبول';

  @override
  String get cuzdanReviewStar4 => 'جيد';

  @override
  String get cuzdanReviewStar5 => 'ممتاز';

  @override
  String get cuzdanReviewThanks => 'شكرًا على تقييمك!';

  @override
  String get cuzdanReviewThis => 'قيّم هذا الشراء';

  @override
  String get cuzdanReviewTitle => 'قيّم عملية الشراء';

  @override
  String get cuzdanReviewYours => 'تقييمك';

  @override
  String cuzdanSar(String amount) {
    return '$amount ريال';
  }

  @override
  String get cuzdanShopDiscount => 'خصم المتجر';

  @override
  String cuzdanShopDiscountPct(int percent) {
    return 'خصم المتجر $percent%';
  }

  @override
  String get cuzdanShops => 'المتاجر';

  @override
  String get cuzdanShowBalance => 'إظهار الرصيد';

  @override
  String get cuzdanSuccessTitle => 'تم تسجيل الشراء';

  @override
  String get cuzdanThisMonth => 'هذا الشهر';

  @override
  String get cuzdanTitle => 'مشترياتي ونقاطي';

  @override
  String get cuzdanToday => 'اليوم';

  @override
  String get cuzdanTotalDiscount => 'الخصم المكتسب';

  @override
  String get cuzdanTotalSpent => 'إجمالي الإنفاق';

  @override
  String cuzdanTxEarnedBig(int points) {
    return 'ربحت +$points نقطة';
  }

  @override
  String cuzdanTxSpentBig(int points) {
    return 'استخدمت $points نقطة';
  }

  @override
  String cuzdanWorthRiyal(String value) {
    return '≈ بقيمة $value ريال';
  }

  @override
  String get cuzdanYesterday => 'أمس';

  @override
  String get dinleAgain => 'استمع مجددًا';

  @override
  String get dinleCandidates => 'الآيات المحتملة';

  @override
  String get dinleCardSub => 'وجّه هاتفك نحو التلاوة لتظهر الآية على الشاشة.';

  @override
  String get dinleCardTitle => 'دعه يستمع إلى الإمام لتعرف الآية';

  @override
  String get dinleKeepListening => 'ما زال يستمع؛ وتتحدّث الآيات المرشحة.';

  @override
  String get dinleListening => 'جارٍ الاستماع… وجّه هاتفك نحو التلاوة.';

  @override
  String get dinleNoArabic =>
      'يحتاج التعرف على العربية إلى اتصال بالإنترنت. للاستخدام دون إنترنت نزّل حزمة العربية من إعدادات التعرف على الكلام من Google.';

  @override
  String get dinleNoPermission =>
      'لم يُمنح إذن الميكروفون أو التعرف على الكلام. امنحه من الإعدادات وحاول مجددًا.';

  @override
  String get dinleNothing => 'لم يُعثر على آية. اقترب من التلاوة وحاول مجددًا.';

  @override
  String get dinlePossible => 'محتملة';

  @override
  String get dinlePreparing => 'جارٍ تجهيز الميكروفون…';

  @override
  String get dinleStop => 'إيقاف';

  @override
  String get dinleStopped => 'الآيات المحتملة أدناه.';

  @override
  String get dinleStrong => 'تطابق قوي';

  @override
  String get dualarAllFilesDownloaded => 'تم تنزيل جميع الملفات بنجاح!';

  @override
  String get dualarArabicText => 'النص العربي';

  @override
  String get dualarBookPageView => 'عرض صفحة الكتاب';

  @override
  String get dualarChangeStartNumber => 'تغيير رقم البداية';

  @override
  String get dualarCompleted => 'اكتمل';

  @override
  String get dualarContentDownloadSuccess => 'تم تنزيل المحتوى بنجاح!';

  @override
  String get dualarContentDownloadTitle => 'تنزيل المحتوى';

  @override
  String get dualarContinue => 'متابعة';

  @override
  String dualarContinueFrom(int count) {
    return 'المتابعة من $count';
  }

  @override
  String get dualarCustom => 'مخصص';

  @override
  String dualarCustomValue(int value) {
    return 'مخصص ($value)';
  }

  @override
  String dualarDeleteZikirConfirm(String name) {
    return 'هل أنت متأكد من حذف ذكر «$name»؟';
  }

  @override
  String get dualarDeleteZikirTitle => 'حذف الذكر';

  @override
  String get dualarDlSay => 'أدعية السعي';

  @override
  String get dualarDlTavaf => 'أدعية الطواف';

  @override
  String get dualarDownload => 'تنزيل';

  @override
  String get dualarDownloadAll => 'تنزيل الكل';

  @override
  String get dualarDownloadContent => 'تنزيل المحتوى';

  @override
  String get dualarDownloadDialogInfo =>
      'نزّل صور صفحات الكتاب لاستخدامها دون إنترنت. نصوص الأدعية موجودة على جهازك بالفعل.';

  @override
  String dualarDownloadErrorDetail(String error) {
    return 'حدث خطأ أثناء التنزيل: $error';
  }

  @override
  String dualarDownloadErrorGeneric(String error) {
    return 'خطأ في التنزيل: $error';
  }

  @override
  String get dualarDownloadFailedShort => 'فشل التنزيل';

  @override
  String get dualarDownloadFailedTitle => 'فشل التنزيل!';

  @override
  String dualarDownloadItemFailed(String name, String error) {
    return 'تعذّر تنزيل $name: $error';
  }

  @override
  String get dualarDownloaded => 'تم التنزيل ✓';

  @override
  String get dualarDownloading => 'جارٍ التنزيل';

  @override
  String get dualarDownloadingTitle => 'جارٍ التنزيل...';

  @override
  String get dualarEditZikirTitle => 'تعديل الذكر';

  @override
  String get dualarEndShort => 'النهاية';

  @override
  String get dualarEnterName => 'يرجى إدخال اسم!';

  @override
  String get dualarEnterNumber => 'يرجى إدخال رقم!';

  @override
  String get dualarEnterTarget => 'يرجى تحديد هدف!';

  @override
  String dualarFileDownloadError(String error) {
    return 'خطأ في تنزيل الملف: $error';
  }

  @override
  String get dualarFileDownloading => 'جارٍ تنزيل الملف...';

  @override
  String dualarFileNotDownloaded(String name, String error) {
    return 'تعذّر تنزيل الملف $name: $error';
  }

  @override
  String dualarFileProgress(int current, int total) {
    return 'جارٍ تنزيل الملف $current/$total...';
  }

  @override
  String get dualarFillAllFields => 'يرجى عدم ترك أي حقل فارغ.';

  @override
  String dualarImageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صورة',
      many: '$count صورةً',
      few: '$count صور',
      two: 'صورتان',
      one: 'صورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get dualarImageNotDownloaded => 'لم يتم تنزيل الصورة بعد';

  @override
  String get dualarMeaning => 'المعنى';

  @override
  String get dualarNewZikir => 'ذكر جديد';

  @override
  String get dualarNoInternet => 'لا يوجد اتصال بالإنترنت';

  @override
  String get dualarNoInternetCheck =>
      'لا يوجد اتصال بالإنترنت. يرجى التحقق من اتصالك.';

  @override
  String get dualarNoLanguageOption => 'لا يتوفر خيار لغة لهذه الصفحة';

  @override
  String get dualarNoSavedZikir => 'لا توجد أذكار محفوظة بعد';

  @override
  String get dualarNoSavedZikirHint =>
      'استخدم «حفظ» في المسبحة لإضافة ذكرك إلى هذه القائمة.';

  @override
  String get dualarOptions => 'خيارات';

  @override
  String dualarOverallProgress(int percent) {
    return 'الإجمالي: $percent٪';
  }

  @override
  String get dualarReading => 'النطق';

  @override
  String get dualarReset => 'إعادة الضبط';

  @override
  String get dualarResetConfirm => 'هل تريد إعادة ضبط العداد؟';

  @override
  String dualarRoundsCompleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'اكتملت $count دورة',
      many: 'اكتملت $count دورةً',
      few: 'اكتملت $count دورات',
      two: 'اكتملت دورتان',
      one: 'اكتملت دورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get dualarSaveAsTitle => 'بأي اسم تريد حفظه في القائمة؟';

  @override
  String get dualarSavedZikirs => 'أذكاري المحفوظة';

  @override
  String dualarSavtCompletedReset(int count) {
    return 'اكتملت الأشواط الـ$count. اضغط مطولًا على العداد لإعادة الضبط.';
  }

  @override
  String dualarSavtCongrats(int count) {
    return 'مبارك! أتممت الأشواط الـ$count.';
  }

  @override
  String get dualarSavtCounter => 'عداد الأشواط';

  @override
  String get dualarSavtPlusOne => 'شوط +1';

  @override
  String dualarSavtShort(int number) {
    return 'الشوط $number';
  }

  @override
  String get dualarSayDownloading => 'جارٍ تنزيل أدعية السعي...';

  @override
  String get dualarSayPageTitle => 'أدعية السعي (الصفا والمروة)';

  @override
  String dualarServerError(int code) {
    return 'خطأ في الخادم: $code';
  }

  @override
  String get dualarSetTargetTitle => 'حدّد لنفسك هدفًا.';

  @override
  String get dualarSilent => 'صامت';

  @override
  String get dualarStartFromTitle => 'من أي رقم تريد أن تبدأ العد؟';

  @override
  String get dualarStartNumberHint => 'رقم البداية';

  @override
  String get dualarStartShort => 'البداية';

  @override
  String get dualarTap => 'اضغط';

  @override
  String get dualarTargetHint => 'مثال: 500';

  @override
  String get dualarTargetReached => 'لقد وصلت إلى هدفك!';

  @override
  String dualarTargetSet(int target) {
    return 'تم تحديد هدفك: $target!';
  }

  @override
  String get dualarTargetTooBig => 'لا يمكن أن يتجاوز هدفك 99999!';

  @override
  String get dualarTargetZero => 'لا يمكن أن يكون هدفك 0!';

  @override
  String get dualarTavafDownloading => 'جارٍ تنزيل أدعية الطواف...';

  @override
  String get dualarTavafPageTitle => 'أدعية أشواط الطواف';

  @override
  String get dualarTextView => 'عرض النص';

  @override
  String get dualarTextViewOffline =>
      'يعمل عرض النص دون اتصال بالإنترنت أيضًا.';

  @override
  String get dualarThemeColor => 'لون السمة';

  @override
  String get dualarTimeout => 'انتهت المهلة';

  @override
  String get dualarTurkishTranslation => 'الترجمة التركية';

  @override
  String get dualarUndo => 'تراجع';

  @override
  String get dualarVibration => 'اهتزاز';

  @override
  String get dualarVibrationOff => 'تم إيقاف الاهتزاز';

  @override
  String get dualarVibrationOn => 'تم تشغيل الاهتزاز';

  @override
  String get dualarViewList => 'عرض القائمة';

  @override
  String dualarYourTarget(int target) {
    return 'هدفك: $target';
  }

  @override
  String dualarZikirContinuing(String name) {
    return 'تواصل ذكر «$name».';
  }

  @override
  String get dualarZikirCount => 'عدد الذكر';

  @override
  String get dualarZikirMaxReached => 'لا يمكن زيادة العداد أكثر!';

  @override
  String get dualarZikirName => 'اسم الذكر';

  @override
  String get dualarZikirNameHint => 'مثال: سبحان الله';

  @override
  String get dualarZikirSaved => 'تم حفظ ذكرك بنجاح!';

  @override
  String dualarZikirSavedCount(String name, int count) {
    return 'تم حفظ «$name» ($count)';
  }

  @override
  String get dualarZikirmatik => 'المسبحة';

  @override
  String get esmaCardSubtitle => 'أسماء الله الحسنى التسعة والتسعون';

  @override
  String esmaCount(int count) {
    return '$count اسمًا';
  }

  @override
  String get esmaDetailMissing => 'الشرح المفصّل لهذا الاسم قيد الإعداد.';

  @override
  String get esmaDraftNote =>
      'هذا المحتوى بانتظار مراجعة محرر متخصص. النطق والمعاني شروح موجزة.';

  @override
  String get esmaEmpty => 'لا يوجد اسم مطابق.';

  @override
  String get esmaFavorite => 'مفضلة';

  @override
  String esmaFavorites(int count) {
    return 'المفضلة ($count)';
  }

  @override
  String get esmaHikmet => 'الحكمة والعبرة';

  @override
  String get esmaInQuran => 'في القرآن';

  @override
  String get esmaListen => 'استمع';

  @override
  String get esmaMana => 'المعنى';

  @override
  String get esmaMenkibeNote =>
      'منقبة: حكاية للعبرة منقولة عن الصالحين، وليست حديثاً ولا آية.';

  @override
  String get esmaNoVoice =>
      'لا يوجد صوت لهذه اللغة على هذا الجهاز. يمكن إضافته من إعدادات \"تحويل النص إلى كلام\".';

  @override
  String get esmaSearchHint => 'ابحث بالاسم أو النطق أو المعنى';

  @override
  String get esmaSourceNote =>
      'أهم المصادر: الغزالي، المقصد الأسنى؛ موسوعة الوقف التركي. الترتيب: الترمذي، الدعوات 82.';

  @override
  String get esmaStoryHadis => 'حديث';

  @override
  String get esmaStoryKissa => 'قصة قرآنية';

  @override
  String get esmaStoryMenkibe => 'منقبة';

  @override
  String get esmaStorySiyer => 'سيرة';

  @override
  String get esmaTitle => 'الأسماء الحسنى';

  @override
  String get esmaVoiceHint =>
      'استمع إلى الأصوات على هاتفك واختر أحدها، وسيُحفظ اختيارك.';

  @override
  String esmaVoiceN(int n) {
    return 'الصوت $n';
  }

  @override
  String get esmaVoiceTitle => 'اختر الصوت';

  @override
  String get esmaZikir => 'الذكر';

  @override
  String esmaZikirLine(String ad, int sayi) {
    return 'يا $ad · $sayi مرة';
  }

  @override
  String get esmaZikirNote =>
      'العدد هو قيمة الاسم بحساب الجُمَّل، وهو عادة عند بعض العلماء وليس واجباً شرعياً.';

  @override
  String get esnafAllTransactions => 'كل العمليات';

  @override
  String get esnafAmountInvalid => 'أدخل مبلغًا صحيحًا.';

  @override
  String get esnafAmountLabel => 'المبلغ (ر.س)';

  @override
  String esnafAmountTooHigh(String max) {
    return 'الحد الأقصى للعملية الواحدة هو $max.';
  }

  @override
  String get esnafBackHome => 'الرئيسية';

  @override
  String get esnafByMethod => 'حسب طريقة الدفع';

  @override
  String esnafCalcCoupon(String code) {
    return 'القسيمة $code';
  }

  @override
  String esnafCalcDiscount(int percent) {
    return 'الخصم ($percent%)';
  }

  @override
  String get esnafCalcGross => 'المبلغ الإجمالي';

  @override
  String get esnafCalcPayable => 'المبلغ المستحق';

  @override
  String get esnafCalcPointsBalance => 'رصيد الضيف';

  @override
  String get esnafCalcPointsEarned => 'النقاط المكتسبة';

  @override
  String get esnafCalcPointsNeeded => 'النقاط المطلوبة';

  @override
  String get esnafCalcPointsSpent => 'النقاط المستخدمة';

  @override
  String get esnafCancelAction => 'إلغاء';

  @override
  String esnafCancelConfirmBody(String guest, String amount) {
    return 'سيتم إلغاء عملية $guest بمبلغ $amount. لا يمكن التراجع عن ذلك.';
  }

  @override
  String get esnafCancelConfirmTitle => 'هل أنت متأكد؟';

  @override
  String get esnafCancelDenied => 'تعذر الإلغاء: ربما انتهت مهلة الـ 24 ساعة.';

  @override
  String get esnafCancelDone => 'تم إلغاء العملية.';

  @override
  String get esnafCancelReason => 'سبب الإلغاء';

  @override
  String get esnafCancelReasonPrompt =>
      'اكتب سبب الإلغاء. ستطلع الوكالة على هذا السجل.';

  @override
  String get esnafCancelReasonRequired => 'يرجى كتابة سبب مختصر.';

  @override
  String get esnafCancelTitle => 'إلغاء العملية';

  @override
  String get esnafCancelWindowPassed => 'يمكن إلغاء العمليات خلال 24 ساعة فقط.';

  @override
  String get esnafCancelledAt => 'وقت الإلغاء';

  @override
  String get esnafCancelledTag => 'ملغاة';

  @override
  String esnafCodeLabel(String code) {
    return 'الرمز: $code';
  }

  @override
  String get esnafContinue => 'متابعة';

  @override
  String get esnafCopied => 'تم نسخ التقرير.';

  @override
  String get esnafCopy => 'نسخ';

  @override
  String esnafCouponApplied(String amount) {
    return 'خصم القسيمة المطبق: $amount';
  }

  @override
  String get esnafCouponEnterAmount => 'يُحسب خصم القسيمة بعد إدخال المبلغ.';

  @override
  String get esnafCouponErrAlreadyUsed => 'استخدم الضيف هذه القسيمة من قبل.';

  @override
  String get esnafCouponErrExhausted => 'بلغت القسيمة حد الاستخدام.';

  @override
  String get esnafCouponErrExpired => 'انتهت صلاحية القسيمة.';

  @override
  String get esnafCouponErrInactive => 'القسيمة غير مفعلة.';

  @override
  String esnafCouponErrMinSpend(String amount) {
    return 'هذه القسيمة صالحة للمشتريات من $amount فأكثر.';
  }

  @override
  String get esnafCouponErrNotFound => 'لم يتم العثور على القسيمة.';

  @override
  String get esnafCouponErrNotStarted => 'لم تبدأ القسيمة بعد.';

  @override
  String get esnafCouponErrOtherAgency => 'القسيمة غير صالحة لوكالة هذا الضيف.';

  @override
  String get esnafCouponErrOtherShop => 'القسيمة غير صالحة في هذا المتجر.';

  @override
  String get esnafCouponErrSave =>
      'تعذر استخدام القسيمة: ربما استخدمها الضيف من قبل أو نفدت للتو. اطلب من الضيف إنشاء رمز جديد بدون القسيمة.';

  @override
  String get esnafCouponErrZero => 'لا يمكن تطبيق خصم القسيمة على هذا المبلغ.';

  @override
  String esnafCouponFixed(String amount) {
    return 'خصم $amount';
  }

  @override
  String get esnafCouponInvalidHint =>
      'لا يمكن تسجيل العملية بهذا الرمز. اطلب من الضيف إنشاء رمز جديد بدون القسيمة.';

  @override
  String get esnafCouponLoading => 'جارٍ التحقق من القسيمة…';

  @override
  String esnafCouponMax(String amount) {
    return 'بحد أقصى $amount';
  }

  @override
  String esnafCouponMin(String amount) {
    return 'للمشتريات من $amount فأكثر';
  }

  @override
  String esnafCouponPercent(String value) {
    return 'خصم $value%';
  }

  @override
  String esnafCouponTitle(String code) {
    return 'القسيمة: $code';
  }

  @override
  String get esnafDayReport => 'تقرير نهاية اليوم';

  @override
  String esnafDiscountBadge(int percent) {
    return 'خصم $percent%';
  }

  @override
  String esnafDiscountShort(String amount) {
    return 'خصم $amount';
  }

  @override
  String get esnafErrExpired => 'انتهت صلاحية الرمز';

  @override
  String get esnafErrExpiredBody =>
      'انتهت صلاحية الرمز. اطلب من الضيف رمزًا جديدًا وامسحه مرة أخرى.';

  @override
  String get esnafErrInvalidCode =>
      'هذا الرمز غير صالح أو منتهي الصلاحية أو مستخدم مسبقًا.';

  @override
  String get esnafErrNetwork =>
      'مشكلة في الاتصال. تحقق من الإنترنت وحاول مرة أخرى.';

  @override
  String get esnafErrNotFound => 'لم يتم العثور على الرمز';

  @override
  String get esnafErrNotOurs => 'هذا ليس رمزًا من دليل العمرة';

  @override
  String get esnafErrNotOursBody => 'اطلب من الضيف فتح رمز المتجر في التطبيق.';

  @override
  String get esnafErrOtherAgency => 'ليست وكالة متعاقدة';

  @override
  String get esnafErrOtherAgencyBody =>
      'لا يوجد اتفاق خصم بين متجرك ووكالة هذا الضيف.';

  @override
  String get esnafErrSave => 'تعذر الحفظ. يرجى المحاولة مرة أخرى.';

  @override
  String get esnafErrTitle => 'لم يتم حفظ العملية';

  @override
  String get esnafErrUsed => 'الرمز مستخدم مسبقًا';

  @override
  String esnafErrUsedAt(String shop) {
    return 'تم استخدام هذا الرمز في متجر \"$shop\". اطلب من الضيف رمزًا جديدًا.';
  }

  @override
  String get esnafErrUsedBody => 'اطلب من الضيف إنشاء رمز جديد.';

  @override
  String get esnafGuest => 'الضيف';

  @override
  String get esnafGuestPoints => 'رصيد النقاط';

  @override
  String get esnafGuestTrip => 'الرحلة';

  @override
  String get esnafHistoryTitle => 'سجل العمليات';

  @override
  String get esnafLoadFailed => 'تعذر تحميل البيانات';

  @override
  String get esnafLoadFailedBody => 'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.';

  @override
  String get esnafLoginCodeError =>
      'يجب أن يتكون رمز التاجر من 6 خانات (A-Z، 2-9).';

  @override
  String get esnafLoginCodeLabel => 'رمز التاجر';

  @override
  String get esnafLoginHint =>
      'يتم تزويدك بالرمز والرقم السري من قبل وكالة السفر.';

  @override
  String get esnafLoginNotMerchant => 'هذا الحساب ليس حساب تاجر.';

  @override
  String get esnafLoginPinError => 'يجب أن يتكون الرقم السري من 6 أرقام.';

  @override
  String get esnafLoginPinLabel => 'الرقم السري (PIN)';

  @override
  String get esnafLoginType => 'تاجر';

  @override
  String get esnafLoginUseMerchant =>
      'هذا حساب تاجر. يرجى اختيار تسجيل الدخول كـ \"تاجر\".';

  @override
  String get esnafLoginWrong => 'رمز التاجر أو الرقم السري غير صحيح.';

  @override
  String get esnafLogoCamera => 'التقط صورة';

  @override
  String get esnafLogoGallery => 'اختر من المعرض';

  @override
  String get esnafLogoRemove => 'إزالة الشعار';

  @override
  String get esnafLogout => 'تسجيل الخروج';

  @override
  String get esnafLogoutConfirm => 'هل تريد تسجيل الخروج؟';

  @override
  String get esnafMenuShopInfo => 'معلومات متجري';

  @override
  String get esnafMethodAll => 'الكل';

  @override
  String get esnafMethodCard => 'بطاقة ائتمان';

  @override
  String get esnafMethodCash => 'نقدًا';

  @override
  String get esnafMethodLabel => 'طريقة الدفع';

  @override
  String get esnafMethodPoints => 'نقاط';

  @override
  String get esnafNewTx => 'عملية جديدة';

  @override
  String get esnafNoCollectNote =>
      'التطبيق لا يحصّل الدفع، بل يسجّل العملية فقط.';

  @override
  String get esnafNoTransactions => 'لا توجد عمليات مطابقة لهذا الفلتر.';

  @override
  String get esnafNoTransactionsToday => 'لا توجد عمليات اليوم بعد.';

  @override
  String get esnafNoteLabel => 'ملاحظة (اختياري)';

  @override
  String esnafPointsInsufficient(String need, String balance) {
    return 'النقاط غير كافية: المطلوب $need، الرصيد $balance.';
  }

  @override
  String get esnafPointsNone => 'لا يملك الضيف نقاطًا، لا يمكن الدفع بالنقاط.';

  @override
  String get esnafRange30 => '30 يومًا';

  @override
  String get esnafRange7 => '7 أيام';

  @override
  String get esnafRangeCustom => 'مخصص';

  @override
  String get esnafRangeToday => 'اليوم';

  @override
  String get esnafRecentTransactions => 'آخر العمليات';

  @override
  String get esnafReportCancelled => 'العمليات الملغاة';

  @override
  String get esnafReportFooter => 'دليل العمرة – لوحة التاجر';

  @override
  String esnafReportHeader(String shop) {
    return '$shop – تقرير نهاية اليوم';
  }

  @override
  String get esnafReportPickDay => 'اختر يوم التقرير';

  @override
  String get esnafReviewComplaint => 'شكوى';

  @override
  String get esnafReviewTitle => 'تقييم الضيف';

  @override
  String esnafSar(String amount) {
    return '$amount ر.س';
  }

  @override
  String get esnafSaveTx => 'حفظ العملية';

  @override
  String get esnafScanAgain => 'امسح مرة أخرى';

  @override
  String get esnafScanQr => 'امسح رمز QR';

  @override
  String get esnafScanQrHint => 'امسح الرمز الظاهر على هاتف الضيف';

  @override
  String get esnafShopDescription => 'الوصف';

  @override
  String get esnafShopHours => 'ساعات العمل';

  @override
  String get esnafShopInactive =>
      'متجرك غير نشط حاليًا ولا يمكن تسجيل عمليات. يرجى التواصل مع الوكالة.';

  @override
  String get esnafShopNotFound => 'لم يتم العثور على المتجر';

  @override
  String get esnafShopNotFoundBody =>
      'لا يوجد متجر مرتبط بحسابك. يرجى التواصل مع وكالة السفر.';

  @override
  String get esnafShopPhone => 'الهاتف';

  @override
  String get esnafShopReadOnlyNote =>
      'يمكن للوكالة فقط تغيير اسم المتجر ونسبة الخصم.';

  @override
  String get esnafShopSaved => 'تم حفظ معلومات المتجر.';

  @override
  String get esnafShopWhatsapp => 'واتساب';

  @override
  String get esnafStatCount => 'العمليات';

  @override
  String get esnafStatDiscount => 'الخصم المقدم';

  @override
  String get esnafStatNet => 'صافي المبيعات';

  @override
  String get esnafSuccessBody =>
      'استلم المبلغ من خلال صندوقك أو جهاز نقاط البيع الخاص بك.';

  @override
  String get esnafSuccessTitle => 'تم حفظ العملية';

  @override
  String get esnafTime => 'الوقت';

  @override
  String get esnafTitle => 'لوحة التاجر';

  @override
  String get esnafTodaySummary => 'ملخص اليوم';

  @override
  String get esnafTxTitle => 'عملية جديدة';

  @override
  String get ezanAlarmAddOwn => 'أضف أذانًا من هاتفي';

  @override
  String get ezanAlarmAddOwnSub => 'اختر تسجيل أذان (MP3) تحبه.';

  @override
  String get ezanAlarmAdhan => 'الأذان';

  @override
  String get ezanAlarmAksam => 'المغرب';

  @override
  String get ezanAlarmAppliedAll => 'طُبّق الصوت على كل الصلوات.';

  @override
  String get ezanAlarmApplyAll => 'استخدم هذا الصوت لكل الصلوات';

  @override
  String get ezanAlarmBadgeOff => 'متوقف';

  @override
  String get ezanAlarmBadgeOn => 'مفعّل';

  @override
  String get ezanAlarmBefore => 'قبل الوقت';

  @override
  String get ezanAlarmBuiltIn => 'مدمج';

  @override
  String get ezanAlarmCardSub =>
      'أذان أو إشعار في الصلوات الخمس، وتذكير قبل الوقت وقبل خروجه';

  @override
  String get ezanAlarmChange => 'تغيير';

  @override
  String get ezanAlarmChannelAdhan => 'الأذان';

  @override
  String get ezanAlarmChannelNotif => 'إشعارات المواقيت';

  @override
  String get ezanAlarmDelete => 'حذف الصوت';

  @override
  String get ezanAlarmDownloadFailed =>
      'تعذّر تنزيل الصوت. تحقّق من اتصال الإنترنت.';

  @override
  String get ezanAlarmDownloaded => 'تم التنزيل';

  @override
  String get ezanAlarmEnable => 'منبّه الأذان';

  @override
  String get ezanAlarmEnableSub =>
      'عند دخول الوقت يُرفع الأذان بصوت المؤذن الذي اخترته أو يصل إشعار عادي، دون إنترنت ودون فتح التطبيق.';

  @override
  String get ezanAlarmEnding => 'قبل خروج الوقت';

  @override
  String get ezanAlarmEndingHint =>
      'نهاية الوقت: الشروق للفجر، والعصر للظهر، والمغرب للعصر، والعشاء للمغرب، وفجر اليوم التالي للعشاء.';

  @override
  String get ezanAlarmFajrBadge => 'أذان الفجر';

  @override
  String get ezanAlarmFajrHint =>
      'يتضمن أذان الفجر «الصلاة خير من النوم»؛ فاختره للفجر فقط.';

  @override
  String get ezanAlarmGroupKudus => 'القدس · المسجد الأقصى';

  @override
  String get ezanAlarmGroupKuveyt => 'الكويت';

  @override
  String get ezanAlarmGroupMedine => 'المدينة · المسجد النبوي';

  @override
  String get ezanAlarmGroupMekke => 'مكة · المسجد الحرام';

  @override
  String get ezanAlarmGroupMisir => 'مصر';

  @override
  String get ezanAlarmGroupOwn => 'ما أضفته';

  @override
  String get ezanAlarmGroupSuudi => 'السعودية';

  @override
  String get ezanAlarmGroupTurkiye => 'تركيا';

  @override
  String get ezanAlarmGroupYemen => 'اليمن';

  @override
  String get ezanAlarmIkindi => 'العصر';

  @override
  String get ezanAlarmIosNote =>
      'على iPhone تُشغَّل عند دخول الوقت أول 28 ثانية من أذان المسجد النبوي أو الأذان التركي كصوت للإشعار. اضغط على الإشعار لسماع الأذان كاملًا بصوت المؤذن الذي اخترته. لا يصدر صوت والهاتف صامت. افتح التطبيق كل بضعة أيام لتستمر التنبيهات.';

  @override
  String get ezanAlarmLocation => 'المواقيت';

  @override
  String get ezanAlarmMedine => 'المدينة المنورة';

  @override
  String get ezanAlarmMedineShort => 'المدينة';

  @override
  String get ezanAlarmMekke => 'مكة المكرمة';

  @override
  String get ezanAlarmMekkeShort => 'مكة';

  @override
  String ezanAlarmMinutes(int count) {
    return '$count د';
  }

  @override
  String ezanAlarmMinutesBefore(int count) {
    return 'قبل $count د';
  }

  @override
  String ezanAlarmMinutesLeft(int count) {
    return 'قبل الخروج بـ $count د';
  }

  @override
  String get ezanAlarmNoTimes =>
      'تعذّر تحميل المواقيت. اتصل بالإنترنت وافتح هذه الشاشة مرة، وتُحفظ المواقيت لشهر.';

  @override
  String get ezanAlarmNone => 'لا توجد تنبيهات.';

  @override
  String get ezanAlarmNotif => 'إشعار';

  @override
  String ezanAlarmNotifAdhan(String vakit) {
    return 'أذان $vakit';
  }

  @override
  String ezanAlarmNotifBefore(String vakit, int count) {
    return 'بقي $count دقيقة على $vakit';
  }

  @override
  String ezanAlarmNotifBody(String yer, String saat) {
    return '$yer · $saat';
  }

  @override
  String ezanAlarmNotifEnding(String vakit, int count) {
    return 'بقي $count دقيقة على خروج وقت $vakit';
  }

  @override
  String ezanAlarmNotifEndingBody(String yer, String saat) {
    return '$yer · يخرج الوقت $saat';
  }

  @override
  String ezanAlarmNotifEntered(String vakit) {
    return 'دخل وقت $vakit';
  }

  @override
  String get ezanAlarmOff => 'إيقاف';

  @override
  String get ezanAlarmOgle => 'الظهر';

  @override
  String get ezanAlarmOnTime => 'عند دخول الوقت';

  @override
  String get ezanAlarmPermBattery => 'إيقاف تحسين البطارية';

  @override
  String get ezanAlarmPermBatterySub =>
      'بعض الهواتف تؤخر المنبّهات في الخلفية؛ اجعل ريحفن دون قيود.';

  @override
  String get ezanAlarmPermExact => 'المنبّهات الدقيقة';

  @override
  String get ezanAlarmPermExactSub =>
      'لازم ليُرفع الأذان في دقيقته. بدونه قد يتأخر المنبّه ويصل إشعار بدل الأذان.';

  @override
  String get ezanAlarmPermNotif => 'إذن الإشعارات';

  @override
  String get ezanAlarmPermNotifSub => 'للإشعارات ولزر الإيقاف أثناء الأذان.';

  @override
  String get ezanAlarmPermTitle => 'ليعمل في وقته';

  @override
  String get ezanAlarmPickTurkiye => 'اختر المحافظة والمنطقة في تركيا';

  @override
  String get ezanAlarmPickVoice => 'اختر المؤذن';

  @override
  String ezanAlarmPickVoiceFor(String vakit) {
    return 'صوت أذان $vakit';
  }

  @override
  String get ezanAlarmPreviewFailed => 'تعذّر تشغيل الصوت.';

  @override
  String get ezanAlarmRefreshBody =>
      'المواقيت المجدولة توشك على الانتهاء. افتح ريحفن مرة للاستمرار.';

  @override
  String get ezanAlarmRefreshTitle => 'منبّه الأذان';

  @override
  String get ezanAlarmSabah => 'الفجر';

  @override
  String get ezanAlarmShortNote =>
      'في التذكير قبل الوقت وقبل خروجه تُسمع التكبيرات الأولى فقط، ويُرفع الأذان كاملًا عند دخول الوقت.';

  @override
  String get ezanAlarmSilentMode => 'لا أذان عندما يكون الهاتف صامتًا';

  @override
  String get ezanAlarmSilentModeSub =>
      'في الوضع الصامت أو الاهتزاز يصل إشعار فقط، ولا يُرفع الأذان أثناء المكالمة.';

  @override
  String ezanAlarmSize(String mb) {
    return '$mb م.ب';
  }

  @override
  String get ezanAlarmSound => 'الصوت';

  @override
  String get ezanAlarmSourceSa => 'تقويم أم القرى، يُحسب على الجهاز دون إنترنت';

  @override
  String get ezanAlarmSourceTr => 'مواقيت رئاسة الشؤون الدينية التركية';

  @override
  String get ezanAlarmStop => 'إيقاف';

  @override
  String get ezanAlarmStopNow => 'إيقاف الأذان';

  @override
  String get ezanAlarmTest => 'تجربة';

  @override
  String get ezanAlarmTestBody =>
      'تجربة: سيعمل المنبّه بهذا الصوت وهذا المستوى.';

  @override
  String get ezanAlarmTitle => 'منبّه الأذان';

  @override
  String get ezanAlarmToday => 'اليوم';

  @override
  String get ezanAlarmTomorrow => 'غدًا';

  @override
  String get ezanAlarmTurkiye => 'تركيا';

  @override
  String get ezanAlarmUpcoming => 'التنبيهات القادمة';

  @override
  String get ezanAlarmVibrate => 'اهتزاز مع الأذان';

  @override
  String get ezanAlarmVoice => 'صوت الأذان';

  @override
  String get ezanAlarmVoiceNote =>
      'الأصوات المعلَّمة \"مدمج\" جاهزة مع التطبيق، والبقية تُنزَّل مرة عند اختيارها ثم تعمل دون إنترنت. اضغط ▶ للاستماع.';

  @override
  String get ezanAlarmVoiceSource =>
      'تسجيلات الأذان: أرشيف Kiwifu/adhan-mp3 المفتوح (GitHub).';

  @override
  String get ezanAlarmVolume => 'مستوى صوت الأذان';

  @override
  String get ezanAlarmVolumeSub => 'نسبةً إلى مستوى صوت المنبّه في الهاتف';

  @override
  String get ezanAlarmYatsi => 'العشاء';

  @override
  String get genelBildirimAudienceNote =>
      'يظهر في صفحة الإشعارات لجميع المستخدمين (الوكالة والأفراد والزوار)، ويصل كتنبيه لمن يفتح التطبيق.';

  @override
  String get genelBildirimConfirmBody =>
      'سيصل هذا الإشعار إلى جميع مستخدمي التطبيق.';

  @override
  String get genelBildirimConfirmTitle => 'إرسال للجميع؟';

  @override
  String get genelBildirimDeleteTitle => 'حذف الإشعار؟';

  @override
  String get genelBildirimFieldBody => 'الرسالة';

  @override
  String get genelBildirimFieldTitle => 'العنوان';

  @override
  String get genelBildirimHistory => 'المُرسلة';

  @override
  String get genelBildirimKaynak => 'Rıhven';

  @override
  String get genelBildirimModuleDesc => 'إعلانات التحديث والتغيير والصيانة';

  @override
  String get genelBildirimNew => 'إشعار جديد';

  @override
  String get genelBildirimSend => 'إرسال للجميع';

  @override
  String get genelBildirimSendError => 'تعذّر إتمام العملية. تحقق من الاتصال.';

  @override
  String get genelBildirimSent => 'تم إرسال الإشعار.';

  @override
  String get genelBildirimSentNoPush =>
      'تم الإرسال. تعذّر الوصول إلى خادم الإشعارات، فيصل الآن فقط لمن يفتح التطبيق، ويراه الآخرون عند فتحه.';

  @override
  String get genelBildirimSubtitle => 'لجميع مستخدمي التطبيق';

  @override
  String get genelBildirimTitle => 'إشعار عام';

  @override
  String get genelBildirimTplBakimBody =>
      'سيخضع نظامنا للصيانة لفترة قصيرة، وقد لا تعمل بعض الأقسام خلالها. شكرًا لتفهمكم.';

  @override
  String get genelBildirimTplBakimTitle => 'صيانة مجدولة';

  @override
  String get genelBildirimTplDegisiklikBody => 'جدّدنا بعض أقسام التطبيق: ';

  @override
  String get genelBildirimTplDegisiklikTitle => 'الجديد في التطبيق';

  @override
  String get genelBildirimTplGuncellemeBody =>
      'صدر إصدار جديد من التطبيق. حدّثه من المتجر لاستخدام الميزات الجديدة.';

  @override
  String get genelBildirimTplGuncellemeTitle => 'إصدار جديد متاح';

  @override
  String get genelBildirimTurBakim => 'صيانة';

  @override
  String get genelBildirimTurDegisiklik => 'جديد';

  @override
  String get genelBildirimTurDuyuru => 'إعلان';

  @override
  String get genelBildirimTurGuncelleme => 'تحديث';

  @override
  String get guestAgencyBody =>
      'يعطيك مرشدك معرّف مستخدم وكلمة مرور. اختر \"ضيف\" في شاشة الدخول وأدخلهما.';

  @override
  String get guestAgencyTitle => 'هل تسافر مع وكالة؟';

  @override
  String get guestContinue => 'المتابعة دون تسجيل الدخول';

  @override
  String get guestIndividualBody =>
      'أنشئ حسابًا خلال ثوانٍ بحساب Apple أو Google؛ واشترِ الباقات وأنشئ خطة رحلتك.';

  @override
  String get guestIndividualBodyNotr =>
      'أنشئ حسابًا خلال ثوانٍ بحساب Apple أو Google وأنشئ خطة رحلتك.';

  @override
  String get guestIndividualTitle => 'هل تسافر بمفردك؟';

  @override
  String get guestLoginButton => 'تسجيل الدخول';

  @override
  String get guestLoginRequiredBody =>
      'إن كنت مسافرًا مع وكالة فسجّل الدخول بمعرّف المستخدم الذي أعطاك إياه مرشدك؛ ويسجّل المستخدمون الأفراد الدخول بحساباتهم.';

  @override
  String get guestLoginRequiredTitle => 'سجّل الدخول لاستخدام هذه الميزة';

  @override
  String get guestProfileBody =>
      'يمكنك استخدام الأدعية والقرآن والمسبحة والقبلة وشاشات المعلومات دون تسجيل الدخول. سجّل الدخول لمعلومات الرحلة واللاسلكي والختمة الجماعية والباقات.';

  @override
  String get guestProfileBodyNotr =>
      'يمكنك استخدام الأدعية والقرآن والمسبحة والقبلة وشاشات المعلومات دون تسجيل الدخول. سجّل الدخول لمعلومات الرحلة واللاسلكي والختمة الجماعية.';

  @override
  String get guestProfileTitle => 'أهلًا بك';

  @override
  String get guestSupport => 'الدعم الفني';

  @override
  String hacArafahDate(String date) {
    return 'يوم عرفة: $date';
  }

  @override
  String get hacBasics => 'أساسيات';

  @override
  String get hacCardSub =>
      'المناسك يومًا بيوم والأدعية والتنبيهات وقائمة الاستعداد';

  @override
  String get hacChecklist => 'قائمة الاستعداد';

  @override
  String hacChecklistProgress(int done, int total) {
    return 'تم $done من $total';
  }

  @override
  String get hacChecklistReset => 'إعادة تعيين القائمة';

  @override
  String get hacDateNote =>
      'تُحسب التواريخ تلقائيًا كل عام وفق تقويم أم القرى، وقد تتغير يومًا بحسب إعلان رؤية الهلال في السعودية.';

  @override
  String get hacDay10 => 'أول أيام العيد';

  @override
  String get hacDay10Sub => 'الرمي والنحر والحلق وطواف الإفاضة';

  @override
  String get hacDay11 => 'أيام التشريق';

  @override
  String get hacDay11Sub => 'المبيت بمنى ورمي الجمرات الثلاث';

  @override
  String get hacDay8 => 'يوم التروية';

  @override
  String get hacDay8Sub => 'الإحرام بالحج والتوجه إلى منى';

  @override
  String get hacDay9 => 'يوم عرفة';

  @override
  String get hacDay9Sub => 'الوقوف بعرفة، ركن الحج الأعظم';

  @override
  String hacDaysLeft(int count) {
    return 'بقي $count يومًا على يوم عرفة';
  }

  @override
  String get hacIntro =>
      'جميع مراحل الحج من الإحرام إلى طواف الوداع. الأحكام على المذهب الحنفي، وما يختلف فيه الشافعية مبيَّن في المربعات الزرقاء.';

  @override
  String get hacNight => 'ليلة العيد';

  @override
  String get hacNightSub => 'المبيت بمزدلفة وجمع الجمار';

  @override
  String get hacRelated => 'شاشات ذات صلة';

  @override
  String get hacSeasonCardSub => 'موسم الحج: المناسك والأدعية وقائمة الاستعداد';

  @override
  String get hacSection => 'لحجاج بيت الله';

  @override
  String get hacTimeline => 'الحج يومًا بيوم';

  @override
  String get hacTitle => 'دليل الحج';

  @override
  String get hacTodayBadge => 'اليوم';

  @override
  String hacTodayIs(String day) {
    return 'اليوم: $day';
  }

  @override
  String get hacVeda => 'المغادرة';

  @override
  String get hacVedaSub => 'طواف الوداع';

  @override
  String get hacVedaWhen => 'عند مغادرة مكة';

  @override
  String hacYear(String year) {
    return 'حج $year';
  }

  @override
  String get haritaAttribution =>
      '© مساهمو OpenStreetMap. بيانات الخريطة متاحة بموجب رخصة ODbL.';

  @override
  String get haritaCancel => 'إلغاء';

  @override
  String get haritaDelete => 'حذف';

  @override
  String haritaDeleteBody(String name) {
    return 'سيتم حذف خريطة $name من الجهاز. يمكنك تحميلها مجددًا في أي وقت.';
  }

  @override
  String get haritaDeleteTitle => 'حذف هذه الخريطة؟';

  @override
  String get haritaDeleted => 'تم حذف الخريطة';

  @override
  String get haritaDownload => 'تحميل';

  @override
  String get haritaEmpty => 'لا توجد حزم خرائط بعد.';

  @override
  String get haritaErrChecksum =>
      'تعذر التحقق من الملف الذي تم تحميله. يرجى المحاولة مجددًا.';

  @override
  String get haritaErrDisk =>
      'لا توجد مساحة كافية على الجهاز أو تعذرت كتابة الملف.';

  @override
  String get haritaErrNetwork => 'حدث خطأ في الاتصال أثناء التحميل.';

  @override
  String get haritaErrUnsafe => 'حزمة الخريطة غير صالحة ولم يتم تثبيتها.';

  @override
  String get haritaInstalledOk => 'تم تحميل الخريطة وتثبيتها';

  @override
  String get haritaIntro =>
      'تُحمَّل الخرائط مسبقًا لتعمل دون إنترنت. الملفات كبيرة، لذا يُنصح بالتحميل عبر Wi-Fi.';

  @override
  String get haritaManifestError =>
      'تعذر تحميل قائمة الخرائط. تُعرض الخرائط المثبّتة على الجهاز فقط.';

  @override
  String get haritaQuickSub => 'حمّل خرائط مكة والمدينة مسبقًا';

  @override
  String get haritaRetry => 'إعادة المحاولة';

  @override
  String haritaSize(String mb) {
    return '$mb م.ب';
  }

  @override
  String haritaStatusDownloading(int percent) {
    return 'جارٍ التحميل $percent%';
  }

  @override
  String get haritaStatusInstalled => 'مثبّتة';

  @override
  String get haritaStatusInstalling => 'جارٍ التثبيت...';

  @override
  String get haritaStatusNone => 'لم يتم التحميل';

  @override
  String get haritaStatusUpdate => 'تحديث متاح';

  @override
  String get haritaTitle => 'الخرائط دون إنترنت';

  @override
  String haritaTotalUsed(String size) {
    return 'المساحة المستخدمة: $size';
  }

  @override
  String get haritaUpdate => 'تحديث';

  @override
  String haritaVersionBoth(int installed, int latest) {
    return 'الإصدار المثبّت: $installed · الأحدث: $latest';
  }

  @override
  String haritaVersionInstalledOnly(int installed) {
    return 'الإصدار المثبّت: $installed';
  }

  @override
  String haritaVersionLatest(int latest) {
    return 'الإصدار: $latest';
  }

  @override
  String get hatimBlock => 'حظر هذا الشخص';

  @override
  String hatimBlockConfirm(String name) {
    return 'لن تُعرض عليك مجموعات $name بعد الآن. هل تريد المتابعة؟';
  }

  @override
  String get hatimBlocked => 'تم حظر الشخص.';

  @override
  String get hatimCancel => 'إلغاء';

  @override
  String get hatimCardSubtitle => 'اختموا القرآن معًا وتقاسموا الأجزاء';

  @override
  String get hatimCompletedBadge => 'مكتملة';

  @override
  String get hatimCompletedBanner => 'اكتملت الختمة، تقبّل الله';

  @override
  String get hatimConfirm => 'نعم';

  @override
  String get hatimContentRules =>
      'يُمنع الاسم أو النية غير اللائقة أو الإهانة في المجموعات العامة، ويُراجع المحتوى المُبلَّغ عنه ويُزال.';

  @override
  String get hatimCreateButton => 'إنشاء المجموعة';

  @override
  String get hatimCreateTitle => 'مجموعة ختمة جديدة';

  @override
  String get hatimCreated => 'تم إنشاء مجموعة الختمة';

  @override
  String hatimDeadline(String date) {
    return 'الموعد: $date';
  }

  @override
  String get hatimDeadlineClear => 'إزالة';

  @override
  String get hatimDeadlineLabel => 'التاريخ المستهدف (اختياري)';

  @override
  String get hatimDeadlineNone => 'لم يُحدَّد تاريخ';

  @override
  String get hatimDelete => 'حذف المجموعة';

  @override
  String get hatimDeleteConfirm => 'ستُحذف المجموعة وكل تقدّمها. هل أنت متأكد؟';

  @override
  String hatimDoneBy(String name) {
    return 'قرأه: $name';
  }

  @override
  String get hatimDoneToast => 'تقبّل الله!';

  @override
  String get hatimEdit => 'تعديل';

  @override
  String get hatimEditTitle => 'تعديل المجموعة';

  @override
  String get hatimEmptyDiscover =>
      'لا توجد مجموعات أخرى يمكنك الانضمام إليها حاليًا.';

  @override
  String get hatimEmptyMine =>
      'ليس لديك مجموعات ختمة بعد. أنشئ مجموعة جديدة أو انضم إلى مجموعة من تبويب الاستكشاف.';

  @override
  String get hatimErrAlreadyDone => 'تمت قراءة هذا الجزء بالفعل';

  @override
  String get hatimErrCreateTooSoon =>
      'يرجى الانتظار دقيقة قبل إنشاء مجموعة أخرى.';

  @override
  String get hatimErrFull => 'المجموعة ممتلئة (200 عضو كحد أقصى)';

  @override
  String get hatimErrGeneric => 'تعذّر إتمام العملية. يرجى المحاولة مرة أخرى.';

  @override
  String get hatimErrNetwork => 'مشكلة في الاتصال. يرجى المحاولة مرة أخرى.';

  @override
  String get hatimErrNotActive => 'اكتملت هذه الختمة. انتظر بدء ختمة جديدة.';

  @override
  String get hatimErrNotSignedIn =>
      'لم يتم العثور على جلسة. يرجى تسجيل الدخول مجددًا.';

  @override
  String get hatimErrNotYours => 'لم يعد هذا الجزء لك';

  @override
  String get hatimErrPermission => 'ليست لديك صلاحية لهذا الإجراء';

  @override
  String get hatimErrQuotaCuz =>
      'يمكنك أخذ 3 أجزاء كحد أقصى. أنهِ ما لديك أولًا.';

  @override
  String get hatimErrQuotaSayfa =>
      'يمكنك أخذ 20 صفحة كحد أقصى. أنهِ ما لديك أولًا.';

  @override
  String get hatimErrRejoinTooSoon =>
      'يرجى الانتظار قليلًا قبل الانضمام إلى المجموعة مجددًا.';

  @override
  String get hatimErrTakenCuz => 'أخذ شخص آخر هذا الجزء للتو';

  @override
  String get hatimErrTakenSayfa => 'أخذ شخص آخر هذه الصفحة للتو';

  @override
  String get hatimErrTooSoon =>
      'امنح نفسك وقتًا للقراءة. يمكنك الإنهاء بعد دقيقة على الأقل من أخذ الجزء.';

  @override
  String get hatimEvCompleted => 'اكتملت الختمة! تقبّل الله';

  @override
  String hatimEvCreate(String name) {
    return 'أنشأ $name المجموعة';
  }

  @override
  String hatimEvDoneCuz(String name, int n, int done, int total) {
    return 'أنهى $name الجزء $n ($done/$total)';
  }

  @override
  String hatimEvDoneSayfa(String name, int n, int done, int total) {
    return 'أنهى $name الصفحة $n ($done/$total)';
  }

  @override
  String hatimEvJoin(String name) {
    return 'انضم $name إلى المجموعة';
  }

  @override
  String hatimEvKick(String name) {
    return 'أزال $name عضوًا من المجموعة';
  }

  @override
  String hatimEvLeave(String name) {
    return 'غادر $name المجموعة';
  }

  @override
  String hatimEvNewRound(int round) {
    return 'بدأت الختمة رقم $round';
  }

  @override
  String hatimEvRelease(String name) {
    return 'تخلّى $name عن جزء';
  }

  @override
  String hatimEvTakeCuz(String name, int n) {
    return 'أخذ $name الجزء $n';
  }

  @override
  String hatimEvTakeSayfa(String name, int n) {
    return 'أخذ $name الصفحة $n';
  }

  @override
  String get hatimFieldName => 'اسم المجموعة';

  @override
  String get hatimFieldNameHint => 'مثال: ختمة لوالدتي';

  @override
  String get hatimFieldNiyet => 'النية / الدعاء (اختياري)';

  @override
  String get hatimFieldNiyetHint => 'لمن هذه الختمة وبأي نية؟';

  @override
  String get hatimGroupNotFound => 'لم يُعثر على المجموعة أو تم حذفها.';

  @override
  String get hatimInviteCopied => 'تم نسخ نص الدعوة';

  @override
  String hatimInviteText(String name) {
    return 'انضم إلى مجموعة الختمة \"$name\"! تجدها في تطبيق Rıhven ضمن الأدعية > الختمة الجماعية.';
  }

  @override
  String get hatimJoin => 'انضم إلى المجموعة';

  @override
  String get hatimJoined => 'انضممت إلى المجموعة';

  @override
  String get hatimKick => 'إزالة العضو';

  @override
  String hatimKickConfirm(String name) {
    return 'هل تريد إزالة $name من المجموعة؟ ستُحرَّر الأجزاء التي لم ينهها.';
  }

  @override
  String get hatimKicked => 'تمت إزالة العضو';

  @override
  String get hatimLastEvent => 'آخر النشاطات';

  @override
  String get hatimLeave => 'مغادرة المجموعة';

  @override
  String get hatimLeaveConfirm => 'هل تريد مغادرة هذه المجموعة؟';

  @override
  String get hatimLegendDone => 'منتهٍ';

  @override
  String get hatimLegendFree => 'متاح';

  @override
  String get hatimLegendMine => 'لي';

  @override
  String get hatimLegendTaken => 'مأخوذ';

  @override
  String get hatimLoadError => 'تعذّر تحميل المجموعات';

  @override
  String get hatimMarkDone => 'أنهيت';

  @override
  String hatimMembers(int count) {
    return '$count عضو';
  }

  @override
  String get hatimNameInvalid => 'يجب أن يكون اسم المجموعة بين 3 و60 حرفًا';

  @override
  String get hatimNewGroup => 'مجموعة ختمة جديدة';

  @override
  String get hatimNewRound => 'بدء ختمة جديدة';

  @override
  String get hatimNewRoundConfirm =>
      'هل تبدأ ختمة جديدة بالمجموعة نفسها؟ سيُعاد ضبط التقدّم.';

  @override
  String get hatimNiyetInvalid => 'يجب ألا تتجاوز النية 300 حرف';

  @override
  String get hatimNotMember => 'انضم إلى المجموعة أولًا لتأخذ جزءًا.';

  @override
  String hatimOwner(String name) {
    return 'أنشأها: $name';
  }

  @override
  String hatimPartCuz(int n) {
    return 'الجزء $n';
  }

  @override
  String hatimPartSayfa(int n) {
    return 'الصفحة $n';
  }

  @override
  String get hatimPrivateBadge => 'خاصة بالوكالة';

  @override
  String get hatimPrivateDesc =>
      'لا يرى المجموعة ولا ينضم إليها إلا من هم في وكالتك نفسها.';

  @override
  String get hatimPrivateTitle => 'وكالتي فقط';

  @override
  String hatimProgress(int done, int total) {
    return '$done/$total';
  }

  @override
  String get hatimPublicBadge => 'عامة';

  @override
  String get hatimPublicDesc =>
      'يرى جميع مستخدمي التطبيق المجموعة في الاستكشاف ويمكنهم الانضمام.';

  @override
  String get hatimPublicTitle => 'عامة';

  @override
  String hatimQuotaInfo(int held, int max) {
    return 'لديك $held/$max';
  }

  @override
  String get hatimRelease => 'تخلَّ عنه';

  @override
  String get hatimReleaseOther => 'تحرير هذا الجزء';

  @override
  String hatimReleaseOtherConfirm(String name) {
    return 'هل تريد تحرير الجزء الذي أخذه $name؟';
  }

  @override
  String get hatimReport => 'إبلاغ';

  @override
  String get hatimReportAbuse => 'تحرش أو إهانة أو خطاب كراهية';

  @override
  String get hatimReportBody =>
      'يصل بلاغك إلى فريقنا ويُراجع خلال 24 ساعة، ويُزال المحتوى غير اللائق.';

  @override
  String get hatimReportInappropriate => 'اسم أو نية غير لائقة';

  @override
  String get hatimReportMisleading => 'مضلل أو احتيال';

  @override
  String get hatimReportNoteHint => 'تفاصيل (اختياري)';

  @override
  String get hatimReportOther => 'أخرى';

  @override
  String get hatimReportSend => 'إرسال';

  @override
  String get hatimReportSent => 'تم استلام بلاغك. شكرًا لك.';

  @override
  String get hatimReportTitle => 'الإبلاغ عن المجموعة';

  @override
  String hatimRound(int round) {
    return 'الختمة رقم $round';
  }

  @override
  String get hatimSave => 'حفظ';

  @override
  String get hatimShare => 'دعوة';

  @override
  String get hatimStartReading => 'ابدأ القراءة';

  @override
  String get hatimTabDiscover => 'استكشاف';

  @override
  String get hatimTabMine => 'مجموعاتي';

  @override
  String get hatimTake => 'خذ';

  @override
  String hatimTakeConfirmCuz(int n) {
    return 'هل تريد أخذ الجزء $n؟';
  }

  @override
  String hatimTakeConfirmSayfa(int n) {
    return 'هل تريد أخذ الصفحة $n؟';
  }

  @override
  String hatimTakenBy(String name) {
    return 'أخذه: $name';
  }

  @override
  String get hatimTakenToast => 'أصبح الجزء لك. قراءة مباركة!';

  @override
  String get hatimTitle => 'الختمة الجماعية';

  @override
  String get hatimUnitCuz => 'جزء';

  @override
  String get hatimUnitCuzDesc => '30 جزءًا. يأخذ كل عضو جزءًا أو أكثر.';

  @override
  String get hatimUnitLabel => 'كيف تُقسَّم الختمة؟';

  @override
  String get hatimUnitLocked =>
      'لا يمكن تغيير وحدة التقسيم بعد إنشاء المجموعة.';

  @override
  String get hatimUnitSayfa => 'صفحة';

  @override
  String get hatimUnitSayfaDesc =>
      '604 صفحات. تنتهي سريعًا مع المجموعات الكبيرة.';

  @override
  String get hatimVisibilityLabel => 'من يمكنه رؤيتها؟';

  @override
  String get hicriCardSubtitle => 'التاريخ الهجري اليوم والمناسبات الدينية';

  @override
  String hicriDaysLeft(int days) {
    return '$days يوم';
  }

  @override
  String get hicriEveBefore => 'في الليلة السابقة';

  @override
  String get hicriMethodNote =>
      'التواريخ محسوبة وفق تقويم أم القرى، وقد تختلف بيوم واحد عن الإعلان الرسمي لرؤية الهلال؛ اعتمد الإعلان الرسمي لرمضان والأعياد.';

  @override
  String get hicriTitle => 'التقويم الهجري';

  @override
  String get hicriToday => 'اليوم';

  @override
  String get hicriTodayShort => 'اليوم';

  @override
  String get hicriUpcoming => 'المناسبات الدينية القادمة';

  @override
  String get homeAnnouncement => 'إعلان';

  @override
  String get homeBirthDate => 'تاريخ الميلاد';

  @override
  String get homeCalendarNoAgency => 'سيظهر البرنامج هنا عند تحديد وكالتك.';

  @override
  String get homeCalendarNotFound => 'لم يتم العثور على معلومات الجدول';

  @override
  String get homeCallAgency => 'اتصل بالوكالة';

  @override
  String get homeChecking => 'جارٍ التحقق...';

  @override
  String get homeContactAgencyHint => 'يرجى التواصل مع الوكالة.';

  @override
  String get homeContactGuide => 'التواصل مع المرشد';

  @override
  String get homeContactGuideSubtitle => 'تواصل مع مرشدك';

  @override
  String get homeCountdownDays => 'يوم';

  @override
  String get homeCountdownHours => 'ساعة';

  @override
  String get homeCountdownMinutes => 'دقيقة';

  @override
  String get homeCountdownSeconds => 'ثانية';

  @override
  String get homeCurrencySar => 'الريال السعودي';

  @override
  String get homeCurrencyTry => 'الليرة التركية';

  @override
  String homeDayN(int day) {
    return 'اليوم $day';
  }

  @override
  String get homeDaysLeftLabel => 'أيام متبقية';

  @override
  String get homeDeletionRequest => 'طلب حذف الحساب';

  @override
  String get homeDeletionRequestBody =>
      'لأن حسابك أنشأته وكالتك، يتولى فريقنا الحذف. خلال 30 يومًا من طلبك يُحذف حسابك وبياناتك الشخصية (الاسم والموقع وبيانات الرحلة والغرفة) ولن تتمكن من الدخول بهذا الحساب.';

  @override
  String get homeDeletionRequestFailed =>
      'تعذّر إرسال الطلب. تحقّق من الإنترنت وحاول مرة أخرى.';

  @override
  String get homeDeletionRequestPending =>
      'تم استلام طلب حذف حسابك وسيُعالج خلال 30 يومًا.';

  @override
  String homeDeletionRequestPendingDate(String date) {
    return 'تم استلام طلب حذف حسابك بتاريخ $date. يحذف فريقنا حسابك وبياناتك خلال 30 يومًا.';
  }

  @override
  String get homeDeletionRequestSend => 'إرسال الطلب';

  @override
  String get homeDeletionRequestSent =>
      'تم استلام طلبك. سيُحذف حسابك خلال 30 يومًا.';

  @override
  String get homeDeletionRequestTitle => 'طلب حذف الحساب';

  @override
  String get homeDhikrSection => 'الذكر';

  @override
  String get homeDownloadContent => 'تنزيل المحتوى';

  @override
  String get homeDuaQuoteCallUpon =>
      'وَقَالَ رَبُّكُمُ ادْعُونِي أَسْتَجِبْ لَكُمْ';

  @override
  String get homeDuaQuoteHearts =>
      'أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ';

  @override
  String get homeDuaQuoteNear =>
      'وَإِذَا سَأَلَكَ عِبَادِي عَنِّي فَإِنِّي قَرِيبٌ ۖ أُجِيبُ دَعْوَةَ الدَّاعِ إِذَا دَعَانِ';

  @override
  String get homeDuaQuoteRemember => 'فَاذْكُرُونِي أَذْكُرْكُمْ';

  @override
  String get homeDuasQuranSubtitle => 'اضغط للقراءة والاستماع';

  @override
  String get homeDuasSai => 'أدعية السعي';

  @override
  String get homeDuasSaiSubtitle => 'اضغط للقراءة بين الصفا والمروة';

  @override
  String get homeDuasTawaf => 'أدعية الطواف';

  @override
  String get homeDuasTitle => 'الأدعية والقرآن الكريم';

  @override
  String get homeDuasUmrahSection => 'أدعية العمرة';

  @override
  String homeDurationH(int hours) {
    return '$hours س';
  }

  @override
  String homeDurationHM(int hours, int minutes) {
    return '$hours س $minutes د';
  }

  @override
  String homeDurationM(int minutes) {
    return '$minutes د';
  }

  @override
  String get homeEventDone => 'انتهت';

  @override
  String get homeEventUpcoming => 'قادمة';

  @override
  String get homeEventsLoadError =>
      'تعذّر تحميل الفعاليات. تحقق من اتصالك بالإنترنت وحاول مرة أخرى.';

  @override
  String get homeFixPermission => 'إصلاح الإذن';

  @override
  String get homeGender => 'الجنس';

  @override
  String get homeGenderFemale => 'أنثى';

  @override
  String get homeGenderMale => 'ذكر';

  @override
  String get homeGreeting => 'السلام عليكم';

  @override
  String get homeGuest => 'ضيف';

  @override
  String get homeGuide => 'المرشد';

  @override
  String get homeGuideLocation => 'موقع المرشد';

  @override
  String get homeHotelInfo => 'معلومات الفندق';

  @override
  String homeHoursAgo(int count) {
    return 'منذ $count س';
  }

  @override
  String get homeJustNow => 'الآن';

  @override
  String homeLastSent(String when) {
    return 'آخر إرسال: $when';
  }

  @override
  String homeLastUpdate(String date) {
    return 'آخر تحديث: $date';
  }

  @override
  String get homeLocationAllow => 'السماح بالوصول إلى الموقع';

  @override
  String get homeLocationBackgroundWarning =>
      'لا يوجد إذن للموقع في الخلفية: عندما تكون الشاشة مغلقة يُحدَّث الموقع نادرًا وبشكل غير دقيق. اختر \"السماح طوال الوقت\" من الإعدادات > الأذونات > الموقع.';

  @override
  String get homeLocationBeingShared => 'تتم مشاركة موقعك';

  @override
  String get homeLocationGpsOff => 'خدمة الموقع (GPS) في الهاتف مغلقة';

  @override
  String get homeLocationPermissionDenied => 'لم يتم منح إذن الموقع';

  @override
  String get homeLocationReceived => 'تم استلام الموقع';

  @override
  String get homeLocationReducedWarning =>
      'خيار \"الموقع التقريبي\" مفعّل: قد ينحرف موقعك بين بضع مئات من الأمتار وعدة كيلومترات. فعّل \"استخدام الموقع الدقيق\" من الإعدادات > الأذونات > الموقع.';

  @override
  String get homeLocationServiceStarting =>
      'المشاركة مفعّلة، جارٍ تشغيل الخدمة...';

  @override
  String get homeLocationSharing => 'مشاركة الموقع';

  @override
  String get homeLocationSharingDesc =>
      'عند التفعيل، تتم مشاركة موقعك مع مرشدك حتى عندما يكون التطبيق مغلقًا.';

  @override
  String get homeLocationSharingDisabled => 'المشاركة متوقفة';

  @override
  String get homeLocationSharingOff => 'تم إيقاف مشاركة الموقع';

  @override
  String get homeLocationSharingOn => 'تم تفعيل مشاركة الموقع';

  @override
  String get homeLocationStart => 'بدء تتبع الموقع';

  @override
  String get homeLocationStartHint => 'ليتمكن مرشدك من رؤية موقعك';

  @override
  String get homeLocationStop => 'إيقاف تتبع الموقع';

  @override
  String get homeLocationTracking => 'تتبع الموقع';

  @override
  String get homeLogout => 'تسجيل الخروج';

  @override
  String get homeLogoutConfirm =>
      'هل أنت متأكد أنك تريد تسجيل الخروج من حسابك؟';

  @override
  String get homeLogoutFailed => 'تعذّر تسجيل الخروج. يرجى المحاولة مرة أخرى.';

  @override
  String homeMinutesAgo(int count) {
    return 'منذ $count د';
  }

  @override
  String get homeNext => 'التالي';

  @override
  String get homeNoActiveTrip => 'ليست لديك رحلة نشطة';

  @override
  String get homeNoEventsHint => 'اختر يومًا آخر لعرض الفعاليات';

  @override
  String get homeNoEventsToday => 'لا توجد فعاليات لهذا اليوم';

  @override
  String get homeNoManagerForTrip => 'لم يتم تعيين مسؤول لهذه الرحلة بعد';

  @override
  String get homeNoName => 'لا يوجد اسم';

  @override
  String get homeNoNotifications => 'لا توجد إشعارات بعد.';

  @override
  String get homeNoNotificationsHint => 'ستظهر هنا إعلانات Rıhven ومرشدك.';

  @override
  String get homeNoPhone => 'لا يوجد رقم هاتف';

  @override
  String get homeNotYet => 'لم يتم بعد';

  @override
  String get homeNotificationsLoadError => 'تعذّر تحميل الإشعارات.';

  @override
  String get homeNotificationsTitle => 'الإشعارات';

  @override
  String get homeOfflineMode => 'وضع عدم الاتصال';

  @override
  String get homeOpenBigMap => 'افتح في الخريطة الكاملة واحصل على الاتجاهات';

  @override
  String get homePersonal => 'خاص بك';

  @override
  String get homePersonalInfo => 'المعلومات الشخصية';

  @override
  String get homePhaseDone => 'اكتملت';

  @override
  String get homePhaseNone => 'غير مخططة';

  @override
  String get homePhaseOngoing => 'جارية';

  @override
  String get homePhaseUpcoming => 'قادمة';

  @override
  String get homePhone => 'الهاتف';

  @override
  String get homePhoneOpenFailed => 'تعذّر فتح تطبيق الهاتف';

  @override
  String get homePickDay => 'اختر يومًا';

  @override
  String get homePrayerAsr => 'العصر';

  @override
  String get homePrayerDhuhr => 'الظهر';

  @override
  String get homePrayerFajr => 'الفجر';

  @override
  String get homePrayerIsha => 'العشاء';

  @override
  String get homePrayerMaghrib => 'المغرب';

  @override
  String get homePrayerSunrise => 'الشروق';

  @override
  String get homePrevious => 'السابق';

  @override
  String get homeProfileTitle => 'الملف الشخصي';

  @override
  String get homeProgramCalendar => 'جدول البرنامج';

  @override
  String homeProgramDay(int day, int total) {
    return 'اليوم $day من البرنامج • المجموع $total يومًا';
  }

  @override
  String get homeQuickDuas => 'الأدعية';

  @override
  String get homeQuickPlaces => 'أماكن للزيارة';

  @override
  String get homeQuickQibla => 'القبلة';

  @override
  String get homeQuickQuran => 'القرآن الكريم';

  @override
  String get homeQuickShops => 'المتاجر المتعاقدة';

  @override
  String get homeQuoteAcceptFromUs =>
      'رَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنتَ السَّمِيعُ الْعَلِيمُ';

  @override
  String get homeQuoteCompleteHajj =>
      'وَأَتِمُّوا الْحَجَّ وَالْعُمْرَةَ لِلَّهِ';

  @override
  String get homeQuoteRamadanUmrah => 'عمرة في رمضان تعدل حجة';

  @override
  String get homeQuoteSafaMarwah =>
      'إِنَّ الصَّفَا وَالْمَرْوَةَ مِن شَعَائِرِ اللَّهِ';

  @override
  String get homeQuoteUmrahExpiation => 'العمرة إلى العمرة كفارة لما بينهما';

  @override
  String get homeRatesAttribution => 'Rates By Exchange Rate API';

  @override
  String get homeRatesError =>
      'تعذّر جلب أسعار الصرف. تحقق من اتصالك بالإنترنت.';

  @override
  String get homeRatesLive => 'السعر اليومي';

  @override
  String get homeRefresh => 'تحديث';

  @override
  String get homeRegistrationDate => 'تاريخ التسجيل';

  @override
  String homeRoom(String room) {
    return 'غرفة $room';
  }

  @override
  String homeRoomCapacity(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخص',
      many: '$count شخصًا',
      few: '$count أشخاص',
      two: 'شخصان',
      one: 'شخص واحد',
    );
    return '($_temp0)';
  }

  @override
  String get homeRoomInfo => 'معلومات الغرفة';

  @override
  String get homeSavedDhikrs => 'أذكاري المحفوظة';

  @override
  String get homeSavedDhikrsSubtitle => 'تابع من حيث توقفت';

  @override
  String get homeSectionCurrency => 'أسعار الصرف';

  @override
  String get homeSectionJourney => 'موعد الرحلة المباركة';

  @override
  String get homeSectionPrayerTimes => 'مواقيت الصلاة';

  @override
  String get homeSectionQuickAccess => 'وصول سريع';

  @override
  String get homeSendMessage => 'إرسال رسالة';

  @override
  String get homeSomethingWrong => 'حدثت مشكلة';

  @override
  String get homeSourceBaqarah127 => 'سورة البقرة، 127';

  @override
  String get homeSourceBaqarah152Short => 'البقرة: 152';

  @override
  String get homeSourceBaqarah158 => 'سورة البقرة، 158';

  @override
  String get homeSourceBaqarah186Short => 'البقرة: 186';

  @override
  String get homeSourceBaqarah196 => 'سورة البقرة، 196';

  @override
  String get homeSourceBaqarah196Short => 'البقرة: 196';

  @override
  String get homeSourceBukhari => 'حديث شريف (البخاري)';

  @override
  String get homeSourceGhafir60Short => 'غافر: 60';

  @override
  String get homeSourceRad28Short => 'الرعد: 28';

  @override
  String get homeTapToRead => 'اضغط للقراءة';

  @override
  String get homeTasbihCounter => 'المسبحة الإلكترونية';

  @override
  String get homeTasbihSubtitle => 'اضغط لبدء الذكر';

  @override
  String get homeTcNo => 'رقم الهوية التركية';

  @override
  String get homeTechSupportInfo => 'معلومات الدعم الفني';

  @override
  String get homeToday => 'اليوم';

  @override
  String get homeTripAccepted => 'تقبّل الله منكم!';

  @override
  String get homeTripNotDefined => 'لم تُحدَّد معلومات الرحلة بعد.';

  @override
  String homeTripOf(String city) {
    return 'رحلة $city';
  }

  @override
  String get homeUmrahInfo => 'معلومات العمرة';

  @override
  String get homeUnknown => 'غير معروف';

  @override
  String homeUpdatedDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم التحديث منذ $count يوم',
      many: 'تم التحديث منذ $count يومًا',
      few: 'تم التحديث منذ $count أيام',
      two: 'تم التحديث منذ يومين',
      one: 'تم التحديث منذ يوم',
    );
    return '$_temp0';
  }

  @override
  String homeUpdatedHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم التحديث منذ $count ساعة',
      many: 'تم التحديث منذ $count ساعةً',
      few: 'تم التحديث منذ $count ساعات',
      two: 'تم التحديث منذ ساعتين',
      one: 'تم التحديث منذ ساعة',
    );
    return '$_temp0';
  }

  @override
  String get homeUpdatedJustNow => 'تم التحديث الآن';

  @override
  String homeUpdatedMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم التحديث منذ $count دقيقة',
      many: 'تم التحديث منذ $count دقيقةً',
      few: 'تم التحديث منذ $count دقائق',
      two: 'تم التحديث منذ دقيقتين',
      one: 'تم التحديث منذ دقيقة',
    );
    return '$_temp0';
  }

  @override
  String get homeUserNotFound => 'لم يتم العثور على معلومات المستخدم';

  @override
  String get homeUserTypeAdmin => 'مشرف';

  @override
  String get homeUserTypePilgrim => 'معتمر';

  @override
  String get homeUserTypeSuperAdmin => 'المشرف العام';

  @override
  String get homeWaitingGuideLocation => 'في انتظار موقع المرشد...';

  @override
  String get homeWhatsAppOpenFailed => 'تعذّر فتح واتساب';

  @override
  String get homeYourGuide => 'مرشدك';

  @override
  String get hutbeAutoTranslated => 'ترجمة آلية؛ اقرأ بتمعّن.';

  @override
  String get hutbeDownloading => 'لا يوجد إنترنت: جارٍ تجهيز حزمة الترجمة…';

  @override
  String get hutbeLarger => 'تكبير الخط';

  @override
  String get hutbeShowOriginal => 'الأصل';

  @override
  String get hutbeShowTranslation => 'الترجمة';

  @override
  String get hutbeShowingOriginal => 'يُعرض النص الأصلي';

  @override
  String get hutbeShowingTranslation => 'تُعرض الترجمة';

  @override
  String get hutbeSmaller => 'تصغير الخط';

  @override
  String get hutbeSource => 'المصدر: The Gate to Haramain (ملخص الخطبة).';

  @override
  String get hutbeTranslateFailed => 'تحتاج الترجمة إلى اتصال بالإنترنت.';

  @override
  String hutbeTranslating(int done, int total) {
    return 'جارٍ الترجمة… $done/$total';
  }

  @override
  String get ibadetEnterIhram => 'الإحرام';

  @override
  String get ibadetEnterIhramSub => 'خطوة بخطوة حسب موقعك';

  @override
  String get ibadetIhramRulesSub => 'محظورات الإحرام';

  @override
  String get ibadetSection => 'العبادة';

  @override
  String get ibadetTabTitle => 'العبادة';

  @override
  String get ibadetUmrahGuideSection => 'مناسك العمرة';

  @override
  String get ihramCancel => 'إلغاء';

  @override
  String get ihramCompleted => 'مكتمل';

  @override
  String get ihramDemoLocation => 'موقع تجريبي';

  @override
  String get ihramDoneHeader => 'عمرة مباركة!';

  @override
  String get ihramGettingLocation => 'جارٍ تحديد الموقع…';

  @override
  String get ihramGrantLocation => 'السماح بالوصول إلى الموقع';

  @override
  String ihramKaabaDistance(String distance) {
    return 'المسافة بخط مستقيم، والاتجاه بالنسبة إلى الشمال. البعد عن الكعبة: $distance.';
  }

  @override
  String get ihramLabbayk => 'لبيك';

  @override
  String get ihramLiveLocation => 'الموقع الحالي';

  @override
  String get ihramMarkDone => 'أتممت';

  @override
  String get ihramMiqatDirection => 'اتجاه الميقات';

  @override
  String get ihramNearestMiqat => 'أقرب ميقات';

  @override
  String get ihramNextStop => 'المحطة التالية';

  @override
  String get ihramNotifySub => 'يذكّرك قبل نحو 50 كم وعند الميقات.';

  @override
  String get ihramNotifyTitle => 'نبّهني عند الاقتراب من الميقات';

  @override
  String get ihramNow => 'الآن';

  @override
  String get ihramOpenTawafSim => 'فتح محاكاة الطواف';

  @override
  String ihramProgress(int done, int total) {
    return 'اكتملت $done من $total مراحل';
  }

  @override
  String get ihramReset => 'إعادة تعيين';

  @override
  String get ihramResetBody => 'ستُزال جميع علامات «أتممت».';

  @override
  String get ihramResetTitle => 'إعادة تعيين التقدم';

  @override
  String get ihramSeeProhibitions => 'عرض جميع محظورات الإحرام';

  @override
  String get ihramSourceNote =>
      'أُعدت المعلومات استنادًا إلى دليل الحج والعمرة الصادر عن رئاسة الشؤون الدينية التركية. وفيما يُشكل عليك استشر مرشد الحملة.';

  @override
  String get ihramStages => 'المراحل';

  @override
  String get ihramStepHeader => 'ادخل في الإحرام خطوة بخطوة';

  @override
  String get ihramTalbiyahCounter => 'عداد التلبية';

  @override
  String ihramTalbiyahDone(int count) {
    return 'لبّيت $count مرات. يمكنك الآن الصلاة على النبي ﷺ والدعاء.';
  }

  @override
  String ihramTalbiyahTap(int count, int total) {
    return 'المس بعد كل تلبية ($count / $total).';
  }

  @override
  String get ihramTitle => 'الدخول في الإحرام';

  @override
  String get ihramUnmark => 'إزالة العلامة';

  @override
  String ihramYourMiqat(String name) {
    return 'ميقات جهتك: $name. المسافة بخط مستقيم، والاتجاه بالنسبة إلى الشمال.';
  }

  @override
  String get ilkSifreCopied => 'تم نسخ معرف المستخدم وكلمة المرور';

  @override
  String get ilkSifreCopy => 'نسخ';

  @override
  String ilkSifreCopyText(String loginId, String secret) {
    return 'بيانات الدخول إلى Rıhven\nمعرف المستخدم: $loginId\nكلمة المرور: $secret\nسيُطلب منك تغييرها عند أول دخول.';
  }

  @override
  String get ilkSifreDone => 'تم التسليم';

  @override
  String get ilkSifreDoneBody =>
      'احذفها إذا سلّمتها. لا يمكن عرض كلمة المرور المحذوفة مرة أخرى؛ جدّد كلمة مرور الشخص عند الحاجة.';

  @override
  String get ilkSifreDoneTitle => 'هل تريد الحذف من القائمة؟';

  @override
  String get ilkSifreEmpty => 'لا توجد كلمات مرور بانتظار التسليم.';

  @override
  String get ilkSifreInfo =>
      'الرموز وكلمات المرور المنشأة للحسابات الجديدة أو المنقولة أو المجددة. احذفها بعد تسليمها؛ تُحذف تلقائيًا بعد 30 يومًا. يجب تغييرها عند أول دخول.';

  @override
  String get ilkSifreLoadError => 'تعذر تحميل القائمة.';

  @override
  String get ilkSifreMenu => 'كلمات المرور الأولية';

  @override
  String get ilkSifreMenuSub => 'سلّم الرموز الجديدة للأشخاص';

  @override
  String get ilkSifreRemoveError => 'تعذر الحذف. حاول مرة أخرى.';

  @override
  String get ilkSifreRemoved => 'تم الحذف من القائمة';

  @override
  String get ilmihalMeaning => 'المعنى';

  @override
  String get ilmihalMezhepIntro =>
      'المذاهب مدارس علمية في فهم القرآن والسنة، وكلها من أهل السنة، متفقة في أصول الاعتقاد، واختلافها في الفروع رحمة. ويعمل كل مسلم بمذهبه.';

  @override
  String get ilmihalMezhepIntroTab => 'المذاهب';

  @override
  String get ilmihalMezhepSub =>
      'آراء الحنفية والمالكية والشافعية والحنابلة جنبًا إلى جنب';

  @override
  String get ilmihalMezhepTitle => 'المذاهب الأربعة';

  @override
  String get ilmihalNamazIntro =>
      'خطوة بخطوة من الاستعداد للصلاة إلى التسليم. الأحكام على المذهب الحنفي، وما يختلف فيه المذهب الشافعي مبيَّن في المربعات الزرقاء.';

  @override
  String get ilmihalNamazSub => 'الوضوء والغسل وكيفية الصلاة وأدعيتها';

  @override
  String get ilmihalNamazTitle => 'دليل الصلاة';

  @override
  String get ilmihalNext => 'الموضوع التالي';

  @override
  String get ilmihalPrev => 'السابق';

  @override
  String get ilmihalReading => 'النطق';

  @override
  String get ilmihalSection => 'الصلاة والفقه';

  @override
  String get ilmihalShafiiNote => 'في المذهب الشافعي';

  @override
  String get ilmihalTurkishOnly => 'محتوى هذا القسم باللغة التركية حاليًا.';

  @override
  String get infoAudioGuideLocked => 'الدليل الصوتي للمشتركين';

  @override
  String get infoAudioGuideLockedBody =>
      'اشترك في باقة العمرة أو العائلة للاستماع إلى شرح هذا المكان.';

  @override
  String get infoBadgeSoon => 'قريبًا';

  @override
  String get infoCardContactGuide => 'تواصل مع المرشد';

  @override
  String get infoCardHotels => 'الفنادق والمطاعم';

  @override
  String get infoCardHotelsSub => 'الفنادق وأماكن الطعام حول الحرم.';

  @override
  String get infoCardIhram => 'محظورات الإحرام';

  @override
  String get infoCardMiqat => 'المواقيت';

  @override
  String get infoCardMiqatSub =>
      'المواقيت الخمسة ومسافاتها ومواقعها على الخريطة.';

  @override
  String get infoCardNeedList => 'قائمة الاحتياجات';

  @override
  String get infoCardNeedListSub => 'ضع علامة على كل غرض أثناء تجهيز حقيبتك.';

  @override
  String get infoCardPedometer => 'عداد الخطوات';

  @override
  String get infoCardPedometerSub => 'تابع عدد خطواتك اليومية.';

  @override
  String get infoCardPlaces => 'أماكن للزيارة';

  @override
  String get infoCardRouteSim => 'محاكاة المسار';

  @override
  String get infoCardRouteSimSub =>
      'مناسك العمرة على الخريطة من الميقات إلى الحلق أو التقصير.';

  @override
  String get infoCardTawafSim => 'محاكاة الطواف';

  @override
  String get infoCardTawafSimSub => 'سبعة أشواط حول الكعبة والاستلام والأدعية.';

  @override
  String get infoCardTechSupport => 'معلومات الدعم الفني';

  @override
  String get infoCardTravelGuide => 'دليل السفر';

  @override
  String get infoCardTravelGuideSub =>
      'التأشيرة والصحة والمال والمواصلات والأرقام المهمة.';

  @override
  String get infoCheckBeforeTravel =>
      'تحقق من أن هذه المعلومات ما زالت سارية قبل السفر.';

  @override
  String get infoCouldNotOpen => 'تعذر الفتح.';

  @override
  String get infoDirections => 'الاتجاهات';

  @override
  String infoDistanceKm(String km) {
    return '~$km كم';
  }

  @override
  String infoDistanceM(int meters) {
    return '~$meters م';
  }

  @override
  String get infoEmail => 'البريد الإلكتروني';

  @override
  String get infoFilterAll => 'الكل';

  @override
  String get infoFilterFood => 'المطاعم';

  @override
  String get infoFilterHotels => 'الفنادق';

  @override
  String get infoGeneralTitle => 'معلومات عامة';

  @override
  String get infoGuide911Note =>
      'يعمل الرقم 911 رقمًا موحدًا للطوارئ في بعض المناطق ومنها مكة المكرمة.';

  @override
  String get infoGuideJeddahConsulate =>
      'القنصلية العامة لجمهورية تركيا في جدة';

  @override
  String get infoGuideMfa => 'وزارة الخارجية التركية';

  @override
  String get infoGuidePhonesSub => 'أرقام الطوارئ السعودية، البعثات التركية';

  @override
  String get infoGuidePhonesTitle => 'أرقام هواتف مهمة';

  @override
  String get infoGuideRiyadhEmbassy => 'سفارة جمهورية تركيا في الرياض';

  @override
  String get infoGuideRulesWarning =>
      'تُحدّث السعودية أنظمة التأشيرات والتصاريح والصحة كثيرًا. جُمعت الأنظمة في هذه الصفحة من مصادر رسمية حتى نوفمبر 2026. اعتمد على إعلانات مجموعتك ورئاسة الشؤون الدينية التركية.';

  @override
  String get infoGuideSaudiEmergency => 'الطوارئ في السعودية';

  @override
  String get infoGuideSources =>
      'المصادر: وزارة الصحة السعودية (moh.gov.sa)، visa.visitsaudi.com، نسك، Diyanet İşleri Başkanlığı، قطار الحرمين السريع (sar.hhr.sa)، وزارة الخارجية التركية (mfa.gov.tr).';

  @override
  String get infoHotelsFootnoteMecca =>
      'المسافات إلى الكعبة بخط مستقيم؛ ويختلف وقت المشي حسب الزحام والباب الذي تدخل منه. المواقع مأخوذة من OpenStreetMap. تواصل مع الفندق لمعرفة الأسعار والتوفر.';

  @override
  String get infoHotelsFootnoteMedina =>
      'المسافات إلى المسجد النبوي بخط مستقيم؛ ويختلف وقت المشي حسب الزحام والباب الذي تدخل منه. المواقع مأخوذة من OpenStreetMap. تواصل مع الفندق لمعرفة الأسعار والتوفر.';

  @override
  String get infoIhramHeader =>
      'تحرم الأفعال التالية من الدخول في الإحرام إلى التحلل منه.';

  @override
  String get infoKaaba => 'الكعبة';

  @override
  String get infoMapCouldNotOpen => 'تعذر فتح الخريطة.';

  @override
  String get infoMapOpenFailed => 'تعذر فتح تطبيق الخرائط.';

  @override
  String get infoMeccaKaaba => 'مكة (الكعبة)';

  @override
  String get infoMiqatAlignNote =>
      'يجوز الإحرام من محاذاة الميقات لا من الميقات نفسه فقط. ولأن المسافات تختلف باختلاف الطرق فقد تذكر المصادر أرقامًا مختلفة.';

  @override
  String infoMiqatAsCrowFlies(String distance) {
    return 'خط مستقيم $distance';
  }

  @override
  String get infoMiqatFive => 'المواقيت الخمسة';

  @override
  String get infoMiqatFlightNote =>
      'من يسافر جوًا من تركيا إلى جدة مباشرةً يُحرم في الطائرة قبل محاذاة الميقات. ويجوز للرجال لبس ثياب الإحرام قبل ركوب الطائرة؛ وتكون النية والتلبية قبل محاذاة الميقات عند إعلان المرشد أو طاقم الطائرة.';

  @override
  String get infoMiqatForWhom => 'لمن:';

  @override
  String infoMiqatRoad(String distance) {
    return 'بالطريق: $distance';
  }

  @override
  String get infoMiqatSource =>
      'المصدر: TDV İslâm Ansiklopedisi، مادة \"Mîkāt\". المواقع: OpenStreetMap.';

  @override
  String get infoNeedAdd => 'إضافة';

  @override
  String get infoNeedAddItem => 'إضافة غرض';

  @override
  String get infoNeedAddYourOwn => 'أضف أغراضك الخاصة';

  @override
  String get infoNeedAllReady => 'حقيبتك جاهزة. رحلة مباركة!';

  @override
  String get infoNeedCategory => 'الفئة';

  @override
  String get infoNeedDisclaimer =>
      'هذه القائمة اقتراح عام؛ راجع أيضًا أحدث إعلانات مجموعتك ورئاسة الشؤون الدينية التركية.';

  @override
  String get infoNeedEmpty =>
      'لا توجد أغراض بعد. يمكنك الإضافة عبر \"إضافة غرض\".';

  @override
  String infoNeedItemDeleted(String item) {
    return 'تم حذف \"$item\".';
  }

  @override
  String get infoNeedItemExample => 'مثال: نظارة احتياطية';

  @override
  String get infoNeedItemName => 'اسم الغرض';

  @override
  String get infoNeedListTitle => 'قائمة الاحتياجات';

  @override
  String get infoNeedMyItem => 'غرضي';

  @override
  String get infoNeedOther => 'أخرى';

  @override
  String infoNeedPercent(int percent) {
    return '$percent٪';
  }

  @override
  String infoNeedReadyCount(int done, int total) {
    return '$done/$total جاهز';
  }

  @override
  String get infoNeedReset => 'إعادة تعيين';

  @override
  String get infoNeedResetAll => 'إعادة تعيين الكل';

  @override
  String get infoNeedResetBody =>
      'ستُزال جميع العلامات. هل تريد حذف الأغراض التي أضفتها أيضًا؟';

  @override
  String get infoNeedResetChecksOnly => 'العلامات فقط';

  @override
  String get infoNeedResetTitle => 'إعادة تعيين القائمة';

  @override
  String get infoOpenInGoogleMaps => 'فتح في خرائط Google';

  @override
  String get infoPedometerNextVersion =>
      'ستتم إضافة عداد الخطوات في الإصدار القادم.';

  @override
  String get infoPlacesMeccaTitle => 'أماكن للزيارة في مكة المكرمة';

  @override
  String get infoPlacesMedinaTitle => 'أماكن للزيارة في المدينة المنورة';

  @override
  String get infoProphetsMosque => 'المسجد النبوي';

  @override
  String get infoShowAll => 'عرض الكل';

  @override
  String get infoShowOnMap => 'عرض على الخريطة';

  @override
  String get infoTapForDetails => 'اضغط لعرض التفاصيل.';

  @override
  String get infoTechContactUs => 'تواصل معنا';

  @override
  String get infoTechContactUsBody =>
      'يمكنك التواصل معنا بشأن أي مشكلة أو اقتراح يتعلق بالتطبيق.';

  @override
  String get infoTechEmail1 => 'البريد الإلكتروني الأول';

  @override
  String get infoTechEmail2 => 'البريد الإلكتروني الثاني';

  @override
  String get infoTechEmailFailed => 'تعذر فتح تطبيق البريد';

  @override
  String get infoTechEmails => 'عناوين البريد الإلكتروني';

  @override
  String get infoTechPhone1 => 'الهاتف الأول';

  @override
  String get infoTechPhone2 => 'الهاتف الثاني';

  @override
  String get infoTechPhoneFailed => 'تعذر فتح تطبيق الهاتف';

  @override
  String get infoTechPhones => 'أرقام الهاتف';

  @override
  String get infoTechTitle => 'الدعم الفني';

  @override
  String get infoTechWhatsAppFailed => 'تعذر فتح WhatsApp';

  @override
  String infoWalkHours(String hours) {
    return '$hours ساعة مشيًا';
  }

  @override
  String infoWalkMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes دقيقة مشيًا',
      many: '$minutes دقيقةً مشيًا',
      few: '$minutes دقائق مشيًا',
      two: 'دقيقتان مشيًا',
      one: 'دقيقة واحدة مشيًا',
    );
    return '$_temp0';
  }

  @override
  String get katilimActiveCodes => 'الرموز المفتوحة';

  @override
  String get katilimAdminBody =>
      'أعطِ المعتمرين أصحاب الحسابات الشخصية رموزًا للاستخدام مرة واحدة. كل رمز لشخص واحد فقط وينتهي بعد المدة التي تختارها. وافق على الطلبات هنا، ثم عيّن الرحلة والغرفة من المستخدمين.';

  @override
  String get katilimAdminRemove => 'إزالة من الوكالة';

  @override
  String katilimAdminRemoveBody(String name) {
    return 'ستتم إزالة \"$name\" من الوكالة مع معلومات الرحلة والفندق والغرفة. لن يُحذف حسابه الشخصي.';
  }

  @override
  String get katilimAdminRemoved => 'تمت الإزالة من الوكالة';

  @override
  String get katilimAdminTitle => 'المنضمون من التطبيق';

  @override
  String get katilimApprove => 'موافقة';

  @override
  String get katilimApproved => 'وافقت وكالتك على طلبك.';

  @override
  String katilimApprovedAdmin(String name) {
    return 'انضم $name إلى وكالتك';
  }

  @override
  String get katilimCancelCode => 'إلغاء الرمز';

  @override
  String get katilimCodeCanceled => 'تم إلغاء الرمز';

  @override
  String get katilimCodeInvalid =>
      'يجب أن يتكون الرمز من 6 أحرف (حروف وأرقام).';

  @override
  String get katilimCodeLabel => 'رمز الانضمام';

  @override
  String get katilimCodeNotFound =>
      'الرمز غير صالح أو مستخدم من قبل أو منتهي الصلاحية. اطلب رمزًا جديدًا من وكالتك.';

  @override
  String get katilimCopied => 'تم نسخ الرمز';

  @override
  String get katilimCopy => 'نسخ';

  @override
  String katilimCopyCodeText(String code) {
    return 'رمز الانضمام إلى وكالتك في Rıhven: $code\nافتح الملف الشخصي ← الانضمام إلى وكالتي في التطبيق. الرمز للاستخدام مرة واحدة.';
  }

  @override
  String get katilimCreateCode => 'إنشاء رمز';

  @override
  String get katilimDetailAccount => 'تاريخ إنشاء الحساب';

  @override
  String get katilimDetailBirth => 'تاريخ الميلاد';

  @override
  String get katilimDetailCheck =>
      'قبل الموافقة تأكد أن هذا الشخص من معتمريك؛ اتصل به إن لزم. بعد الموافقة عيّن الرحلة والغرفة من المستخدمين.';

  @override
  String get katilimDetailCode => 'الرمز المستخدم';

  @override
  String get katilimDetailEmail => 'البريد الإلكتروني';

  @override
  String get katilimDetailGender => 'الجنس';

  @override
  String get katilimDetailLang => 'لغة التطبيق';

  @override
  String get katilimDetailNote => 'الرمز كان لـ';

  @override
  String get katilimDetailPhone => 'الهاتف';

  @override
  String get katilimDetailProvider => 'طريقة الدخول';

  @override
  String get katilimDetailRequested => 'وقت الطلب';

  @override
  String get katilimDetailTitle => 'تفاصيل الطلب';

  @override
  String get katilimDur1h => 'ساعة واحدة';

  @override
  String get katilimDur24h => '24 ساعة';

  @override
  String get katilimDur3d => '3 أيام';

  @override
  String get katilimDur7d => '7 أيام';

  @override
  String get katilimDuration => 'مدة الصلاحية';

  @override
  String get katilimFailed =>
      'تعذر إكمال العملية. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get katilimFind => 'ابحث عن الوكالة';

  @override
  String get katilimIntro =>
      'أدخل رمز الانضمام المكون من 6 أحرف الذي أعطتك إياه وكالتك. سترى اسم الوكالة وترسل طلبًا؛ وبعد موافقة الوكالة تُفتح رحلتك وفندقك والإعلانات واللاسلكي في حسابك.';

  @override
  String get katilimLeave => 'مغادرة الوكالة';

  @override
  String get katilimLeaveBody =>
      'ستُزال معلومات الرحلة والفندق والغرفة من حسابك. تبقى باقتك.';

  @override
  String get katilimLeaveTitle => 'هل تريد مغادرة الوكالة؟';

  @override
  String katilimLeftDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'بقي $n يوم',
      many: 'بقي $n يومًا',
      few: 'بقي $n أيام',
      two: 'بقي يومان',
      one: 'بقي يوم واحد',
    );
    return '$_temp0';
  }

  @override
  String katilimLeftHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'بقيت $n ساعة',
      many: 'بقيت $n ساعة',
      few: 'بقيت $n ساعات',
      two: 'بقيت ساعتان',
      one: 'بقيت ساعة واحدة',
    );
    return '$_temp0';
  }

  @override
  String katilimLeftMinutes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'بقيت $n دقيقة',
      many: 'بقيت $n دقيقة',
      few: 'بقيت $n دقائق',
      two: 'بقيت دقيقتان',
      one: 'بقيت دقيقة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get katilimLinkedBody =>
      'الرحلة والفندق والإعلانات واللاسلكي تأتي من وكالتك.';

  @override
  String get katilimLinkedTitle => 'أنت مرتبط بوكالتك';

  @override
  String get katilimNewCode => 'رمز جديد';

  @override
  String get katilimNewCodeBody =>
      'الرمز للاستخدام مرة واحدة: ينتهي عندما يستخدمه شخص واحد، وينتهي أيضًا بعد المدة التي تختارها.';

  @override
  String get katilimNewCodeTitle => 'رمز انضمام جديد';

  @override
  String get katilimNoCode => 'لا توجد رموز مفتوحة';

  @override
  String get katilimNoRequests => 'لا توجد طلبات معلقة.';

  @override
  String get katilimNote =>
      'تبقى باقتك ومدفوعاتك في حسابك الشخصي. يمكنك مغادرة الوكالة في أي وقت.';

  @override
  String get katilimNoteHint => 'مثال: أحمد يلماز';

  @override
  String get katilimNoteLabel => 'لمن هذا الرمز؟ (اختياري)';

  @override
  String get katilimPendingBody => 'سيُربط حسابك تلقائيًا بعد موافقة وكالتك.';

  @override
  String katilimPendingTitle(String agency) {
    return 'في انتظار موافقة $agency';
  }

  @override
  String get katilimReject => 'رفض';

  @override
  String get katilimRequestsTitle => 'الطلبات المعلقة';

  @override
  String get katilimSend => 'إرسال طلب الانضمام';

  @override
  String get katilimSent => 'تم إرسال طلبك إلى وكالتك.';

  @override
  String get katilimTapHint => 'اضغط على الشخص لعرض التفاصيل.';

  @override
  String get katilimWithdraw => 'سحب الطلب';

  @override
  String get kesfetContactGuideSub => 'تواصل مع مرشدك';

  @override
  String get kesfetHotelsSub => 'حول الحرم';

  @override
  String get kesfetNeedListSub => 'قائمة الأمتعة';

  @override
  String get kesfetNew => 'جديد';

  @override
  String get kesfetPedometerSub => 'خطواتك اليومية';

  @override
  String get kesfetPlacesSub => 'الأماكن التاريخية والمقدسة';

  @override
  String get kesfetSectionHaremeyn => 'مكة والمدينة';

  @override
  String get kesfetSectionHelp => 'المساعدة والدعم';

  @override
  String get kesfetSectionTrip => 'الرحلة';

  @override
  String get kesfetTechSupportSub => 'أبلغ عن مشكلة';

  @override
  String get kesfetTitle => 'استكشف';

  @override
  String get kesfetTravelGuideSub => 'التحضير والنصائح';

  @override
  String get kibleArMode => 'الواقع المعزز';

  @override
  String get kibleArSoon => 'سيُضاف وضع الواقع المعزز قريبًا';

  @override
  String get kibleCalibrate => 'معايرة';

  @override
  String get kibleCalibrateStep1 =>
      'أمسك هاتفك وابتعد عن الأشياء المعدنية والمغناطيس.';

  @override
  String get kibleCalibrateStep2 =>
      'حرّك الهاتف في الهواء على شكل رقم 8 أفقي عدة مرات.';

  @override
  String get kibleCalibrateStep3 => 'أدر الهاتف بمعصمك أثناء تحريكه.';

  @override
  String get kibleCalibrateTitle => 'معايرة البوصلة';

  @override
  String get kibleCalibrationHint => 'حرّك هاتفك في الهواء على شكل الرقم 8';

  @override
  String get kibleCalibrationNeeded => 'يلزم معايرة البوصلة: ';

  @override
  String get kibleCompassE => 'ق';

  @override
  String get kibleCompassN => 'ش';

  @override
  String get kibleCompassS => 'ج';

  @override
  String get kibleCompassW => 'غ';

  @override
  String get kibleDirE => 'الشرق';

  @override
  String get kibleDirN => 'الشمال';

  @override
  String get kibleDirNE => 'الشمال الشرقي';

  @override
  String get kibleDirNW => 'الشمال الغربي';

  @override
  String get kibleDirS => 'الجنوب';

  @override
  String get kibleDirSE => 'الجنوب الشرقي';

  @override
  String get kibleDirSW => 'الجنوب الغربي';

  @override
  String get kibleDirW => 'الغرب';

  @override
  String kibleDistanceKm(String value) {
    return '$value كم';
  }

  @override
  String kibleDistanceM(String value) {
    return '$value م';
  }

  @override
  String get kibleDistanceTitle => 'المسافة إلى القبلة';

  @override
  String get kibleDistanceToKaaba => 'المسافة إلى الكعبة';

  @override
  String get kibleFacingQibla => 'أنت متجه إلى القبلة';

  @override
  String get kibleGettingLocation => 'جارٍ تحديد الموقع…';

  @override
  String get kibleHelp => 'مساعدة';

  @override
  String get kibleHelpText =>
      'أمسك هاتفك موازيًا للأرض واستدر حول نفسك ببطء. عندما يشير المؤشر إلى الأعلى تمامًا وتتطابق شارة الكعبة مع العلامة العلوية تكون متجهًا إلى القبلة، ويهتز الهاتف اهتزازًا خفيفًا.\n\nقد تؤثر الأشياء المعدنية والأغطية المغناطيسية والأجهزة الإلكترونية في البوصلة. إذا لاحظت انحرافًا فاتبع خطوات \"المعايرة\".\n\nتُحسب زاوية القبلة بالنسبة إلى الشمال الحقيقي.';

  @override
  String get kibleLocationFailedText =>
      'تعذّر تحديد موقعك. يرجى المحاولة مرة أخرى.';

  @override
  String get kibleLocationFailedTitle => 'تعذّر تحديد الموقع';

  @override
  String get kibleLocationNotYet => 'لم يتم تحديد الموقع بعد';

  @override
  String get kibleMeccaSaudi => 'مكة المكرمة، المملكة العربية السعودية';

  @override
  String get kibleNoCompass => 'لم يُعثر على مستشعر بوصلة في جهازك';

  @override
  String get kibleOpenSettings => 'فتح الإعدادات';

  @override
  String get kiblePermissionDeniedForeverText =>
      'يُحسب اتجاه القبلة والمسافة إلى الكعبة حسب موقعك. تم رفض إذن الموقع نهائيًا؛ يرجى السماح به من الإعدادات.';

  @override
  String get kiblePermissionDeniedText =>
      'يُحسب اتجاه القبلة والمسافة إلى الكعبة حسب موقعك. يُستخدم موقعك لهذا الحساب فقط.';

  @override
  String get kiblePermissionTitle => 'إذن الموقع مطلوب';

  @override
  String get kiblePreparingCompass => 'جارٍ تجهيز البوصلة…';

  @override
  String kibleQiblaDegrees(int degrees) {
    return 'القبلة $degrees°';
  }

  @override
  String get kibleQiblaUnknown => 'القبلة —';

  @override
  String get kibleRefreshLocation => 'تحديث الموقع';

  @override
  String get kibleRouteTitle => 'مسار القبلة';

  @override
  String get kibleServiceOffText =>
      'شغّل خدمة الموقع في جهازك لحساب اتجاه القبلة.';

  @override
  String get kibleServiceOffTitle => 'خدمة الموقع متوقفة';

  @override
  String get kibleShowMyLocation => 'إظهار موقعي';

  @override
  String get kibleSoon => 'قريبًا';

  @override
  String get kibleSubtitle => 'توجّه إلى القبلة ووجّه قلبك إلى السكينة.';

  @override
  String get kibleTipLabel => 'نصيحة: ';

  @override
  String get kibleTipText => 'ضع جهازك على سطح مستوٍ للحصول على نتائج أدق.';

  @override
  String get kibleTitle => 'اتجاه القبلة';

  @override
  String get kibleTrueNorthNote =>
      '(بالنسبة إلى الشمال الحقيقي، باتجاه عقارب الساعة)';

  @override
  String get kibleTryAgain => 'حاول مرة أخرى';

  @override
  String kibleTurnLeft(int degrees) {
    return 'أدر الهاتف $degrees° إلى اليسار';
  }

  @override
  String kibleTurnRight(int degrees) {
    return 'أدر الهاتف $degrees° إلى اليمين';
  }

  @override
  String get konaklamaAddHotelSubtitle =>
      'إذا ضللت الطريق فاعثر على فندقك بلمسة واحدة.';

  @override
  String get konaklamaAddHotelTitle => 'أضف فندقك';

  @override
  String get konaklamaAddress => 'عنوان الفندق (اختياري)';

  @override
  String get konaklamaCcEmergency => 'جهة الطوارئ';

  @override
  String get konaklamaCcEmpty => 'لم يُدخل المستخدم أي بيانات بعد.';

  @override
  String get konaklamaCcResidence => 'المدينة / الدولة';

  @override
  String get konaklamaCcTitle => 'الإقامة والملف الشخصي';

  @override
  String get konaklamaCcTravel => 'السفر';

  @override
  String get konaklamaCity => 'مدينة إقامتك';

  @override
  String get konaklamaContactHint => 'يرجى إبلاغ هذا الشخص بأنك أدخلت بياناته.';

  @override
  String get konaklamaContactName => 'الاسم الكامل';

  @override
  String get konaklamaContactPhone => 'رقم هاتفه';

  @override
  String get konaklamaCountry => 'الدولة';

  @override
  String get konaklamaEmergencySection => 'جهة اتصال الطوارئ';

  @override
  String get konaklamaHotelPhone => 'هاتف الفندق (اختياري)';

  @override
  String get konaklamaImHere => 'أنا هنا الآن، هذا فندقي';

  @override
  String get konaklamaIntro =>
      'أدخل فندقك ليرشدك خيار \"خذني إلى فندقي\" إليه. لا يوجد حقل إلزامي.';

  @override
  String get konaklamaLocationFailed =>
      'تعذر تحديد موقعك. تحقق من خدمة الموقع والإذن.';

  @override
  String get konaklamaLocationNone =>
      'لم يُضف الموقع (يُبحث عن الفندق باسمه في الخريطة)';

  @override
  String get konaklamaLocationRemove => 'إزالة';

  @override
  String get konaklamaLocationSet => 'تم حفظ موقع الفندق';

  @override
  String get konaklamaNameRequired =>
      'اكتب اسم الفندق للمدينة التي أضفت فيها بيانات الفندق.';

  @override
  String get konaklamaPickConfirm => 'فندقي هنا';

  @override
  String get konaklamaPickHint => 'حرّك الخريطة حتى يصبح الدبوس فوق فندقك.';

  @override
  String get konaklamaPickOnMap => 'حدّد على الخريطة';

  @override
  String get konaklamaPrivacy =>
      'تُحفظ هذه المعلومات في حسابك، ولا يطّلع عليها سواك وفريق دعم رِحفن المخوّل. لا نطلب رقم الهوية أو جواز السفر. وتُحذف عند حذف حسابك.';

  @override
  String get konaklamaProfileSection => 'بيانات الملف الشخصي';

  @override
  String get konaklamaRoom => 'رقم الغرفة (اختياري)';

  @override
  String get konaklamaSave => 'احفظ بياناتي';

  @override
  String get konaklamaSaveFailed =>
      'حُفظت على الجهاز ولكن تعذر إرسالها إلى الخادم. حاول مرة أخرى.';

  @override
  String get konaklamaSaved => 'تم حفظ بياناتك.';

  @override
  String get konaklamaSavedOffline =>
      'حُفظت على الجهاز وستُرسل عند الاتصال بالإنترنت.';

  @override
  String get konaklamaStayDates => 'اختر تاريخي الدخول والمغادرة';

  @override
  String get konaklamaSubtitle => 'فندقي وتواريخ سفري وجهة اتصال الطوارئ';

  @override
  String get konaklamaTitle => 'إقامتي وملفي الشخصي';

  @override
  String get konaklamaTravelDates => 'اختر تاريخي الذهاب والعودة';

  @override
  String get konaklamaTravelSection => 'تواريخ السفر';

  @override
  String get konusmaListening => 'جارٍ الاستماع…';

  @override
  String get konusmaTapToSpeak => 'اضغط وتكلّم';

  @override
  String get konusmaTitle => 'محادثة صوتية';

  @override
  String get magazaAddTripDates => 'أضف تواريخ رحلتك';

  @override
  String get magazaContentLoadFailed => 'تعذّر تحميل المحتوى.';

  @override
  String magazaHotelCheckIn(String city) {
    return 'دخول فندق $city';
  }

  @override
  String magazaHotelCheckOut(String city) {
    return 'مغادرة فندق $city';
  }

  @override
  String get magazaMyTripDates => 'تواريخ رحلتي';

  @override
  String get magazaStartFailedBody =>
      'حدثت مشكلة أثناء فتح التطبيق. تحقّق من اتصالك بالإنترنت وحاول مرة أخرى.';

  @override
  String get magazaTripDeparture => 'المغادرة';

  @override
  String get magazaTripReturn => 'العودة';

  @override
  String get mesajAccept => 'قبول';

  @override
  String get mesajActionFailed => 'تعذّر تنفيذ العملية. تحقق من الاتصال.';

  @override
  String get mesajAddFriend => 'أضف صديقًا بالرمز';

  @override
  String get mesajAlreadyFriends => 'أنتما صديقان بالفعل.';

  @override
  String get mesajCancel => 'إلغاء';

  @override
  String get mesajCodeFailed => 'تعذّر الحصول على الرمز. تحقق من الاتصال.';

  @override
  String get mesajCodeInput => 'رمز صديقك (8 خانات)';

  @override
  String get mesajCodeNotFound => 'لم يُعثر على أحد بهذا الرمز. تحقق منه.';

  @override
  String get mesajCopied => 'تم نسخ الرمز.';

  @override
  String get mesajCopy => 'نسخ';

  @override
  String get mesajDelete => 'حذف الرسالة';

  @override
  String get mesajDeleteFailed => 'تعذّر حذف الرسالة.';

  @override
  String get mesajDirect => 'المحادثات الخاصة';

  @override
  String get mesajEmpty => 'لا رسائل بعد. قل السلام!';

  @override
  String get mesajFind => 'ابحث';

  @override
  String mesajFriendRequestBody(String ad) {
    return '$ad يريد إضافتك صديقًا.';
  }

  @override
  String get mesajFriendRequestTitle => 'طلب صداقة';

  @override
  String get mesajFriends => 'أصدقائي';

  @override
  String get mesajGiveUp => 'تراجع';

  @override
  String get mesajGroupEmpty => 'لا رسائل بعد. ابدأ بالسلام!';

  @override
  String get mesajGroupName => 'مجموعة الوكالة';

  @override
  String get mesajGroupSub => 'تحدث مع الجميع في وكالتك';

  @override
  String get mesajHint => 'اكتب رسالة';

  @override
  String get mesajIncoming => 'طلبات الصداقة';

  @override
  String get mesajLoadError => 'تعذّر تحميل الرسائل. تحقق من الاتصال.';

  @override
  String get mesajLocationDenied => 'لم يُمنح إذن الموقع.';

  @override
  String get mesajLocationFailed => 'تعذّر تحديد الموقع.';

  @override
  String get mesajLocationText => 'موقعي';

  @override
  String get mesajMyCode => 'رمز الصداقة الخاص بي';

  @override
  String get mesajMyCodeHint =>
      'يمكن لمن تعطيه هذا الرمز أن يرسل إليك طلب صداقة.';

  @override
  String get mesajNameMissing => 'أضف اسمك إلى ملفك الشخصي أولًا.';

  @override
  String get mesajNew => 'محادثة جديدة';

  @override
  String get mesajNewCode => 'رمز جديد';

  @override
  String get mesajNewCodeConfirm =>
      'لن يعمل رمزك القديم بعد الآن. لن يُحذف أصدقاؤك.';

  @override
  String get mesajNoAgency => 'المراسلة مخصصة للمعتمرين وفريق الوكالة.';

  @override
  String get mesajNoContacts =>
      'لا أحد هنا. يمكنك مراسلة المعتمرين الآخرين بالنقر على أسمائهم في المجموعة.';

  @override
  String get mesajNoDirect =>
      'لا توجد محادثات خاصة بعد. اضغط مطولًا على رسالة في المجموعة واختر \"رد خاص\" أو ابدأ محادثة جديدة.';

  @override
  String get mesajNoFriends => 'لا أصدقاء بعد. شارك رمزك أو أضف رمز صديقك.';

  @override
  String get mesajNotFriends =>
      'هذا الشخص ليس في قائمة أصدقائك. لا يمكن إرسال رسائل جديدة.';

  @override
  String get mesajNowFriends => 'أصبحتما صديقين.';

  @override
  String get mesajOfflineBanner =>
      'لا يوجد إنترنت. تنتقل رسالتك مشفّرة عبر الهواتف القريبة، وتُحفظ في الخادم عند عودة الاتصال. 140 حرفًا كحد أقصى.';

  @override
  String get mesajOfflineGroupNoKey =>
      'لا يوجد إنترنت. المجموعة غير جاهزة للاستخدام دون إنترنت بعد (افتح التطبيق مرة مع الإنترنت). ستُرسل رسالتك عند عودة الاتصال.';

  @override
  String get mesajOfflineNoKey =>
      'لا يوجد إنترنت. هذه المحادثة غير جاهزة للاستخدام دون إنترنت بعد (يجب أن يفتح كلاكما التطبيق مرة مع الإنترنت). ستُرسل رسالتك عند عودة الاتصال.';

  @override
  String get mesajOpenFailed => 'تعذّر فتح المحادثة.';

  @override
  String get mesajOpenMap => 'افتح في الخريطة';

  @override
  String get mesajOutgoing => 'الطلبات المرسلة';

  @override
  String get mesajOwnCode => 'هذا رمزك أنت.';

  @override
  String get mesajPending => 'لم تصل إلى الخادم بعد';

  @override
  String get mesajPickPerson => 'لمن تريد أن تكتب؟';

  @override
  String get mesajReject => 'رفض';

  @override
  String get mesajRemoveFriend => 'إزالة الصديق';

  @override
  String mesajRemoveFriendConfirm(String ad) {
    return 'هل تريد إزالة $ad من أصدقائك؟ لن تتمكنا من تبادل الرسائل.';
  }

  @override
  String get mesajReplyPrivately => 'رد خاص';

  @override
  String get mesajRequestAlready => 'لقد أرسلت طلبًا لهذا الشخص من قبل.';

  @override
  String get mesajRequestSent => 'تم إرسال طلب الصداقة.';

  @override
  String get mesajRetry => 'أعد المحاولة';

  @override
  String get mesajRoleAgency => 'موظف الوكالة';

  @override
  String get mesajRoleGuide => 'مرشد';

  @override
  String get mesajRolePilgrim => 'معتمر';

  @override
  String get mesajSearch => 'بحث';

  @override
  String get mesajSeen => 'تمت المشاهدة';

  @override
  String get mesajSendFailed => 'لم تُرسل الرسالة.';

  @override
  String get mesajSendRequest => 'أرسل الطلب';

  @override
  String get mesajSent => 'أُرسلت';

  @override
  String get mesajShare => 'مشاركة';

  @override
  String get mesajShareLocation => 'شارك الموقع';

  @override
  String mesajShareText(String kod) {
    return 'أضفني صديقًا في Rıhven. رمز الصداقة: $kod';
  }

  @override
  String get mesajStartHint => 'ابدأ المحادثة';

  @override
  String get mesajTabAgency => 'الوكالة';

  @override
  String get mesajTabFriends => 'الأصدقاء';

  @override
  String get mesajTitle => 'الرسائل';

  @override
  String get mesajToday => 'اليوم';

  @override
  String get mesajUnverified =>
      'لم يتم التحقق من المرسل بعد (يتم عند عودة الاتصال)';

  @override
  String get mesajViaMesh => 'وصلت دون إنترنت';

  @override
  String get mesajWaiting => 'بانتظار الرد';

  @override
  String get mesajYesterday => 'أمس';

  @override
  String get mesajYou => 'أنت';

  @override
  String get odemeRowPackage => 'الباقة';

  @override
  String get odemeRowPeriod => 'المدة';

  @override
  String get odemeRowTotal => 'الإجمالي';

  @override
  String get odemeSuccess => 'تم الدفع بنجاح';

  @override
  String get odemeSuccessBody =>
      'تم تفعيل باقتك. يمكنك الآن إدخال بيانات رحلتك.';

  @override
  String get odemeSuccessFull =>
      'تم استلام طلبك. سيتواصل معك مسؤولنا للموافقة وتحديد المواعيد.';

  @override
  String get offlineBuiltIn => 'مضمّن في التطبيق';

  @override
  String get offlineDelete => 'حذف';

  @override
  String get offlineReady => 'جاهز';

  @override
  String get offlineTitle => 'مركز دون إنترنت';

  @override
  String get offlineTranslation => 'حزم الترجمة';

  @override
  String get olusturucuTitle => 'كوّن جملة';

  @override
  String get onemliAmbulance => 'الإسعاف';

  @override
  String get onemliCardSubtitle => 'مستشفى، مركز صحي، صيدلية، قنصلية';

  @override
  String get onemliCivilDefence => 'الدفاع المدني';

  @override
  String get onemliClinic => 'مركز صحي';

  @override
  String get onemliEmergency911 => 'الطوارئ الموحد';

  @override
  String get onemliEmergencyTitle => 'أرقام الطوارئ';

  @override
  String get onemliHospital => 'مستشفى';

  @override
  String get onemliHospitalsTitle => 'مستشفيات كبرى قريبة من الحرم';

  @override
  String get onemliLostNote =>
      'إذا ضللت الطريق فاهدأ: أخبر موظفي الحرم برقم الباب الذي أنت عنده، واتصل بمرشدك، أو استخدم \"خذني إلى فندقي\".';

  @override
  String get onemliMissionsTitle => 'البعثات التركية';

  @override
  String get onemliNearestHint => 'تبحث خرائط Google حول موقعك الحالي.';

  @override
  String get onemliNearestTitle => 'ابحث عن الأقرب';

  @override
  String get onemliPharmacy => 'صيدلية';

  @override
  String get onemliPolice => 'الشرطة';

  @override
  String get onemliPoliceStation => 'مركز شرطة';

  @override
  String get onemliTitle => 'الطوارئ والأماكن المهمة';

  @override
  String get otelAddressCopied => 'تم نسخ اسم الفندق وعنوانه';

  @override
  String get otelCall => 'اتصل بالفندق';

  @override
  String get otelChooseTitle => 'إلى أي فندق تريد الذهاب؟';

  @override
  String get otelCopyAddress => 'نسخ العنوان';

  @override
  String get otelCurrentBadge => 'الحالي';

  @override
  String get otelDriverHint => 'اعرض هذه الشاشة على سائق التاكسي.';

  @override
  String get otelGoSubtitle => 'تُفتح الاتجاهات في خرائط Google';

  @override
  String get otelGoTitle => 'خذني إلى فندقي';

  @override
  String get otelInfoTitle => 'فنادقي';

  @override
  String get otelLocationHelp =>
      'الصق رابط خرائط Google الكامل أو اكتبه بصيغة \"21.4189, 39.8256\". إذا تُرك فارغًا يبحث \"خذني إلى فندقي\" باسم الفندق وعنوانه.';

  @override
  String get otelLocationInvalid =>
      'تعذّرت قراءة الموقع. اكتب \"خط العرض، خط الطول\" أو الصق رابط خرائط Google الكامل (الروابط القصيرة لا تحتوي على إحداثيات).';

  @override
  String get otelLocationLabel => 'موقع الفندق (اختياري)';

  @override
  String get otelNone =>
      'لا توجد معلومات فندق مسجّلة لك. ستظهر هنا عند تعيينها.';

  @override
  String get otelPhoneLabel => 'هاتف الفندق (اختياري)';

  @override
  String get otelShowDriver => 'اعرض على سائق التاكسي';

  @override
  String get otelTakeMe => 'خذني';

  @override
  String get paketlerAgencyNote =>
      'إذا كنت تسافر مع وكالة متعاقدة فستقدّم لك وكالتك هذه الميزات مجانًا.';

  @override
  String get paketlerAileF1 => 'كل ما في باقة العمرة لستة أشخاص';

  @override
  String get paketlerAileF2 => 'خريطة مباشرة خاصة بمجموعتك';

  @override
  String get paketlerAileF3 => 'لاسلكي عبر الإنترنت داخل المجموعة';

  @override
  String get paketlerAileName => 'باقة العائلة / الأصدقاء';

  @override
  String get paketlerAilePeriod => '30 يومًا · حتى 6 أشخاص';

  @override
  String get paketlerAilePrice => '1,039.99 TL';

  @override
  String get paketlerBestValue => 'الأوفر للشخص';

  @override
  String get paketlerBrowse => 'عرض الباقات';

  @override
  String get paketlerBuy => 'شراء';

  @override
  String get paketlerCancel => 'إلغاء';

  @override
  String get paketlerCancelFullBody =>
      'سيُحذف طلب باقة العمرة الكاملة. يمكنك إرسال طلب جديد لاحقًا.';

  @override
  String get paketlerCancelFullRequest => 'سحب طلب الباقة الكاملة';

  @override
  String get paketlerCancelFullTitle => 'هل تريد سحب الطلب؟';

  @override
  String get paketlerChooseSub =>
      'العد التنازلي لمكة والمدينة والدليل الصوتي والمزيد';

  @override
  String get paketlerChooseTitle => 'اختر باقتك';

  @override
  String get paketlerConfirm => 'نعم، انتقل';

  @override
  String get paketlerContactUs => 'تواصل معنا';

  @override
  String get paketlerCurrent => 'خطتك الحالية';

  @override
  String get paketlerDiscountLocked =>
      'خصومات المتاجر متاحة مع الباقات المدفوعة.';

  @override
  String get paketlerEditPlan => 'تعديل التواريخ والفنادق';

  @override
  String get paketlerExtend => 'تمديد (+30 يومًا)';

  @override
  String get paketlerFootnote =>
      'لا تتجدد الباقات تلقائيًا. تبدأ المدة من لحظة الشراء.';

  @override
  String get paketlerFreeBadge => 'متاح للجميع';

  @override
  String get paketlerFreeF1 => 'الأدعية والقرآن الكريم والمسبحة';

  @override
  String get paketlerFreeF2 => 'مواقيت الصلاة والقبلة';

  @override
  String get paketlerFreeF3 => 'الأماكن التي تُزار وأبواب الحرم ومعلومات النقل';

  @override
  String get paketlerFreeF4 => 'مجموعات الختمة الجماعية';

  @override
  String get paketlerFreeName => 'مجاني';

  @override
  String get paketlerFreePrice => '0 TL';

  @override
  String get paketlerFullBadge => 'شامل كل شيء';

  @override
  String get paketlerFullCta => 'شراء';

  @override
  String get paketlerFullF1 => 'تذاكر طيران ذهابًا وإيابًا';

  @override
  String get paketlerFullF2 => 'تأشيرة العمرة';

  @override
  String get paketlerFullF3 => 'الإقامة الفندقية في مكة والمدينة';

  @override
  String get paketlerFullF4 => 'الطعام والشراب';

  @override
  String get paketlerFullF5 => 'النقل من المطار وبين المدن';

  @override
  String get paketlerFullF6 => 'شريحة eSIM للسعودية (إنترنت)';

  @override
  String get paketlerFullF7 => 'جميع ميزات التطبيق في باقة العمرة';

  @override
  String get paketlerFullName => 'باقة العمرة الشاملة';

  @override
  String get paketlerFullPeriod => '10 أيام · للشخص';

  @override
  String get paketlerFullPrice => '1500 \$';

  @override
  String get paketlerFullRequestCancelled => 'تم سحب طلب العمرة الكاملة.';

  @override
  String get paketlerGiveUp => 'تراجع';

  @override
  String get paketlerIntro =>
      'إذا كنت تخطط لعمرتك بنفسك فاختر الباقة المناسبة لك. الميزات الأساسية مجانية دائمًا.';

  @override
  String get paketlerKurNot =>
      'يتم الدفع بالليرة التركية (TRY). الأسعار باليورو تقريبية وفق سعر الصرف الحالي.';

  @override
  String get paketlerOnlyBody =>
      'تتوفر خصومات المتاجر والنقاط وسجل الإنفاق مع باقات العمرة والعائلة والشاملة.';

  @override
  String get paketlerOnlyTitle => 'خاص بالباقات المدفوعة';

  @override
  String get paketlerPendingBadge => 'بانتظار الموافقة';

  @override
  String get paketlerPendingBody =>
      'تم استلام طلب باقة العمرة الشاملة. بعد الموافقة سيتواصل معك مسؤولنا لتحديد مواعيد رحلتك.';

  @override
  String get paketlerPendingShort => 'بانتظار الموافقة · تواصل معنا';

  @override
  String get paketlerPendingTitle => 'بانتظار الموافقة';

  @override
  String get paketlerPlanHotel => 'اسم الفندق';

  @override
  String get paketlerPlanIntro =>
      'أدخل تواريخ إقامتك وفندقك في مكة والمدينة. تُعرض بطاقات العد التنازلي في الصفحة الرئيسية بهذه البيانات.';

  @override
  String get paketlerPlanMedine => 'المدينة';

  @override
  String get paketlerPlanMekke => 'مكة';

  @override
  String get paketlerPlanPickDates => 'اختر تاريخي الوصول والمغادرة';

  @override
  String get paketlerPlanSave => 'حفظ';

  @override
  String get paketlerPlanSaved => 'تم حفظ بيانات رحلتك.';

  @override
  String get paketlerPlanTitle => 'بيانات رحلتي';

  @override
  String get paketlerQuickSub => 'باقات العمرة والعائلة';

  @override
  String get paketlerRecommended => 'موصى بها';

  @override
  String get paketlerRestore => 'استعادة المشتريات';

  @override
  String get paketlerRestoreDone => 'تم تحديث معلومات باقتك.';

  @override
  String get paketlerTitle => 'الباقات';

  @override
  String get paketlerUmreF1 => 'دليل صوتي احترافي';

  @override
  String get paketlerUmreF2 => 'استخدام كامل دون إنترنت';

  @override
  String get paketlerUmreF3 => 'خطة عمرة شخصية';

  @override
  String get paketlerUmreF4 => 'متابعة العائلة: يرى أهلك موقعك عبر رابط';

  @override
  String get paketlerUmreF5 => 'خصومات المتاجر';

  @override
  String get paketlerUmreName => 'باقة العمرة';

  @override
  String get paketlerUmrePeriod => '30 يومًا · شخص واحد';

  @override
  String get paketlerUmrePrice => '454.99 TL';

  @override
  String paketlerYourPackage(String name) {
    return 'باقتك: $name';
  }

  @override
  String get platformAdminLogin => 'دخول المشرف';

  @override
  String get platformAgencyInactive =>
      'وكالتك غير نشطة حاليًا. يرجى التواصل مع وكالتك.';

  @override
  String get platformMaintenanceDefault =>
      'التطبيق قيد الصيانة مؤقتًا. يرجى المحاولة لاحقًا.';

  @override
  String get platformMaintenanceTitle => 'التطبيق قيد الصيانة';

  @override
  String get platformRetryFailed => 'تعذر الاتصال.';

  @override
  String get platformUpdateBody =>
      'يرجى التحديث إلى أحدث إصدار لمتابعة استخدام التطبيق.';

  @override
  String get platformUpdateButton => 'تحديث';

  @override
  String get platformUpdateOpenFailed => 'تعذر فتح الرابط.';

  @override
  String get platformUpdateTitle => 'التحديث مطلوب';

  @override
  String get profilRolePilgrimHajj => 'حاج';

  @override
  String get profilRolePilgrimUmrah => 'معتمر';

  @override
  String get profilSectionSettings => 'الإعدادات';

  @override
  String get profilSectionShortcuts => 'اختصارات';

  @override
  String get profilWalletTitle => 'مصروفاتي ونقاطي';

  @override
  String get quranAddBookmark => 'إضافة علامة';

  @override
  String quranAgoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'منذ $count يوم',
      many: 'منذ $count يومًا',
      few: 'منذ $count أيام',
      two: 'منذ يومين',
      one: 'منذ يوم',
    );
    return '$_temp0';
  }

  @override
  String quranAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'منذ $count ساعة',
      many: 'منذ $count ساعةً',
      few: 'منذ $count ساعات',
      two: 'منذ ساعتين',
      one: 'منذ ساعة',
    );
    return '$_temp0';
  }

  @override
  String get quranAgoJustNow => 'الآن';

  @override
  String quranAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'منذ $count دقيقة',
      many: 'منذ $count دقيقةً',
      few: 'منذ $count دقائق',
      two: 'منذ دقيقتين',
      one: 'منذ دقيقة',
    );
    return '$_temp0';
  }

  @override
  String get quranArabicFontSize => 'حجم الخط العربي';

  @override
  String get quranAyahActions => 'خيارات الآية';

  @override
  String quranAyahBookmarkAdded(String ref) {
    return 'أُضيفت $ref إلى العلامات';
  }

  @override
  String quranAyahBookmarkRemoved(String ref) {
    return 'أُزيلت $ref من العلامات';
  }

  @override
  String quranAyahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count آية',
      many: '$count آيةً',
      few: '$count آيات',
      two: 'آيتان',
      one: 'آية واحدة',
    );
    return '$_temp0';
  }

  @override
  String get quranAyahsLabel => 'الآيات';

  @override
  String get quranBack => 'رجوع';

  @override
  String get quranBookmarkAyah => 'علامة على الآية';

  @override
  String get quranBookmarkPage => 'وضع علامة على الصفحة';

  @override
  String get quranClear => 'مسح';

  @override
  String get quranContinueReading => 'متابعة القراءة';

  @override
  String get quranCopied => 'نُسخت الآية';

  @override
  String get quranCopy => 'نسخ';

  @override
  String get quranDayMode => 'الوضع النهاري';

  @override
  String get quranFilter => 'تصفية';

  @override
  String get quranFilterAll => 'جميع السور';

  @override
  String get quranFilterMeccan => 'السور المكية';

  @override
  String get quranFilterMedinan => 'السور المدنية';

  @override
  String get quranGo => 'انتقال';

  @override
  String get quranGoToPage => 'الانتقال إلى صفحة';

  @override
  String quranJuz(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'الجزء $numberString';
  }

  @override
  String quranJuzSubtitle(String surah, int ayah, int page) {
    return '$surah، الآية $ayah • الصفحة $page';
  }

  @override
  String get quranLast10 => 'آخر 10 سجلات';

  @override
  String get quranListen => 'استماع';

  @override
  String get quranListenAyah => 'استمع إلى هذه الآية';

  @override
  String get quranListened => 'تم الاستماع';

  @override
  String get quranMeal => 'الترجمة';

  @override
  String get quranMealFailed => 'تعذّر تحميل الترجمة. حاول لاحقًا.';

  @override
  String get quranMealOffline =>
      'يلزم اتصال بالإنترنت لعرض الترجمة. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String quranMealSource(String source) {
    return 'المصدر: $source';
  }

  @override
  String get quranMeccanAdj => 'مكية';

  @override
  String get quranMedinanAdj => 'مدنية';

  @override
  String get quranNextSurah => 'السورة التالية';

  @override
  String get quranNightMode => 'الوضع الليلي';

  @override
  String get quranNoAyahAudio => 'لا يوجد تسجيل لكل آية لهذا القارئ';

  @override
  String get quranNoBookmarks => 'لا توجد علامات';

  @override
  String get quranNoBookmarksHint =>
      'يمكنك الإضافة بالضغط على رمز العلامة في قائمة السور أو في القارئ.';

  @override
  String get quranNoHistory => 'لا يوجد سجل بعد';

  @override
  String get quranNoHistoryHint =>
      'ستظهر هنا السور التي قرأتها أو استمعت إليها.';

  @override
  String get quranNoResults => 'لا توجد نتائج';

  @override
  String get quranNoResultsHint =>
      'جرّب كتابة اسم السورة (مثل يس) أو رقمها (مثل 36 أو 2:255).';

  @override
  String quranPage(int page) {
    return 'الصفحة $page';
  }

  @override
  String quranPageBookmarkAdded(int page) {
    return 'تمت إضافة الصفحة $page إلى العلامات';
  }

  @override
  String quranPageBookmarkRemoved(int page) {
    return 'تمت إزالة الصفحة $page من العلامات';
  }

  @override
  String quranPageJuz(int page, int juz) {
    final intl.NumberFormat juzNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String juzString = juzNumberFormat.format(juz);

    return 'الصفحة $page • الجزء $juzString';
  }

  @override
  String quranPageOfTotalJuz(int page, int total, int juz) {
    final intl.NumberFormat juzNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String juzString = juzNumberFormat.format(juz);

    return 'الصفحة $page / $total • الجزء $juzString';
  }

  @override
  String get quranPagesLabel => 'الصفحات';

  @override
  String quranPercent(int value) {
    return '$value٪';
  }

  @override
  String get quranPlaceMeccan => 'مكية';

  @override
  String get quranPlaceMedinan => 'مدنية';

  @override
  String get quranPlayFailed => 'تعذّر تشغيل الصوت. يرجى المحاولة مرة أخرى.';

  @override
  String get quranPreparing => 'جارٍ تجهيز المصحف…';

  @override
  String get quranPrevSurah => 'السورة السابقة';

  @override
  String get quranReciterSelection => 'اختيار القارئ';

  @override
  String get quranReciterStyleHafsMurattal => 'حفص • مرتل';

  @override
  String get quranRemoveBookmark => 'إزالة العلامة';

  @override
  String get quranSearchHint => 'ابحث عن سورة أو آية';

  @override
  String get quranSettings => 'الإعدادات';

  @override
  String get quranStartReading => 'ابدأ القراءة';

  @override
  String get quranStop => 'إيقاف';

  @override
  String get quranStopAyah => 'إيقاف';

  @override
  String get quranStreamingNote => 'تُبث التلاوات مباشرة عبر الإنترنت.';

  @override
  String get quranSubtitle => 'اقرأ لتجد السكينة، وعِش لتفهم.';

  @override
  String quranSurahBookmarkAdded(String surah) {
    return 'تمت إضافة $surah إلى العلامات';
  }

  @override
  String quranSurahBookmarkRemoved(String surah) {
    return 'تمت إزالة $surah من العلامات';
  }

  @override
  String quranSurahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count سورة',
      many: '$count سورةً',
      few: '$count سور',
      two: 'سورتان',
      one: 'سورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String quranSurahTitle(String name) {
    return 'سورة $name';
  }

  @override
  String get quranTabBookmarks => 'العلامات';

  @override
  String get quranTabJuz => 'الأجزاء';

  @override
  String get quranTabRecents => 'آخر ما قُرئ';

  @override
  String get quranTabSurahs => 'السور';

  @override
  String get quranTextLoadFailed => 'تعذّر تحميل نص القرآن.';

  @override
  String get quranTextSource => 'مصدر النص';

  @override
  String get quranTextSourceBody =>
      'نص القرآن: مشروع تنزيل (tanzil.net)، رواية حفص، بالرسم العثماني. ترتيب الصفحات: مصحف المدينة (٦٠٤ صفحات). الخط: Amiri Quran (رخصة SIL المفتوحة). الترجمات: quran.com.';

  @override
  String get quranTitle => 'القرآن الكريم';

  @override
  String get rolesAgencyAdmin => 'مسؤول الوكالة';

  @override
  String get rolesFinance => 'المحاسبة';

  @override
  String get rolesGuest => 'ضيف';

  @override
  String get rolesManager => 'مشرف';

  @override
  String get rolesManagerDesc => 'جميع الوكالات';

  @override
  String get rolesMerchant => 'تاجر';

  @override
  String get rolesNoAccess => 'ليست لديك صلاحية للوصول إلى هذا القسم';

  @override
  String get rolesSelectAgencyFirst => 'اختر وكالة أولًا';

  @override
  String get rolesStaff => 'المسؤولون';

  @override
  String get rolesSuperAdmin => 'المشرف العام';

  @override
  String get rolesSupport => 'الدعم';

  @override
  String get sahabeBorn => 'الولادة';

  @override
  String sahabeCount(int count) {
    return '$count صحابي';
  }

  @override
  String get sahabeDied => 'الوفاة';

  @override
  String get sahabeGrave => 'القبر';

  @override
  String get sahabeHadisNote =>
      'أعداد المرويات تقريبية بحسب مسند بقي بن مخلد، وتشمل المكرر.';

  @override
  String get sahabeHadiths => 'أحاديث مما رواه';

  @override
  String get sahabeIntro =>
      'الصحابي من لقي النبي ﷺ مؤمنًا به ومات على الإسلام. يعرض هذا القسم سيرة كل صحابي وأخلاقه وذكرياته مع النبي ﷺ ومصادرها.';

  @override
  String get sahabeKesfetSub =>
      'الخلفاء الأربعة والصحابة والصحابيات ورواة الحديث';

  @override
  String get sahabeKesfetTitle => 'الصحابة';

  @override
  String get sahabeLife => 'سيرته';

  @override
  String get sahabeMemories => 'ذكرياته مع النبي ﷺ';

  @override
  String sahabeNarrations(int count) {
    return '≈ $count حديث';
  }

  @override
  String get sahabeNoResult => 'لا توجد نتائج مطابقة.';

  @override
  String get sahabeSearchHint => 'ابحث عن صحابي';

  @override
  String get sahabeSectionErkek => 'الصحابة من الرجال';

  @override
  String get sahabeSectionErkekSub => 'من حمزة إلى أبي أيوب الأنصاري';

  @override
  String get sahabeSectionHadis => 'رواة الحديث من الصحابة';

  @override
  String get sahabeSectionHadisSub => 'المكثرون من الرواية وأحاديث مما رووه';

  @override
  String get sahabeSectionHulefa => 'الخلفاء الراشدون';

  @override
  String get sahabeSectionHulefaSub => 'أبو بكر وعمر وعثمان وعلي رضي الله عنهم';

  @override
  String get sahabeSectionKadin => 'الصحابيات';

  @override
  String get sahabeSectionKadinSub => 'خديجة وعائشة وفاطمة والصحابيات';

  @override
  String get sahabeSources => 'المصادر';

  @override
  String get sahabeSubtitle =>
      'صحابة النبي ﷺ الكرام: سيرهم وأخلاقهم وما عاشوه معه';

  @override
  String get sahabeTitle => 'الصحابة';

  @override
  String get sahabeTraits => 'أخلاقه وما اعتنى به';

  @override
  String get sayacCardSubtitle => 'عدّ الأشواط بلمسة';

  @override
  String get sayacDone => 'اكتملت الأشواط السبعة';

  @override
  String get sayacMerveSafa => 'المروة ← الصفا';

  @override
  String sayacNext(int n, String yon) {
    return 'الشوط $n: $yon';
  }

  @override
  String sayacNextTawaf(int n) {
    return 'الشوط $n';
  }

  @override
  String get sayacReset => 'إعادة';

  @override
  String get sayacResetBody => 'ستُمسح الأشواط في هذا العد.';

  @override
  String get sayacResetTitle => 'إعادة ضبط العداد؟';

  @override
  String get sayacSafaMerve => 'الصفا ← المروة';

  @override
  String get sayacSai => 'السعي';

  @override
  String get sayacTap => 'اضغط عند إتمام الشوط';

  @override
  String get sayacTawaf => 'الطواف';

  @override
  String get sayacTitle => 'عدّاد الطواف والسعي';

  @override
  String get sayacUndo => 'تراجع';

  @override
  String sepetBuy(String price) {
    return 'شراء · $price';
  }

  @override
  String get sepetErrFull => 'لا يمكن شراء باقة أخرى مع وجود طلب عمرة كاملة.';

  @override
  String get sepetErrGeneric => 'تعذّر إتمام العملية. يرجى المحاولة مرة أخرى.';

  @override
  String get sepetErrNetwork =>
      'تعذّر الوصول إلى الخادم. إن تم الخصم فستُفتح باقتك تلقائيًا عند عودة الإنترنت.';

  @override
  String get sepetErrUsed =>
      'هذه العملية تخص حسابًا آخر. سجّل الدخول بالحساب الذي استخدمته عند الشراء.';

  @override
  String get sepetExtendNote =>
      'تُضاف 30 يومًا إلى المدة المتبقية من باقتك الحالية.';

  @override
  String get sepetFullNote =>
      'لا يتم الدفع داخل التطبيق لباقة العمرة الكاملة. بعد طلبك يتصل بك مديرنا لتخطيط الطيران والتأشيرة والفندق معًا، ويُتفق على الدفع خلال المكالمة.';

  @override
  String get sepetFullRequest => 'إرسال الطلب';

  @override
  String get sepetFullRequested => 'تم استلام طلبك';

  @override
  String get sepetIndividualOnly =>
      'الباقات للمستخدمين الأفراد. يحصل الحجاج المسافرون مع وكالة على جميع الميزات عبر وكالتهم.';

  @override
  String get sepetNoWithdrawal =>
      'تُفعَّل الباقة فور شرائها. ولأنها خدمة رقمية تُنفَّذ فورًا، فإنك بالشراء تقبل عدم سريان حق العدول (المادة 15 من لائحة العقود عن بُعد التركية).';

  @override
  String get sepetPending => 'الدفع قيد الانتظار';

  @override
  String get sepetPendingBody =>
      'تُفتح باقتك تلقائيًا بعد أن يؤكد المتجر الدفع. يمكنك مغادرة هذه الشاشة.';

  @override
  String get sepetRetry => 'حاول مرة أخرى';

  @override
  String get sepetRowUsage => 'الاستخدام';

  @override
  String get sepetStoreNoteAndroid =>
      'يتم الدفع من وسيلة الدفع في حساب Google Play الخاص بك. لا تصل بيانات بطاقتك إلى التطبيق.';

  @override
  String get sepetStoreNoteIos =>
      'يتم الدفع عبر App Store من وسيلة الدفع المرتبطة بمعرّف Apple الخاص بك. لا تصل بيانات بطاقتك إلى التطبيق.';

  @override
  String get sepetStoreUnavailable =>
      'تعذّر الاتصال بالمتجر. تحقّق من الإنترنت وحاول مرة أخرى.';

  @override
  String get sepetTitle => 'سلتي';

  @override
  String get sepetUsageValue => 'مرة واحدة، لا يتجدد تلقائيًا';

  @override
  String get sepetVerifying => 'جارٍ التحقق من الدفع';

  @override
  String get sepetVerifyingBody =>
      'قد يستغرق ذلك بضع ثوانٍ. يرجى عدم إغلاق هذه الشاشة.';

  @override
  String get shopsAbout => 'نبذة';

  @override
  String shopsActivated(String name) {
    return 'تم تفعيل $name.';
  }

  @override
  String get shopsActive => 'نشط';

  @override
  String get shopsActiveSub => 'المتاجر غير النشطة لا تظهر للضيوف.';

  @override
  String get shopsAdd => 'إضافة متجر';

  @override
  String get shopsAdded => 'تمت إضافة المتجر.';

  @override
  String get shopsAddress => 'العنوان';

  @override
  String get shopsAdminLoadFailed => 'تعذّر تحميل المتاجر.';

  @override
  String get shopsAgency => 'الوكالة';

  @override
  String get shopsAll => 'الكل';

  @override
  String get shopsAllAgencies => 'جميع الوكالات';

  @override
  String get shopsCall => 'اتصال';

  @override
  String get shopsCamera => 'الكاميرا';

  @override
  String shopsCameraFailed(String code) {
    return 'تعذّر فتح الكاميرا. تحقق من إذن الكاميرا.\n($code)';
  }

  @override
  String get shopsCatBooks => 'كتب ومسابح';

  @override
  String get shopsCatDatesFood => 'تمور وأغذية';

  @override
  String get shopsCatGifts => 'هدايا وتذكارات';

  @override
  String get shopsCatJeweler => 'مجوهرات';

  @override
  String get shopsCatOther => 'أخرى';

  @override
  String get shopsCatPerfume => 'عطور ومسك';

  @override
  String get shopsCatRestaurant => 'مطاعم ومقاهٍ';

  @override
  String get shopsCatTextile => 'منسوجات وإحرام';

  @override
  String get shopsCategory => 'الفئة';

  @override
  String get shopsCity => 'المدينة';

  @override
  String get shopsCityJeddah => 'جدة';

  @override
  String get shopsCityOther => 'أخرى';

  @override
  String get shopsCodeGuestTitle => 'ضيف دليل العمرة';

  @override
  String get shopsCodeShowAtCheckout =>
      'يرجى إظهار هذه الشاشة للبائع عند الدفع.';

  @override
  String get shopsCodeVerifyLater => 'سيتم التحقق منه عند جاهزية لوحة التاجر.';

  @override
  String get shopsContactSection => 'التواصل';

  @override
  String shopsDeactivated(String name) {
    return 'تم إلغاء تفعيل $name.';
  }

  @override
  String shopsDeleteConfirm(String name) {
    return 'هل تريد حذف \"$name\"؟ لا يمكن التراجع عن هذا الإجراء.';
  }

  @override
  String shopsDeleteFailed(String error) {
    return 'تعذّر الحذف: $error';
  }

  @override
  String get shopsDeleteTitle => 'حذف المتجر';

  @override
  String get shopsDeleted => 'تم حذف المتجر.';

  @override
  String get shopsDescription => 'الوصف';

  @override
  String get shopsDetailsSection => 'بيانات المتجر';

  @override
  String get shopsDirections => 'الاتجاهات';

  @override
  String get shopsDiscountBadge => 'خصم';

  @override
  String get shopsDiscountNotNumber => 'أدخل رقمًا (0-100)';

  @override
  String get shopsDiscountNote => 'ملاحظة الخصم';

  @override
  String get shopsDiscountNoteHint => 'مثال: صالح عند الدفع نقدًا';

  @override
  String shopsDiscountPercent(int percent) {
    return 'خصم $percent٪';
  }

  @override
  String get shopsDiscountPercentHint => 'مثال: 15';

  @override
  String shopsDiscountPercentLower(int percent) {
    return 'خصم $percent٪';
  }

  @override
  String get shopsDiscountPercentRequired => 'نسبة الخصم *';

  @override
  String get shopsDiscountRange => 'يجب أن يكون بين 0 و100';

  @override
  String get shopsDiscountSection => 'الخصم';

  @override
  String get shopsEdit => 'تعديل المتجر';

  @override
  String get shopsEmpty => 'لم تتم إضافة متاجر متعاقدة بعد.';

  @override
  String get shopsEmptyAdminHint => 'ابدأ بزر \"إضافة متجر\".';

  @override
  String get shopsFixFields => 'يرجى تصحيح الحقول المحددة.';

  @override
  String get shopsForAllAgencies => 'متاح لجميع الوكالات';

  @override
  String get shopsForAllAgenciesSub => 'سيرى ضيوف جميع الوكالات هذا المتجر.';

  @override
  String get shopsGallery => 'المعرض';

  @override
  String get shopsGuest => 'ضيف';

  @override
  String shopsImagePickFailed(String error) {
    return 'تعذّر اختيار الصورة: $error';
  }

  @override
  String get shopsInfo => 'المعلومات';

  @override
  String get shopsInfoBanner =>
      'أظهر رمز QR في هذه المتاجر لتثبت أنك ضيف في دليل العمرة واحصل على خصم.';

  @override
  String get shopsInvalid => 'غير صالح';

  @override
  String get shopsLatLngBoth =>
      'أدخل خط العرض وخط الطول معًا أو اترك كليهما فارغًا.';

  @override
  String get shopsLatitude => 'خط العرض';

  @override
  String get shopsLinkOpenFailed => 'تعذّر فتح الرابط.';

  @override
  String get shopsListView => 'قائمة';

  @override
  String get shopsLoadFailed =>
      'تعذّر تحميل المتاجر. تحقق من اتصالك بالإنترنت.';

  @override
  String get shopsLocFailed => 'تعذّر الحصول على الموقع.';

  @override
  String get shopsLocPermissionDenied => 'لم يتم منح إذن الموقع.';

  @override
  String get shopsLocServiceOff => 'خدمة الموقع متوقفة.';

  @override
  String get shopsLocation => 'الموقع';

  @override
  String get shopsLogo => 'الشعار';

  @override
  String shopsLogoAdded(int size) {
    return 'تمت إضافة الشعار ($size ك.ب).';
  }

  @override
  String shopsLogoTooLarge(int size) {
    return 'الشعار كبير جدًا ($size ك.ب). اختر صورة أصغر.';
  }

  @override
  String get shopsLongitude => 'خط الطول';

  @override
  String get shopsMapView => 'خريطة';

  @override
  String shopsMerchantCode(String code) {
    return 'رمز التاجر: $code  (للوحة التاجر)';
  }

  @override
  String shopsMissingLocation(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count متجر بلا موقع ولا تظهر على الخريطة.',
      many: '$count متجرًا بلا موقع ولا تظهر على الخريطة.',
      few: '$count متاجر بلا موقع ولا تظهر على الخريطة.',
      two: 'متجران بلا موقع ولا تظهر على الخريطة.',
      one: 'متجر واحد بلا موقع ولا تظهر على الخريطة.',
    );
    return '$_temp0';
  }

  @override
  String get shopsNameMissing => 'الاسم مطلوب';

  @override
  String get shopsNameRequired => 'اسم المتجر *';

  @override
  String get shopsNoMatch => 'لا توجد متاجر تطابق هذا الفلتر.';

  @override
  String shopsOrderSaveFailed(String error) {
    return 'تعذّر حفظ الترتيب: $error';
  }

  @override
  String shopsPercent(int percent) {
    return '$percent٪';
  }

  @override
  String get shopsPhone => 'الهاتف';

  @override
  String get shopsPickerHint => 'اضغط على مكان المتجر في الخريطة لوضع دبوس.';

  @override
  String get shopsPublishSection => 'النشر';

  @override
  String get shopsQrExplain =>
      'رمز \"قادم من طرفنا\" الخاص بالمتجر. يعرض الضيف رمز QR هذا في شاشة الخصم. إذا تُرك فارغًا يُنشأ رمز تحقق خاص بالضيف.';

  @override
  String get shopsQrManual => 'أدخل يدويًا (نص أو رابط)';

  @override
  String get shopsQrScanHint => 'ضع رمز QR الخاص بالمتجر داخل الإطار.';

  @override
  String get shopsQrScanTitle => 'امسح رمز QR';

  @override
  String get shopsQrScanWithCamera => 'امسح بالكاميرا';

  @override
  String get shopsQrScanned => 'تمت قراءة رمز QR.';

  @override
  String get shopsQrSection => 'رمز QR';

  @override
  String get shopsRemove => 'إزالة';

  @override
  String get shopsRemoveLocation => 'إزالة الموقع';

  @override
  String get shopsReorderHint => 'اسحب المقبض لإعادة الترتيب.';

  @override
  String shopsSaveFailed(String error) {
    return 'تعذّر الحفظ: $error';
  }

  @override
  String get shopsSaving => 'جارٍ الحفظ...';

  @override
  String get shopsSearchHint => 'ابحث عن متجر';

  @override
  String get shopsSelectAgency =>
      'اختر وكالة أو فعّل خيار \"متاح لجميع الوكالات\".';

  @override
  String get shopsSharedSection => 'متاحة لجميع الوكالات (يديرها المشرف العام)';

  @override
  String get shopsShowMyCode => 'اعرض رمز الخصم';

  @override
  String get shopsSpecialPrice => 'سعر خاص';

  @override
  String get shopsSpecialPriceLower => 'سعر خاص';

  @override
  String get shopsTitle => 'المتاجر المتعاقدة';

  @override
  String get shopsTorch => 'المصباح';

  @override
  String shopsUpdateFailed(String error) {
    return 'تعذّر التحديث: $error';
  }

  @override
  String get shopsUpdated => 'تم تحديث المتجر.';

  @override
  String get shopsUseMyLocation => 'استخدم موقعي الحالي';

  @override
  String get shopsWhatsappHint => 'مع رمز الدولة، مثال: 9665xxxxxxxx';

  @override
  String get shopsWorkingHours => 'ساعات العمل';

  @override
  String get shopsWorkingHoursHint => 'مثال: 09:00 - 23:00';

  @override
  String simApproximate(String place) {
    return '$place (تقريبي)';
  }

  @override
  String get simAutoPlay => 'تشغيل تلقائي';

  @override
  String get simCircuit => 'الشوط';

  @override
  String get simContinue => 'متابعة';

  @override
  String get simFirstThreeRaml => 'الأشواط الثلاثة الأولى: يرمل الرجال';

  @override
  String get simIstilam => 'الاستلام';

  @override
  String get simNext => 'التالي';

  @override
  String get simNormalWalk => 'مشي عادي';

  @override
  String get simPause => 'إيقاف مؤقت';

  @override
  String get simPrayBehindMaqam => 'تُصلّى ركعتا الطواف خلف مقام إبراهيم.';

  @override
  String get simPrevious => 'السابق';

  @override
  String get simReplay => 'إعادة التشغيل';

  @override
  String get simReset => 'إعادة تعيين';

  @override
  String get simRouteTitle => 'محاكاة مسار العمرة';

  @override
  String get simSaiDuas => 'أدعية السعي';

  @override
  String simSaiLap(int lap) {
    return 'السعي: الشوط $lap';
  }

  @override
  String get simSevenCircuitsDone => 'اكتملت الأشواط السبعة';

  @override
  String simSpeed(String speed) {
    return '${speed}x';
  }

  @override
  String get simStart => 'ابدأ';

  @override
  String get simStartOver => 'البدء من جديد';

  @override
  String simStepOf(int step, int total) {
    return 'الخطوة $step/$total';
  }

  @override
  String get simStop => 'إيقاف';

  @override
  String get simSupplicationToRecite => 'الدعاء';

  @override
  String get simTawafCompleted => 'اكتمل الطواف';

  @override
  String get simTawafDuas => 'أدعية الطواف';

  @override
  String get simTawafEssentials => 'ما ينبغي معرفته في الطواف';

  @override
  String get simTawafSource =>
      'المصدر: منشورات الحج والعمرة لرئاسة الشؤون الدينية التركية (Diyanet İşleri Başkanlığı)؛ البقرة ٢٠١.';

  @override
  String get simThingsToNote => 'تنبيهات';

  @override
  String get simWhatToDo => 'ماذا يُفعل؟';

  @override
  String get siyerBackToMap => 'العودة إلى الخريطة';

  @override
  String get siyerCardSub => 'حياة النبي: رحلة مصوّرة مع سرد صوتي';

  @override
  String get siyerComplete => 'أكملتُ';

  @override
  String get siyerCompleted => 'اكتملت المحطة';

  @override
  String get siyerContinue => 'تابع';

  @override
  String get siyerEndTitle => 'صلاةٌ على النبي في آخر الطريق';

  @override
  String get siyerFinishTitle => 'أتممتَ الرحلة';

  @override
  String get siyerLanguage => 'لغة السرد';

  @override
  String get siyerLesson => 'من هذه المحطة';

  @override
  String get siyerListen => 'استمع إلى السرد';

  @override
  String get siyerListening => 'جارٍ الاستماع…';

  @override
  String get siyerNext => 'المحطة التالية';

  @override
  String siyerProgress(int done, int total) {
    return '$done / $total محطة';
  }

  @override
  String get siyerReset => 'إعادة ضبط التقدم';

  @override
  String get siyerRestart => 'من البداية';

  @override
  String get siyerSalavat => 'اللهم صلّ على محمد وعلى آل محمد';

  @override
  String get siyerSource =>
      'المصادر: ابن هشام، السيرة النبوية؛ رئاسة الشؤون الدينية التركية؛ موسوعة وقف الديانة التركي. لا يُصوَّر النبي ﷺ ولا الصحابة؛ الصور للأماكن فقط.';

  @override
  String get siyerStart => 'ابدأ';

  @override
  String siyerStation(int n, int total) {
    return 'المحطة $n / $total';
  }

  @override
  String get siyerSubtitle => 'حياة النبي ﷺ محطةً محطة';

  @override
  String get siyerTitle => 'أطلس السيرة';

  @override
  String get siyerVerse => 'من القرآن';

  @override
  String get siyerVoiceDevice => 'يُقرأ بصوت الجهاز التركي';

  @override
  String get siyerVoiceRecorded => 'سرد صوتي';

  @override
  String get siyerVoiceUnavailable => 'لا يوجد صوت تركي على هذا الجهاز';

  @override
  String get sozAyet => 'آية';

  @override
  String get sozBgColors => 'الألوان';

  @override
  String get sozBgPhotos => 'صور';

  @override
  String get sozBgScenes => 'مناظر';

  @override
  String get sozCardSub => 'شارك الآيات والأحاديث والحكم كبطاقات';

  @override
  String get sozEsma => 'الأسماء';

  @override
  String get sozHadis => 'حديث';

  @override
  String get sozLabelAyet => 'آية كريمة';

  @override
  String get sozLabelEsma => 'الأسماء الحسنى';

  @override
  String get sozLabelHadis => 'حديث شريف';

  @override
  String get sozLabelSoz => 'حكمة';

  @override
  String get sozMealOffline => 'يلزم الاتصال بالإنترنت مرة واحدة لجلب الترجمة.';

  @override
  String get sozPickAdd => 'ضعها على البطاقة';

  @override
  String get sozPickFrom => 'من الآية';

  @override
  String get sozPickSurah => 'السورة';

  @override
  String get sozPickTo => 'إلى الآية';

  @override
  String get sozPickVerse => 'اختر السورة والآية';

  @override
  String get sozPost => 'منشور';

  @override
  String get sozShare => 'شارك البطاقة';

  @override
  String get sozShareFailed => 'تعذّرت مشاركة البطاقة.';

  @override
  String get sozSoz => 'حكمة';

  @override
  String get sozStory => 'قصة';

  @override
  String get sozTitle => 'بطاقات المشاركة';

  @override
  String get telsizAllAgency => 'الوكالة بأكملها';

  @override
  String get telsizBroadcastGroup => 'مجموعة البث';

  @override
  String get telsizCancelRequest => 'إلغاء الطلب';

  @override
  String get telsizCheckInternet => 'تحقق من اتصالك بالإنترنت.';

  @override
  String get telsizConnectFailed => 'تعذّر الاتصال. يرجى المحاولة مرة أخرى.';

  @override
  String get telsizConnecting => 'جارٍ الاتصال…';

  @override
  String get telsizConnectionLost => 'انقطع الاتصال، جارٍ إعادة الاتصال…';

  @override
  String get telsizDuplicateIdentity => 'تم الاتصال بهذا الحساب من جهاز آخر.';

  @override
  String get telsizDuration => 'المدة';

  @override
  String get telsizEnd => 'إنهاء';

  @override
  String get telsizEndBroadcast => 'إنهاء البث';

  @override
  String get telsizEndBroadcastConfirm => 'سينتهي البث المباشر. هل أنت متأكد؟';

  @override
  String get telsizEndBroadcastTitle => 'إنهاء البث';

  @override
  String get telsizEnded => 'انتهى البث';

  @override
  String get telsizGrant => 'سماح';

  @override
  String get telsizGuest => 'ضيف';

  @override
  String get telsizGuide => 'المرشد';

  @override
  String get telsizGuideHint =>
      'يستمر البث حتى لو أطفأت الشاشة. لا تنسَ إنهاء البث؛ ضيوفك يستمعون فقط ولا يمكنهم التحدث.';

  @override
  String get telsizGuideNotLive => 'مرشدك ليس على الهواء الآن';

  @override
  String get telsizGuideNotLiveBody =>
      'عندما يبدأ مرشدك البث سيظهر هنا. يمكنك الاستماع إلى مرشدك مباشرةً من هنا أثناء الجولات وفي الأماكن المزدحمة.';

  @override
  String get telsizGuideVoice => 'صوت المرشد';

  @override
  String get telsizHotspotFailed =>
      'تعذّر تشغيل نقطة الاتصال. يرجى المحاولة مرة أخرى.';

  @override
  String get telsizHotspotHint =>
      'استخدمه عند عدم توفر الإنترنت. يفتح هاتفك شبكة Wi-Fi للاسلكي فقط (دون مشاركة الإنترنت). يمسح الضيوف رمز QR للانضمام.';

  @override
  String get telsizHotspotIncompatible =>
      'تعذّر تشغيل نقطة الاتصال: قد تكون نقطة اتصال الهاتف أو مشاركة Wi-Fi قيد التشغيل. أوقفها وحاول مرة أخرى.';

  @override
  String get telsizHotspotLocationOff => 'شغّل موقع الهاتف لنقطة الاتصال.';

  @override
  String get telsizHotspotManualBody =>
      'شغّل الإعدادات › نقطة الاتصال الشخصية. أدخل اسم الشبكة وكلمة المرور أدناه مرة واحدة؛ يحفظهما التطبيق وينشئ رمز QR للضيوف.';

  @override
  String get telsizHotspotManualHint =>
      'على iPhone لا يمكن للتطبيق فتح نقطة الاتصال (قاعدة Apple). اضغط \"بدء البث\" أثناء تشغيل نقطة الاتصال الشخصية.';

  @override
  String telsizHotspotManualReminder(String ssid) {
    return 'تأكد من تشغيل نقطة الاتصال الشخصية ($ssid).';
  }

  @override
  String get telsizHotspotManualTitle => 'iPhone: نقطة الاتصال الشخصية';

  @override
  String get telsizHotspotNetwork => 'الشبكة';

  @override
  String get telsizHotspotPassword => 'كلمة المرور';

  @override
  String get telsizHotspotPermission =>
      'يلزم إذن \"الأجهزة المجاورة\" (الموقع في الإصدارات الأقدم) لنقطة الاتصال.';

  @override
  String get telsizHotspotScanBody =>
      'عند المسح بكاميرا الهاتف يتصلون بشبكة Wi-Fi. أو يمكنهم إدخال اسم الشبكة وكلمة المرور يدويًا.';

  @override
  String get telsizHotspotScanTitle => 'ليمسح الضيوف هذا الرمز';

  @override
  String get telsizHotspotStart => 'تشغيل نقطة الاتصال';

  @override
  String get telsizHotspotStop => 'إيقاف نقطة الاتصال';

  @override
  String get telsizHotspotStoppedBySystem => 'أوقف الهاتف نقطة الاتصال.';

  @override
  String get telsizHotspotUnsupported =>
      'لا يدعم هذا الجهاز فتح نقطة اتصال من التطبيق. يجب بدء وضع نقطة الاتصال من هاتف المرشد.';

  @override
  String telsizIsTalking(String name) {
    return '$name يتحدث';
  }

  @override
  String get telsizKick => 'إزالة';

  @override
  String get telsizListen => 'استمع';

  @override
  String get telsizListenerHint =>
      'يُنصح باستخدام سماعات الأذن. يمكنك متابعة الاستماع حتى والشاشة مغلقة.';

  @override
  String get telsizListeners => 'المستمعون';

  @override
  String get telsizListening => 'جارٍ الاستماع';

  @override
  String get telsizLiveBadge => 'مباشر';

  @override
  String get telsizLiveNow => 'بث مباشر الآن';

  @override
  String telsizLocalAddress(String ip) {
    return 'عنوان البث: $ip';
  }

  @override
  String get telsizLocalBadQr => 'هذا ليس رمز Wi-Fi للاسلكي.';

  @override
  String get telsizLocalBusyCloud => 'أنهِ البث عبر الإنترنت أولاً.';

  @override
  String get telsizLocalConnectFailed =>
      'تعذّر الاتصال بالمرشد. حاول مرة أخرى.';

  @override
  String get telsizLocalGuestHint =>
      'إن لم يتوفر الإنترنت فامسح رمز QR الذي يعرضه المرشد. إن كنت متصلاً بشبكة Wi-Fi الخاصة بالمرشد فسيُفتح البث تلقائيًا.';

  @override
  String get telsizLocalGuestTitle => 'بث بدون إنترنت';

  @override
  String telsizLocalJoinFailed(String ssid) {
    return 'تعذّر الانضمام إلى شبكة \"$ssid\".';
  }

  @override
  String telsizLocalJoinManualBody(String ssid, String password) {
    return 'اتصل بهذه الشبكة من إعدادات Wi-Fi في الهاتف، ثم عد إلى هذه الشاشة؛ سيُفتح البث تلقائيًا.\n\nالشبكة: $ssid\nكلمة المرور: $password';
  }

  @override
  String get telsizLocalJoinManualTitle => 'اتصل بشبكة Wi-Fi';

  @override
  String get telsizLocalKicked => 'أزالك المرشد من البث.';

  @override
  String get telsizLocalListen => 'ابحث عن المرشد عبر Wi-Fi';

  @override
  String get telsizLocalLost =>
      'انقطع الاتصال بالمرشد. تأكد من وجودك ضمن نطاق Wi-Fi.';

  @override
  String get telsizLocalNoPeers => 'لم ينضم أحد بعد. ليمسح الضيوف رمز QR.';

  @override
  String get telsizLocalNotFound =>
      'لم يُعثر على بث المرشد. تأكد من اتصالك بشبكة Wi-Fi الخاصة بالمرشد ومن تشغيل البث.';

  @override
  String get telsizLocalNotifGuide =>
      'بث نقطة الاتصال قيد التشغيل. يستمع الضيوف عبر Wi-Fi.';

  @override
  String get telsizLocalPeers => 'الضيوف المتصلون';

  @override
  String get telsizLocalScanHint =>
      'ضع رمز QR الخاص بشبكة Wi-Fi على هاتف المرشد داخل الإطار.';

  @override
  String get telsizLocalScanQr => 'امسح رمز QR الخاص بالمرشد';

  @override
  String get telsizLocalSearching => 'جارٍ البحث عن المرشد…';

  @override
  String get telsizLoginRequired => 'يجب تسجيل الدخول لاستخدام اللاسلكي.';

  @override
  String get telsizMicLevel => 'مستوى الميكروفون';

  @override
  String get telsizMicOpenTalk => 'الميكروفون مفتوح، تحدث';

  @override
  String get telsizMicPermanentlyDenied =>
      'إذن الميكروفون مغلق. فعّله من الإعدادات.';

  @override
  String get telsizMicRequired => 'يلزم إذن الميكروفون للبث.';

  @override
  String get telsizModeHotspot => 'نقطة اتصال (بدون إنترنت)';

  @override
  String get telsizModeInternet => 'عبر الإنترنت';

  @override
  String get telsizMute => 'كتم الصوت';

  @override
  String get telsizNoAgency => 'لم يتم العثور على معلومات الوكالة.';

  @override
  String get telsizNoAgencyHint => 'يتوفر اللاسلكي للحسابات المرتبطة بوكالتك.';

  @override
  String get telsizNoInternet =>
      'لا يوجد اتصال بالإنترنت أو يتعذّر الوصول إلى الخادم.';

  @override
  String get telsizNoPermission => 'ليست لديك صلاحية لاستخدام اللاسلكي.';

  @override
  String get telsizNoTalkRequests => 'لا يوجد من يطلب الكلام حاليًا.';

  @override
  String get telsizNotConfiguredBody =>
      'لم يتم إدخال بيانات خادم الصوت المباشر بعد. يرجى التواصل مع الدعم الفني.';

  @override
  String get telsizNotConfiguredError => 'لم يتم إعداد اللاسلكي.';

  @override
  String get telsizNotConfiguredTitle => 'لم يتم إعداد اللاسلكي';

  @override
  String get telsizNotConnected => 'غير متصل';

  @override
  String get telsizNotifBroadcastText =>
      'ضيوفك يستمعون إليك. عد إلى التطبيق للإنهاء.';

  @override
  String get telsizNotifBroadcastTitle => 'اللاسلكي على الهواء – المرشد';

  @override
  String get telsizNotifGuestsListening => 'ضيوفك يستمعون إليك.';

  @override
  String telsizNotifListeningText(String name) {
    return 'بث $name. عد إلى التطبيق للإغلاق.';
  }

  @override
  String get telsizNotifListeningTitle => 'جارٍ الاستماع إلى اللاسلكي';

  @override
  String get telsizNotifMicOff => 'الميكروفون مغلق.';

  @override
  String get telsizOffAir => 'لست على الهواء';

  @override
  String get telsizOnAir => 'أنت على الهواء';

  @override
  String get telsizOnAirMuted => 'على الهواء – الميكروفون مغلق';

  @override
  String get telsizOpenSettings => 'الإعدادات';

  @override
  String get telsizReconnecting => 'جارٍ إعادة الاتصال…';

  @override
  String get telsizReject => 'رفض';

  @override
  String get telsizReleaseTalk => 'إنهاء الكلام';

  @override
  String get telsizRequestTalk => 'طلب الكلام';

  @override
  String get telsizRevoke => 'سحب الكلام';

  @override
  String telsizServerDenied(int code) {
    return 'تعذّر الحصول على إذن من خادم اللاسلكي ($code).';
  }

  @override
  String get telsizSpeakerLabel => 'صاحب الكلمة';

  @override
  String get telsizSpeakerSilent => 'الميكروفون مغلق';

  @override
  String get telsizSpeakerTalking => 'يتحدث';

  @override
  String get telsizStartBroadcast => 'بدء البث';

  @override
  String get telsizStatusError => 'تعذّر جلب معلومات البث.';

  @override
  String get telsizStatusSaveDenied => 'تعذّر حفظ حالة البث: لا توجد صلاحية.';

  @override
  String get telsizStop => 'إيقاف';

  @override
  String get telsizTalkGranted =>
      'منحك المرشد الكلام. الميكروفون مفتوح، يمكنك التحدث.';

  @override
  String get telsizTalkGuideHint =>
      'يطلب الضيوف الإذن عبر \"طلب الكلام\". يُفتح ميكروفون الضيف الذي تسمح له تلقائيًا ويتحدث حتى تضغط \"سحب الكلام\". ضيف واحد فقط في كل مرة.';

  @override
  String get telsizTalkRequestFailed => 'تعذّر إرسال طلب الكلام.';

  @override
  String get telsizTalkRequests => 'طلبات الكلام';

  @override
  String get telsizTalkRevoked => 'انتهى دورك في الكلام.';

  @override
  String get telsizTalkingNow => 'أنت تتحدث…';

  @override
  String get telsizTitle => 'اللاسلكي';

  @override
  String get telsizToAllAgency => 'بث لكامل الوكالة';

  @override
  String get telsizToYourTrip => 'بث لرحلتك';

  @override
  String get telsizTrip => 'رحلة';

  @override
  String get telsizUnmute => 'إلغاء الكتم';

  @override
  String get telsizVolumeKeysHint =>
      'يمكنك أيضًا استخدام أزرار الصوت في هاتفك.';

  @override
  String get telsizWaitingApproval => 'في انتظار موافقة المرشد…';

  @override
  String get telsizWaitingGuide => 'تم الاتصال، في انتظار صوت المرشد…';

  @override
  String get tercumanAutoNote =>
      'تتم الترجمة الآلية على هاتفك (Google ML Kit) ولا يُرسل نصك إلى أي مكان. في الأمور الصحية والدينية والرسمية استخدم العبارات الجاهزة.';

  @override
  String get tercumanCardSubtitle => 'التركية ↔ العربية دون إنترنت';

  @override
  String get tercumanCopied => 'تم نسخ الترجمة';

  @override
  String get tercumanCopy => 'نسخ';

  @override
  String get tercumanDownload => 'تنزيل';

  @override
  String get tercumanDownloadFailed => 'تعذّر تنزيل الحزمة. تحقّق من الاتصال.';

  @override
  String get tercumanFailed =>
      'تعذّرت الترجمة. يمكنك استخدام العبارات الجاهزة.';

  @override
  String get tercumanFullscreen => 'عرض كبير';

  @override
  String get tercumanGenderBadge => 'تتغير بحسب الجنس';

  @override
  String get tercumanGenderFemale => 'أنثى';

  @override
  String get tercumanGenderFreeNote =>
      'تخرج الترجمة الحرة غالبًا بصيغة المذكر لأن التركية لا تميز الجنس. استخدم العبارات الجاهزة أدناه حين تحتاج صيغة المؤنث.';

  @override
  String get tercumanGenderMale => 'ذكر';

  @override
  String get tercumanGenderMe => 'أنا';

  @override
  String get tercumanGenderOther => 'المخاطَب';

  @override
  String get tercumanGenderSub =>
      'تتغير الجملة في العربية بحسب جنس المتكلم والمخاطَب. تُعرض العبارات الجاهزة بصيغة المذكر أو المؤنث بحسب اختيارك.';

  @override
  String get tercumanGenderTitle => 'صيغة التذكير والتأنيث';

  @override
  String get tercumanGoogleCredit => 'تمت الترجمة بواسطة Google (على الجهاز)';

  @override
  String get tercumanHint => 'اكتب النص المراد ترجمته أو تحدّث في الميكروفون';

  @override
  String get tercumanLangAr => 'العربية';

  @override
  String get tercumanLangEn => 'الإنجليزية';

  @override
  String get tercumanLangTr => 'التركية';

  @override
  String get tercumanNoInternet =>
      'نزّل حزمة الترجمة أولًا أو استخدم العبارات الجاهزة.';

  @override
  String get tercumanNoSpeech =>
      'يحتاج التعرف على الكلام بهذه اللغة إلى اتصال بالإنترنت.';

  @override
  String tercumanPackNeeded(String a, String b) {
    return 'نزّل حزمتي $a و$b مرة واحدة للترجمة (~30 ميغابايت لكل لغة)، ثم تعمل دون إنترنت.';
  }

  @override
  String get tercumanPhraseSearch => 'ابحث في العبارات الجاهزة';

  @override
  String get tercumanPhrases => 'عبارات جاهزة';

  @override
  String get tercumanPhrasesDraft =>
      'العبارات الجاهزة بانتظار مراجعة محرر عربي. اضغط لعرضها بخط كبير.';

  @override
  String get tercumanResultHint => 'ستظهر الترجمة هنا';

  @override
  String get tercumanSpeak => 'إملاء صوتي';

  @override
  String get tercumanTitle => 'المترجم دون إنترنت';

  @override
  String get vakitCardChoose => 'اختر الموقع';

  @override
  String get vakitCardEmptyBody =>
      'اختر مدينتك ومنطقتك في تركيا لتظهر المواقيت هنا.';

  @override
  String get vakitCardEmptyTitle => 'مواقيت مدينتك';

  @override
  String get vakitChange => 'تغيير الموقع';

  @override
  String get vakitDate => 'التاريخ';

  @override
  String get vakitDistrictNote =>
      'تجمع رئاسة الشؤون الدينية المناطق المركزية تحت اسم المدينة. إن لم تجد منطقتك فاختر اسم المدينة.';

  @override
  String vakitDistrictsOf(String il) {
    return 'مناطق $il';
  }

  @override
  String get vakitErrAbroad => 'أنت خارج تركيا؛ يمكنك اختيار مدينة من القائمة.';

  @override
  String get vakitErrNoFix => 'تعذر تحديد موقعك. حاول مجددًا في مكان مفتوح.';

  @override
  String get vakitErrNotFound =>
      'تعذرت مطابقة مدينتك، يرجى الاختيار من القائمة.';

  @override
  String get vakitErrPermission => 'لم يتم منح إذن الموقع.';

  @override
  String get vakitErrServiceOff => 'خدمة الموقع متوقفة. شغّلها وحاول مجددًا.';

  @override
  String get vakitFinding => 'جارٍ تحديد الموقع…';

  @override
  String get vakitLoadError => 'تعذر تحميل المواقيت. تحقق من اتصال الإنترنت.';

  @override
  String get vakitRetry => 'تحديث';

  @override
  String vakitSaved(String yer) {
    return 'تم ضبط المواقيت لـ $yer';
  }

  @override
  String get vakitSearchDistrict => 'ابحث عن منطقة';

  @override
  String get vakitSearchProvince => 'ابحث عن مدينة';

  @override
  String get vakitSelectTitle => 'اختر الموقع';

  @override
  String get vakitShortcutSub => 'حسب مدينتك ومنطقتك';

  @override
  String get vakitSource => 'المصدر: رئاسة الشؤون الدينية التركية';

  @override
  String get vakitTitle => 'مواقيت الصلاة';

  @override
  String get vakitUseMyLocation => 'استخدم موقعي';

  @override
  String get vakitUseMyLocationSub => 'يحدد مدينتك ومنطقتك عبر GPS';

  @override
  String get weatherClear => 'صافٍ';

  @override
  String get weatherCloudy => 'غائم';

  @override
  String get weatherColdTip => 'الليالي باردة: خذ معك سترة خفيفة أو شالًا.';

  @override
  String get weatherDrizzle => 'رذاذ';

  @override
  String weatherFeels(String temp) {
    return 'المحسوسة $temp°';
  }

  @override
  String get weatherFog => 'ضبابي';

  @override
  String get weatherForecast => 'توقعات 5 أيام';

  @override
  String get weatherHeatTip =>
      'حرّ شديد: أكثر من شرب الماء، واستخدم المظلة والملابس الفاتحة، وابقَ في الظل وقت الظهيرة.';

  @override
  String weatherHumidity(String value) {
    return 'الرطوبة $value%';
  }

  @override
  String get weatherPartlyCloudy => 'غائم جزئيًا';

  @override
  String get weatherRain => 'ممطر';

  @override
  String get weatherSnow => 'ثلجي';

  @override
  String get weatherSource => 'البيانات: MET Norway';

  @override
  String get weatherThunder => 'عاصفة رعدية';

  @override
  String get weatherTitle => 'الطقس';

  @override
  String get weatherToday => 'اليوم';

  @override
  String get weatherUnavailable => 'تعذّر جلب حالة الطقس الآن.';

  @override
  String weatherUpdated(String time) {
    return 'آخر تحديث $time';
  }

  @override
  String weatherUv(String value) {
    return 'UV $value';
  }

  @override
  String get weatherUvTip =>
      'الأشعة فوق البنفسجية مرتفعة جدًا: استخدم واقي الشمس والمظلة وارتدِ قبعة.';

  @override
  String weatherWind(String value) {
    return 'الرياح $value كم/س';
  }

  @override
  String get yasalAcikRiza => 'نص الموافقة الصريحة';

  @override
  String get yasalGizlilik => 'سياسة الخصوصية';

  @override
  String get yasalKosullar => 'شروط الاستخدام';

  @override
  String get yasalKvkk => 'إشعار حماية البيانات الشخصية';

  @override
  String get yasalOpenError => 'تعذر فتح الصفحة. تحقق من اتصالك بالإنترنت.';

  @override
  String get yasalSubtitle => 'حماية البيانات، الخصوصية، الموافقة، الشروط';

  @override
  String get yasalTitle => 'الخصوصية والنصوص القانونية';
}
