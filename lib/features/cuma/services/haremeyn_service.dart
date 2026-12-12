import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cuma_bilgisi.dart';
import '../models/haremeyn_program.dart';

/// thegatetoharamain.com'dan haftalık imam programını ve son Cuma hutbelerini çeker.
///
/// Site WordPress: HTML yerine REST API (JSON) kullanılır.
/// - Program sayfası (id 3926): içinde Mekke ve Medine için iki tablo
///   (Prayer | Imam Name | Backup Imam).
/// - "Friday Sermon" kategorisi (id 31): her hafta Mekke ve Medine hutbe yazıları.
/// Sonuç SharedPreferences'ta önbelleklenir; ağ yoksa son çekilen gösterilir.
class HaremeynService {
  HaremeynService._();

  static const _base = 'https://thegatetoharamain.com/wp-json/wp/v2';
  static const _sayfaId = 3926;
  static const _hutbeKategori = 31;
  static const _cacheKey = 'cached_haremeyn_program_v2'; // v2: hutbe tam metni (bloklar)
  static const _tazelik = Duration(hours: 3);
  static const _timeout = Duration(seconds: 15);
  static const _headers = {'Accept': 'application/json', 'User-Agent': 'Mozilla/5.0 (Android) KASVIA'};

  /// Kaynak sayfa (kullanıcıya "kaynak" olarak gösterilir).
  static const kaynakUrl =
      'https://thegatetoharamain.com/weekly-schedule-for-the-imams-of-the-two-holy-mosques-in-makkah-and-madina/';

  /// Önbellek tazeyse onu, değilse ağdan yenisini döner. Ağ hatasında eski önbellek; o da yoksa null.
  static Future<HaremeynProgram?> getir({bool zorla = false}) async {
    final onbellek = await _oku();
    if (!zorla && onbellek != null && DateTime.now().difference(onbellek.cekildi) < _tazelik) return onbellek;
    try {
      final yeni = await _cek();
      await _yaz(yeni);
      return yeni;
    } catch (e) {
      debugPrint('HaremeynService: $e');
      return onbellek;
    }
  }

  /// Ağ beklemeden yalnız önbellek (ekran hemen dolsun diye).
  static Future<HaremeynProgram?> onbellek() => _oku();

  static Future<HaremeynProgram> _cek() async {
    final sonuclar = await Future.wait([
      _json('$_base/pages/$_sayfaId?_fields=modified_gmt,content'),
      _json('$_base/posts?categories=$_hutbeKategori&per_page=6&_fields=date,link,title,excerpt,content'),
    ]);
    final sayfa = sonuclar[0] as Map<String, dynamic>;
    final yazilar = sonuclar[1] as List;

    final html = (sayfa['content'] as Map)['rendered'] as String;
    final tablolar = parseTablolar(html);
    final hafta = parseHafta(_metin(html));
    final guncellendi = DateTime.tryParse('${sayfa['modified_gmt']}Z');

    final hutbeler = <CumaHutbesi>[];
    for (final y in yazilar.cast<Map<String, dynamic>>()) {
      final h = parseHutbe(y);
      if (h != null) hutbeler.add(h);
    }
    if (tablolar[CumaSehir.mekke]!.isEmpty && tablolar[CumaSehir.medine]!.isEmpty && hutbeler.isEmpty) {
      throw const FormatException('Haremeyn sayfası beklenen biçimde değil');
    }
    return HaremeynProgram(
      mekke: tablolar[CumaSehir.mekke]!,
      medine: tablolar[CumaSehir.medine]!,
      hutbeler: hutbeler,
      baslangic: hafta?.$1,
      bitis: hafta?.$2,
      guncellendi: guncellendi,
      cekildi: DateTime.now(),
    );
  }

