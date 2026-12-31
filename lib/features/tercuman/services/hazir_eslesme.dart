import '../data/cumle_olusturucu.dart';
import '../data/hazir_cumleler.dart';

/// Yazılan metin hazır cümlelerden / cümle oluşturucudan biriyle tam eşleşiyorsa insan
/// çevirisini döner (büyük-küçük harf, noktalama, boşluk ve Arapça hareke farkı sayılmaz).
String? hazirCeviri(
  String metin,
  String kaynak,
  String hedef, {
  Cinsiyet konusan = Cinsiyet.erkek,
  Cinsiyet muhatap = Cinsiyet.erkek,
}) {
  final aranan = sadelestir(metin, kaynak);
  if (aranan.isEmpty) return null;
  final hepsi = [
    for (final k in kHazirCumleler) ...k.cumleler,
    for (final t in kCumleTablosu.values) ...t.values,
  ];
  for (final c in hepsi) {
    final kaynakBicimleri = switch (kaynak) {
      'tr' => [c.tr],
      'en' => [c.en],
      'ar' => [c.ar, ?c.konusanK?.$1, ?c.muhatapK?.$1, ?c.ikisiK?.$1],
      _ => const <String>[],
    };
    if (!kaynakBicimleri.any((b) => sadelestir(b, kaynak) == aranan)) continue;
    return switch (hedef) {
      'tr' => c.tr,
      'en' => c.en,
      'ar' => c.icin(konusan, muhatap).ar,
      _ => null,
    };
  }
  return null;
}

String sadelestir(String s, String dil) {
  if (dil == 'tr') s = s.replaceAll('İ', 'i').replaceAll('I', 'ı');
  return s
      .toLowerCase()
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '') // Arapça hareke ve uzatma
      .replaceAll(RegExp('[.,!?;:…"«»()\\-–—\'’‘\u061F\u060C\u061B]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
