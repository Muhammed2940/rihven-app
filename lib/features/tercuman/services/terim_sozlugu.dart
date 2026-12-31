/// Dini / umre terimleri: makine çevirisi bunları gündelik anlamıyla çevirmesin diye
/// çeviriden önce yer tutucuyla (⟦T1⟧) değiştirilir, sonra hedef dil karşılığı konur.
library;

/// Her terimde dil başına yazım biçimleri; ilk biçim hedefte kullanılandır.
const List<Map<String, List<String>>> kTerimler = [
  {'tr': ['tavaf'], 'en': ['Tawaf', 'circumambulation'], 'ar': ['الطواف', 'طواف']},
  // "say" Türkçede gündelik sözcük olduğu için yalnız kesmeli biçimler.
  {'tr': ["sa'y", 'sa’y'], 'en': ["Sa'i", "Sa'y", 'Sa’i'], 'ar': ['السعي']},
  {'tr': ['ihram'], 'en': ['Ihram'], 'ar': ['الإحرام', 'إحرام']},
  {'tr': ['mîkat', 'mikat'], 'en': ['Miqat', 'Meeqat'], 'ar': ['الميقات', 'ميقات']},
  {'tr': ['telbiye'], 'en': ['Talbiyah', 'Talbiya'], 'ar': ['التلبية']},
  {'tr': ['umre'], 'en': ['Umrah'], 'ar': ['العمرة', 'عمرة']},
  {'tr': ['Kâbe'], 'en': ['Kaaba', "Ka'bah", 'Kaabah'], 'ar': ['الكعبة']},
  {'tr': ['Mescid-i Haram', 'Mescidi Haram'], 'en': ['Masjid al-Haram', 'the Grand Mosque', 'Grand Mosque'], 'ar': ['المسجد الحرام']},
  {'tr': ['Mescid-i Nebevî', 'Mescid-i Nebevi', 'Mescidi Nebevi'], 'en': ["Masjid an-Nabawi", "the Prophet's Mosque", "Prophet's Mosque"], 'ar': ['المسجد النبوي']},
  {'tr': ['Hacer-i Esved', 'Hacerül Esved', 'Hacerü’l-Esved'], 'en': ['the Black Stone', 'Black Stone', 'Hajar al-Aswad'], 'ar': ['الحجر الأسود']},
  {'tr': ['Makam-ı İbrahim', 'Makamı İbrahim'], 'en': ['Maqam Ibrahim', 'the Station of Abraham', 'Station of Abraham'], 'ar': ['مقام إبراهيم']},
  {'tr': ['zemzem'], 'en': ['Zamzam'], 'ar': ['ماء زمزم', 'زمزم']},
  {'tr': ['Safa'], 'en': ['Safa'], 'ar': ['الصفا']},
  {'tr': ['Merve'], 'en': ['Marwa', 'Marwah'], 'ar': ['المروة']},
  {'tr': ['Arafat'], 'en': ['Arafat', 'Arafah'], 'ar': ['عرفات', 'عرفة']},
  {'tr': ['Müzdelife'], 'en': ['Muzdalifah', 'Muzdalifa'], 'ar': ['مزدلفة']},
  {'tr': ['Mina'], 'en': ['Mina'], 'ar': ['منى']},
  {'tr': ['hutbe'], 'en': ['khutbah', 'sermon', 'khutba'], 'ar': ['الخطبة', 'خطبة']},
  {'tr': ['hutbeler'], 'en': ['khutbahs', 'sermons'], 'ar': ['الخطب']},
  {'tr': ['imam'], 'en': ['Imam'], 'ar': ['الإمام', 'إمام']},
  {'tr': ['müezzin'], 'en': ['muezzin'], 'ar': ['المؤذن', 'مؤذن']},
  {'tr': ['ezan'], 'en': ['Adhan', 'Azan', 'call to prayer'], 'ar': ['الأذان', 'أذان']},
  {'tr': ['kıble'], 'en': ['Qibla', 'Qiblah'], 'ar': ['القبلة']},
  {'tr': ['abdest'], 'en': ['wudu', 'ablution'], 'ar': ['الوضوء', 'وضوء']},
];

