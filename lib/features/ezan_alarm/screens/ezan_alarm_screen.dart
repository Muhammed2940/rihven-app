import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../vakitler/models/vakit_konumu.dart';
import '../../vakitler/screens/ezan_konum_sec_screen.dart';
import '../../vakitler/services/diyanet_vakit_service.dart';
import '../models/ezan_ayar.dart';
import '../services/ezan_alarm_service.dart';
import '../services/ezan_ses_deposu.dart';
import '../widgets/ezan_widgets.dart';
import 'muezzin_sec_screen.dart';

/// Ezan vakti hatırlatıcısı ayarları: aç/kapat, vakitlerin yeri, beş vaktin her biri için
/// vaktinde / vakitten önce / vakit çıkmadan uyarısı (kapalı, bildirim, ezan sesi) ve müezzin,
/// ses ayarları, izinler ve sıradaki uyarılar.
class EzanAlarmScreen extends StatefulWidget {
  const EzanAlarmScreen({super.key});

  @override
  State<EzanAlarmScreen> createState() => _EzanAlarmScreenState();
}

class _EzanAlarmScreenState extends State<EzanAlarmScreen> with WidgetsBindingObserver {
  final _svc = EzanAlarmService.instance;
  Map<NamazVakti, DateTime> _bugun = const {};
  NamazVakti? _acikVakit;
  bool _bildirim = true;
  bool _tamAlarm = true;
  bool _pilMuaf = true;
  double? _sesSurukle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hazirla();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _izinleriOku();
  }

  Future<void> _hazirla() async {
    await _svc.yukle();
    await DiyanetVakitService.instance.baslat();
    await _izinleriOku();
    await _yenile();
  }

  Future<void> _yenile() async {
    final b = await _svc.bugun();
    if (_svc.ayar.value.acik) {
      await _svc.tazele();
    } else {
      _svc.plan.value = await _svc.uyarilar();
    }
    if (mounted) setState(() => _bugun = b);
  }

  Future<void> _izinleriOku() async {
    if (!EzanAlarmService.destekli) return;
    final b = await _svc.bildirimIzni();
    final a = await _svc.tamAlarmIzni();
    final p = await _svc.pilMuaf();
    if (!mounted) return;
    setState(() {
      _bildirim = b;
      _tamAlarm = a;
      _pilMuaf = p;
    });
  }

  Future<void> _kaydet(EzanAyar yeni) async {
    await _svc.ayarla(yeni);
    if (!yeni.acik) _svc.plan.value = await _svc.uyarilar();
    if (mounted) setState(() {});
  }

  Future<void> _ac(bool acik) async {
    if (acik) {
      await _svc.bildirimIzniIste();
      if (_svc.ayar.value.konum == EzanKonumu.turkiye && DiyanetVakitService.instance.secili.value == null) {
        if (!await _turkiyeSec()) return;
      }
    }
    await _kaydet(_svc.ayar.value.copyWith(acik: acik));
    await _izinleriOku();
  }

  Future<bool> _turkiyeSec() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const EzanKonumSecScreen()));
    if (ok == true) {
      await _yenile();
      return true;
    }
    return false;
  }

  Future<void> _konum(EzanKonumu k) async {
    if (k == EzanKonumu.turkiye && DiyanetVakitService.instance.secili.value == null) {
      if (!await _turkiyeSec()) return;
    }
    await _kaydet(_svc.ayar.value.copyWith(konum: k));
    await _yenile();
  }

  Future<void> _vakit(NamazVakti v, VakitAyari a) => _kaydet(_svc.ayar.value.vakitDegistir(v, a));

  Future<void> _sesSec(NamazVakti v) async {
    final a = _svc.ayar.value.vakit(v);
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => MuezzinSecScreen(
          secili: a.sesId,
          baslik: context.l10n.ezanAlarmPickVoiceFor(EzanAlarmService.vakitAdi(v)),
          sabahMi: v == NamazVakti.sabah,
        ),
      ),
    );
    if (id != null) await _vakit(v, a.copyWith(sesId: id));
  }

  Future<void> _tumuneUygula(String sesId) async {
    final ayar = _svc.ayar.value;
    await _kaydet(
      ayar.copyWith(vakitler: {for (final v in NamazVakti.values) v: ayar.vakit(v).copyWith(sesId: sesId)}),
    );
    if (mounted) GlobalSnackbar.showSuccess(context.l10n.ezanAlarmAppliedAll);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(l.ezanAlarmTitle)),
      body: ValueListenableBuilder<EzanAyar>(
        valueListenable: _svc.ayar,
        builder: (context, ayar, _) {
          final destekli = EzanAlarmService.destekli;
          final ios = EzanAlarmService.ios;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _ustKart(ayar),
              const SizedBox(height: 14),
              if (ios) ...[
                ValueListenableBuilder<bool>(
                  valueListenable: _svc.caliyor,
                  builder: (context, caliyor, _) => caliyor
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: FilledButton.icon(
                            onPressed: _svc.durdur,
                            icon: const Icon(Icons.stop_rounded),
                            label: Text(l.ezanAlarmStopNow),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                EzanNot(icon: Icons.phone_iphone_rounded, text: l.ezanAlarmIosNote),
                const SizedBox(height: 14),
              ],
              EzanBaslik(l.ezanAlarmLocation, Icons.place_rounded),
              _konumKarti(ayar),
              ValueListenableBuilder<bool>(
                valueListenable: _svc.vakitYok,
                builder: (context, yok, _) => yok
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: EzanNot(icon: Icons.wifi_off_rounded, text: l.ezanAlarmNoTimes),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 16),
              for (final v in NamazVakti.values) ...[_vakitKarti(ayar, v), const SizedBox(height: 10)],
              EzanNot(icon: Icons.info_outline_rounded, text: l.ezanAlarmEndingHint),
              // Ses seviyesi, sessiz mod ve titreşim iOS'ta bildirime ait; uygulama ayarlayamaz.
              if (!ios) ...[
                const SizedBox(height: 16),
                EzanBaslik(l.ezanAlarmSound, Icons.volume_up_rounded),
                _sesKarti(ayar),
              ],
              if (destekli && ayar.acik) ...[
                const SizedBox(height: 16),
                EzanBaslik(l.ezanAlarmPermTitle, Icons.alarm_on_rounded),
                _izinSatiri(
                  baslik: l.ezanAlarmPermNotif,
                  alt: l.ezanAlarmPermNotifSub,
                  tamam: _bildirim,
                  onTap: () async {
                    await _svc.bildirimIzniIste(ayarlaraGit: true);
                    await _izinleriOku();
                  },
                ),
                if (!ios) ...[
                _izinSatiri(
                  baslik: l.ezanAlarmPermExact,
                  alt: l.ezanAlarmPermExactSub,
                  tamam: _tamAlarm,
                  onTap: _svc.tamAlarmIzniIste,
                ),
                _izinSatiri(
                  baslik: l.ezanAlarmPermBattery,
                  alt: l.ezanAlarmPermBatterySub,
                  tamam: _pilMuaf,
                  onTap: _svc.pilAyarlari,
                ),
                ],
              ],
              const SizedBox(height: 16),
              _yaklasanlar(ayar),
            ],
          );
        },
      ),
    );
  }

  Widget _ustKart(EzanAyar ayar) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.5)),
                ),
                child: const Icon(Icons.campaign_rounded, color: AppColors.goldLight, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l.ezanAlarmEnable,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              Switch.adaptive(
                value: ayar.acik,
                onChanged: EzanAlarmService.destekli ? _ac : null,
                activeThumbColor: AppColors.gold,
                activeTrackColor: AppColors.goldLight.withValues(alpha: 0.45),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 2,
            decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 10),
          Text(
            l.ezanAlarmEnableSub,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13.5, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _konumKarti(EzanAyar ayar) {
    final l = context.l10n;
    return EzanKart(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<EzanKonumu>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: EzanKonumu.turkiye, label: Text(l.ezanAlarmTurkiye)),
                ButtonSegment(value: EzanKonumu.mekke, label: Text(l.ezanAlarmMekkeShort)),
                ButtonSegment(value: EzanKonumu.medine, label: Text(l.ezanAlarmMedineShort)),
              ],
              selected: {ayar.konum},
              onSelectionChanged: (s) => _konum(s.first),
            ),
            const SizedBox(height: 10),
            ValueListenableBuilder<VakitKonumu?>(
              valueListenable: DiyanetVakitService.instance.secili,
              builder: (context, k, _) => Row(
                children: [
                  const Icon(Icons.verified_rounded, size: 16, color: AppColors.goldDark),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ayar.konum == EzanKonumu.turkiye && k == null ? l.ezanAlarmPickTurkiye : _svc.konumAdi(),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
                        ),
                        Text(
                          ayar.konum == EzanKonumu.turkiye ? l.ezanAlarmSourceTr : l.ezanAlarmSourceSa,
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  if (ayar.konum == EzanKonumu.turkiye)
                    TextButton(onPressed: _turkiyeSec, child: Text(l.ezanAlarmChange)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _turAdi(UyariTuru t) {
    final l = context.l10n;
    return switch (t) {
      UyariTuru.kapali => l.ezanAlarmOff,
      UyariTuru.bildirim => l.ezanAlarmNotif,
      UyariTuru.ezan => l.ezanAlarmAdhan,
    };
  }

  /// Kartın kapalı halindeki özet: "Ezan sesi · 15 dk önce bildirim".
  String _ozet(VakitAyari a) {
    final l = context.l10n;
    if (a.hepsiKapali) return l.ezanAlarmOff;
    return [
      if (a.vaktinde != UyariTuru.kapali) _turAdi(a.vaktinde),
      if (a.onceTur != UyariTuru.kapali) '${l.ezanAlarmMinutesBefore(a.onceDk)} ${_turAdi(a.onceTur).toLowerCase()}',
      if (a.cikisTur != UyariTuru.kapali) '${l.ezanAlarmMinutesLeft(a.cikisDk)} ${_turAdi(a.cikisTur).toLowerCase()}',
    ].join(' · ');
  }

  Widget _vakitKarti(EzanAyar ayar, NamazVakti v) {
    final a = ayar.vakit(v);
    final acik = _acikVakit == v;
    final saat = _bugun[v];
    final ikon = switch (v) {
      NamazVakti.sabah => Icons.wb_twilight_rounded,
      NamazVakti.ogle => Icons.wb_sunny_rounded,
      NamazVakti.ikindi => Icons.sunny_snowing,
      NamazVakti.aksam => Icons.nights_stay_outlined,
      NamazVakti.yatsi => Icons.dark_mode_rounded,
    };
    return EzanKart(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _acikVakit = acik ? null : v),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                children: [
                  EzanRozet(ikon, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              EzanAlarmService.vakitAdi(v),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                            ),
                            if (saat != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                DateFormat('HH:mm').format(saat),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.goldDark,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _ozet(a),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: a.hepsiKapali ? AppColors.textMuted : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    a.vaktinde == UyariTuru.ezan
                        ? Icons.volume_up_rounded
                        : a.hepsiKapali
                        ? Icons.notifications_off_outlined
                        : Icons.notifications_active_outlined,
                    color: a.hepsiKapali ? AppColors.textMuted : AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 4),
                  Icon(acik ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: AppColors.textMuted),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: acik ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: _vakitAyrinti(v, a),
          ),
        ],
      ),
    );
  }

  Widget _vakitAyrinti(NamazVakti v, VakitAyari a) {
    final kisaEzan = a.onceTur == UyariTuru.ezan || a.cikisTur == UyariTuru.ezan;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 12),
          _turSatiri(
            etiket: context.l10n.ezanAlarmOnTime,
            tur: a.vaktinde,
            onTur: (t) => _vakit(v, a.copyWith(vaktinde: t)),
          ),
          const SizedBox(height: 12),
          _turSatiri(
            etiket: context.l10n.ezanAlarmBefore,
            tur: a.onceTur,
            onTur: (t) => _vakit(v, a.copyWith(onceTur: t)),
            dakika: a.onceDk,
            onDakika: (d) => _vakit(v, a.copyWith(onceDk: d)),
          ),
          const SizedBox(height: 12),
          _turSatiri(
            etiket: context.l10n.ezanAlarmEnding,
            tur: a.cikisTur,
            onTur: (t) => _vakit(v, a.copyWith(cikisTur: t)),
            dakika: a.cikisDk,
            onDakika: (d) => _vakit(v, a.copyWith(cikisDk: d)),
          ),
          if (kisaEzan && !EzanAlarmService.ios) ...[
            const SizedBox(height: 10),
            EzanNot(icon: Icons.record_voice_over_outlined, text: context.l10n.ezanAlarmShortNote),
          ],
          const SizedBox(height: 12),
          ValueListenableBuilder<List<OzelEzanSesi>>(
            valueListenable: EzanSesDeposu.instance.ozeller,
            builder: (context, _, _) => Material(
              color: AppColors.mint.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(14),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.record_voice_over_rounded, color: AppColors.primary),
                title: Text(
                  EzanSesDeposu.instance.ad(a.sesId),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text),
                ),
                subtitle: Text(context.l10n.ezanAlarmVoice, style: const TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _sesSec(v),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _tumuneUygula(a.sesId),
                  icon: const Icon(Icons.done_all_rounded, size: 18),
                  label: Text(context.l10n.ezanAlarmApplyAll, textAlign: TextAlign.center),
                ),
              ),
              if (EzanAlarmService.destekli) ...[
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  onPressed: () => _svc.dene(v),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(context.l10n.ezanAlarmTest),
                ),
                IconButton(
                  tooltip: context.l10n.ezanAlarmStopNow,
                  onPressed: _svc.durdur,
                  icon: const Icon(Icons.stop_rounded, color: AppColors.bordo),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _turSatiri({
    required String etiket,
    required UyariTuru tur,
    required ValueChanged<UyariTuru> onTur,
    int? dakika,
    ValueChanged<int>? onDakika,
  }) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                etiket,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.text),
              ),
            ),
            if (dakika != null && onDakika != null)
              DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: EzanAlarmService.dakikalar.contains(dakika) ? dakika : EzanAlarmService.dakikalar[2],
                  isDense: true,
                  borderRadius: BorderRadius.circular(12),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: tur == UyariTuru.kapali ? AppColors.textMuted : AppColors.primary,
                  ),
                  items: [
                    for (final d in EzanAlarmService.dakikalar)
                      DropdownMenuItem(value: d, child: Text(l.ezanAlarmMinutes(d))),
                  ],
                  onChanged: (d) {
                    if (d != null) onDakika(d);
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SegmentedButton<UyariTuru>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: [
            ButtonSegment(value: UyariTuru.kapali, label: Text(l.ezanAlarmOff)),
            ButtonSegment(
              value: UyariTuru.bildirim,
              icon: const Icon(Icons.notifications_rounded, size: 16),
              label: Text(l.ezanAlarmNotif),
            ),
            ButtonSegment(
              value: UyariTuru.ezan,
              icon: const Icon(Icons.volume_up_rounded, size: 16),
              label: Text(l.ezanAlarmAdhan),
            ),
          ],
          selected: {tur},
          onSelectionChanged: (s) => onTur(s.first),
        ),
      ],
    );
  }

  Widget _sesKarti(EzanAyar ayar) {
    final l = context.l10n;
    return EzanKart(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                const Icon(Icons.volume_down_rounded, color: AppColors.textMuted),
                Expanded(
                  child: Slider(
                    value: _sesSurukle ?? ayar.ses,
                    min: 0.1,
                    max: 1,
                    divisions: 9,
                    label: '${((_sesSurukle ?? ayar.ses) * 100).round()}%',
                    activeColor: AppColors.primary,
                    onChanged: (v) => setState(() => _sesSurukle = v),
                    onChangeEnd: (v) async {
                      await _kaydet(ayar.copyWith(ses: v));
                      if (mounted) setState(() => _sesSurukle = null);
                    },
                  ),
                ),
                const Icon(Icons.volume_up_rounded, color: AppColors.primary),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Row(
              children: [
                Text(
                  l.ezanAlarmVolume,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.text),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(l.ezanAlarmVolumeSub, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          SwitchListTile.adaptive(
            value: ayar.sessizdeOkuma,
            onChanged: (v) => _kaydet(ayar.copyWith(sessizdeOkuma: v)),
            activeThumbColor: AppColors.gold,
            activeTrackColor: AppColors.primary,
            title: Text(
              l.ezanAlarmSilentMode,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
            ),
            subtitle: Text(l.ezanAlarmSilentModeSub, style: const TextStyle(fontSize: 12.5, height: 1.35)),
          ),
          const Divider(height: 1),
          SwitchListTile.adaptive(
            value: ayar.titresim,
            onChanged: (v) => _kaydet(ayar.copyWith(titresim: v)),
            activeThumbColor: AppColors.gold,
            activeTrackColor: AppColors.primary,
            title: Text(
              l.ezanAlarmVibrate,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }

  Widget _izinSatiri({
    required String baslik,
    required String alt,
    required bool tamam,
    required Future<void> Function() onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: EzanKart(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                tamam ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                color: tamam ? AppColors.success : AppColors.warning,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      baslik,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.text),
                    ),
                    const SizedBox(height: 2),
                    Text(alt, style: const TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // İzin yalnız sistem ayarlarından değişir: anahtar o ekranı açar, dönünce yeniden okunur.
              Switch.adaptive(
                value: tamam,
                activeThumbColor: AppColors.gold,
                activeTrackColor: AppColors.primary,
                onChanged: (_) => onTap(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _yaklasanlar(EzanAyar ayar) {
    final l = context.l10n;
    final saat = DateFormat('HH:mm');
    final gun = DateFormat('EEE d MMM', Localizations.localeOf(context).toString());
    final simdi = DateTime.now();
    String gunAdi(DateTime t) {
      final f = DateTime(t.year, t.month, t.day).difference(DateTime(simdi.year, simdi.month, simdi.day)).inDays;
      return f == 0 ? l.ezanAlarmToday : (f == 1 ? l.ezanAlarmTomorrow : gun.format(t));
    }

    return ValueListenableBuilder<List<EzanUyarisi>>(
      valueListenable: _svc.plan,
      builder: (context, plan, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EzanBaslik(l.ezanAlarmUpcoming, Icons.schedule_rounded),
          EzanKart(
            child: plan.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(l.ezanAlarmNone, style: const TextStyle(color: AppColors.textMuted)),
                  )
                : Column(
                    children: [
                      for (final (i, u) in plan.take(8).indexed) ...[
                        if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                        Opacity(
                          opacity: ayar.acik ? 1 : 0.5,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 64,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        saat.format(u.zaman),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.text,
                                        ),
                                      ),
                                      Text(
                                        gunAdi(u.zaman),
                                        maxLines: 1,
                                        overflow: TextOverflow.fade,
                                        style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _svc.baslik(u),
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.text),
                                  ),
                                ),
                                Icon(
                                  u.tur == UyariTuru.ezan ? Icons.volume_up_rounded : Icons.notifications_rounded,
                                  size: 18,
                                  color: u.tur == UyariTuru.ezan ? AppColors.goldDark : AppColors.sage,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
