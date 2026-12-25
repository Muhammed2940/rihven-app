import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../vakitler/screens/ezan_konum_sec_screen.dart';
import '../../vakitler/services/diyanet_vakit_service.dart';
import '../models/vakit_ayeti.dart';
import '../services/ayet_duvar_service.dart';

/// Vakit Ayetleri ayar ekranı: aç/kapat, hedef (ana/kilit), görsel türü, izinler,
/// sıradaki duvar kâğıdının önizlemesi ve sıradaki vakitler.
class AyetDuvarScreen extends StatefulWidget {
  const AyetDuvarScreen({super.key});

  @override
  State<AyetDuvarScreen> createState() => _AyetDuvarScreenState();
}

class _AyetDuvarScreenState extends State<AyetDuvarScreen> with WidgetsBindingObserver {
  final _svc = AyetDuvarService.instance;
  Uint8List? _onizleme;
  DuvarSlotu? _onizlemeSlot;
  List<DuvarSlotu> _slotlar = const [];
  bool _tamAlarm = true;
  bool _pilMuaf = true;
  bool _uyguluyor = false;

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
    await _onizlemeYap();
  }

  Future<void> _izinleriOku() async {
    if (!AyetDuvarService.destekli) return;
    final a = await _svc.tamAlarmIzni();
    final p = await _svc.pilMuaf();
    if (!mounted) return;
    setState(() {
      _tamAlarm = a;
      _pilMuaf = p;
    });
  }

  Future<void> _onizlemeYap() async {
    final s = await _svc.slotlar();
    if (!mounted) return;
    setState(() => _slotlar = s);
    if (s.isEmpty) {
      setState(() {
        _onizleme = null;
        _onizlemeSlot = null;
      });
      return;
    }
    // İçinde bulunulan vakit değil, sıradaki vakit önizlenir (yoksa şimdiki).
    final hedef = s.length > 1 ? s[1] : s.first;
    final png = await _svc.onizleme(hedef);
    if (!mounted) return;
    setState(() {
      _onizleme = png;
      _onizlemeSlot = hedef;
    });
  }

  Future<bool> _konumSec() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const EzanKonumSecScreen()));
    if (ok == true) {
      await _onizlemeYap();
      if (_svc.ayar.value.acik) await _svc.tazele(yenidenCiz: true);
      return true;
    }
    return false;
  }

  Future<void> _ac(bool acik) async {
    final l = context.l10n;
    if (acik && DiyanetVakitService.instance.secili.value == null) {
      if (!await _konumSec()) return;
    }
    await _svc.ayarla(_svc.ayar.value.kopya(acik: acik));
    if (acik) {
      GlobalSnackbar.showSuccess(l.ayetDuvarOn);
    } else {
      GlobalSnackbar.showInfo(l.ayetDuvarOff);
    }
    await _onizlemeYap();
  }

  Future<void> _gorsel(DuvarGorsel g) async {
    await _svc.ayarla(_svc.ayar.value.kopya(gorsel: g));
    await _onizlemeYap();
  }

  Future<void> _simdiUygula() async {
    final l = context.l10n;
    setState(() => _uyguluyor = true);
    final ok = await _svc.simdiUygula();
    if (!mounted) return;
    setState(() => _uyguluyor = false);
    ok ? GlobalSnackbar.showSuccess(l.ayetDuvarApplied) : GlobalSnackbar.showError(l.ayetDuvarApplyFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.ayetDuvarTitle)),
      body: ValueListenableBuilder<AyetDuvarAyar>(
        valueListenable: _svc.ayar,
        builder: (context, ayar, _) {
          final destekli = AyetDuvarService.destekli;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _OnizlemeKart(png: _onizleme, slot: _onizlemeSlot),
              const SizedBox(height: 16),
              if (!destekli) _Not(icon: Icons.phone_iphone_rounded, text: l.ayetDuvarIosNote),
              if (destekli) ...[
                _Kart(
                  child: SwitchListTile.adaptive(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    value: ayar.acik,
                    onChanged: _ac,
                    activeThumbColor: AppColors.gold,
                    activeTrackColor: AppColors.primary,
                    secondary: const _Rozet(Icons.auto_awesome_rounded),
                    title: Text(
                      l.ayetDuvarEnable,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                    ),
                    subtitle: Text(
                      l.ayetDuvarEnableSub,
                      style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textMuted),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _konumKarti(),
                const SizedBox(height: 12),
                _Baslik(l.ayetDuvarTarget, Icons.smartphone_rounded),
                _hedefSecici(ayar),
                const SizedBox(height: 16),
                _Baslik(l.ayetDuvarStyle, Icons.image_rounded),
                for (final g in DuvarGorsel.values) _gorselSecenek(g, ayar.gorsel == g),
                const SizedBox(height: 16),
                if (ayar.acik) ...[
                  _Baslik(l.ayetDuvarPermTitle, Icons.alarm_on_rounded),
                  _izinSatiri(
                    baslik: l.ayetDuvarPermExact,
                    alt: l.ayetDuvarPermExactSub,
                    tamam: _tamAlarm,
                    onTap: _svc.tamAlarmIzniIste,
                  ),
                  _izinSatiri(
                    baslik: l.ayetDuvarPermBattery,
                    alt: l.ayetDuvarPermBatterySub,
                    tamam: _pilMuaf,
                    onTap: _svc.pilAyarlari,
                  ),
                  const SizedBox(height: 16),
                  _yaklasanlar(),
                  const SizedBox(height: 16),
                  ValueListenableBuilder<bool>(
                    valueListenable: _svc.hazirlaniyor,
                    builder: (context, hazir, _) => FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: (_uyguluyor || hazir) ? null : _simdiUygula,
                      icon: (_uyguluyor || hazir)
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.wallpaper_rounded),
                      label: Text(
                        hazir ? l.ayetDuvarPreparing : l.ayetDuvarApplyNow,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 16),
              Text(
                l.ayetDuvarSource,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, height: 1.5, color: AppColors.textMuted),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _konumKarti() {
    final l = context.l10n;
    return ValueListenableBuilder(
      valueListenable: DiyanetVakitService.instance.secili,
      builder: (context, konum, _) => _Kart(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: const _Rozet(Icons.place_rounded),
          title: Text(
            l.ayetDuvarLocation,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMuted),
          ),
          subtitle: Text(
            konum?.etiket ?? l.ayetDuvarLocationNone,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.text),
          ),
          trailing: TextButton(
            onPressed: _konumSec,
            child: Text(konum == null ? l.ayetDuvarChoose : l.ayetDuvarChange),
          ),
        ),
      ),
    );
  }

  Widget _hedefSecici(AyetDuvarAyar ayar) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Row(
        children: [
          for (final (h, ad, ikon) in [
            (DuvarHedef.ikisi, l.ayetDuvarTargetBoth, Icons.layers_rounded),
            (DuvarHedef.ana, l.ayetDuvarTargetHome, Icons.home_rounded),
            (DuvarHedef.kilit, l.ayetDuvarTargetLock, Icons.lock_rounded),
          ])
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _svc.ayarla(ayar.kopya(hedef: h)),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    gradient: ayar.hedef == h ? AppColors.primaryGradient : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(ikon, size: 20, color: ayar.hedef == h ? AppColors.goldLight : AppColors.textMuted),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          ad,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: ayar.hedef == h ? FontWeight.w800 : FontWeight.w600,
                            color: ayar.hedef == h ? Colors.white : AppColors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _gorselSecenek(DuvarGorsel g, bool secili) {
    final l = context.l10n;
    final (ad, alt, renkler) = switch (g) {
      DuvarGorsel.gokyuzu => (
        l.ayetDuvarStyleSky,
        l.ayetDuvarStyleSkySub,
        const [Color(0xFF2B3566), Color(0xFFB8485A), Color(0xFFEE8A45)],
      ),
      DuvarGorsel.harem => (
        l.ayetDuvarStylePhoto,
        l.ayetDuvarStylePhotoSub,
        const [AppColors.emerald900, AppColors.emerald600, AppColors.gold],
      ),
      DuvarGorsel.karisik => (
        l.ayetDuvarStyleMix,
        l.ayetDuvarStyleMixSub,
        const [Color(0xFF2B3566), AppColors.emerald600, AppColors.goldLight],
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _gorsel(g),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: secili ? AppColors.primary : AppColors.divider, width: secili ? 1.8 : 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: renkler),
                  ),
                  child: Icon(
                    g == DuvarGorsel.harem ? Icons.mosque_rounded : Icons.nightlight_round,
                    color: Colors.white.withValues(alpha: 0.85),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ad,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.text),
                      ),
                      const SizedBox(height: 2),
                      Text(alt, style: const TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                Icon(
                  secili ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: secili ? AppColors.primary : AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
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
      child: _Kart(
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
              // İzin yalnız sistem ayarlarından değişir: anahtar o ekranı açar,
              // geri dönülünce durum yeniden okunur (didChangeAppLifecycleState).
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

  Widget _yaklasanlar() {
    final l = context.l10n;
    if (_slotlar.isEmpty) return const SizedBox.shrink();
    final dil = Localizations.localeOf(context).languageCode;
    final saat = DateFormat('HH:mm');
    final gun = DateFormat('EEE', Localizations.localeOf(context).toString());
    final simdi = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Baslik(l.ayetDuvarUpcoming, Icons.schedule_rounded),
        _Kart(
          child: Column(
            children: [
              for (final (i, s) in _slotlar.take(6).indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 58,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.zaman.isAfter(simdi) ? saat.format(s.zaman) : l.ayetDuvarNow,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: s.zaman.isAfter(simdi) ? AppColors.text : AppColors.goldDark,
                              ),
                            ),
                            Text(
                              gun.format(s.zaman),
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AyetDuvarService.vakitEtiketi(s.vakit),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                            Text(s.ayet.kaynak(dil), style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      Icon(
                        s.fotograf == null ? Icons.wb_twilight_rounded : Icons.photo_rounded,
                        size: 18,
                        color: AppColors.sage,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Telefon çerçevesi içinde sıradaki duvar kâğıdı + tanıtım metni.
class _OnizlemeKart extends StatelessWidget {
  const _OnizlemeKart({required this.png, required this.slot});

  final Uint8List? png;
  final DuvarSlotu? slot;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Telefon çerçevesi
          Container(
            width: 128,
            height: 128 * 2.1,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0xFF0A0F0E),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.5), width: 1.2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: png == null
                  ? const ColoredBox(
                      color: AppColors.emerald800,
                      child: Center(child: Icon(Icons.auto_awesome_rounded, color: AppColors.goldLight, size: 32)),
                    )
                  : Image.memory(png!, fit: BoxFit.cover, gaplessPlayback: true),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.ayetDuvarTitle,
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 36,
                  height: 2,
                  decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(height: 10),
                Text(
                  l.ayetDuvarIntro,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13.5, height: 1.5),
                ),
                if (slot != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    l.ayetDuvarPreview,
                    style: const TextStyle(color: AppColors.goldLight, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${AyetDuvarService.vakitEtiketi(slot!.vakit)} · ${slot!.ayet.kaynak(Localizations.localeOf(context).languageCode)}',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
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

class _Kart extends StatelessWidget {
  const _Kart({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _Rozet extends StatelessWidget {
  const _Rozet(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(13)),
    child: Icon(icon, color: AppColors.goldLight, size: 22),
  );
}

class _Baslik extends StatelessWidget {
  const _Baslik(this.text, this.icon);

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 4),
    child: Row(
      children: [
        Icon(icon, size: 17, color: AppColors.primary),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primary),
        ),
      ],
    ),
  );
}

class _Not extends StatelessWidget {
  const _Not({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(16)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.goldDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.text)),
        ),
      ],
    ),
  );
}
