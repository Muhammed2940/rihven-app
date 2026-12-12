import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:share_plus/share_plus.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../otelim/services/otelim_service.dart';
import '../data/acente_katilim_service.dart';

/// Acente admini paneli: tek kullanımlık, süreli katılım kodları ve bekleyen katılım talepleri.
/// Talebe dokununca başvuranın ayrıntıları açılır; onay/ret oradan ya da satırdan yapılır.
/// Onaylanan bireysel kullanıcıya sefer/otel/oda Kullanıcılar ekranından atanır.
class KatilimTalepleriCard extends StatefulWidget {
  final String agencyId;
  const KatilimTalepleriCard({super.key, required this.agencyId});

  @override
  State<KatilimTalepleriCard> createState() => _KatilimTalepleriCardState();
}

class _KatilimTalepleriCardState extends State<KatilimTalepleriCard> {
  final _svc = AcenteKatilimService.instance;
  late final Stream<List<KatilimTalebi>> _talepler = _svc.bekleyenler(widget.agencyId);
  late final Stream<List<KatilimKodu>> _kodlar = _svc.aktifKodlar(widget.agencyId);
  Timer? _saat;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Kalan süre yazısı ve süresi dolan kodun listeden düşmesi için.
    _saat = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _saat?.cancel();
    super.dispose();
  }

  Future<String> _acenteAdi() async {
    try {
      final d = await FirebaseFirestore.instance.collection('agencies').doc(widget.agencyId).get();
      final n = (d.data()?['name'] as String?)?.trim() ?? '';
      if (n.isNotEmpty) return n;
    } catch (_) {}
    return widget.agencyId;
  }

  String _sureAdi(Duration d) {
    final l = context.l10n;
    if (d.inDays >= 7) return l.katilimDur7d;
    if (d.inDays >= 3) return l.katilimDur3d;
    if (d.inHours >= 24) return l.katilimDur24h;
    return l.katilimDur1h;
  }

  String _kalan(DateTime bitis) {
    final l = context.l10n;
    final k = bitis.difference(DateTime.now());
    if (k.inDays >= 1) return l.katilimLeftDays(k.inDays);
    if (k.inHours >= 1) return l.katilimLeftHours(k.inHours);
    return l.katilimLeftMinutes(k.inMinutes < 1 ? 1 : k.inMinutes);
  }

  Future<void> _kodUret() async {
    final l = context.l10n;
    final notC = TextEditingController();
    var sure = AcenteKatilimService.sureler[1];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(l.katilimNewCodeTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.katilimNewCodeBody, style: const TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.35)),
                const SizedBox(height: 14),
                TextField(
                  controller: notC,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: l.katilimNoteLabel, hintText: l.katilimNoteHint),
                ),
                const SizedBox(height: 4),
                Text(l.katilimDuration, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in AcenteKatilimService.sureler)
                      ChoiceChip(
                        label: Text(_sureAdi(s)),
                        selected: sure == s,
                        onSelected: (_) => setD(() => sure = s),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.commonCancel)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.katilimCreateCode)),
          ],
        ),
      ),
    );
    final not = notC.text;
    notC.dispose();
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final kod = await _svc.kodOlustur(widget.agencyId, await _acenteAdi(), sure: sure, not: not);
      await Clipboard.setData(ClipboardData(text: kod));
      GlobalSnackbar.showSuccess('$kod · ${l.katilimCopied}');
    } catch (e) {
      debugPrint('Katılım kodu üretilemedi: $e');
      GlobalSnackbar.showError(l.katilimFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _kodIptal(KatilimKodu k) async {
    final l = context.l10n;
    try {
      await _svc.kodSil(k.kod);
      GlobalSnackbar.showInfo(l.katilimCodeCanceled);
    } catch (e) {
      debugPrint('Kod iptali: $e');
      GlobalSnackbar.showError(l.katilimFailed);
    }
  }

  Future<void> _onayla(KatilimTalebi t) async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      await _svc.onayla(t, widget.agencyId);
      GlobalSnackbar.showSuccess(l.katilimApprovedAdmin(t.userName));
    } catch (e) {
      debugPrint('Katılım onayı: $e');
      GlobalSnackbar.showError(l.katilimFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reddet(KatilimTalebi t) async {
    setState(() => _busy = true);
    try {
      await _svc.reddet(t.uid);
    } catch (e) {
      debugPrint('Katılım reddi: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ayrinti(KatilimTalebi t) async {
    final l = context.l10n;
    final dil = Localizations.localeOf(context).toLanguageTag();
    String tarih(DateTime? d, {bool saat = true}) =>
        d == null ? '' : DateFormat(saat ? 'd MMMM y, HH:mm' : 'd MMMM y', dil).format(d);
    const dilAdlari = {'tr': 'Türkçe', 'en': 'English', 'ar': 'العربية'};
    final saglayici = switch (t.saglayici) {
      'google' || 'google.com' => 'Google',
      'apple' || 'apple.com' => 'Apple',
      final s => s,
    };
    final secim = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.primaryLight,
                    child: Text(
                      t.userName.trim().isEmpty ? '?' : t.userName.trim()[0].toUpperCase(),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.userName,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text)),
                        Text(l.katilimDetailTitle, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _bilgi(Icons.alternate_email_rounded, l.katilimDetailEmail, t.email, kopyala: true),
              _bilgi(Icons.call_rounded, l.katilimDetailPhone, t.telefon, tel: true),
              _bilgi(Icons.login_rounded, l.katilimDetailProvider, saglayici),
              _bilgi(Icons.wc_rounded, l.katilimDetailGender, t.cinsiyet),
              _bilgi(Icons.cake_rounded, l.katilimDetailBirth, t.dogumTarihi),
              _bilgi(Icons.translate_rounded, l.katilimDetailLang, dilAdlari[t.dil] ?? t.dil),
              _bilgi(Icons.person_add_alt_1_rounded, l.katilimDetailAccount, tarih(t.hesapAcilis, saat: false)),
              _bilgi(Icons.schedule_rounded, l.katilimDetailRequested, tarih(t.createdAt)),
              _bilgi(Icons.key_rounded, l.katilimDetailCode, t.kod),
              _bilgi(Icons.sticky_note_2_rounded, l.katilimDetailNote, t.kodNotu),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(12)),
                child: Text(l.katilimDetailCheck, style: const TextStyle(fontSize: 12.5, color: AppColors.text, height: 1.4)),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(c, false),
                      icon: const Icon(Icons.close_rounded),
                      label: Text(l.katilimReject),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pop(c, true),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(l.katilimApprove),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || secim == null) return;
    secim ? await _onayla(t) : await _reddet(t);
  }

  Widget _bilgi(IconData ikon, String etiket, String deger, {bool tel = false, bool kopyala = false}) {
    if (deger.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(ikon, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(etiket, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                SelectableText(deger, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
              ],
            ),
          ),
          if (tel)
            IconButton(
              tooltip: etiket,
              onPressed: () => telefonAc(context, deger),
              icon: const Icon(Icons.phone_forwarded_rounded, color: AppColors.primary),
            ),
          if (kopyala)
            IconButton(
              tooltip: context.l10n.katilimCopy,
              onPressed: () => Clipboard.setData(ClipboardData(text: deger)),
              icon: const Icon(Icons.copy_rounded, size: 20, color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }

  Widget _kodSatiri(KatilimKodu k) {
    final l = context.l10n;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(k.kod,
                    style: const TextStyle(
                        fontSize: 21, letterSpacing: 5, fontWeight: FontWeight.w800, color: AppColors.text)),
                Text(
                  [if (k.not.isNotEmpty) k.not, if (k.expiresAt != null) _kalan(k.expiresAt!)].join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded, size: 21),
            onPressed: () => SharePlus.instance.share(ShareParams(text: l.katilimCopyCodeText(k.kod))),
          ),
          IconButton(
            tooltip: l.katilimCopy,
            icon: const Icon(Icons.copy_rounded, size: 21),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: k.kod));
              GlobalSnackbar.showInfo(l.katilimCopied);
            },
          ),
          IconButton(
            tooltip: l.katilimCancelCode,
            icon: const Icon(Icons.delete_outline_rounded, size: 21, color: AppColors.textMuted),
            onPressed: () => _kodIptal(k),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.group_add_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l.katilimAdminTitle,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.text)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(l.katilimAdminBody, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.35)),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _kodUret,
              icon: const Icon(Icons.add_circle_outline),
              label: Text(l.katilimNewCode),
            ),
            StreamBuilder<List<KatilimKodu>>(
              stream: _kodlar,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(minHeight: 2));
                }
                final list = snap.data!.where((k) => !k.suresiDoldu).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    Text(list.isEmpty ? l.katilimNoCode : l.katilimActiveCodes,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                    for (final k in list) _kodSatiri(k),
                  ],
                );
              },
            ),
            const Divider(height: 28),
            StreamBuilder<List<KatilimTalebi>>(
              stream: _talepler,
              builder: (context, snap) {
                final list = snap.data ?? const <KatilimTalebi>[];
                if (list.isEmpty) {
                  return Text(l.katilimNoRequests, style: const TextStyle(color: AppColors.textMuted));
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l.katilimRequestsTitle, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.text)),
                    Text(l.katilimTapHint, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    for (final t in list)
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _busy ? null : () => _ayrinti(t),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 18,
                                backgroundColor: AppColors.primaryLight,
                                child: Icon(Icons.person_rounded, color: AppColors.primary, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t.userName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(
                                      [if (t.kodNotu.isNotEmpty) t.kodNotu, if (t.email.isNotEmpty) t.email].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: l.katilimReject,
                                onPressed: _busy ? null : () => _reddet(t),
                                icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                              ),
                              FilledButton(
                                onPressed: _busy ? null : () => _onayla(t),
                                child: Text(l.katilimApprove),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
