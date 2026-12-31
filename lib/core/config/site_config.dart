/// Alan adı ve ondan türeyen adresler. Kurulum: docs/ALAN_ADI_KURULUM.md
library;

const String kAlanAdi = String.fromEnvironment('ALAN_ADI', defaultValue: 'rihven.com');
const String kAlanKoken = 'https://$kAlanAdi';

/// Alan adının e-posta yönlendirmesi kurulup denenince `--dart-define=ALAN_EPOSTA=true`
/// (ya da varsayılan true). O zamana dek çalışan adres gösterilir.
const bool kAlanEpostaHazir = bool.fromEnvironment('ALAN_EPOSTA');
const String kDestekEposta = kAlanEpostaHazir ? 'support@$kAlanAdi' : 'hekzapotsoftwaree@gmail.com';
const String kBilgiEposta = kAlanEpostaHazir ? 'info@$kAlanAdi' : '';

/// Web sitesi kök adresi (yasal metinler, hesap silme, takip bağlantısı, harita manifesti).
/// Kanonik adres `www`'lidir; `rihven.com` ve `rıhven.com` oraya yönlenir.
/// Farklı bir adresle denemek için `--dart-define=SITE_URL=...` (sonunda `/` olmadan).
const String kSiteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://www.rihven.com');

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
