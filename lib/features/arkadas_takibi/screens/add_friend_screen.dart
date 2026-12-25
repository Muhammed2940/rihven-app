import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../shops/screens/qr_scanner_screen.dart';
import '../models/arkadas_models.dart';
import '../providers/arkadas_takibi_provider.dart';

/// Arkadaş ekleme: QR'ımı göster (süreli, tek kullanımlık) / QR okut / kod.
/// QR yüz yüze, internetsiz de çalışır; istek Bluetooth veya yerel ağla da ulaşır.
/// Kod yalnız internet varken çalışır. Her iki yolda da karşı taraf onaylamadan
/// konum paylaşılmaz.
class AddFriendScreen extends StatefulWidget {
  const AddFriendScreen({super.key});

  @override
  State<AddFriendScreen> createState() => _AddFriendScreenState();
}

class _AddFriendScreenState extends State<AddFriendScreen> {
  FriendQr? _qr;
  FriendInvite? _code;
  Timer? _timer;
  bool _busy = false;
  final _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _newQr());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final q = _qr;
      if (q != null && DateTime.now().isAfter(q.expiresAt)) {
        _newQr();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _newQr() async {
    final p = context.read<ArkadasTakibiProvider>();
    final old = _qr;
    final q = await p.createInvite();
    // Süresi dolan davetin sunucu kaydı temizlenir (yerel kayıt geç gelen istek için kısa süre kalır).
    if (old != null) unawaited(p.retireInvite(old.inviteId));
    if (mounted) setState(() => _qr = q);
  }

  Future<void> _makeCode() async {
    final p = context.read<ArkadasTakibiProvider>();
    setState(() => _busy = true);
    final inv = await p.createCodeInvite();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _code = inv;
    });
    if (inv == null) GlobalSnackbar.showError(context.l10n.arkadasCodeNeedsOnline);
  }

  Future<void> _submit(String raw) async {
    final p = context.read<ArkadasTakibiProvider>();
    final l = context.l10n;
    setState(() => _busy = true);
    final err = await p.addFromQrOrCode(raw);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (err) {
      case null:
        GlobalSnackbar.showSuccess(l.arkadasRequestSent);
        Navigator.of(context).pop();
      case 'self':
        GlobalSnackbar.showError(l.arkadasErrSelf);
      case 'expired':
        GlobalSnackbar.showError(l.arkadasErrExpired);
      case 'exists':
        GlobalSnackbar.showInfo(l.arkadasErrExists);
      case 'needOnline':
        GlobalSnackbar.showError(l.arkadasCodeNeedsOnline);
      case 'codeNotFound':
        GlobalSnackbar.showError(l.arkadasErrCode);
      default:
        GlobalSnackbar.showError(l.arkadasErrInvalid);
    }
  }

  Future<void> _scan() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => QrScannerScreen(hint: context.l10n.arkadasScanHint)),
    );
    if (raw != null && mounted) await _submit(raw);
  }

  String _left(DateTime until) {
    final s = until.difference(DateTime.now()).inSeconds.clamp(0, 3600);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.watch<ArkadasTakibiProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(l.arkadasAddFriend)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(l.arkadasAddIntro, style: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.textMuted)),
          const SizedBox(height: 14),
          InfoCardBox(
            child: Column(
              children: [
                InfoSectionLabel(l.arkadasMyQr, icon: Icons.qr_code_2_rounded),
                if (_qr == null)
                  const Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())
                else ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: QrImageView(data: _qr!.encode(), size: 230, backgroundColor: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  Text(l.arkadasQrValid(_left(_qr!.expiresAt)),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary)),
                  const SizedBox(height: 4),
                  Text(l.arkadasQrNote, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                  const SizedBox(height: 8),
                  Center(
                    child: InfoChip(
                      l.arkadasFingerprint(fingerprintOf(context.read<ArkadasTakibiProvider>().engine.identity.pub)),
                      icon: Icons.verified_user_outlined,
                    ),
                  ),
                  TextButton.icon(onPressed: _newQr, icon: const Icon(Icons.refresh_rounded), label: Text(l.arkadasQrRenew)),
                ],
              ],
            ),
          ),
          InfoCardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InfoSectionLabel(l.arkadasScanTitle, icon: Icons.qr_code_scanner_rounded),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : _scan,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: Text(l.arkadasScanButton),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 9,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\- ]'))],
                  decoration: InputDecoration(
                    labelText: l.arkadasCodeLabel,
                    hintText: 'ABCD-2345',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.send_rounded),
                      onPressed: _busy ? null : () => _submit(_codeCtrl.text),
                    ),
                  ),
                  onSubmitted: _busy ? null : _submit,
                ),
                if (!p.online) InfoNote(l.arkadasCodeOfflineNote, warning: true),
              ],
            ),
          ),
          InfoCardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InfoSectionLabel(l.arkadasMyCode, icon: Icons.password_rounded),
                if (_code != null && _code!.isValid()) ...[
                  Center(
                    child: SelectableText(
                      '${_code!.code!.substring(0, 4)}-${_code!.code!.substring(4)}',
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 3, color: AppColors.text),
                    ),
                  ),
                  Center(
                    child: Text(l.arkadasQrValid(_left(_code!.expiresAt)),
                        style: const TextStyle(fontSize: 13, color: AppColors.primary)),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(l.arkadasMyCodeSub, style: const TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.textMuted)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy || !p.online ? null : _makeCode,
                  icon: const Icon(Icons.key_rounded),
                  label: Text(l.arkadasMakeCode),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
