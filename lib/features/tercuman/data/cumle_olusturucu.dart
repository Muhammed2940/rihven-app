import 'package:flutter/material.dart';

import '../../info_screen/data/l10n_text.dart';
import 'hazir_cumleler.dart';

/// Cümle oluşturucu (şartname §6): serbest üretim değil, doğrulanmış niyet × nesne tablosu.
/// Her geçerli kombinasyonun Türkçe ve Arapça (MSA) metni elle yazılmıştır; tabloda olmayan
/// kombinasyon seçilemez (anlamsız cümle sunulmaz).
///
/// Niyet kalıpları ("أين", "أحتاج", "أريد", "كم") konuşanın cinsiyetiyle değişmez; kadın
/// kullanıcılar için "Kadın doktor" (طبيبة) nesnesi ayrıca vardır.
enum Niyet { nerede, ihtiyac, istiyorum, fiyat }

enum Nesne { otel, su, taksi, hastane, eczane, doktor, kadinDoktor, tuvalet, harem }

const kNiyetAdlari = {
  Niyet.nerede: L10nText(tr: 'Nerede?', en: 'Where?', ar: 'أين؟'),
  Niyet.ihtiyac: L10nText(tr: 'İhtiyacım var', en: 'I need', ar: 'أحتاج'),
  Niyet.istiyorum: L10nText(tr: 'İstiyorum', en: 'I want', ar: 'أريد'),
  Niyet.fiyat: L10nText(tr: 'Ne kadar?', en: 'How much?', ar: 'بكم؟'),
};

const kNesneler = {
  Nesne.otel: (L10nText(tr: 'Otel', en: 'Hotel', ar: 'فندق'), Icons.hotel_rounded),
  Nesne.su: (L10nText(tr: 'Su', en: 'Water', ar: 'ماء'), Icons.water_drop_rounded),
  Nesne.taksi: (L10nText(tr: 'Taksi', en: 'Taxi', ar: 'تاكسي'), Icons.local_taxi_rounded),
  Nesne.hastane: (L10nText(tr: 'Hastane', en: 'Hospital', ar: 'مستشفى'), Icons.local_hospital_rounded),
  Nesne.eczane: (L10nText(tr: 'Eczane', en: 'Pharmacy', ar: 'صيدلية'), Icons.local_pharmacy_rounded),
  Nesne.doktor: (L10nText(tr: 'Doktor', en: 'Doctor', ar: 'طبيب'), Icons.medical_services_rounded),
  Nesne.kadinDoktor: (L10nText(tr: 'Kadın doktor', en: 'Female doctor', ar: 'طبيبة'), Icons.woman_rounded),
  Nesne.tuvalet: (L10nText(tr: 'Tuvalet', en: 'Toilet', ar: 'دورة المياه'), Icons.wc_rounded),
  Nesne.harem: (L10nText(tr: 'Harem', en: 'Haram', ar: 'الحرم'), Icons.mosque_rounded),
};

