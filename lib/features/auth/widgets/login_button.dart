import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/locale_provider.dart';
import '../providers/login_provider.dart';

/// Giriş butonu: koyu yeşil zemin, altın kenar ve ok (giriş ekranı tasarımı).
/// Yüklenirken devre dışı kalır ve gösterge gösterir.
class LoginButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String? label;

  const LoginButton({super.key, required this.onPressed, this.label});

  static const _yesil = Color(0xFF0B5A3C);
  static const _yesilKoyu = Color(0xFF063D28);
  static const _altin = Color(0xFFC9A44C);

  @override
  Widget build(BuildContext context) {
    return Consumer<LoginProvider>(
      builder: (context, login, _) => Container(
        height: 58,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_yesil, _yesilKoyu]),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _altin, width: 1.6),
          boxShadow: [BoxShadow(color: _yesil.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: login.isLoading ? null : onPressed,
            child: Center(
              child: login.isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          label ?? context.l10n.authLoginButton,
                          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
