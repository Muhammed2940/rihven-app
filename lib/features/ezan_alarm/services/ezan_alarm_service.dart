import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/utils/ezan_hesap.dart';
import '../../vakitler/services/diyanet_vakit_service.dart';
import '../data/ezan_sesleri.dart';
import '../models/ezan_ayar.dart';
import 'ezan_ses_deposu.dart';

/// Ezan vakti hatırlatıcısı: beş vakitte, vakitten önce ve vakit çıkmadan önce normal bildirim
/// ya da seçili müezzinin sesiyle ezan.
///
/// Çalışma şekli ([AyetDuvarService] ile aynı): uygulama açıkken önümüzdeki [_ufukGun] günün
/// uyarıları hesaplanır ve Android tarafına (EzanAlarm.kt) liste olarak verilir. Android sıradaki
/// uyarı için tek bir tam zamanlı alarm kurar; alarm çalınca bildirimi gösterir ya da ezanı ön
/// plan servisinde okutur ve bir sonrakini kurar. Uygulamanın açık olması gerekmez; cihaz yeniden
/// başlarsa zincir kendiliğinden kurulur.
///
/// Saatler: Diyanet (Türkiye) ve Ümmü'l-Kurâ (Mekke/Medine) vakitleri yerel saattir; ikisi de
/// UTC+3 (yaz saati yok). Bu yüzden telefon başka saat dilimindeyse de doğru anda çalar.
class EzanAlarmService {
  EzanAlarmService._();
  static final EzanAlarmService instance = EzanAlarmService._();

  static const _kanal = MethodChannel('rihven/ezan_alarm');
  static const _kAyar = 'ezan_alarm_ayar';
  static const _ufukGun = 7;

  /// Vakitten önce / vakit çıkmadan seçilebilen dakikalar.
  static const dakikalar = [5, 10, 15, 20, 30, 45, 60];

  static bool get destekli => !kIsWeb && Platform.isAndroid;

  final ayar = ValueNotifier<EzanAyar>(const EzanAyar());
  final plan = ValueNotifier<List<EzanUyarisi>>(const []);

  /// Türkiye seçili ama Diyanet vakitleri alınamadıysa true (ekranda uyarı).
  final vakitYok = ValueNotifier<bool>(false);

  bool _yuklendi = false;
  Future<void>? _tazeleIs;