  static Future<Object> _json(String url) async {
    final r = await http.get(Uri.parse(url), headers: _headers).timeout(_timeout);
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}', Uri.parse(url));
    return jsonDecode(utf8.decode(r.bodyBytes)) as Object;
  }

  // ---------------------------------------------------------------- ayrıştırma

  /// Sayfadaki tabloları şehre göre ayırır. Şehir, tablodan önceki başlıktan anlaşılır
  /// ("Masjid al-Haram (Makkah)" / "Al-Masjid an-Nabawi (Madinah)"); bulunamazsa sıra (1. Mekke).
  @visibleForTesting
  static Map<CumaSehir, List<VakitImami>> parseTablolar(String html) {
    final sonuc = {CumaSehir.mekke: <VakitImami>[], CumaSehir.medine: <VakitImami>[]};
    final tabloRx = RegExp(r'<table[\s\S]*?</table>', caseSensitive: false);
    var sira = 0;
    for (final m in tabloRx.allMatches(html)) {
      final once = _metin(html.substring((m.start - 1200).clamp(0, m.start), m.start)).toLowerCase();
      final iMedine = once.lastIndexOf(RegExp(r'nabawi|madinah|medina'));
      final iMekke = once.lastIndexOf(RegExp(r'masjid al-haram|makkah|mecca'));
      final sehir = (iMedine >= 0 || iMekke >= 0)
          ? (iMedine > iMekke ? CumaSehir.medine : CumaSehir.mekke)
          : (sira == 0 ? CumaSehir.mekke : CumaSehir.medine);
      sira++;
      final satirlar = <VakitImami>[];
      for (final tr in RegExp(r'<tr[\s\S]*?</tr>', caseSensitive: false).allMatches(m.group(0)!)) {
        final hucreler = [
          for (final c in RegExp(r'<t[dh][^>]*>([\s\S]*?)</t[dh]>', caseSensitive: false).allMatches(tr.group(0)!))
            _metin(c.group(1)!),
        ];
        if (hucreler.length < 2) continue;
        final v = _vakit(hucreler[0]);
        if (v == null || hucreler[1].isEmpty) continue; // başlık satırı vb.
        satirlar.add(VakitImami(vakit: v, imam: hucreler[1], yedek: hucreler.length > 2 ? hucreler[2] : ''));
      }
      if (satirlar.isNotEmpty && sonuc[sehir]!.isEmpty) sonuc[sehir] = satirlar;
    }
    return sonuc;
  }

  static Vakit? _vakit(String s) {
    final k = s.toLowerCase().trim();
    if (k.startsWith('fa')) return Vakit.sabah;
    if (k.startsWith('zu') || k.startsWith('dh') || k.startsWith('zh')) return Vakit.ogle;
    if (k.startsWith('as')) return Vakit.ikindi;
    if (k.startsWith('ma')) return Vakit.aksam;
    if (k.startsWith('is') || k.startsWith('es')) return Vakit.yatsi;
    return null;
  }

  /// "from Sunday, 6 December 2026, to Saturday, 12 December 2026" → (6 Ara, 12 Ara).
  @visibleForTesting
  static (DateTime, DateTime)? parseHafta(String metin) {
    final m = RegExp(r'from \w+day,? (\d{1,2} [A-Za-z]+ \d{4}),? to \w+day,? (\d{1,2} [A-Za-z]+ \d{4})').firstMatch(metin);
    if (m == null) return null;
    try {
      final f = DateFormat('d MMMM yyyy', 'en_US');
      return (f.parseLoose(m.group(1)!), f.parseLoose(m.group(2)!));
    } catch (_) {
      return null;
    }
  }

  static final _hatipRx = RegExp(
      // Unvanlar (Dr, Prof) isim kelimesi sayılmaz: kesik özetteki "Sheikh Dr…" eşleşmez, içeriğe bakılır.
      r"Sheikh(?:\s+(?:Prof\.|Dr\.))*((?:\s+(?!(?:Dr|Prof)\b)(?:[Aa]l-|bin\s|ibn\s)?[A-Z][A-Za-z'’\-]+){1,5})");

  /// Tek hutbe yazısı. Şehir başlıktan (Nabawi/Prophet → Medine, Haram → Mekke).
  @visibleForTesting
  static CumaHutbesi? parseHutbe(Map<String, dynamic> y) {
    final baslik = _metin((y['title'] as Map?)?['rendered'] as String? ?? '');
    final CumaSehir sehir;
    if (RegExp(r'nabawi|prophet', caseSensitive: false).hasMatch(baslik)) {
      sehir = CumaSehir.medine;
    } else if (RegExp(r'haram|makkah|mecca', caseSensitive: false).hasMatch(baslik)) {
      sehir = CumaSehir.mekke;
    } else {
      return null;
    }
    final tarih = DateTime.tryParse(y['date'] as String? ?? '');
    if (tarih == null) return null;
    final ozet = _metin((y['excerpt'] as Map?)?['rendered'] as String? ?? '')
        .replaceAll(RegExp(r'\s*(Read the full summary[\s\S]*|Continue\s*)$'), '')
        .trim();
    final icerik = _metin((y['content'] as Map?)?['rendered'] as String? ?? '');
    String hatip = '';
    for (final kaynak in [ozet, icerik, baslik]) {
      final m = _hatipRx.allMatches(kaynak).where((m) => m.group(1)!.trim().isNotEmpty).firstOrNull;
      if (m != null) {
        hatip = m.group(0)!.replaceAll(RegExp(r'\s+'), ' ').trim();
        break;
      }
    }
    return CumaHutbesi(
      sehir: sehir,
      tarih: DateTime(tarih.year, tarih.month, tarih.day),
      baslik: baslik,
      ozet: ozet,
      link: y['link'] as String? ?? '',
      hatip: hatip,
      bloklar: parseBloklar((y['content'] as Map?)?['rendered'] as String? ?? ''),
    );
  }

  /// Yazının içeriğini okunacak bloklara ayırır. Sitenin "Sık sorulan sorular",
  /// "Ziyaretinizi planlayın" (tanıtım) bölümleri ve "Also read" bağlantıları atılır.
  @visibleForTesting
  static List<HutbeBlok> parseBloklar(String html) {
    final sonuc = <HutbeBlok>[];
    final rx = RegExp(r'<(h[2-4]|p|li|blockquote)[^>]*>([\s\S]*?)</\1>', caseSensitive: false);
    for (final m in rx.allMatches(html)) {
      final etiket = m.group(1)!.toLowerCase();
      final metin = _metin(m.group(2)!);
      if (metin.isEmpty) continue;
      final kucuk = metin.toLowerCase();
      if (etiket.startsWith('h') &&
          (kucuk.startsWith('frequently asked') || kucuk.startsWith('planning your visit') || kucuk.startsWith('related'))) {
        break;
      }
      if (kucuk.startsWith('also read') || kucuk.startsWith('read the full') || kucuk.startsWith('share this')) continue;
      sonuc.add(HutbeBlok(etiket.startsWith('h') ? 'h' : (etiket == 'li' ? 'li' : 'p'), metin));
    }
    return sonuc;
  }

  /// HTML → düz metin (etiketler, varlıklar, fazla boşluk).
  static String _metin(String html) {
    var s = html
        .replaceAll(RegExp(r'<(script|style)[\s\S]*?</\1>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');
    s = s.replaceAllMapped(RegExp(r'&#(x?[0-9a-fA-F]+);'), (m) {
      final g = m.group(1)!;
      final code = g.startsWith('x') ? int.tryParse(g.substring(1), radix: 16) : int.tryParse(g);
      return code == null ? m.group(0)! : String.fromCharCode(code);
    });
    const varliklar = {'&amp;': '&', '&nbsp;': ' ', '&quot;': '"', '&apos;': "'", '&lt;': '<', '&gt;': '>', '&hellip;': '…'};
    varliklar.forEach((k, v) => s = s.replaceAll(k, v));
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  // ---------------------------------------------------------------- önbellek

  static Future<HaremeynProgram?> _oku() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_cacheKey);
      if (s == null) return null;
      return HaremeynProgram.fromJson((jsonDecode(s) as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  static Future<void> _yaz(HaremeynProgram prog) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_cacheKey, jsonEncode(prog.toJson()));
    } catch (_) {}
  }
}