/// Yer tutuculu metin ve sırayla yerine konacak hedef dil karşılıkları.
class TerimKorumasi {
  TerimKorumasi._(this.metin, this._karsiliklar);

  final String metin;
  final List<String> _karsiliklar;

  bool get bos => _karsiliklar.isEmpty;

  static final _onbellek = <String, List<(RegExp, int)>>{};

  /// [kaynak] dilindeki terimleri yer tutucuya çevirir (yalnız tam sözcük; Türkçe ek
  /// almış biçimlere dokunulmaz, ek yer tutucunun yanında anlamsız kalırdı).
  factory TerimKorumasi.koru(String metin, String kaynak, String hedef) {
    final desenler = _onbellek[kaynak] ??= _desenler(kaynak);
    final karsiliklar = <String>[];
    var s = metin;
    for (final (desen, i) in desenler) {
      s = s.replaceAllMapped(desen, (m) {
        var k = kTerimler[i][hedef]!.first;
        final ilk = m[0]![0];
        // Büyük harfle başlayan sözcüğün karşılığı da büyük başlar.
        if (ilk != ilk.toLowerCase() && k.isNotEmpty) {
          k = (k[0] == 'i' && hedef == 'tr' ? 'İ' : k[0].toUpperCase()) + k.substring(1);
        }
        karsiliklar.add(k);
        return '⟦T${karsiliklar.length}⟧';
      });
    }
    return TerimKorumasi._(s, karsiliklar);
  }

  /// Çeviride yer tutucuların her biri tam bir kez duruyorsa karşılıklarını koyar;
  /// biri bile bozulmuş, kaybolmuş ya da çoğalmışsa null.
  String? yerineKoy(String ceviri) {
    var s = ceviri;
    for (var i = 0; i < _karsiliklar.length; i++) {
      final d = RegExp('⟦\\s*[TtТ]\\s*${i + 1}\\s*⟧');
      if (d.allMatches(s).length != 1) return null;
      s = s.replaceFirst(d, _karsiliklar[i]);
    }
    return s.contains('⟦') || s.contains('⟧') ? null : s;
  }

  static List<(RegExp, int)> _desenler(String dil) {
    final l = <(String, int)>[
      for (var i = 0; i < kTerimler.length; i++)
        for (final b in kTerimler[i][dil] ?? const <String>[]) (b, i),
    ]..sort((a, b) => b.$1.length.compareTo(a.$1.length)); // uzun terim önce
    return [
      for (final (b, i) in l)
        (RegExp('(?<![\\p{L}\\p{M}\\p{N}])${_harfler(b, dil)}(?![\\p{L}\\p{M}\\p{N}\'’])', unicode: true), i),
    ];
  }

  /// Büyük/küçük harfe duyarsız desen (Türkçe i/İ ve ı/I ayrımıyla).
  static String _harfler(String s, String dil) {
    final b = StringBuffer();
    for (final r in s.runes) {
      final c = String.fromCharCode(r);
      final k = c.toLowerCase();
      if (c == ' ') {
        b.write(r'\s+');
      } else if (dil == 'tr' && (c == 'i' || c == 'İ')) {
        b.write('[iİ]');
      } else if (dil == 'tr' && (c == 'ı' || c == 'I')) {
        b.write('[ıI]');
      } else if (c == 'â' || c == 'Â') {
        b.write('[âÂaA]');
      } else if (c == 'î' || c == 'Î') {
        b.write(dil == 'tr' ? '[îÎiİ]' : '[îÎiI]');
      } else if (k != c.toUpperCase()) {
        b.write('[$k${c.toUpperCase()}]');
      } else {
        b.write(RegExp.escape(c));
      }
    }
    return b.toString();
  }
}
