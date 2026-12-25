/// Web sitesi kök adresi (yasal metinler, hesap silme). Alan adı (rihven.app) alınınca
/// `--dart-define=SITE_URL=https://rihven.app` ile ya da buradaki varsayılanla değişir.
const String kSiteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://muhammed2940.github.io/rihven');

/// Yasal belge yolları sitedekiyle aynı: `/yasal/BELGE/` (TR), `/en/yasal/BELGE/`, `/ar/yasal/BELGE/`.
enum YasalBelge { kvkk, gizlilik, acikRiza, kosullar }

String yasalUrl(YasalBelge belge, String dilKodu) {
  final slug = switch (belge) {
    YasalBelge.kvkk => 'kvkk',
    YasalBelge.gizlilik => 'gizlilik',
    YasalBelge.acikRiza => 'acik-riza',
    YasalBelge.kosullar => 'kullanim-kosullari',
  };
  final onek = switch (dilKodu) {
    'tr' => '',
    'ar' => '/ar',
    _ => '/en',
  };
  return '$kSiteUrl$onek/yasal/$slug/';
}
