import 'package:flutter/material.dart';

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
  Niyet.nerede: 'Nerede?',
  Niyet.ihtiyac: 'İhtiyacım var',
  Niyet.istiyorum: 'İstiyorum',
  Niyet.fiyat: 'Ne kadar?',
};

const kNesneler = {
  Nesne.otel: ('Otel', Icons.hotel_rounded),
  Nesne.su: ('Su', Icons.water_drop_rounded),
  Nesne.taksi: ('Taksi', Icons.local_taxi_rounded),
  Nesne.hastane: ('Hastane', Icons.local_hospital_rounded),
  Nesne.eczane: ('Eczane', Icons.local_pharmacy_rounded),
  Nesne.doktor: ('Doktor', Icons.medical_services_rounded),
  Nesne.kadinDoktor: ('Kadın doktor', Icons.woman_rounded),
  Nesne.tuvalet: ('Tuvalet', Icons.wc_rounded),
  Nesne.harem: ('Harem', Icons.mosque_rounded),
};

const Map<Niyet, Map<Nesne, HazirCumle>> kCumleTablosu = {
  Niyet.nerede: {
    Nesne.otel: HazirCumle('Otel nerede?', 'أين الفندق؟', 'eyne\'l-funduk'),
    Nesne.su: HazirCumle('Su nerede?', 'أين الماء؟', 'eyne\'l-mâ\''),
    Nesne.taksi: HazirCumle('Taksi nerede?', 'أين التاكسي؟', 'eyne\'t-tâksî'),
    Nesne.hastane: HazirCumle('Hastane nerede?', 'أين المستشفى؟', 'eyne\'l-müsteşfâ'),
    Nesne.eczane: HazirCumle('Eczane nerede?', 'أين الصيدلية؟', 'eyne\'s-saydaliyye'),
    Nesne.doktor: HazirCumle('Doktor nerede?', 'أين الطبيب؟', 'eyne\'t-tabîb'),
    Nesne.kadinDoktor: HazirCumle('Kadın doktor nerede?', 'أين الطبيبة؟', 'eyne\'t-tabîbe'),
    Nesne.tuvalet: HazirCumle('Tuvalet nerede?', 'أين دورة المياه؟', 'eyne devretü\'l-miyâh'),
    Nesne.harem: HazirCumle('Harem nerede?', 'أين الحرم؟', 'eyne\'l-harem'),
  },
  Niyet.ihtiyac: {
    Nesne.otel: HazirCumle('Otele ihtiyacım var.', 'أحتاج إلى فندق.', 'ahtâcu ilâ funduk'),
    Nesne.su: HazirCumle('Suya ihtiyacım var.', 'أحتاج إلى ماء.', 'ahtâcu ilâ mâ\''),
    Nesne.taksi: HazirCumle('Taksiye ihtiyacım var.', 'أحتاج إلى تاكسي.', 'ahtâcu ilâ tâksî'),
    Nesne.hastane: HazirCumle('Hastaneye gitmem gerekiyor.', 'أحتاج إلى الذهاب إلى المستشفى.', 'ahtâcu ile\'z-zehâbi ile\'l-müsteşfâ'),
    Nesne.eczane: HazirCumle('Eczaneye gitmem gerekiyor.', 'أحتاج إلى الذهاب إلى الصيدلية.', 'ahtâcu ile\'z-zehâbi ile\'s-saydaliyye'),
    Nesne.doktor: HazirCumle('Doktora ihtiyacım var.', 'أحتاج إلى طبيب.', 'ahtâcu ilâ tabîb'),
    Nesne.kadinDoktor: HazirCumle('Kadın doktora ihtiyacım var.', 'أحتاج إلى طبيبة.', 'ahtâcu ilâ tabîbe'),
    Nesne.tuvalet: HazirCumle('Tuvalete gitmem gerekiyor.', 'أحتاج إلى دورة المياه.', 'ahtâcu ilâ devreti\'l-miyâh'),
    Nesne.harem: HazirCumle('Harem\'e gitmem gerekiyor.', 'أحتاج إلى الذهاب إلى الحرم.', 'ahtâcu ile\'z-zehâbi ile\'l-harem'),
  },
  Niyet.istiyorum: {
    Nesne.otel: HazirCumle('Otele gitmek istiyorum.', 'أريد الذهاب إلى الفندق.', 'urîdu\'z-zehâbe ile\'l-funduk'),
    Nesne.su: HazirCumle('Su istiyorum.', 'أريد ماءً.', 'urîdu mâ\'en'),
    Nesne.taksi: HazirCumle('Taksi istiyorum.', 'أريد تاكسي.', 'urîdu tâksî'),
    Nesne.hastane: HazirCumle('Hastaneye gitmek istiyorum.', 'أريد الذهاب إلى المستشفى.', 'urîdu\'z-zehâbe ile\'l-müsteşfâ'),
    Nesne.eczane: HazirCumle('Eczaneye gitmek istiyorum.', 'أريد الذهاب إلى الصيدلية.', 'urîdu\'z-zehâbe ile\'s-saydaliyye'),
    Nesne.doktor: HazirCumle('Doktor istiyorum.', 'أريد طبيبًا.', 'urîdu tabîben'),
    Nesne.kadinDoktor: HazirCumle('Kadın doktor istiyorum.', 'أريد طبيبة.', 'urîdu tabîbeten'),
    Nesne.tuvalet: HazirCumle('Tuvalete gitmek istiyorum.', 'أريد الذهاب إلى دورة المياه.', 'urîdu\'z-zehâbe ilâ devreti\'l-miyâh'),
    Nesne.harem: HazirCumle('Harem\'e gitmek istiyorum.', 'أريد الذهاب إلى الحرم.', 'urîdu\'z-zehâbe ile\'l-harem'),
  },
  Niyet.fiyat: {
    Nesne.otel: HazirCumle('Otelde bir gecelik ücret ne kadar?', 'كم سعر الليلة في الفندق؟', 'kem si\'ru\'l-leyleti fi\'l-funduk'),
    Nesne.su: HazirCumle('Su ne kadar?', 'بكم الماء؟', 'bi-kemi\'l-mâ\''),
    Nesne.taksi: HazirCumle('Taksi ücreti ne kadar?', 'كم أجرة التاكسي؟', 'kem ücretü\'t-tâksî'),
  },
};
