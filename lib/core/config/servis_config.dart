/// Dış servis adresleri ve istemci kimliği tek yerde (hava durumu, çeviri, harita karoları).
///
/// Hepsi ticari kullanıma lisansı uygun ücretsiz kaynaklardır; anahtar gerektirmez.
library;

import 'worker_config.dart';

/// pubspec.yaml `version: x.y.z+BUILD` içindeki x.y.z ile aynı olmalı (testle denetlenir).
const String kUygulamaSurumu = '1.0.0';

/// MET Norway ve OSM politikaları User-Agent'ta iletişim ister. Kişisel e-posta YAZILMAZ.
const String kIletisimUrl = 'https://github.com/Muhammed2940/rihven-app';

const String kUserAgent = 'Rihven/$kUygulamaSurumu $kIletisimUrl';

/// MET Norway (CC BY 4.0, atıf zorunlu). Trafik artınca Worker `/veri` üzerinden okunmalıdır.
const String kMetNorwayUrl = 'https://api.met.no/weatherapi/locationforecast/2.0/complete';

/// Ağ harita karosu şablonu. İleride Haremeyn bölgesi kendi sunucumuzdan verilecek;
/// o zamana dek her yer OSM. `--dart-define=KARO_URL=...` ile değiştirilebilir.
const String kKaroUrl = String.fromEnvironment(
  'KARO_URL',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
);

/// Worker veri ucu (`GET /veri`, sözleşme: hava_durumu_service.dart). Worker yoksa null.
String? get kVeriUrl => WorkerConfig.isConfigured ? '${WorkerConfig.baseUrl}/veri' : null;

/// Worker çeviri ucu (`POST /ceviri`, sözleşme: ceviri_motoru.dart). Kullanıcı metni cihaz
/// dışına çıkacağı için Worker adresinden AYRI ve açıkça verilir; boşken hiçbir metin
/// gönderilmez. Açmadan önce tercüman notu ve gizlilik metni güncellenmelidir.
const String kCeviriUrl = String.fromEnvironment('CEVIRI_URL');
