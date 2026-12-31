import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../info_screen/widgets/gezi_widgets.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../konaklama/providers/konaklama_provider.dart';
import '../../konaklama/utils/konaklama_oteller.dart';
import '../../paketler/providers/personal_plan_provider.dart';

/// "Otelime götür" için kullanıcının bir oteli.
class OtelHedefi {
  const OtelHedefi({
    required this.mekke,
    required this.ad,
    this.adres = '',
    this.telefon = '',
    this.oda = '',
    this.giris,
    this.cikis,
    this.konum,
  });

  /// true: Mekke, false: Medine.
  final bool mekke;
  final String ad;
  final String adres;
  final String telefon;
  final String oda;
  final DateTime? giris;
  final DateTime? cikis;
  final LatLng? konum;

  /// Bugün bu otelde mi kalınıyor? (giriş–çıkış aralığı)
  bool get suAn {
    if (giris == null || cikis == null) return false;
    final n = DateTime.now();
    final bugun = DateTime(n.year, n.month, n.day);
    return !bugun.isBefore(DateTime(giris!.year, giris!.month, giris!.day)) &&
        !bugun.isAfter(DateTime(cikis!.year, cikis!.month, cikis!.day));
  }

  /// Konum yoksa haritada aranacak metin.
  String get aramaMetni => [ad, adres, mekke ? 'Makkah' : 'Madinah', 'Saudi Arabia'].where((s) => s.trim().isNotEmpty).join(', ');
}

/// Kullanıcının otelleri: acente misafiri için atanmış otel/oda; bireysel için kendi girdiği
/// konaklama (yoksa paketteki otel adı).
List<OtelHedefi> otellerim(BuildContext context) {
  final app = context.read<AppStateProvider>();
  final user = app.currentUser;
  if (user == null) return const [];
  final list = <OtelHedefi>[];
  if (user.isBireysel) {
    final p = context.read<PersonalPlanProvider>();
    return bireyselOtelleri(
      context.read<KonaklamaProvider>().bilgi,
      mekkePlan: p.mekke,
      medinePlan: p.medine,
      planKesin: p.isApprovedFull,
    );
  }
  for (final (mekke, h, oda, trip) in [
    (true, app.mekkeHotel, app.mekkeOda, app.mekkeTrip),
    (false, app.medineHotel, app.medineOda, app.medineTrip),
  ]) {
    if (h == null || h.name.trim().isEmpty) continue;
    list.add(OtelHedefi(
      mekke: mekke,
      ad: h.name.trim(),
      adres: h.address?.trim() ?? '',
      telefon: h.phone?.trim() ?? '',
      oda: oda?.roomNumber.trim() ?? '',
      giris: trip?.startDate,
      cikis: trip?.endDate,
      konum: (h.latitude != null && h.longitude != null) ? LatLng(h.latitude!, h.longitude!) : null,
    ));
  }
  return list;
}

/// Şu an kalınan otel: tarih aralığına göre; yoksa konuma en yakın; o da yoksa ilki.
Future<OtelHedefi?> aktifOtel(List<OtelHedefi> oteller) async {
  if (oteller.isEmpty) return null;
  for (final o in oteller) {
    if (o.suAn) return o;
  }
  if (oteller.length == 1) return oteller.first;
  final k = await GeziKonum.al();
  if (k != null) {
    const haram = LatLng(21.422517, 39.826182);
    const nebevi = LatLng(24.467224, 39.611146);
    final mekkeYakin = distanceMeters(k, haram) < distanceMeters(k, nebevi);
    return oteller.firstWhere((o) => o.mekke == mekkeYakin, orElse: () => oteller.first);
  }
  return oteller.first;
}

/// Google Haritalar'da otele yol tarifi.
Future<void> oteleYolTarifi(BuildContext context, OtelHedefi o) async {
  final k = o.konum;
  if (k != null) return openDirections(context, k.latitude, k.longitude);
  final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(o.aramaMetni)}');
  await _ac(context, uri);
}

/// Haritada adıyla bilinen bir yere yol tarifi (koordinat uydurmamak için ad ile aranır).
Future<void> adaYolTarifi(BuildContext context, String sorgu) =>
    _ac(context, Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(sorgu)}'));

/// "En yakın hastane" gibi aramalar: Google Haritalar kullanıcının çevresinde arar.
/// Android'de `geo:` (uygulama doğrudan açılır), diğerlerinde web bağlantısı.
Future<void> yakindaAra(BuildContext context, String sorgu) async {
  final k = await GeziKonum.al();
  if (!context.mounted) return;
  final q = Uri.encodeComponent(sorgu);
  if (defaultTargetPlatform == TargetPlatform.android) {
    final geo = Uri.parse(k == null ? 'geo:0,0?q=$q' : 'geo:${k.latitude},${k.longitude}?q=$q');
    try {
      if (await launchUrl(geo, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
  }
  if (!context.mounted) return;
  final web = k == null
      ? Uri.parse('https://www.google.com/maps/search/?api=1&query=$q')
      : Uri.parse('https://www.google.com/maps/search/$q/@${k.latitude},${k.longitude},15z');
  await _ac(context, web);
}

Future<void> telefonAc(BuildContext context, String numara) =>
    _ac(context, Uri(scheme: 'tel', path: numara.replaceAll(RegExp(r'[\s()-]'), '')));

Future<void> _ac(BuildContext context, Uri uri) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.infoMapOpenFailed)));
  }
}
