import 'package:latlong2/latlong.dart';

/// Yöneticinin yapıştırdığı konumu okur:
/// - "21.4189, 39.8256" (enlem, boylam)
/// - Google Haritalar bağlantısı: `...@21.4189,39.8256,17z`, `...?q=21.41,39.82`, `...!3d21.41!4d39.82`
/// Kısa bağlantı (maps.app.goo.gl) koordinat içermez: null döner.
LatLng? konumAyristir(String metin) {
  final s = Uri.decodeFull(metin.trim());
  if (s.isEmpty) return null;
  const sayi = r'(-?\d{1,3}(?:\.\d+)?)';
  final kaliplar = [
    RegExp('!3d$sayi!4d$sayi'),
    RegExp('@$sayi,\\s*$sayi'),
    RegExp('[?&](?:q|query|ll|destination)=$sayi,\\s*$sayi'),
    RegExp('^$sayi\\s*[,;\\s]\\s*$sayi\$'),
  ];
  for (final k in kaliplar) {
    final m = k.firstMatch(s);
    if (m == null) continue;
    final lat = double.tryParse(m.group(1)!);
    final lng = double.tryParse(m.group(2)!);
    if (lat == null || lng == null || lat.abs() > 90 || lng.abs() > 180) continue;
    return LatLng(lat, lng);
  }
  return null;
}