  Future<void> yukle() async {
    if (_yuklendi) return;
    _yuklendi = true;
    await EzanSesDeposu.instance.yukle();
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kAyar);
    if (raw != null) {
      try {
        ayar.value = EzanAyar.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        return;
      } catch (_) {}
    }
    // İlk açılış: Türkiye konumu seçiliyse Türkiye vakitleri ve Türk ezanı, yoksa Mekke.
    await DiyanetVakitService.instance.baslat();
    final turkiye = DiyanetVakitService.instance.secili.value != null;
    ayar.value = varsayilan(turkiye ? EzanKonumu.turkiye : EzanKonumu.mekke);
  }

  static EzanAyar varsayilan(EzanKonumu konum) {
    final ses = konum == EzanKonumu.turkiye ? kVarsayilanTurkEzan : kVarsayilanEzan;
    return EzanAyar(
      konum: konum,
      vakitler: {for (final v in NamazVakti.values) v: VakitAyari(sesId: ses)},
    );
  }

  /// Uygulama açılışında: açıksa planı tazeler (7 günlük listeyi ileri kaydırır).
  Future<void> baslat() async {
    if (!destekli) return;
    await yukle();
    if (ayar.value.acik) await tazele();
  }

  Future<void> ayarla(EzanAyar yeni) async {
    ayar.value = yeni;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAyar, jsonEncode(yeni.toJson()));
    if (!destekli) return;
    if (!yeni.acik) {
      try {
        await _kanal.invokeMethod('iptal');
      } catch (e) {
        debugPrint('EzanAlarm iptal: $e');
      }
      plan.value = const [];
      return;
    }
    await tazele();
  }

  // ───────── Vakitler ─────────

  static String vakitAdi(NamazVakti v) => switch (v) {
    NamazVakti.sabah => l10n.ezanAlarmSabah,
    NamazVakti.ogle => l10n.ezanAlarmOgle,
    NamazVakti.ikindi => l10n.ezanAlarmIkindi,
    NamazVakti.aksam => l10n.ezanAlarmAksam,
    NamazVakti.yatsi => l10n.ezanAlarmYatsi,
  };

  String konumAdi([EzanKonumu? k]) => switch (k ?? ayar.value.konum) {
    EzanKonumu.turkiye => DiyanetVakitService.instance.secili.value?.etiket ?? l10n.ezanAlarmTurkiye,
    EzanKonumu.mekke => l10n.ezanAlarmMekke,
    EzanKonumu.medine => l10n.ezanAlarmMedine,
  };

  /// 'HH:mm' (UTC+3 yerel) → mutlak an (cihazın saat dilimine çevrilmiş).
  static DateTime? _an(DateTime gun, String hhmm) {
    final p = hhmm.trim().split(':');
    if (p.length < 2) return null;
    final sa = int.tryParse(p[0]), dk = int.tryParse(p[1]);
    if (sa == null || dk == null) return null;
    return DateTime.utc(gun.year, gun.month, gun.day, sa, dk).subtract(const Duration(hours: 3)).toLocal();
  }

  /// Gün gün vakitler: [imsak, güneş, öğle, ikindi, akşam, yatsı]. Gün yoksa null.
  Future<List<DateTime>? Function(DateTime gun)> _gunVakitleri() async {
    final konum = ayar.value.konum;
    if (konum == EzanKonumu.turkiye) {
      await DiyanetVakitService.instance.baslat();
      final k = DiyanetVakitService.instance.secili.value;
      if (k == null) return (_) => null;
      final gunler = await DiyanetVakitService.instance.vakitler(k.ilceId);
      return (gun) {
        final v = DiyanetVakitService.gunFor(gunler, gun);
        if (v == null) return null;
        final l = [v.imsak, v.gunes, v.ogle, v.ikindi, v.aksam, v.yatsi].map((s) => _an(gun, s)).toList();
        return l.contains(null) ? null : l.cast<DateTime>();
      };
    }
    final sehir = konum == EzanKonumu.medine ? EzanSehri.medine : EzanSehri.mekke;
    return (gun) {
      final v = EzanHesap.hesapla(sehir, DateTime(gun.year, gun.month, gun.day));
      final l = v.liste.map((s) => _an(gun, s)).toList();
      if (l.contains(null)) return null;
      final r = l.cast<DateTime>();
      // Ramazan'da yatsı gece yarısını geçebilir: sıralamayı koru.
      for (var i = 1; i < r.length; i++) {
        if (r[i].isBefore(r[i - 1])) r[i] = r[i].add(const Duration(days: 1));
      }
      return r;
    };
  }

  /// Bugünün vakit girişleri (ekrandaki vakit kartları için). Vakit yoksa boş.
  Future<Map<NamazVakti, DateTime>> bugun() async {
    try {
      final gunVakti = await _gunVakitleri();
      final y = DateTime.now().toUtc().add(const Duration(hours: 3));
      final v = gunVakti(DateTime(y.year, y.month, y.day));
      if (v == null) return const {};
      return {
        NamazVakti.sabah: v[0],
        NamazVakti.ogle: v[2],
        NamazVakti.ikindi: v[3],
        NamazVakti.aksam: v[4],
        NamazVakti.yatsi: v[5],
      };
    } catch (_) {
      return const {};
    }
  }

  /// Önümüzdeki [_ufukGun] günün uyarıları (zaman sırasıyla, yalnız gelecektekiler).
  Future<List<EzanUyarisi>> uyarilar({DateTime? simdi}) async {
    final a = ayar.value;
    final su = simdi ?? DateTime.now();
    final gunVakti = await _gunVakitleri();
    // Vakitlerin yerel takvim günü (UTC+3).
    final yerel = su.toUtc().add(const Duration(hours: 3));
    final bugun = DateTime(yerel.year, yerel.month, yerel.day);
    final sinir = su.add(const Duration(days: _ufukGun));
    final l = <EzanUyarisi>[];
    var bulunan = 0;
    for (var g = -1; g <= _ufukGun; g++) {
      final gun = DateTime(bugun.year, bugun.month, bugun.day + g);
      final v = gunVakti(gun);
      if (v == null) continue;
      bulunan++;
      final ertesi = gunVakti(DateTime(gun.year, gun.month, gun.day + 1));
      for (final vakit in NamazVakti.values) {
        final va = a.vakit(vakit);
        final (giris, cikis) = switch (vakit) {
          NamazVakti.sabah => (v[0], v[1]),
          NamazVakti.ogle => (v[2], v[3]),
          NamazVakti.ikindi => (v[3], v[4]),
          NamazVakti.aksam => (v[4], v[5]),
          // Yatsı ertesi günün imsakına kadar; ertesi gün yoksa uyarı kurulmaz.
          NamazVakti.yatsi => (v[5], ertesi?[0] ?? v[5]),
        };
        void ekle(DateTime t, UyariAni an, UyariTuru tur, DateTime saat, int dk) {
          if (tur == UyariTuru.kapali || !t.isAfter(su) || t.isAfter(sinir)) return;
          l.add(EzanUyarisi(zaman: t, vakit: vakit, an: an, tur: tur, vakitSaati: saat, dakika: dk));
        }

        ekle(giris.subtract(Duration(minutes: va.onceDk)), UyariAni.once, va.onceTur, giris, va.onceDk);
        ekle(giris, UyariAni.vaktinde, va.vaktinde, giris, 0);
        final c = cikis.subtract(Duration(minutes: va.cikisDk));
        if (c.isAfter(giris)) ekle(c, UyariAni.cikis, va.cikisTur, cikis, va.cikisDk);
      }
    }
    vakitYok.value = bulunan == 0;
    l.sort((x, y) => x.zaman.compareTo(y.zaman));
    return l;
  }

  // ───────── Android'e plan ─────────

  static String _saat(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String baslik(EzanUyarisi u) {
    final ad = vakitAdi(u.vakit);
    return switch (u.an) {
      UyariAni.once => l10n.ezanAlarmNotifBefore(ad, u.dakika),
      UyariAni.cikis => l10n.ezanAlarmNotifEnding(ad, u.dakika),
      UyariAni.vaktinde => u.tur == UyariTuru.ezan ? l10n.ezanAlarmNotifAdhan(ad) : l10n.ezanAlarmNotifEntered(ad),
    };
  }

  String metin(EzanUyarisi u) => u.an == UyariAni.cikis
      ? l10n.ezanAlarmNotifEndingBody(konumAdi(), _saat(u.vakitSaati))
      : l10n.ezanAlarmNotifBody(konumAdi(), _saat(u.vakitSaati));

  /// Planı hesaplar, eksik sesleri gömülü sese düşürür ve Android'e verir.
  Future<void> tazele() => _tazeleIs ??= _tazele().whenComplete(() => _tazeleIs = null);

  Future<void> _tazele() async {
    if (!destekli || !ayar.value.acik) return;
    try {
      final liste = await uyarilar();
      plan.value = liste;
      final a = ayar.value;
      final turk = a.konum == EzanKonumu.turkiye;
      final yollar = <NamazVakti, String?>{};
      for (final v in NamazVakti.values) {
        yollar[v] = await EzanSesDeposu.instance.yolYaDaVarsayilan(a.vakit(v).sesId, turk: turk);
      }
      await _kanal.invokeMethod('planla', {
        'plan': [
          for (final u in liste.take(160))
            {
              't': u.zaman.millisecondsSinceEpoch,
              'b': baslik(u),
              'm': metin(u),
              // Vaktinde tam ezan; önce/çıkış hatırlatmasında ezanın başı.
              'tur': u.tur == UyariTuru.ezan ? (u.an == UyariAni.vaktinde ? 'ezan' : 'kisa') : 'bildirim',
              if (u.tur == UyariTuru.ezan) 's': yollar[u.vakit] ?? '',
            },
        ],
        'ses': a.ses,
        'sessizde': a.sessizdeOkuma,
        'titresim': a.titresim,
        'durdur': l10n.ezanAlarmStop,
        'kanalBildirim': l10n.ezanAlarmChannelNotif,
        'kanalEzan': l10n.ezanAlarmChannelAdhan,
        'yenileBaslik': l10n.ezanAlarmRefreshTitle,
        'yenileMetin': l10n.ezanAlarmRefreshBody,
      });
    } catch (e) {
      debugPrint('EzanAlarm tazele: $e');
    }
  }

  /// Seçili sesi hemen alarm servisiyle çalar (gerçek alarmla aynı yol: ses seviyesi, sessiz mod).
  Future<void> dene(NamazVakti v) async {
    if (!destekli) return;
    final a = ayar.value;
    final yol = await EzanSesDeposu.instance.yolYaDaVarsayilan(a.vakit(v).sesId, turk: a.konum == EzanKonumu.turkiye);
    if (yol == null) return;
    final ad = vakitAdi(v);
    await _kanal.invokeMethod('dene', {
      'b': l10n.ezanAlarmNotifAdhan(ad),
      'm': l10n.ezanAlarmTestBody,
      's': yol,
      'ses': a.ses,
      'titresim': a.titresim,
      'durdur': l10n.ezanAlarmStop,
      'kanalEzan': l10n.ezanAlarmChannelAdhan,
    });
  }

  Future<void> durdur() async {
    if (!destekli) return;
    try {
      await _kanal.invokeMethod('durdur');
    } catch (_) {}
  }

  // ───────── İzinler ─────────

  Future<bool> tamAlarmIzni() async => destekli && (await _kanal.invokeMethod<bool>('tamAlarmIzni') ?? true);

  Future<void> tamAlarmIzniIste() => _kanal.invokeMethod('tamAlarmIzniIste');

  Future<bool> pilMuaf() async => destekli && (await _kanal.invokeMethod<bool>('pilMuaf') ?? false);

  Future<void> pilAyarlari() => _kanal.invokeMethod('pilAyarlari');

  Future<bool> bildirimIzni() async => destekli && (await _kanal.invokeMethod<bool>('bildirimIzni') ?? true);
}
