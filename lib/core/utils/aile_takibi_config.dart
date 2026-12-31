import '../config/site_config.dart';

/// Aile Takibi web adresi (docs/plan/AILE_TAKIBI_SOZLESME.md).
///
/// Derlemede `WEB_ORIGIN` ile değiştirilebilir (telsiz.env.json / magaza.env.json), sonunda `/`
/// olmadan. Verilmezse [kSiteUrl] (`site_config.dart`). Takip sayfası (`/t/`) konumu doğrudan Realtime Database'den okur
/// (`tracking_public/{sha256(token)}`), sunucu gerektirmez.
class AileTakibiConfig {
  AileTakibiConfig._();

  static const _origin = String.fromEnvironment(
    'WEB_ORIGIN',
    defaultValue: kSiteUrl,
  );

  static String get webOrigin => _origin.endsWith('/') ? _origin.substring(0, _origin.length - 1) : _origin;

  /// Token `#` sonrasında: sunucu logu ve Referer'a düşmez.
  static String linkFor(String token) => '$webOrigin/t/#$token';
}
