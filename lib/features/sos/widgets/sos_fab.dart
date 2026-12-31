import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/user_model.dart';
import '../providers/sos_controller.dart';
import '../screens/sos_active_screen.dart';
import '../../../core/utils/global_snackbar.dart';
import '../sos_strings.dart';

/// Misafir ana ekranındaki yüzen SOS butonu (MainScreen → Scaffold.floatingActionButton).
/// Yalnız acenteli misafirde görünür ([visibleFor]): uyarıyı alacak rehber/acente olmalı.
/// 3 sn basılı tutunca (halka dolar) SOS gönderilir; kısa dokunuş yalnız ipucu gösterir
/// (cepte/yanlışlıkla gönderimi önler). SOS aktifse dokunuş doğrudan SOS ekranını açar.
class SosFab extends StatefulWidget {
  const SosFab({super.key});

  /// Giriş yapmış, acenteye bağlı misafir (acente hacısı ya da "Acenteme katıl" ile bağlanan
  /// kişisel hesap). Bireysel, girişsiz, rehber ve yöneticiler göremez.
  static bool visibleFor(UserModel? user) =>
      user != null && user.userType == UserType.misafir && (user.agencyId ?? '').isNotEmpty;

  @override
  State<SosFab> createState() => _SosFabState();
}

class _SosFabState extends State<SosFab> with SingleTickerProviderStateMixin {
  final SosController _c = SosController.instance;
  String? _attachedFor;
  static const holdDuration = Duration(seconds: 3);
  late final AnimationController _hold = AnimationController(vsync: this, duration: holdDuration)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _fire();
    });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _down() {
    if (_c.isActive) return;
    HapticFeedback.selectionClick();
    _hold.forward(from: 0);
  }

  void _up() {
    if (_hold.isAnimating) {
      final early = _hold.value < 0.15;
      _hold.reverse();
      if (early) GlobalSnackbar.showInfo(SosStrings.holdHint);
    }
  }

  Future<void> _fire() async {
    HapticFeedback.heavyImpact();
    _hold.value = 0;
    final nav = Navigator.of(context);
    await nav.push(MaterialPageRoute(builder: (_) => const SosActiveScreen(sendOnOpen: true)));
  }

  void _syncAttach(UserModel? user) {
    final id = SosFab.visibleFor(user) ? user!.id : null;
    if (id == _attachedFor) return;
    _attachedFor = id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (id == null) {
        _c.detach();
      } else {
        final app = context.read<AppStateProvider>();
        _c.attach(app.currentUser!, activeTrip: SosController.activeTripOf(app));
      }
    });
  }

  Future<void> _onTap() async {
    if (!_c.isActive) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SosActiveScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<AppStateProvider, UserModel?>((a) => a.currentUser);
    _syncAttach(user);
    if (!SosFab.visibleFor(user)) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([_c, _hold]),
      builder: (context, _) {
        final active = _c.isActive;
        return Semantics(
          button: true,
          label: SosStrings.buttonTooltip,
          child: Tooltip(
            message: active ? SosStrings.buttonActive : SosStrings.buttonTooltip,
            child: Material(
              color: active ? AppColors.error : AppColors.bordo,
              shape: const CircleBorder(side: BorderSide(color: Colors.white, width: 3)),
              elevation: 6,
              shadowColor: AppColors.bordo.withValues(alpha: 0.5),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: active ? _onTap : null,
                onTapDown: active ? null : (_) => _down(),
                onTapUp: active ? null : (_) => _up(),
                onTapCancel: active ? null : _up,
                child: SizedBox(
                  width: 62,
                  height: 62,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!active && _hold.value > 0)
                        SizedBox(
                          width: 58,
                          height: 58,
                          child: CircularProgressIndicator(
                            value: _hold.value,
                            strokeWidth: 4,
                            color: Colors.white,
                            backgroundColor: Colors.white24,
                          ),
                        ),
                      Center(
                    child: active
                        ? const Icon(Icons.sos_rounded, color: Colors.white, size: 34)
                        : const Text(
                            SosStrings.button,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              letterSpacing: 1,
                            ),
                          ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
