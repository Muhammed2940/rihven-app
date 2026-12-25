import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/locale_provider.dart';
import '../../home/models/prayer_time_model.dart';
import '../../info_screen/data/gezi_gorselleri.dart';
import '../../vakitler/services/diyanet_vakit_service.dart';
import '../data/vakit_ayetleri.dart';
import '../models/vakit_ayeti.dart';
import 'duvar_cizici.dart';

/// Vakit ayetleri: her namaz vaktinde ana ekran / kilit ekranı duvar kâğıdına o vakte uygun
/// bir ayet ve görsel yerleştirir.
///
/// Çalışma şekli: Uygulama açıkken önümüzdeki [_ufuk] için her vaktin görseli çizilip
/// uygulama klasörüne PNG olarak kaydedilir ve liste Android tarafına (AyetDuvar.kt) verilir.
/// Android, AlarmManager ile her vakitte sıradaki dosyayı duvar kâğıdı yapar; uygulamanın
/// açık olması gerekmez. Liste azalınca kullanıcıya "uygulamayı bir kez aç" bildirimi gider.
/// iOS'ta uygulamalar duvar kâğıdını değiştiremez; özellik yalnız Android'de etkin.
class AyetDuvarService {
  AyetDuvarService._();
  static final AyetDuvarService instance = AyetDuvarService._();

  static const _kanal = MethodChannel('rihven/ayet_duvar');
  static const _kAyar = 'ayet_duvar_ayar';
  static const _ufuk = Duration(hours: 52);

  /// Arka plan için kullanılan Harem/siyer fotoğrafları (Gezilecek Yerler'de gömülü olanlar).
  static const _fotoIdleri = [
    'mescid_i_haram',
    'mescid_i_nebevi',
    'kuba',
    'kibleteyn',
    'hira',
    'arafat',
    'mina',
    'mescid_i_nemire',
    'mescid_i_cuma',
    'ebu_kubeys',
  ];

  static bool get destekli => !kIsWeb && Platform.isAndroid;

  final ayar = ValueNotifier<AyetDuvarAyar>(const AyetDuvarAyar());

  /// Plan hazırlanırken true (ekranda ilerleme göstergesi).
  final hazirlaniyor = ValueNotifier<bool>(false);

  /// Son hazırlanan plan (ekrandaki "sıradaki vakitler" listesi).
  final plan = ValueNotifier<List<DuvarSlotu>>(const []);

  bool _yuklendi = false;
  Future<void>? _tazeleIs;

  Future<void> yukle() async {
    if (_yuklendi) return;
    _yuklendi = true;
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kAyar);
    if (raw != null) {
      try {
        ayar.value = AyetDuvarAyar.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
  }

  /// Uygulama açılışında çağrılır: açıksa planı tazeler.
  Future<void> baslat() async {
    if (!destekli) return;
    await yukle();
    if (ayar.value.acik) await tazele();
  }

  Future<void> ayarla(AyetDuvarAyar yeni) async {
    final eski = ayar.value;
    ayar.value = yeni;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAyar, jsonEncode(yeni.toJson()));
    if (!destekli) return;
    if (!yeni.acik) {
      await _kanal.invokeMethod('iptal');
      plan.value = const [];
      await _klasoruTemizle(const {});
      return;
    }
    final icerikDegisti = eski.gorsel != yeni.gorsel || !eski.acik;
    await tazele(yenidenCiz: icerikDegisti);
  }

  // ───────── Plan ─────────

