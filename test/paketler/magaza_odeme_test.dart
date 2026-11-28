import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/paketler/services/magaza_odeme_service.dart';

/// Uygulamanın satın almaya eklediği hesap işareti, sunucunun (server/telsiz-token-worker
/// src/odeme_kural.js accountHash / accountUuid) hesapladığıyla BİREBİR aynı olmalı;
/// tutmazsa her satın alma "başka hesabın" diye reddedilir. Beklenen değerler sunucudan alındı.
void main() {
  test('Android: sha256(uid) hex sunucuyla aynı', () {
    expect(MagazaOdemeService.hesapIsareti('u1', ios: false),
        'bb82030dbc2bcaba32a90bf2e207a84a856fc5f033b77c480836ab6f77f40f19');
  });
  test('iOS: UUID sunucuyla aynı', () {
    expect(MagazaOdemeService.hesapIsareti('u1', ios: true), 'bb82030d-bc2b-4aba-b2a9-0bf2e207a84a');
    expect(MagazaOdemeService.hesapIsareti('oQqLnTRFToRGQuJlWIgJhol2mNA3', ios: true),
        'e1caa4e4-3981-406b-8ada-49c959d667ca');
  });
  test('ürün kimlikleri sunucudakiyle aynı', () {
    expect(MagazaOdemeService.urunler.values.toSet(), {'umre_paketi_30g', 'aile_paketi_30g'});
  });
}
