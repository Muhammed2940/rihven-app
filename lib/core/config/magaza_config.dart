import 'package:flutter/foundation.dart';

/// Mağaza sürümü (App Store / Google Play). Mağaza derleme betikleri `--dart-define=MAGAZA=true`
/// verir (magaza_derle.ps1, codemagic.yaml). Test APK'larında (derle.ps1) kapalıdır.
///
/// Açıkken uygulamanın İÇİNDEKİ yarım özellikler gizlenir (App Store 2.1: işlevsiz düğme /
/// "sonraki sürümde" yer tutucusu kabul edilmez): Kıble AR modu, "acentenizle eşleşin",
/// hazır olmayan diller, seyahat rehberindeki E-SIM kutusu, bilgi ekranındaki "Çok Yakında"
/// bölümü ve demo (sahte) konum seçenekleri.
const bool kMagazaSurumu = bool.fromEnvironment('MAGAZA');

/// Ücretli paket satışı (Paketler ekranı, paket kartı, "Paketleri incele" düğmeleri). Mağaza
/// sürümünde ödeme altyapısı (Worker, mağaza ürünleri) sunucuyla birlikte açılana kadar kapalı;
/// açmak için `--dart-define=PAKET_SATISI=true`. Test APK'larında açık. Acente hacıları ve
/// panelden paket tanımlanan kullanıcılar etkilenmez, yalnız satın alma yolu gizlenir.
const bool kPaketSatisi = bool.fromEnvironment('PAKET_SATISI', defaultValue: !kMagazaSurumu);

/// Demo / simülasyon konum seçenekleri (tavaf-say sayacı, ihram): mağaza sürümünde yok.
const bool kDemoKonum = !kMagazaSurumu || kDebugMode;
