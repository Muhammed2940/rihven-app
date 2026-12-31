import '../../otelim/services/otelim_service.dart';
import '../../paketler/providers/personal_plan_provider.dart';
import '../models/konaklama_model.dart';

/// Bireysel kullanıcının otelleri (Mekke, Medine sırasıyla).
///
/// Öncelik: kullanıcının girdiği otel; yoksa kişisel plandaki otel adı. [planKesin]
/// (onaylı Full paket) ise yöneticinin girdiği otel adı ve tarihler geçerlidir; kullanıcının
/// adres/konum gibi ayrıntıları yalnız aynı otel içinse eklenir.
List<OtelHedefi> bireyselOtelleri(
  KonaklamaBilgisi bilgi, {
  CityPlan mekkePlan = const CityPlan(),
  CityPlan medinePlan = const CityPlan(),
  bool planKesin = false,
}) {
  final list = <OtelHedefi>[];
  for (final (mekke, s, plan) in [(true, bilgi.mekke, mekkePlan), (false, bilgi.medine, medinePlan)]) {
    final kendi = s.ad.trim();
    final planAd = plan.hotel.trim();
    final yonetici = planKesin && planAd.isNotEmpty;
    final ad = yonetici || kendi.isEmpty ? planAd : kendi;
    if (ad.isEmpty) continue;
    final ayni = kendi.isEmpty || kendi.toLowerCase() == ad.toLowerCase();
    final d = ayni ? s : const SehirKonaklama();
    list.add(
      OtelHedefi(
        mekke: mekke,
        ad: ad,
        adres: d.adres.trim(),
        telefon: d.telefon.trim(),
        oda: d.oda.trim(),
        giris: yonetici ? plan.start ?? d.giris : d.giris ?? plan.start,
        cikis: yonetici ? plan.end ?? d.cikis : d.cikis ?? plan.end,
        konum: d.konum,
      ),
    );
  }
  return list;
}
