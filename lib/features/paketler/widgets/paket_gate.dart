import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/magaza_config.dart';
import '../../../common/widgets/empty_state_widget.dart';
import '../../../common/widgets/login_required.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../auth/models/user_model.dart';
import '../providers/personal_plan_provider.dart';

/// Esnaf indirimi / Harcamalarım girişleri gösterilsin mi: paket satışı açıkken herkese
/// (hakkı yoksa kilidiyle), kapalıyken yalnız hakkı olana (acente hacısı, paketli bireysel).
bool indirimGirisiGorunur(BuildContext context) {
  final user = context.select<AppStateProvider, UserModel?>((a) => a.currentUser);
  final paketli = context.select<PersonalPlanProvider, bool>((p) => p.canUseDiscounts);
  return kPaketSatisi || (user != null && (!user.isBireysel || paketli));
}

/// Ücretli paket özelliği (esnaf indirimi, puan, Harcamalarım) olan bir ekranı sarar:
/// acente hacısı her zaman görür; bireysel yalnız aktif (onaylı) ücretli paketle.
/// Aksi halde ekran hiç kurulmaz, uygulamanın boş durum görünümü ve "Paketleri incele".
class PaketGate extends StatelessWidget {
  final Widget child;
  final String Function(BuildContext context) title;
  final IconData icon;

  const PaketGate({super.key, required this.child, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    if (context.select<AppStateProvider, bool>((a) => a.currentUser == null)) {
      return LoginRequiredScreen(title: title(context), icon: icon);
    }
    final bireysel = context.select<AppStateProvider, bool>((a) => a.currentUser?.isBireysel ?? false);
    final ok = context.select<PersonalPlanProvider, bool>((p) => p.canUseDiscounts);
    if (!bireysel || ok) return child;
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(title(context))),
      body: EmptyStateWidget(
        icon: icon,
        // Satış kapalıyken paket adı/satın alma çağrısı gösterilmez.
        message: kPaketSatisi ? l.paketlerOnlyTitle : l.aileUnavailableTitle,
        subtitle: kPaketSatisi ? l.paketlerOnlyBody : null,
        action: kPaketSatisi
            ? ElevatedButton.icon(
                onPressed: () => Navigator.of(context).pushNamed('/paketler'),
                icon: const Icon(Icons.workspace_premium_rounded),
                label: Text(l.paketlerBrowse),
              )
            : null,
      ),
    );
  }
}
