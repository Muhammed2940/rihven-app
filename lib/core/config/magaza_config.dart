/// Mağaza sürümü (App Store / Google Play). Mağaza derleme betikleri `--dart-define=MAGAZA=true`
/// verir (magaza_derle.ps1, codemagic.yaml). Test APK'larında (derle.ps1) kapalıdır.
///
/// Açıkken uygulamanın İÇİNDEKİ yarım özellikler gizlenir (App Store 2.1: işlevsiz düğme /
/// "sonraki sürümde" yer tutucusu kabul edilmez): adımsayar, Kıble AR modu, "acentenizle eşleşin",
/// hazır olmayan diller, seyahat rehberindeki E-SIM kutusu. Bilgi ekranının üstündeki
/// "Çok Yakında" duyuru bölümü (yeni hizmetlerin tanıtımı) iki sürümde de kalır.
const bool kMagazaSurumu = bool.fromEnvironment('MAGAZA');