const Map<Niyet, Map<Nesne, HazirCumle>> kCumleTablosu = {
  Niyet.nerede: {
    Nesne.otel: HazirCumle('Otel nerede?', en: 'Where is the hotel?', 'أين الفندق؟', 'eyne\'l-funduk'),
    Nesne.su: HazirCumle('Su nerede?', en: 'Where is the water?', 'أين الماء؟', 'eyne\'l-mâ\''),
    Nesne.taksi: HazirCumle('Taksi nerede?', en: 'Where is the taxi?', 'أين التاكسي؟', 'eyne\'t-tâksî'),
    Nesne.hastane: HazirCumle('Hastane nerede?', en: 'Where is the hospital?', 'أين المستشفى؟', 'eyne\'l-müsteşfâ'),
    Nesne.eczane: HazirCumle('Eczane nerede?', en: 'Where is the pharmacy?', 'أين الصيدلية؟', 'eyne\'s-saydaliyye'),
    Nesne.doktor: HazirCumle('Doktor nerede?', en: 'Where is the doctor?', 'أين الطبيب؟', 'eyne\'t-tabîb'),
    Nesne.kadinDoktor: HazirCumle('Kadın doktor nerede?', en: 'Where is the female doctor?', 'أين الطبيبة؟', 'eyne\'t-tabîbe'),
    Nesne.tuvalet: HazirCumle('Tuvalet nerede?', en: 'Where is the toilet?', 'أين دورة المياه؟', 'eyne devretü\'l-miyâh'),
    Nesne.harem: HazirCumle('Harem nerede?', en: 'Where is the Haram?', 'أين الحرم؟', 'eyne\'l-harem'),
  },
  Niyet.ihtiyac: {
    Nesne.otel: HazirCumle('Otele ihtiyacım var.', en: 'I need a hotel.', 'أحتاج إلى فندق.', 'ahtâcu ilâ funduk'),
    Nesne.su: HazirCumle('Suya ihtiyacım var.', en: 'I need water.', 'أحتاج إلى ماء.', 'ahtâcu ilâ mâ\''),
    Nesne.taksi: HazirCumle('Taksiye ihtiyacım var.', en: 'I need a taxi.', 'أحتاج إلى تاكسي.', 'ahtâcu ilâ tâksî'),
    Nesne.hastane: HazirCumle('Hastaneye gitmem gerekiyor.', en: 'I need to go to the hospital.', 'أحتاج إلى الذهاب إلى المستشفى.', 'ahtâcu ile\'z-zehâbi ile\'l-müsteşfâ'),
    Nesne.eczane: HazirCumle('Eczaneye gitmem gerekiyor.', en: 'I need to go to the pharmacy.', 'أحتاج إلى الذهاب إلى الصيدلية.', 'ahtâcu ile\'z-zehâbi ile\'s-saydaliyye'),
    Nesne.doktor: HazirCumle('Doktora ihtiyacım var.', en: 'I need a doctor.', 'أحتاج إلى طبيب.', 'ahtâcu ilâ tabîb'),
    Nesne.kadinDoktor: HazirCumle('Kadın doktora ihtiyacım var.', en: 'I need a female doctor.', 'أحتاج إلى طبيبة.', 'ahtâcu ilâ tabîbe'),
    Nesne.tuvalet: HazirCumle('Tuvalete gitmem gerekiyor.', en: 'I need to go to the toilet.', 'أحتاج إلى دورة المياه.', 'ahtâcu ilâ devreti\'l-miyâh'),
    Nesne.harem: HazirCumle('Harem\'e gitmem gerekiyor.', en: 'I need to go to the Haram.', 'أحتاج إلى الذهاب إلى الحرم.', 'ahtâcu ile\'z-zehâbi ile\'l-harem'),
  },
  Niyet.istiyorum: {
    Nesne.otel: HazirCumle('Otele gitmek istiyorum.', en: 'I want to go to the hotel.', 'أريد الذهاب إلى الفندق.', 'urîdu\'z-zehâbe ile\'l-funduk'),
    Nesne.su: HazirCumle('Su istiyorum.', en: 'I would like some water.', 'أريد ماءً.', 'urîdu mâ\'en'),
    Nesne.taksi: HazirCumle('Taksi istiyorum.', en: 'I would like a taxi.', 'أريد تاكسي.', 'urîdu tâksî'),
    Nesne.hastane: HazirCumle('Hastaneye gitmek istiyorum.', en: 'I want to go to the hospital.', 'أريد الذهاب إلى المستشفى.', 'urîdu\'z-zehâbe ile\'l-müsteşfâ'),
    Nesne.eczane: HazirCumle('Eczaneye gitmek istiyorum.', en: 'I want to go to the pharmacy.', 'أريد الذهاب إلى الصيدلية.', 'urîdu\'z-zehâbe ile\'s-saydaliyye'),
    Nesne.doktor: HazirCumle('Doktor istiyorum.', en: 'I would like a doctor.', 'أريد طبيبًا.', 'urîdu tabîben'),
    Nesne.kadinDoktor: HazirCumle('Kadın doktor istiyorum.', en: 'I would like a female doctor.', 'أريد طبيبة.', 'urîdu tabîbeten'),
    Nesne.tuvalet: HazirCumle('Tuvalete gitmek istiyorum.', en: 'I want to go to the toilet.', 'أريد الذهاب إلى دورة المياه.', 'urîdu\'z-zehâbe ilâ devreti\'l-miyâh'),
    Nesne.harem: HazirCumle('Harem\'e gitmek istiyorum.', en: 'I want to go to the Haram.', 'أريد الذهاب إلى الحرم.', 'urîdu\'z-zehâbe ile\'l-harem'),
  },
  Niyet.fiyat: {
    Nesne.otel: HazirCumle('Otelde bir gecelik ücret ne kadar?', en: 'How much is one night at the hotel?', 'كم سعر الليلة في الفندق؟', 'kem si\'ru\'l-leyleti fi\'l-funduk'),
    Nesne.su: HazirCumle('Su ne kadar?', en: 'How much is the water?', 'بكم الماء؟', 'bi-kemi\'l-mâ\''),
    Nesne.taksi: HazirCumle('Taksi ücreti ne kadar?', en: 'How much is the taxi fare?', 'كم أجرة التاكسي؟', 'kem ücretü\'t-tâksî'),
  },
};
