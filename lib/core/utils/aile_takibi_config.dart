/// Aile Takibi web adresi (docs/plan/AILE_TAKIBI_SOZLESME.md).
///
/// Derlemede `WEB_ORIGIN` ile değiştirilebilir (telsiz.env.json / magaza.env.json), sonunda `/`
/// olmadan. Verilmezse test sitesi: GitHub Pages (`umrerehberim-web` deposunun yayını).
/// Alan adı alınınca yalnız burası (ya da env dosyası) ve web deposundaki `site/src/config.ts`
/// (`ALAN`) değişir. Takip sayfası (`/t/`) konumu doğrudan Realtime Database'den okur
/// (`tracking_public/{sha256(token)}`), sunucu gerektirmez.
class AileTakibiConfig {
  AileTakibiConfig._();

  static const _origin = String.fromEnvironment(
    'WEB_ORIGIN',
    defaultValue: 'https://muhammed2940.github.io/umrerehberim',
  );

  static String get webOrigin => _origin.endsWith('/') ? _origin.substring(0, _origin.length - 1) : _origin;

  /// Token `#` sonrasında: sunucu logu ve Referer'a düşmez.
  static String linkFor(String token) => '$webOrigin/t/#$token';
}
