import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../providers/paket_fiyat_provider.dart';
import '../providers/personal_plan_provider.dart';
import '../services/magaza_odeme_service.dart';

/// Sepete giden animasyonlu geçiş: aşağıdan kayarak ve belirerek açılır;
/// paket ikonu [Hero] ile kartın üstünden özet kartına uçar.
Route<bool> sepetRoute(SepetArgs args) => PageRouteBuilder<bool>(
      transitionDuration: const Duration(milliseconds: 520),
      reverseTransitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, _, _) => SepetScreen(args: args),
      transitionsBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    );

class SepetArgs {
  final PaketId id;
  final IconData icon;
  final String name;

  /// Mağaza fiyatı yüklenemezse gösterilecek metin (paketler.json).
  final String fallbackPrice;
  final String? period;

  const SepetArgs({required this.id, required this.icon, required this.name, required this.fallbackPrice, this.period});

  String get heroTag => 'paket-icon-${id.name}';
}

/// Sepet: paket, süre ve mağaza fiyatı; "Satın Al" App Store / Google Play penceresini açar.
/// Ödeme mağazada alınır, sunucu doğrulayınca paket açılır ([MagazaOdemeService]).
/// Full Umre mağazadan satılmaz: "Talep Oluştur" (yönetici iletişime geçer).
class SepetScreen extends StatefulWidget {
  final SepetArgs args;

  const SepetScreen({super.key, required this.args});

  @override
  State<SepetScreen> createState() => _SepetScreenState();
}

class _SepetScreenState extends State<SepetScreen> {
  bool _fullGonderiliyor = false;
  bool _fullTamam = false;

  bool get _full => widget.args.id == PaketId.full;

  @override
  void initState() {
    super.initState();
    paketFiyat.yukle();
    magazaOdeme.durumuSifirla();
    if (!_full && !magazaOdeme.urunHazir(widget.args.id)) magazaOdeme.urunleriYukle();
    magazaOdeme.addListener(_izle);
  }

  @override
  void dispose() {
    magazaOdeme.removeListener(_izle);
    super.dispose();
  }

