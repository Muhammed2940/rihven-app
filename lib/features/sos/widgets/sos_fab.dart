import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/user_model.dart';
import '../providers/sos_controller.dart';
import '../screens/sos_active_screen.dart';
import '../sos_strings.dart';
import 'sos_countdown_dialog.dart';

/// Misafir ana ekranındaki yüzen SOS butonu (MainScreen → Scaffold.floatingActionButton).
/// Test süresince herkese görünür; tam akış (rehbere/acenteye uyarı) yalnız acenteli misafirde.
/// Basınca 3 sn geri sayım → SOS ekranı. SOS aktifse doğrudan SOS ekranını açar.
class SosFab extends StatefulWidget {
  const SosFab({super.key});

  @override
  State<SosFab> createState() => _SosFabState();
}

class _SosFabState extends State<SosFab> {
  final SosController _c = SosController.instance;
  String? _attachedFor;

  void _syncAttach(UserModel? user) {
    final id = user != null && user.userType == UserType.misafir ? user.id : null;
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
    final nav = Navigator.of(context);
    if (_c.isActive) {
      await nav.push(MaterialPageRoute(builder: (_) => const SosActiveScreen()));
      return;
    }
    if (!await showSosCountdown(context)) return;
    await nav.push(MaterialPageRoute(builder: (_) => const SosActiveScreen(sendOnOpen: true)));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<AppStateProvider, UserModel?>((a) => a.currentUser);
    _syncAttach(user);
    // TEST: buton herkese görünür. Misafir dışındakilerde (girişsiz, yönetici) gönderim
    // kurala takılır ve yedek kanal (arama/SMS/911) ekranı açılır. Kendi sunucu kurulunca gözden geçir.
    return ListenableBuilder(
      listenable: _c,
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
                onTap: _onTap,
                child: SizedBox(
                  width: 62,
                  height: 62,
                  child: Center(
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
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
