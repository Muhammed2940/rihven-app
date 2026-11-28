import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../common/services/auth_api_service.dart';
import '../../../common/services/google_auth_service.dart';
import '../../../common/widgets/language_picker.dart';
import '../../../core/config/auth_api_config.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../models/user_model.dart';
import '../providers/login_provider.dart';
import 'kayit_tamamla.dart';
import '../widgets/apple_sign_in_button.dart';
import '../widgets/google_sign_in_button.dart';
import '../widgets/kvkk_dialog.dart';
import '../widgets/login_button.dart';
import '../widgets/user_type_selector.dart';

/// Giriş ekranı: giriş tipi + KVKK onayı ile Kullanıcı ID + gizli bilgi
/// - AUTH_API açıkken: PIN (misafir) / şifre (yönetici), PHP servisi,
/// - AUTH_API kapalıyken (Firebase kimlik modu): herkes için şifre, Firebase Auth.
/// TC ile giriş yoktur. Esnaf her iki durumda da dükkan kodu + PIN ile girer.
/// Başarılı girişten sonra AppWrapper kullanıcı tipine göre ekranı değiştirir.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _pinController = TextEditingController();
  final _loginIdController = TextEditingController();
  final _secretController = TextEditingController();
  bool _pinVisible = false;
  bool _secretVisible = false;
  String _userType = UserType.misafir;
  bool _kvkkAccepted = false;

  late final AnimationController _controller;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _codeController.dispose();
    _pinController.dispose();
    _loginIdController.dispose();
    _secretController.dispose();
    super.dispose();
  }

  bool get _isMerchant => _userType == UserType.esnaf;

  bool get _usesPin => AuthApiService.usesPin(_userType);

  String? _validateLoginId(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return context.l10n.authFieldRequired;
    if (!AuthApiService.loginIdPattern.hasMatch(s)) return context.l10n.authApiLoginIdError;
    return null;
  }

  String? _validateSecret(String? v) {
    final s = v ?? '';
    if (s.isEmpty) return context.l10n.authFieldRequired;
    if (_usesPin) return AuthApiService.pinPattern.hasMatch(s) ? null : context.l10n.authApiPinError;
    return s.length >= AuthApiService.minPasswordLength ? null : context.l10n.authApiPasswordError;
  }

  void _showForgot() {
    final t = context.l10n;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.support_agent_rounded, color: AppColors.primary, size: 36),
        title: Text(t.authApiForgotTitle, textAlign: TextAlign.center),
        content: Text(authApiEnabled ? t.authApiForgotBody : t.authFbForgotBody, style: const TextStyle(height: 1.4)),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx),
            child: Text(t.authApiOk),
          ),
        ],
      ),
    );
  }

  String? _validateCode(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return context.l10n.authFieldRequired;
    if (!RegExp(r'^[A-Z2-9]{6}$').hasMatch(s)) return context.l10n.esnafLoginCodeError;
    return null;
  }

  String? _validatePin(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return context.l10n.authFieldRequired;
    if (!RegExp(r'^[0-9]{6}$').hasMatch(s)) return context.l10n.esnafLoginPinError;
    return null;
  }

  Future<void> _openKvkk() async {
    final accepted = await KvkkDialog.show(context);
    if (!mounted) return;
    setState(() => _kvkkAccepted = accepted);
  }

  /// Bireysel (Google) giriş. KVKK onayı yeni hesapta Kayıt Tamamla ekranında alınır;
  /// kayıtlı hesap onayı zaten vermiştir.
  Future<void> _appleLogin() async {
    final login = context.read<LoginProvider>();
    final ok = await login.handleAppleLogin(appState: context.read<AppStateProvider>());
    if (ok || !mounted) return;
    final pending = login.pendingGoogleUser;
    if (pending == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => KayitTamamlaScreen(googleUser: pending)),
    );
  }

  Future<void> _googleLogin() async {
    FocusScope.of(context).unfocus();
    final login = context.read<LoginProvider>();
    final ok = await login.handleGoogleLogin(appState: context.read<AppStateProvider>());
    if (ok || !mounted) return;
    final pending = login.pendingGoogleUser;
    if (pending == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => KayitTamamlaScreen(googleUser: pending)),
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_kvkkAccepted) {
      GlobalSnackbar.showError(context.l10n.authKvkkRequired);
      return;
    }
    if (_isMerchant) {
      await context.read<LoginProvider>().handleMerchantLogin(
            code: _codeController.text,
            pin: _pinController.text,
            appState: context.read<AppStateProvider>(),
          );
      return;
    }
    final login = context.read<LoginProvider>();
    if (authApiEnabled) {
      await login.handleApiLogin(
        loginId: _loginIdController.text.trim().toUpperCase(),
        secret: _secretController.text,
        userType: _userType,
        appState: context.read<AppStateProvider>(),
      );
      return;
    }
    await login.handleFirebaseIdLogin(
      loginId: _loginIdController.text.trim().toUpperCase(),
      password: _secretController.text,
      userType: _userType,
      appState: context.read<AppStateProvider>(),
    );
  }

  /// Giriş ekranına özel alan görünümü: beyaz, yuvarlak, ince altın kenar (tasarım: logingörselparçaları).
  InputDecoration _field(String label, IconData icon, {Widget? suffix, String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(start: 14, end: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: LoginRenk.yesil),
              const SizedBox(width: 10),
              Container(width: 1, height: 24, color: LoginRenk.kenar),
            ],
          ),
        ),
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: LoginRenk.kenar),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: LoginRenk.kenar),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: LoginRenk.altin, width: 1.6),
        ),
      );

  Widget _goz(bool visible, VoidCallback toggle) => IconButton(
        tooltip: visible ? context.l10n.authApiHideSecret : context.l10n.authApiShowSecret,
        icon: Icon(visible ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: LoginRenk.yesil),
        onPressed: toggle,
      );

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final l = context.l10n;
    final loading = context.watch<LoginProvider>().isLoading;
    return Scaffold(
      backgroundColor: LoginRenk.krem,
      body: Stack(
        children: [
          // Harem fotoğrafı: ekranın üst yarısı, alta doğru kreme yumuşak geçiş.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: w * 1.25,
            child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.72, 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: Image.asset('assets/images/login/arka_plan.jpg', fit: BoxFit.cover, alignment: Alignment.bottomCenter),
            ),
          ),
          // Fotoğrafın üstü açık: logo ve yazı okunsun diye krem bir pus.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: w * 0.95,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xF2F7F3EA), Color(0xCCF7F3EA), Color(0x00F7F3EA)],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
          ),
          // Üst kemer süsü
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: Image.asset('assets/images/login/ust_kemer.png', fit: BoxFit.fitWidth)),
          ),
          // Alt cami süsü
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: Image.asset('assets/images/login/alt_susleme.png', fit: BoxFit.fitWidth)),
          ),
          SafeArea(
            child: FadeTransition(
              opacity: _fade,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(24, 4, 24, w * 0.22),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Dil seçici: koyu yeşil hap, altın kenar (yeşil kemerin üstünde okunur).
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: LoginRenk.yesilKoyu,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: LoginRenk.altin, width: 1.4),
                            ),
                            child: const LanguageButton(color: Colors.white),
                          ),
                        ),
                      ),
                      Center(
                        child: Image.asset('assets/images/login/logo.png', width: w * 0.62, fit: BoxFit.contain),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l.authTagline,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18, height: 1.3, color: LoginRenk.yazi, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                      const _AltinAyrac(),
                      // Fotoğraftaki Kâbe görünsün.
                      SizedBox(height: w * 0.36),
                      UserTypeSelector(
                        selectedType: _userType,
                        onChanged: (t) => setState(() {
                          // PIN ile şifre farklı biçimde; tip değişince gizli alan temizlenir.
                          if (t != _userType) _secretController.clear();
                          _userType = t;
                        }),
                      ),
                      const SizedBox(height: 20),
                      if (_isMerchant) ...[
                        TextFormField(
                          key: const ValueKey('esnaf-code'),
                          controller: _codeController,
                          keyboardType: TextInputType.visiblePassword,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            _UpperCaseFormatter(),
                            FilteringTextInputFormatter.allow(RegExp(r'[A-Z2-9]')),
                            LengthLimitingTextInputFormatter(6),
                          ],
                          validator: _validateCode,
                          decoration: _field(l.esnafLoginCodeLabel, Icons.storefront_outlined, hint: 'K7P2QX'),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const ValueKey('esnaf-pin'),
                          controller: _pinController,
                          obscureText: !_pinVisible,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          validator: _validatePin,
                          onFieldSubmitted: (_) => _submit(),
                          style: const TextStyle(fontSize: 16, color: AppColors.text, letterSpacing: 4),
                          decoration: _field(
                            l.esnafLoginPinLabel,
                            Icons.lock_outline,
                            suffix: _goz(_pinVisible, () => setState(() => _pinVisible = !_pinVisible)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l.esnafLoginHint,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.35),
                        ),
                      ] else ...[
                        TextFormField(
                          key: const ValueKey('api-login-id'),
                          controller: _loginIdController,
                          keyboardType: TextInputType.visiblePassword,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                            LengthLimitingTextInputFormatter(8),
                            TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
                          ],
                          validator: _validateLoginId,
                          decoration: _field(l.authApiLoginIdLabel, Icons.badge_outlined, hint: '1234567'),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: ValueKey(_usesPin ? 'api-pin' : 'api-password'),
                          controller: _secretController,
                          obscureText: !_secretVisible,
                          enableSuggestions: false,
                          autocorrect: false,
                          keyboardType: _usesPin ? TextInputType.number : TextInputType.visiblePassword,
                          textInputAction: TextInputAction.done,
                          inputFormatters: _usesPin
                              ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)]
                              : null,
                          validator: _validateSecret,
                          onFieldSubmitted: (_) => _submit(),
                          style: TextStyle(fontSize: 16, color: AppColors.text, letterSpacing: _usesPin ? 4 : 0.5),
                          decoration: _field(
                            _usesPin ? l.authApiPinLabel : l.authApiPasswordLabel,
                            Icons.lock_outline,
                            suffix: _goz(_secretVisible, () => setState(() => _secretVisible = !_secretVisible)),
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            onPressed: _showForgot,
                            child: Text(
                              authApiEnabled ? l.authApiForgot : l.authFbForgot,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: LoginRenk.yesil,
                                decoration: TextDecoration.underline,
                                decorationColor: LoginRenk.altin,
                              ),
                            ),
                          ),
                        ),
                      ],
                      Row(
                        children: [
                          Checkbox(
                            value: _kvkkAccepted,
                            activeColor: LoginRenk.yesil,
                            onChanged: (v) async {
                              if (v == true) {
                                await _openKvkk();
                              } else {
                                setState(() => _kvkkAccepted = false);
                              }
                            },
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: _openKvkk,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  l.authKvkkCheckbox,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: LoginRenk.yesil,
                                    decoration: TextDecoration.underline,
                                    decorationColor: LoginRenk.yesil,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LoginButton(onPressed: _submit),
                      // Bireysel hacı: Apple (iOS) / Google ile kendi hesabını açar ya da girer.
                      if (_userType == UserType.misafir && GoogleAuthService.isAvailable) ...[
                        const SizedBox(height: 18),
                        _VeyaAyrac(text: l.authOr),
                        const SizedBox(height: 18),
                        // iOS: Apple ile giriş Google'ın üstünde ve aynı boyda (App Store 4.8).
                        if (GoogleAuthService.appleAvailable) ...[
                          AppleSignInButton(onPressed: _appleLogin, loading: loading),
                          const SizedBox(height: 12),
                        ],
                        GoogleSignInButton(onPressed: _googleLogin, loading: loading),
                      ],
                      const SizedBox(height: 14),
                      // App Store 5.1.1: hesap gerektirmeyen içerik girişsiz açılır.
                      SizedBox(
                        height: 54,
                        child: OutlinedButton.icon(
                          onPressed: () => context.read<AppStateProvider>().startGuest(),
                          icon: const Icon(Icons.explore_outlined),
                          label: Text(l.guestContinue, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: LoginRenk.yesil,
                            backgroundColor: Colors.white.withValues(alpha: 0.7),
                            side: const BorderSide(color: LoginRenk.yesil, width: 1.5),
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Giriş ekranı renkleri (logo ve süslerle uyumlu).
class LoginRenk {
  LoginRenk._();
  static const yesil = Color(0xFF0B5A3C);
  static const yesilKoyu = Color(0xFF063D28);
  static const altin = Color(0xFFC9A44C);
  static const krem = Color(0xFFF7F3EA);
  static const kenar = Color(0xFFE6DCC6);
  static const yazi = Color(0xFF14251E);
}

/// Karşılama yazısının altındaki altın çizgi + kubbe.
class _AltinAyrac extends StatelessWidget {
  const _AltinAyrac();

  @override
  Widget build(BuildContext context) {
    Widget cizgi() => Expanded(child: Container(height: 1.2, color: LoginRenk.altin.withValues(alpha: 0.7)));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48),
      child: Row(
        children: [
          cizgi(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Icon(Icons.mosque_outlined, color: LoginRenk.altin, size: 26),
          ),
          cizgi(),
        ],
      ),
    );
  }
}

/// "veya" ayracı.
class _VeyaAyrac extends StatelessWidget {
  final String text;
  const _VeyaAyrac({required this.text});

  @override
  Widget build(BuildContext context) {
    Widget cizgi() => Expanded(child: Container(height: 1, color: LoginRenk.kenar));
    return Row(
      children: [
        cizgi(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(text, style: const TextStyle(color: AppColors.textMuted, fontSize: 14)),
        ),
        cizgi(),
      ],
    );
  }
}

/// Esnaf kodunu yazarken büyük harfe çevirir.
class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}
