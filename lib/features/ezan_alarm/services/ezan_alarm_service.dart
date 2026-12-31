import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../app/routes.dart';
import '../../../common/services/local_notification_service.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/utils/ezan_hesap.dart';
import '../../splash/providers/splash_provider.dart';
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
/// iOS'ta arka planda kod çalıştırılamadığı için uyarılar yerel bildirim olarak önceden planlanır
/// (flutter_local_notifications, en çok [_iosSinir] adet). Ses olarak paketteki 28/20 sn'lik ezan
/// kesitleri çalar (ios/Runner/ezan_*.wav); bildirime dokununca seçili müezzinin tam ezanı
/// uygulama içinde okunur.
///
/// Saatler: Diyanet (Türkiye) ve Ümmü'l-Kurâ (Mekke/Medine) vakitleri yerel saattir; ikisi de
/// UTC+3 (yaz saati yok). Bu yüzden telefon başka saat dilimindeyse de doğru anda çalar.
class EzanAlarmService {
  EzanAlarmService._();
  static final EzanAlarmService instance = EzanAlarmService._();

  static const _kanal = MethodChannel('rihven/ezan_alarm');
  static const _kAyar = 'ezan_alarm_ayar';
  // iOS bekleyen bildirim sınırı 64; kalanı "uygulamayı açın" hatırlatmasına ve diğerlerine.
  static const _iosSinir = 60;
  static const _iosIlkId = 920000000;
  static const _iosPayload = 'ezan:';

  /// iOS'ta az uyarı seçildiyse 60 bildirim daha uzun süre yeter.
  static int get _ufukGun => ios ? 14 : 7;

  /// Vakitten önce / vakit çıkmadan seçilebilen dakikalar.
  static const dakikalar = [5, 10, 15, 20, 30, 45, 60];

  static bool get android => !kIsWeb && Platform.isAndroid;
  static bool get ios => !kIsWeb && Platform.isIOS;
  static bool get destekli => android || ios;