  /// Seçili Türkiye konumunun vakitlerinden [baslangic]..[baslangic]+[_ufuk] arası slotlar.
  /// İçinde bulunulan vakit (son geçmiş slot) da listenin başında yer alır.
  Future<List<DuvarSlotu>> slotlar({DateTime? baslangic}) async {
    final konum = DiyanetVakitService.instance.secili.value;
    if (konum == null) return const [];
    final gunler = await DiyanetVakitService.instance.vakitler(konum.ilceId);
    final simdi = baslangic ?? DateTime.now();
    final tum = <DuvarSlotu>[];
    for (var g = -1; g <= 3; g++) {
      final gun = DateTime(simdi.year, simdi.month, simdi.day + g);
      final v = DiyanetVakitService.gunFor(gunler, gun);
      if (v == null) continue;
      for (final vakit in AyetVakti.values) {
        final t = _zaman(gun, _saat(v, vakit));
        if (t == null) continue;
        tum.add(_slot(t, vakit));
      }
    }
    tum.sort((a, b) => a.zaman.compareTo(b.zaman));
    final gecmis = tum.where((x) => !x.zaman.isAfter(simdi)).toList();
    final gelecek = tum.where((x) => x.zaman.isAfter(simdi) && x.zaman.isBefore(simdi.add(_ufuk))).toList();
    return [if (gecmis.isNotEmpty) gecmis.last, ...gelecek];
  }

  static String _saat(PrayerTimeModel v, AyetVakti vakit) => switch (vakit) {
    AyetVakti.imsak => v.imsak,
    AyetVakti.ogle => v.ogle,
    AyetVakti.ikindi => v.ikindi,
    AyetVakti.aksam => v.aksam,
    AyetVakti.yatsi => v.yatsi,
  };

  static DateTime? _zaman(DateTime gun, String hhmm) {
    final p = hhmm.trim().split(':');
    if (p.length < 2) return null;
    final sa = int.tryParse(p[0]), dk = int.tryParse(p[1]);
    if (sa == null || dk == null) return null;
    return DateTime(gun.year, gun.month, gun.day, sa, dk);
  }

  /// Ayet ve fotoğraf seçimi tarih + vakte göre sabittir (aynı slot her seferinde aynı içerik).
  DuvarSlotu _slot(DateTime t, AyetVakti vakit) {
    final liste = kVakitAyetleri[vakit]!;
    final gunNo = DateTime.utc(t.year, t.month, t.day).difference(DateTime.utc(2026)).inDays;
    final ayet = liste[(gunNo * 7 + vakit.index * 3) % liste.length];
    final fotolar = _fotoIdleri.map(geziGorselAsset).whereType<String>().toList();
    final fotoSec = switch (ayar.value.gorsel) {
      DuvarGorsel.gokyuzu => false,
      DuvarGorsel.harem => true,
      DuvarGorsel.karisik => (gunNo + vakit.index).isOdd,
    };
    final foto = fotoSec && fotolar.isNotEmpty ? fotolar[(gunNo * 5 + vakit.index) % fotolar.length] : null;
    return DuvarSlotu(zaman: t, vakit: vakit, ayet: ayet, fotograf: foto);
  }

  static String vakitEtiketi(AyetVakti v) => switch (v) {
    AyetVakti.imsak => l10n.ayetDuvarSlotImsak,
    AyetVakti.ogle => l10n.ayetDuvarSlotOgle,
    AyetVakti.ikindi => l10n.ayetDuvarSlotIkindi,
    AyetVakti.aksam => l10n.ayetDuvarSlotAksam,
    AyetVakti.yatsi => l10n.ayetDuvarSlotYatsi,
  };

  static ui.Size get ekranBoyutu {
    final views = ui.PlatformDispatcher.instance.views;
    final s = views.isEmpty ? const ui.Size(1080, 2400) : views.first.physicalSize;
    // Dikey ve en fazla 1440 px genişlik (bellek/dosya boyu).
    var w = s.shortestSide, h = s.longestSide;
    if (w > 1440) {
      h = h * 1440 / w;
      w = 1440;
    }
    return ui.Size(w.roundToDouble(), h.roundToDouble());
  }

  /// Ekrandaki önizleme için düşük çözünürlüklü çizim.
  Future<Uint8List> onizleme(DuvarSlotu slot, {double genislik = 540}) {
    final e = ekranBoyutu;
    return DuvarCizici.ciz(
      slot: slot,
      boyut: ui.Size(genislik, (genislik * e.height / e.width).roundToDouble()),
      dil: localeProvider.locale.languageCode,
      vakitEtiketi: vakitEtiketi(slot.vakit),
      marka: l10n.ayetDuvarBrand,
    );
  }

