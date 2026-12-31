import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../cuzdan/data/wallet_watcher.dart';
import '../../home/screens/dualar.dart';
import '../../home/screens/guest_profil.dart';
import '../../home/screens/home_screen.dart';
import '../../home/screens/info_screen.dart';
import '../../home/screens/profil.dart';
import '../../home/screens/takvim_sekmesi.dart';
import '../../sos/widgets/sos_fab.dart';
import '../widgets/rihven_nav_bar.dart';

/// Misafir kullanıcının alt menülü ana ekranı. Girişsiz kullanımda da açılır
/// (Profil sekmesi giriş sayfası, acente sekmeleri "giriş yapın" gösterir).
/// Not: Sekme ekranları kendi Scaffold'larını kullanır; geri tuşu göstermemeleri için
/// AppBar'da `automaticallyImplyLeading: false` önerilir.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // Esnaf işlemi gelince yerel bildirim (paketli bireysel de indirim kullanır).
    WalletWatcher.instance.start();
  }

  static final _screens = <Widget>[
    const HomeScreen(),
    const Dualar(),
    // Acenteli: etkinlik takvimi; bireysel ve girişsiz: hicri takvim + kendi tarihleri.
    const TakvimSekmesi(showBack: false),
    const GeneralInfoScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _currentIndex = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: [
            ..._screens,
            // TickerMode: sekme görünmüyorken döviz yenilemesi durur.
            TickerMode(enabled: _currentIndex == _screens.length, child: const _ProfileTab()),
          ],
        ),
        // SOS – Kayboldum: yalnız acenteli misafirde görünür (SosFab kendisi gizlenir).
        floatingActionButton: const SosFab(),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        bottomNavigationBar: RihvenNavBar(
          currentIndex: _currentIndex,
          onTap: (i) => setState(() => _currentIndex = i),
          items: [
            RihvenNavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: context.l10n.coreNavHome),
            RihvenNavItem(
              icon: FlutterIslamicIcons.prayer,
              activeIcon: FlutterIslamicIcons.solidPrayer,
              label: context.l10n.coreNavPrayers,
            ),
            RihvenNavItem(
              icon: Icons.calendar_month_outlined,
              activeIcon: Icons.calendar_month_rounded,
              label: context.l10n.coreNavCalendar,
            ),
            RihvenNavItem(
              icon: Icons.explore_outlined,
              activeIcon: Icons.explore_rounded,
              label: context.l10n.coreNavInfo,
            ),
            RihvenNavItem(
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              label: context.l10n.coreNavProfile,
            ),
          ],
        ),
      ),
    );
  }
}

/// Giriş yapılmışsa profil, girişsiz kullanımda giriş sayfası.
class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context) {
    final guest = context.select<AppStateProvider, bool>((a) => a.currentUser == null);
    return guest ? const GuestProfileScreen() : const ProfilScreen();
  }
}
