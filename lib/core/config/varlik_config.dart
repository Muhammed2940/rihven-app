/// Uygulama dışından indirilen varlıkların merkezi adresi.
///
/// Dua kitabı görselleri önce `assets/dualar/<klasör>/` içinden okunur. Pakette olmayan
/// dosyalar için uzak adres derlemede `--dart-define=DUA_GORSEL_URL=https://.../dualar`
/// ile (sonunda `/` olmadan) ya da buradaki varsayılanla verilir; altında
/// `tavaf_dualari/` ve `say_dualari/` klasörleri beklenir. Boşsa uzak indirme kapalıdır.
/// Eski `hactapot.xyz` sunucusu kapandığı ve alan adı park edildiği için yedek adres
/// olarak da bırakılmadı (başkasının eline geçen alandan içerik indirilmemeli).
library;

const String kDuaGorselUrl = String.fromEnvironment('DUA_GORSEL_URL');

/// Uzak indirme açık mı (indirme düğmeleri yalnız o zaman gösterilir).
const bool kDuaIndirmeAcik = kDuaGorselUrl != '';
