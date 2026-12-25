/// Kullanıcının ezan vakitleri için seçtiği il/ilçe (Diyanet kimlikleriyle).
class VakitKonumu {
  const VakitKonumu({
    required this.ilId,
    required this.ilAd,
    required this.ilceId,
    required this.ilceAd,
    this.gpsIle = false,
  });

  final String ilId;
  final String ilAd;
  final String ilceId;
  final String ilceAd;

  /// Konumdan otomatik bulunduysa true.
  final bool gpsIle;

  /// Kartta gösterilen ad: "Kadıköy, İstanbul" değil Diyanet'in vakit bölgesi;
  /// ilçe adı ille aynıysa yalnız il ("İstanbul"), değilse "Başakşehir, İstanbul".
  String get etiket => ilceAd.toLowerCase() == ilAd.toLowerCase() ? ilAd : '$ilceAd, $ilAd';

  factory VakitKonumu.fromJson(Map<String, dynamic> j) => VakitKonumu(
    ilId: '${j['il_id']}',
    ilAd: '${j['il_ad']}',
    ilceId: '${j['ilce_id']}',
    ilceAd: '${j['ilce_ad']}',
    gpsIle: j['gps'] == true,
  );

  Map<String, dynamic> toJson() => {'il_id': ilId, 'il_ad': ilAd, 'ilce_id': ilceId, 'ilce_ad': ilceAd, 'gps': gpsIle};
}