  /// iOS'ta uygulama içinde ezan okunuyor mu (ekrandaki "Durdur" için).
  final caliyor = ValueNotifier<bool>(false);
  AudioPlayer? _oynatici;
  AppLifecycleListener? _dinleyici;
  DateTime? _sonPlan;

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
    // iOS: uygulama arka plandan dönünce de plan ileri kaydırılır.
    if (ios) {
      _dinleyici ??= AppLifecycleListener(
        onResume: () {
          final son = _sonPlan;
          if (son == null || DateTime.now().difference(son) > const Duration(hours: 1)) tazele();
        },
      );
    }
    if (ayar.value.acik) await tazele();
  }

  Future<void> ayarla(EzanAyar yeni) async {
    ayar.value = yeni;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAyar, jsonEncode(yeni.toJson()));
    if (!destekli) return;
    if (!yeni.acik) {
      try {
        if (ios) {
          await _iosIptal();
        } else {
          await _kanal.invokeMethod('iptal');
        }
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
    final sinir = su.add(Duration(days: _ufukGun));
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
  Future<void> tazele() => _tazeleIs ??= _tazeleGuncel().whenComplete(() => _tazeleIs = null);

  /// Planlama sürerken ayar değiştiyse yeni ayarla bir daha planlar.
  Future<void> _tazeleGuncel() async {
    EzanAyar a;
    do {
      a = ayar.value;
      await _tazele();
    } while (!identical(a, ayar.value) && ayar.value.acik);
    if (ios && !ayar.value.acik) await _iosIptal();
  }

  Future<void> _tazele() async {
    if (!destekli || !ayar.value.acik) return;
    try {
      final liste = await uyarilar();
      if (ios) {
        await _iosPlanla(liste);
        return;
      }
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

  // ───────── iOS: yerel bildirimler ─────────

  FlutterLocalNotificationsPlugin get _bildirimler => LocalNotificationService.plugin;

  Future<void> _iosIptal() async {
    try {
      for (final p in await _bildirimler.pendingNotificationRequests()) {
        if (p.id >= _iosIlkId && p.id <= _iosIlkId + _iosSinir) await _bildirimler.cancel(id: p.id);
      }
    } catch (e) {
      debugPrint('EzanAlarm iOS iptal: $e');
    }
  }

  /// Paketteki kesit: seçili ses Türk okuyuşuysa Türkiye, değilse Medine ezanı.
  String _iosSes(EzanUyarisi u) {
    final s = ezanSesiBul(ayar.value.vakit(u.vakit).sesId);
    final turk = s == null ? ayar.value.konum == EzanKonumu.turkiye : s.ulke == EzanUlke.turkiye;
    final kisa = u.an == UyariAni.vaktinde ? '' : '_kisa';
    return 'ezan_${turk ? 'istanbul' : 'medine'}$kisa.wav';
  }

  Future<void> _iosKur(int id, DateTime zaman, String baslik, String metin, {String? ses, String? payload}) =>
      _bildirimler.zonedSchedule(
        id: id,
        title: baslik,
        body: metin,
        payload: payload,
        // Mutlak an UTC olarak verilir; cihazın saat dilimi veritabanı gerekmez.
        scheduledDate: tz.TZDateTime.from(zaman.toUtc(), tz.UTC),
        notificationDetails: NotificationDetails(
          iOS: DarwinNotificationDetails(presentSound: true, sound: ses, threadIdentifier: 'ezan'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

  Future<void> _iosPlanla(List<EzanUyarisi> liste) async {
    await LocalNotificationService.init();
    await _iosIptal();
    final secilen = liste.take(_iosSinir).toList();
    plan.value = secilen;
    var id = _iosIlkId;
    for (final u in secilen) {
      // Hesap sürerken geçmişte kalan an planlanamaz.
      if (!u.zaman.isAfter(DateTime.now())) continue;
      final ezan = u.tur == UyariTuru.ezan;
      await _iosKur(
        id++,
        u.zaman,
        baslik(u),
        metin(u),
        ses: ezan ? _iosSes(u) : null,
        payload: ezan && u.an == UyariAni.vaktinde ? '$_iosPayload${u.vakit.name}' : null,
      );
    }
    if (secilen.isNotEmpty) {
      await _iosKur(
        _iosIlkId + _iosSinir,
        secilen.last.zaman.add(const Duration(minutes: 5)),
        l10n.ezanAlarmRefreshTitle,
        l10n.ezanAlarmRefreshBody,
      );
    }
    _sonPlan = DateTime.now();
  }

  /// Bildirime dokunma: seçili müezzinin tam ezanını okur ve ezan ekranını açar.
  static void fromPayload(String? p) {
    if (!ios || p == null || !p.startsWith(_iosPayload)) return;
    final v = NamazVakti.values.where((e) => e.name == p.substring(_iosPayload.length)).firstOrNull;
    if (v != null) instance._bildirimdenAc(v);
  }

  Future<void> _bildirimdenAc(NamazVakti v) async {
    await yukle();
    // Uygulama kapalıyken açıldıysa açılış ekranı bitene kadar beklenir (en çok ~30 sn).
    for (var i = 0; i < 100; i++) {
      final ctx = AppRoutes.navigatorKey.currentContext;
      if (ctx != null && ctx.mounted && !ctx.read<SplashProvider>().isLoading) {
        AppRoutes.navigatorKey.currentState?.pushNamed('/ezan-alarmi');
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    await _iosCal(v);
  }

  Future<void> _iosCal(NamazVakti v) async {
    try {
      final a = ayar.value;
      final yol = await EzanSesDeposu.instance.yolYaDaVarsayilan(a.vakit(v).sesId, turk: a.konum == EzanKonumu.turkiye);
      if (yol == null) return;
      final o = _oynatici ??= AudioPlayer();
      await o.stop();
      await o.setFilePath(yol);
      caliyor.value = true;
      await o.play(); // bitince ya da durdurulunca döner
    } catch (e) {
      debugPrint('EzanAlarm iOS çalma: $e');
    }
    if (_oynatici?.playing != true || _oynatici?.processingState == ProcessingState.completed) caliyor.value = false;
  }

  /// Seçili sesi hemen alarm servisiyle çalar (gerçek alarmla aynı yol: ses seviyesi, sessiz mod).
  Future<void> dene(NamazVakti v) async {
    if (ios) return _iosCal(v);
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
    if (ios) {
      await _oynatici?.stop();
      caliyor.value = false;
      return;
    }
    if (!destekli) return;
    try {
      await _kanal.invokeMethod('durdur');
    } catch (_) {}
  }

  // ───────── İzinler ─────────

  Future<bool> tamAlarmIzni() async => android && (await _kanal.invokeMethod<bool>('tamAlarmIzni') ?? true);

  Future<void> tamAlarmIzniIste() => _kanal.invokeMethod('tamAlarmIzniIste');

  Future<bool> pilMuaf() async => android && (await _kanal.invokeMethod<bool>('pilMuaf') ?? false);

  Future<void> pilAyarlari() => _kanal.invokeMethod('pilAyarlari');

  Future<bool> bildirimIzni() async {
    if (ios) {
      await LocalNotificationService.init();
      final i = _bildirimler.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return (await i?.checkPermissions())?.isEnabled ?? false;
    }
    return android && (await _kanal.invokeMethod<bool>('bildirimIzni') ?? true);
  }

  /// Sistem penceresini açar. iOS pencereyi bir kez gösterir; reddedildiyse ayarlara götürür
  /// ([ayarlaraGit] yalnız kullanıcı izin satırına dokunduğunda).
  Future<void> bildirimIzniIste({bool ayarlaraGit = false}) async {
    if (!ios) {
      await LocalNotificationService.requestPermission();
      return;
    }
    await LocalNotificationService.init();
    final i = _bildirimler.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final verildi = await i?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    if (!verildi && ayarlaraGit) await openAppSettings();
  }
}