  /// Başarıda sepet kapanır (paket ekranı Yolculuk Bilgilerim'i açar); hatada mesaj.
  void _izle() {
    if (!mounted || magazaOdeme.islemdeki != widget.args.id) return;
    final l = context.l10n;
    switch (magazaOdeme.durum) {
      case OdemeDurum.basarili:
        Future<void>.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) Navigator.of(context).pop(true);
        });
      case OdemeDurum.hata:
        GlobalSnackbar.showError(switch (magazaOdeme.hataKodu) {
          'network' => l.sepetErrNetwork,
          'full_exists' => l.sepetErrFull,
          'used_by_other' || 'account' => l.sepetErrUsed,
          _ => l.sepetErrGeneric,
        });
        magazaOdeme.durumuSifirla();
      default:
        break;
    }
  }

  Future<void> _fullTalep() async {
    setState(() => _fullGonderiliyor = true);
    try {
      await personalPlan.requestFull();
      if (mounted) setState(() => _fullTamam = true);
      await Future<void>.delayed(const Duration(milliseconds: 1700));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('Full talebi açılamadı: $e');
      if (mounted) GlobalSnackbar.showError(context.l10n.sepetErrGeneric);
    } finally {
      if (mounted) setState(() => _fullGonderiliyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([magazaOdeme, paketFiyat]),
      builder: (context, _) {
        final mine = magazaOdeme.islemdeki == widget.args.id;
        final d = mine ? magazaOdeme.durum : OdemeDurum.bos;
        final mesgul = d == OdemeDurum.magazada || d == OdemeDurum.dogrulaniyor || _fullGonderiliyor;
        final Widget govde;
        if (_fullTamam) {
          govde = _Durum(key: const ValueKey('fullok'), icon: Icons.check_rounded, title: l.sepetFullRequested, body: l.odemeSuccessFull);
        } else if (d == OdemeDurum.basarili) {
          govde = _Durum(key: const ValueKey('ok'), icon: Icons.check_rounded, title: l.odemeSuccess, body: l.odemeSuccessBody);
        } else if (d == OdemeDurum.dogrulaniyor) {
          govde = _Durum(key: const ValueKey('dog'), icon: null, title: l.sepetVerifying, body: l.sepetVerifyingBody);
        } else if (d == OdemeDurum.bekliyor) {
          govde = _Durum(
            key: const ValueKey('bek'),
            icon: Icons.hourglass_top_rounded,
            title: l.sepetPending,
            body: l.sepetPendingBody,
          );
        } else {
          govde = _ozet(context, mesgul: mesgul);
        }
        return PopScope(
          canPop: !mesgul,
          child: Scaffold(
            appBar: AppBar(title: Text(l.sepetTitle), automaticallyImplyLeading: !mesgul),
            body: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(anim), child: child),
              ),
              child: govde,
            ),
          ),
        );
      },
    );
  }

  Widget _ozet(BuildContext context, {required bool mesgul}) {
    final l = context.l10n;
    final a = widget.args;
    final user = context.watch<AppStateProvider>().currentUser;
    final bireysel = user?.isKisiselHesap ?? false;
    final storePrice = magazaOdeme.fiyat(a.id);
    final dil = Localizations.localeOf(context).languageCode;
    final listeFiyati = paketFiyat.goster(a.id, dil, a.fallbackPrice);
    final fiyat = _full ? listeFiyati : (storePrice ?? listeFiyati);
    final hazir = _full || magazaOdeme.urunHazir(a.id);
    final uzatma = !_full && personalPlan.hasPaidPackage && !personalPlan.awaitingApproval;
    final ios = !kIsWeb && Platform.isIOS;

    return ListView(
      key: const ValueKey('ozet'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // Özet kartı: profil başlığının yeşil degradesi.
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 6)),
            ],
          ),
          child: Row(
            children: [
              Hero(
                tag: a.heroTag,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(a.icon, color: Colors.white, size: 30),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
                    if (a.period != null) ...[
                      const SizedBox(height: 4),
                      Text(a.period!, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        InfoSectionLabel(l.sepetTitle, icon: Icons.shopping_bag_rounded),
        InfoCardBox(
          child: Column(
            children: [
              _satir(l.odemeRowPackage, a.name),
              if (a.period != null) _satir(l.odemeRowPeriod, a.period!),
              if (!_full) _satir(l.sepetRowUsage, l.sepetUsageValue),
              const Divider(height: 22, color: AppColors.divider),
              _satir(l.odemeRowTotal, fiyat, strong: true),
            ],
          ),
        ),
        if (_full) ...[
          InfoNote(l.sepetFullNote, icon: Icons.support_agent_rounded),
        ] else ...[
          if (uzatma) InfoNote(l.sepetExtendNote, icon: Icons.update_rounded),
          InfoNote(l.sepetNoWithdrawal, icon: Icons.bolt_rounded),
          InfoNote(ios ? l.sepetStoreNoteIos : l.sepetStoreNoteAndroid, icon: Icons.lock_rounded),
          if (!hazir) InfoNote(l.sepetStoreUnavailable, warning: true),
        ],
        if (!bireysel) InfoNote(l.sepetIndividualOnly, warning: true),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: mesgul || !bireysel || !hazir
              ? null
              : _full
                  ? _fullTalep
                  : () => magazaOdeme.satinAl(a.id),
          icon: mesgul
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Icon(_full ? Icons.send_rounded : Icons.shopping_cart_checkout_rounded),
          label: Text(_full ? l.sepetFullRequest : l.sepetBuy(fiyat)),
        ),
        if (!_full && !hazir) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: magazaOdeme.urunleriYukle,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l.sepetRetry),
          ),
        ],
      ],
    );
  }

  Widget _satir(String k, String v, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(k, style: const TextStyle(fontSize: 14, color: AppColors.textMuted))),
            const SizedBox(width: 12),
            Flexible(
              flex: 2,
              child: Text(
                v,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: strong ? 20 : 14.5,
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                  color: strong ? AppColors.primary : AppColors.text,
                ),
              ),
            ),
          ],
        ),
      );
}

/// İşleniyor / bekliyor / başarılı görünümü: ortada büyüyerek gelen yuvarlak.
class _Durum extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String body;

  const _Durum({super.key, required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 650),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  color: icon == null ? AppColors.primaryLight : AppColors.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: AppColors.primary.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 6)),
                  ],
                ),
                child: icon == null
                    ? const Padding(
                        padding: EdgeInsets.all(30),
                        child: CircularProgressIndicator(strokeWidth: 4, color: AppColors.primary),
                      )
                    : Icon(icon, color: Colors.white, size: 60),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.text),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
