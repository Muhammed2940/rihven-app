import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/ezan_sesleri.dart';

/// Kullanıcının telefondan eklediği ezan kaydı.
class OzelEzanSesi {
  const OzelEzanSesi({required this.id, required this.ad, required this.yol});

  final String id;
  final String ad;
  final String yol;

  factory OzelEzanSesi.fromJson(Map<String, dynamic> j) =>
      OzelEzanSesi(id: '${j['id']}', ad: '${j['ad']}', yol: '${j['yol']}');

  Map<String, dynamic> toJson() => {'id': id, 'ad': ad, 'yol': yol};
}

/// Ezan seslerinin cihazdaki dosyaları.
///
/// Android'deki alarm servisi (EzanAlarm.kt) sesi dosya yolundan çalar; bu yüzden uygulamayla
/// gelen sesler de ilk kullanımda uygulama klasörüne kopyalanır.
class EzanSesDeposu {
  EzanSesDeposu._();
  static final EzanSesDeposu instance = EzanSesDeposu._();

  static const _kOzel = 'ezan_ozel_sesler';

  /// İndirilmiş (ya da gömülü olup kopyalanmış) ses kimlikleri.
  final hazirlar = ValueNotifier<Set<String>>(const {});

  /// İndirilmekte olan seslerin ilerlemesi (0..1).
  final indirilenler = ValueNotifier<Map<String, double>>(const {});

  final ozeller = ValueNotifier<List<OzelEzanSesi>>(const []);

  bool _yuklendi = false;

  Future<Directory> _klasor() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/ezan');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  Future<File> _dosya(String id) async => File('${(await _klasor()).path}/$id.mp3');

  Future<void> yukle() async {
    if (_yuklendi) return;
    _yuklendi = true;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kOzel);
      if (raw != null) {
        ozeller.value = [
          for (final x in jsonDecode(raw) as List) OzelEzanSesi.fromJson(Map<String, dynamic>.from(x as Map)),
        ].where((o) => File(o.yol).existsSync()).toList();
      }
      final hazir = <String>{};
      for (final s in kEzanSesleri) {
        if (s.gomulu || (await _dosya(s.id)).existsSync()) hazir.add(s.id);
      }
      hazirlar.value = hazir;
    } catch (e) {
      debugPrint('EzanSesDeposu.yukle: $e');
    }
  }

  bool hazirMi(String id) => id.startsWith('ozel_') ? ozelBul(id) != null : hazirlar.value.contains(id);

  OzelEzanSesi? ozelBul(String id) {
    for (final o in ozeller.value) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// Sesin görünen adı (katalog ya da cihazdan eklenen).
  String ad(String id) => ezanSesiBul(id)?.ad ?? ozelBul(id)?.ad ?? (ezanSesiBul(kVarsayilanEzan)!.ad);

  /// Çalınabilir dosya yolu. Ses cihazda yoksa null (indirme gerekir).
  /// Gömülü sesler gerekirse uygulama klasörüne kopyalanır.
  Future<String?> yol(String id) async {
    await yukle();
    final o = ozelBul(id);
    if (o != null) return o.yol;
    final s = ezanSesiBul(id);
    if (s == null) return null;
    final f = await _dosya(id);
    if (f.existsSync() && f.lengthSync() > 0) return f.path;
    if (s.asset != null) {
      try {
        final b = await rootBundle.load(s.asset!);
        await f.writeAsBytes(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes), flush: true);
        return f.path;
      } catch (e) {
        debugPrint('EzanSesDeposu gömülü ses kopyalanamadı: $e');
      }
    }
    return null;
  }

  /// Çalınabilir yol; ses yoksa vakte uygun gömülü sese düşer (alarm hiç sessiz kalmasın).
  Future<String?> yolYaDaVarsayilan(String id, {bool turk = false}) async =>
      await yol(id) ?? await yol(turk ? kVarsayilanTurkEzan : kVarsayilanEzan);

  /// Sesi indirir. Hata olursa fırlatır.
  Future<void> indir(EzanSesi s) async {
    final url = s.url;
    if (url == null) {
      await yol(s.id);
      return;
    }
    if (indirilenler.value.containsKey(s.id)) return;
    indirilenler.value = {...indirilenler.value, s.id: 0};
    final hedef = await _dosya(s.id);
    final gecici = File('${hedef.path}.part');
    final istemci = http.Client();
    try {
      final yanit = await istemci.send(http.Request('GET', Uri.parse(url))).timeout(const Duration(seconds: 20));
      if (yanit.statusCode != 200) throw HttpException('HTTP ${yanit.statusCode}');
      final toplam = yanit.contentLength ?? s.boyutKb * 1024;
      var gelen = 0;
      final yaz = gecici.openWrite();
      try {
        await for (final parca in yanit.stream.timeout(const Duration(seconds: 30))) {
          yaz.add(parca);
          gelen += parca.length;
          indirilenler.value = {...indirilenler.value, s.id: toplam > 0 ? (gelen / toplam).clamp(0, 1).toDouble() : 0};
        }
      } finally {
        await yaz.close();
      }
      if (gelen < 10 * 1024) throw const FormatException('ses dosyası eksik');
      await gecici.rename(hedef.path);
      hazirlar.value = {...hazirlar.value, s.id};
    } finally {
      istemci.close();
      if (gecici.existsSync()) {
        try {
          gecici.deleteSync();
        } catch (_) {}
      }
      indirilenler.value = Map.of(indirilenler.value)..remove(s.id);
    }
  }

  /// İndirilen sesi siler (gömülü sesler silinmez).
  Future<void> sil(String id) async {
    final o = ozelBul(id);
    if (o != null) {
      try {
        File(o.yol).deleteSync();
      } catch (_) {}
      ozeller.value = ozeller.value.where((x) => x.id != id).toList();
      await _ozelKaydet();
      return;
    }
    final s = ezanSesiBul(id);
    if (s == null || s.gomulu) return;
    final f = await _dosya(id);
    if (f.existsSync()) f.deleteSync();
    hazirlar.value = Set.of(hazirlar.value)..remove(id);
  }

  /// Telefondan bir ses dosyası seçtirip ekler. Vazgeçilirse null.
  Future<OzelEzanSesi?> cihazdanEkle() async {
    final secilen = await FilePicker.pickFile(type: FileType.audio);
    if (secilen == null) return null;
    final id = 'ozel_${DateTime.now().millisecondsSinceEpoch}';
    final uzanti = (secilen.extension ?? 'mp3').toLowerCase();
    final hedef = File('${(await _klasor()).path}/$id.$uzanti');
    await hedef.writeAsBytes(await secilen.xFile.readAsBytes(), flush: true);
    var ad = secilen.name;
    final nokta = ad.lastIndexOf('.');
    if (nokta > 0) ad = ad.substring(0, nokta);
    final o = OzelEzanSesi(id: id, ad: ad.replaceAll('_', ' ').trim(), yol: hedef.path);
    ozeller.value = [...ozeller.value, o];
    await _ozelKaydet();
    return o;
  }

  Future<void> _ozelKaydet() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kOzel, jsonEncode([for (final o in ozeller.value) o.toJson()]));
  }
}