  Future<Directory> _klasor() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/ayet_duvar');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  Future<void> _klasoruTemizle(Set<String> tut) async {
    final d = await _klasor();
    for (final f in d.listSync().whereType<File>()) {
      if (!tut.contains(f.path)) {
        try {
          f.deleteSync();
        } catch (_) {}
      }
    }
  }

  /// Görselleri çizer (eksik olanları) ve Android'e planı verir. İçinde bulunulan vaktin
  /// görselini hemen uygular.
  Future<void> tazele({bool yenidenCiz = false}) {
    return _tazeleIs ??= _tazele(yenidenCiz).whenComplete(() => _tazeleIs = null);
  }

  Future<void> _tazele(bool yenidenCiz) async {
    if (!destekli || !ayar.value.acik) return;
    hazirlaniyor.value = true;
    try {
      final liste = await slotlar();
      plan.value = liste;
      if (liste.isEmpty) return;
      final dil = localeProvider.locale.languageCode;
      final d = await _klasor();
      final boyut = ekranBoyutu;
      final dosyalar = <String>[];
      for (final slot in liste) {
        final f = File('${d.path}/${slot.dosyaAdi(dil)}');
        if (yenidenCiz || !f.existsSync()) {
          final png = await DuvarCizici.ciz(
            slot: slot,
            boyut: boyut,
            dil: dil,
            vakitEtiketi: vakitEtiketi(slot.vakit),
            marka: l10n.ayetDuvarBrand,
          );
          await f.writeAsBytes(png, flush: true);
          // Arayüz takılmasın.
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
        dosyalar.add(f.path);
      }
      await _klasoruTemizle(dosyalar.toSet());
      final simdi = DateTime.now();
      await _kanal.invokeMethod('planla', {
        'plan': [
          for (var i = 0; i < liste.length; i++)
            if (liste[i].zaman.isAfter(simdi)) {'t': liste[i].zaman.millisecondsSinceEpoch, 'f': dosyalar[i]},
        ],
        'hedef': ayar.value.hedef.name,
        'bildirimBaslik': l10n.ayetDuvarNotifTitle,
        'bildirimMetin': l10n.ayetDuvarNotifBody,
      });
      // İçinde bulunulan vakit.
      if (!liste.first.zaman.isAfter(simdi)) {
        await _kanal.invokeMethod('uygula', {'f': dosyalar.first, 'hedef': ayar.value.hedef.name});
      }
    } catch (e) {
      debugPrint('AyetDuvar tazele: $e');
    } finally {
      hazirlaniyor.value = false;
    }
  }

  /// İçinde bulunulan vaktin görselini hemen uygular. Başarılıysa true.
  Future<bool> simdiUygula() async {
    if (!destekli) return false;
    final liste = await slotlar();
    if (liste.isEmpty) return false;
    final slot = liste.first;
    final dil = localeProvider.locale.languageCode;
    final f = File('${(await _klasor()).path}/${slot.dosyaAdi(dil)}');
    if (!f.existsSync()) {
      final png = await DuvarCizici.ciz(
        slot: slot,
        boyut: ekranBoyutu,
        dil: dil,
        vakitEtiketi: vakitEtiketi(slot.vakit),
        marka: l10n.ayetDuvarBrand,
      );
      await f.writeAsBytes(png, flush: true);
    }
    final ok = await _kanal.invokeMethod<bool>('uygula', {'f': f.path, 'hedef': ayar.value.hedef.name});
    return ok ?? false;
  }

  // ───────── İzinler ─────────

  Future<bool> tamAlarmIzni() async => destekli && (await _kanal.invokeMethod<bool>('tamAlarmIzni') ?? true);

  Future<void> tamAlarmIzniIste() => _kanal.invokeMethod('tamAlarmIzniIste');

  Future<bool> pilMuaf() async => destekli && (await _kanal.invokeMethod<bool>('pilMuaf') ?? false);

  Future<void> pilAyarlari() => _kanal.invokeMethod('pilAyarlari');
}
