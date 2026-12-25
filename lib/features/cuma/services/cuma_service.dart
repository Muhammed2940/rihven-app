import '../data/content_repository.dart';
import '../models/cuma_bilgisi.dart';

/// `content/cuma` okuma/yazma ([ContentRepository]: Firebase ya da API). Okuma: oturum açmış
/// herkes; yazma: süper admin.
class CumaService {
  CumaService._();

  static const _path = 'cuma';

  /// Canlı bilgi. Okunamazsa (girişsiz kullanım, ağ yok) boş bilgi döner.
  static Stream<CumaBilgisi> izle() => ContentRepository.instance
      .watch(_path)
      .map(CumaBilgisi.fromMap)
      .handleError((Object _) {});

  static Future<void> kaydet(CumaSehir sehir, CumaSehirBilgisi bilgi) =>
      ContentRepository.instance.merge(_path, {sehir.name: bilgi.toMap()});
}
