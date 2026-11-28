import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_state_provider.dart';
import '../../core/providers/locale_provider.dart';
import 'empty_state_widget.dart';

/// Girişsiz kullanımda hesap isteyen bir ekranı sarar: kullanıcı yoksa ekran hiç
/// kurulmaz (Firestore okuması yapılmaz), yerine [LoginRequiredScreen] gösterilir.
class LoginRequiredGate extends StatelessWidget {
  final Widget child;
  final String Function(BuildContext context) title;
  final IconData icon;

  const LoginRequiredGate({
    super.key,
    required this.child,
    required this.title,
    this.icon = Icons.lock_outline_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final guest = context.select<AppStateProvider, bool>((a) => a.currentUser == null);
    if (!guest) return child;
    return LoginRequiredScreen(title: title(context), icon: icon);
  }
}

/// "Bu özellik için giriş yapın": acenteyle gelen hacı rehberinin verdiği Kullanıcı ID ile,
/// bireysel kullanıcı Apple/Google hesabıyla girer.
class LoginRequiredScreen extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool showBack;

  const LoginRequiredScreen({super.key, required this.title, required this.icon, this.showBack = true});

  /// Girişsiz kullanımdan çıkıp giriş ekranına döner (AppWrapper LoginScreen'i gösterir).
  static Future<void> goToLogin(BuildContext context) async {
    final app = context.read<AppStateProvider>();
    final nav = Navigator.of(context);
    nav.popUntil((r) => r.isFirst);
    await app.endGuest();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(title), automaticallyImplyLeading: showBack),
      body: EmptyStateWidget(
        icon: icon,
        message: l.guestLoginRequiredTitle,
        subtitle: l.guestLoginRequiredBody,
        action: ElevatedButton.icon(
          onPressed: () => goToLogin(context),
          icon: const Icon(Icons.login_rounded),
          label: Text(l.guestLoginButton),
        ),
      ),
    );
  }
}
