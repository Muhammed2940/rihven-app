import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../splash/providers/splash_provider.dart';
import '../data/acente_katilim_service.dart';

/// Bireysel kullanıcı: "Acenteme katıl". Acentenin verdiği 6 haneli kodu girer, acente adını
/// görür, katılım talebi gönderir; acente onaylayınca hesap acenteye bağlanır (oturum yenilenir).
/// Bağlıyken acentenin adı ve "Acenteden ayrıl".
class AcenteKatilScreen extends StatefulWidget {
  const AcenteKatilScreen({super.key});

  @override
  State<AcenteKatilScreen> createState() => _AcenteKatilScreenState();
}

class _AcenteKatilScreenState extends State<AcenteKatilScreen> {
  final _svc = AcenteKatilimService.instance;
  final _kod = TextEditingController();
  ({String agencyId, String agencyName, String not})? _bulunan;
  bool _busy = false;
  StreamSubscription<String>? _acenteSub;
  String _bilinenAcente = '';

  @override
  void initState() {
    super.initState();
    final u = context.read<AppStateProvider>().currentUser;
    if (u == null) return;
    _bilinenAcente = u.agencyId ?? '';
    // Onay gelince (users.agency_id doldu) oturum yeniden yüklenir.
    _acenteSub = _svc.acentem(u.id).listen((a) async {
      if (a == _bilinenAcente) return;
      _bilinenAcente = a;
      if (!mounted) return;
      await _oturumuYenile();
      if (a.isNotEmpty && mounted) GlobalSnackbar.showSuccess(context.l10n.katilimApproved);
    });
  }

  @override
  void dispose() {
    _acenteSub?.cancel();
    _kod.dispose();
    super.dispose();
  }

  Future<void> _oturumuYenile() async {
    final app = context.read<AppStateProvider>();
    try {
      await context.read<SplashProvider>().userCheck(app);
    } catch (e) {
      debugPrint('Katılım sonrası oturum yenilenemedi: $e');
    }
  }

  Future<void> _bul() async {
    final kod = _kod.text.trim().toUpperCase();
    if (!AcenteKatilimService.kodBicimi.hasMatch(kod)) {
      GlobalSnackbar.showError(context.l10n.katilimCodeInvalid);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await _svc.kodBul(kod);
      if (!mounted) return;
      if (r == null) {
        GlobalSnackbar.showError(context.l10n.katilimCodeNotFound);
      }
      setState(() => _bulunan = r);
    } catch (e) {
      debugPrint('Katılım kodu: $e');
      GlobalSnackbar.showError(context.l10n.katilimFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _gonder() async {
    final u = context.read<AppStateProvider>().currentUser;
    final b = _bulunan;
    if (u == null || b == null) return;
    setState(() => _busy = true);
    try {
      await _svc.talepEt(u,
          kod: _kod.text.trim().toUpperCase(),
          agencyId: b.agencyId,
          agencyName: b.agencyName,
          kodNotu: b.not,
          dil: Localizations.localeOf(context).languageCode);
      if (mounted) GlobalSnackbar.showSuccess(context.l10n.katilimSent);
    } catch (e) {
      debugPrint('Katılım talebi: $e');
      if (mounted) GlobalSnackbar.showError(context.l10n.katilimFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ayril(String uid) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.katilimLeaveTitle),
        content: Text(l.katilimLeaveBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.katilimLeave),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _svc.ayril(uid);
    } catch (e) {
      debugPrint('Acenteden ayrılma: $e');
      if (mounted) GlobalSnackbar.showError(l.katilimFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final u = context.watch<AppStateProvider>().currentUser;
    return Scaffold(
      appBar: AppBar(title: Text(l.bireyselJoinAgency)),
      body: u == null
          ? const SizedBox.shrink()
          : StreamBuilder<KatilimTalebi?>(
              stream: _svc.talebim(u.id),
              builder: (context, snap) {
                final talep = snap.data;
                final bagli = (u.agencyId ?? '').isNotEmpty;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    if (bagli)
                      _durumKarti(
                        icon: Icons.verified_rounded,
                        baslik: l.katilimLinkedTitle,
                        metin: l.katilimLinkedBody,
                        alt: OutlinedButton.icon(
                          onPressed: _busy ? null : () => _ayril(u.id),
                          icon: const Icon(Icons.logout_rounded),
                          label: Text(l.katilimLeave),
                          style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                        ),
                      )
                    else if (talep != null)
                      _durumKarti(
                        icon: Icons.hourglass_top_rounded,
                        baslik: l.katilimPendingTitle(talep.agencyName),
                        metin: l.katilimPendingBody,
                        alt: TextButton.icon(
                          onPressed: _busy ? null : () => _svc.geriCek(u.id),
                          icon: const Icon(Icons.close_rounded),
                          label: Text(l.katilimWithdraw),
                          style: TextButton.styleFrom(foregroundColor: AppColors.error),
                        ),
                      )
                    else ...[
                      Text(l.katilimIntro, style: const TextStyle(color: AppColors.textMuted, height: 1.45)),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _kod,
                        textCapitalization: TextCapitalization.characters,
                        inputFormatters: [
                          TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
                          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                          LengthLimitingTextInputFormatter(6),
                        ],
                        onChanged: (_) {
                          if (_bulunan != null) setState(() => _bulunan = null);
                        },
                        onSubmitted: (_) => _bul(),
                        style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w700),
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          labelText: l.katilimCodeLabel,
                          hintText: 'HKZ7Q2',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_bulunan == null)
                        ElevatedButton.icon(
                          onPressed: _busy ? null : _bul,
                          icon: const Icon(Icons.search_rounded),
                          label: Text(l.katilimFind),
                        )
                      else ...[
                        InfoCardBox(
                          child: Row(
                            children: [
                              const InfoIconBadge(Icons.business_rounded),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _bulunan!.agencyName,
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _busy ? null : _gonder,
                          icon: const Icon(Icons.send_rounded),
                          label: Text(l.katilimSend),
                        ),
                      ],
                      const SizedBox(height: 16),
                      InfoNote(l.katilimNote, icon: Icons.info_outline_rounded),
                    ],
                  ],
                );
              },
            ),
    );
  }

  Widget _durumKarti({required IconData icon, required String baslik, required String metin, required Widget alt}) {
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoIconBadge(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(baslik, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(metin, style: const TextStyle(color: AppColors.textMuted, height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          alt,
        ],
      ),
    );
  }
}
