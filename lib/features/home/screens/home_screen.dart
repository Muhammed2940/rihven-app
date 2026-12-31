import 'package:card_swiper/card_swiper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/config/magaza_config.dart';
import '../../konaklama/providers/konaklama_provider.dart';
import '../../otelim/services/otelim_service.dart';
import '../../paketler/providers/personal_plan_provider.dart';
import '../../paketler/widgets/onay_bekliyor_card.dart';
import '../../paketler/widgets/paket_sec_card.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/models/prayer_time_model.dart';
import '../data/genel_bildirim.dart';
import '../providers/home_provider.dart';
import '../widgets/basliklar.dart';
import '../widgets/ezan_vakitleri.dart';
import '../widgets/hava_durumu_card.dart';
import '../../otelim/widgets/otelim_widgets.dart';
import '../../haremeyn_canli/screens/haremeyn_canli_screen.dart';
import '../widgets/quick_action_card.dart';
import '../../hac/widgets/hac_ana_sayfa_karti.dart';
import '../../ayet_duvar/services/ayet_duvar_service.dart';
import '../../ezan_alarm/services/ezan_alarm_service.dart';
import '../../../common/services/location_permission.dart';
import '../../mesajlar/data/mesaj_service.dart';
import '../../vakitler/services/diyanet_vakit_service.dart';
import '../../vakitler/widgets/turkiye_vakit_karti.dart';
import '../../vakitler/widgets/vakit_cami_kisayollari.dart';

/// Misafir ana sayfası: geri sayım, ezan vakitleri, hızlı erişim, döviz.
/// Duyurular (genel + acente) üst alandaki zilden (Bildirimler sayfası) görülür.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _fadeController;
  late final Animation<double> _fade;
  final _scroll = ScrollController();
  final _kaydi = ValueNotifier<bool>(false);

  // Veri gelmezse sahte saat göstermek yerine "--:--" gösterilir.
  static const _defaultMekke = [
    MapEntry('İmsak', ''),
    MapEntry('Güneş', ''),
    MapEntry('Öğle', ''),
    MapEntry('İkindi', ''),
    MapEntry('Akşam', ''),
    MapEntry('Yatsı', ''),
  ];
  static const _defaultMedine = _defaultMekke;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _fade = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
    _scroll.addListener(() => _kaydi.value = _scroll.offset > 8);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final home = context.read<HomeProvider>();
      home.startRates();
      // Vakit ayetleri, Türkiye vakitleri yüklendikten sonra tazelenir.
      DiyanetVakitService.instance.baslat().then((_) async {
        await AyetDuvarService.instance.baslat();
        // Ezan hatırlatıcısı: 7 günlük uyarı listesini ileri kaydırır.
        await EzanAlarmService.instance.baslat();
      });
      final u = context.read<AppStateProvider>().currentUser;
      home.loadInbox(u);
      // Bildirim izni: acenteli kullanıcıda konum akışı zaten sorar. Google/Apple ile giren
      // (bireysel) ve girişsiz kullanıcıya burada sorulur; yoksa genel bildirim push'u görünmez.
      if (u == null || u.isBireysel) {
        Future<void>.delayed(const Duration(seconds: 2), LocationPermissionHelper.requestNotificationPermission);
      }
      // Genel bildirimler: uygulama açıkken yeni geleni yerel bildirimle göster, rozeti yenile.
      GenelBildirimWatcher.instance
        ..onYeni = () {
          if (mounted) home.loadInbox(context.read<AppStateProvider>().currentUser);
        }
        ..start();
      // Mesajlar: okunmamış rozeti ve uygulama açıkken yeni mesaj bildirimi.
      if (u != null && !u.isMerchant) {
        MesajService.instance.izle(uid: u.id, agencyId: u.agencyId ?? '', grupAdi: context.l10n.mesajGroupName);
      }
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scroll.dispose();
    _kaydi.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    final app = context.read<AppStateProvider>();
    final user = app.currentUser;
    await context.read<HomeProvider>().refresh(user?.agencyId, user: user, app: app);
  }

  Future<void> _openInbox() async {
    await Navigator.of(context).pushNamed('/bildirimler');
  }

  void _open(String route) => Navigator.of(context).pushNamed(route);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppStateProvider>();
    return Consumer<HomeProvider>(
      builder: (context, home, _) {
        final userName = app.currentUser?.userName.trim() ?? '';
        // Girişsiz kullanıcı acentesiz bireysel gibi görünür (yolculuk/zil yok, paket kartı var).
        final bireysel = (app.currentUser?.isBireysel ?? false) || app.isGuest;
        // Bireysel: Kutsal Yolculuk kartları yalnız paket seçiliyse, kullanıcının kendi
        // girdiği Mekke/Medine bilgisiyle (PersonalPlanProvider; ücretsizde bölüm yok).
        final plan = context.watch<PersonalPlanProvider>();
        final uid = app.currentUser?.id;
        final konaklama = context.watch<KonaklamaProvider>();
        if (bireysel && uid != null) {
          plan.loadFor(uid);
          konaklama.loadFor(uid);
        }
        final otelEkle =
            (app.currentUser?.isBireysel ?? false) && konaklama.yuklendi && otellerim(context).isEmpty;

        return Scaffold(
          body: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Stack(
              children: [
                RefreshIndicator(
                  color: AppColors.primary,
                  edgeOffset: MediaQuery.paddingOf(context).top,
                  onRefresh: _onRefresh,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ustAlan(app, home, userName: userName, bireysel: bireysel),
                        if (app.isOffline) _OfflineBanner(lastUpdate: app.lastDataUpdate),
                        FadeTransition(
                          opacity: _fade,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (bireysel && plan.awaitingApproval) ...[
                                  const OnayBekliyorCard(),
                                  const SizedBox(height: 16),
                                ],
                                const HaremeynCanliKarti(),
                                const SizedBox(height: 16),
                                const VakitCamiKisayollari(),
                                const SizedBox(height: 16),
                                const HacAnaSayfaKarti(),
                                QuickActionCard(
                                  icon: Icons.translate_rounded,
                                  title: context.l10n.tercumanTitle,
                                  subtitle: context.l10n.tercumanCardSubtitle,
                                  color: AppColors.goldDark,
                                  onTap: () => Navigator.pushNamed(context, '/tercuman'),
                                ),
                                const SizedBox(height: 12),
                                QuickActionCard(
                                  icon: FlutterIslamicIcons.solidMosque,
                                  title: context.l10n.cumaTitle,
                                  subtitle: context.l10n.cumaCardSubtitle,
                                  color: AppColors.emerald700,
                                  onTap: () => Navigator.pushNamed(context, '/cuma'),
                                ),
                                SectionHeader(title: context.l10n.weatherTitle, icon: Icons.wb_sunny_rounded),
                                const HavaDurumuCard(),
                                if (bireysel && kPaketSatisi) ...[const SizedBox(height: 20), const PaketSecCard()],
                                SectionHeader(
                                  title: context.l10n.homeSectionQuickAccess,
                                  icon: Icons.grid_view_rounded,
                                ),
                                if (otelEkle) ...[
                                  QuickActionCard(
                                    icon: Icons.add_business_rounded,
                                    title: context.l10n.konaklamaAddHotelTitle,
                                    subtitle: context.l10n.konaklamaAddHotelSubtitle,
                                    color: AppColors.goldDark,
                                    onTap: () => _open('/konaklama-bilgilerim'),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                const OtelVeAcilSatiri(),
                                const SizedBox(height: 14),
                                _quickActions(bireysel: bireysel),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Kaydırınca durum çubuğunun altı koyulaşır; simgeler beyaz zeminde kaybolmasın.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _kaydi,
                    builder: (context, k, _) => AnimatedOpacity(
                      opacity: k ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Container(height: MediaQuery.paddingOf(context).top, color: AppColors.emerald900),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Üst alan: selam + isim + mesaj/bildirim düğmeleri ve ezan vakitleri kaydırıcısı.
  /// Zeminde o an görünen şehrin fotoğrafı (Mekke/Medine) ve degrade; Türkiye kartında yeşil degrade.
  Widget _ustAlan(AppStateProvider app, HomeProvider home, {required String userName, required bool bireysel}) {
    final kartlar = _prayerCards(app, bireysel: bireysel);
    final i = home.currentPrayerIndex.clamp(0, kartlar.length - 1);
    final zemin = kartlar[i].$1;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              child: KeyedSubtree(key: ValueKey(zemin), child: _zemin(zemin)),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.emerald900.withValues(alpha: 0.80),
                    Colors.black.withValues(alpha: 0.18),
                    Colors.black.withValues(alpha: 0.30),
                    AppColors.primaryDark.withValues(alpha: 0.95),
                  ],
                  stops: const [0, 0.32, 0.55, 1],
                ),
              ),
            ),
          ),
          Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.homeGreeting,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                                shadows: [Shadow(color: Colors.black38, blurRadius: 6)],
                              ),
                            ),
                            if (userName.isNotEmpty)
                              Text(
                                userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13.5),
                              ),
                          ],
                        ),
                      ),
                      // Mesajlar her girişli kullanıcıda (bireysel: arkadaşlar); girişsiz misafirde yok.
                      if (app.currentUser != null)
                        ValueListenableBuilder<int>(
                          valueListenable: MesajService.instance.okunmamis,
                          builder: (context, n, _) => _BellButton(
                            count: n,
                            icon: Icons.chat_bubble_outline_rounded,
                            activeIcon: Icons.chat_bubble_rounded,
                            onTap: () => Navigator.pushNamed(context, '/mesajlar'),
                          ),
                        ),
                      // Zil herkese: Rıhven'in genel bildirimleri (güncelleme, bakım…) + acenteliyse
                      // acente duyuruları aynı sayfada.
                      const SizedBox(width: 8),
                      _BellButton(count: home.unreadCount, onTap: _openInbox),
                    ],
                  ),
                ),
              ),
              SizedBox(
                height: 178,
                child: Swiper(
                  itemCount: kartlar.length,
                  itemBuilder: (_, j) => kartlar[j].$2,
                  index: i,
                  onIndexChanged: home.setCurrentPrayerIndex,
                  loop: false,
                  pagination: const SwiperPagination(
                    margin: EdgeInsets.only(bottom: 10),
                    builder: DotSwiperPaginationBuilder(
                      activeColor: AppColors.accent,
                      color: Colors.white54,
                      size: 6,
                      activeSize: 8,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _zemin(String tur) {
    if (tur == 'turkiye') {
      return Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        alignment: AlignmentDirectional.bottomEnd,
        padding: const EdgeInsetsDirectional.only(end: 10, bottom: 40),
        child: Icon(FlutterIslamicIcons.solidMosque, size: 150, color: Colors.white.withValues(alpha: 0.08)),
      );
    }
    return Image.asset(
      tur == 'mekke' ? 'assets/images/kabe.webp' : 'assets/images/medine.jpg',
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => Container(color: AppColors.primaryDark),
    );
  }

  /// Ezan kartları ve her birinin zemini ('mekke' / 'medine' / 'turkiye').
  List<(String, Widget)> _prayerCards(AppStateProvider app, {required bool bireysel}) {
    List<MapEntry<String, String>> timesOf(PrayerTimeModel? p, List<MapEntry<String, String>> fallback) {
      if (p == null) return fallback;
      final e = p.entries;
      return e.every((x) => x.value.trim().isEmpty) ? fallback : e;
    }

    // Türkiye il/ilçe kartı: acenteli umreci için sona, diğerleri için başa.
    return [
      if (bireysel) ('turkiye', const TurkiyeVakitKarti(bare: true)),
      (
        'mekke',
        PrayerTimesCard(
          city: 'Mekke',
          times: timesOf(app.mekkePrayer, _defaultMekke),
          hicri: app.mekkePrayer?.hicri,
          day: app.mekkePrayer?.day,
          bare: true,
        ),
      ),
      (
        'medine',
        PrayerTimesCard(
          city: 'Medine',
          times: timesOf(app.medinePrayer, _defaultMedine),
          hicri: app.medinePrayer?.hicri,
          day: app.medinePrayer?.day,
          bare: true,
        ),
      ),
      if (!bireysel) ('turkiye', const TurkiyeVakitKarti(bare: true)),
    ];
  }

  Widget _quickActions({required bool bireysel}) {
    final l = context.l10n;
    // Bireysel: acente özellikleri (telsiz, rehber, takvim) yerine ücretsiz içerikler;
    // anlaşmalı dükkan listesi herkese açık (indirim ücretli pakette).
    final items = bireysel
        ? <(IconData, String, String, Color)>[
            (FlutterIslamicIcons.solidQuran, l.homeQuickQuran, '/kuran', AppColors.emerald800),
            (FlutterIslamicIcons.solidPrayer, l.homeQuickDuas, '/dualar', AppColors.primary),
            (FlutterIslamicIcons.solidQibla, l.homeQuickQibla, '/kible', AppColors.emerald700),
            (Icons.groups_rounded, l.hatimTitle, '/hatim', AppColors.emerald600),
            (Icons.place_rounded, l.homeQuickPlaces, '/gezilecek-yerler', AppColors.emerald600),
            (Icons.luggage_rounded, l.infoCardTravelGuide, '/seyahat-rehberi', AppColors.emerald800),
            (Icons.checklist_rounded, l.infoCardNeedList, '/ihtiyac-listesi', AppColors.emerald700),
            (Icons.storefront_rounded, l.homeQuickShops, '/dukkanlar', AppColors.emerald600),
          ]
        : <(IconData, String, String, Color)>[
            (FlutterIslamicIcons.solidQuran, l.homeQuickQuran, '/kuran', AppColors.emerald800),
            (FlutterIslamicIcons.solidPrayer, l.homeQuickDuas, '/dualar', AppColors.primary),
            (FlutterIslamicIcons.solidQibla, l.homeQuickQibla, '/kible', AppColors.emerald700),
            (Icons.settings_input_antenna_rounded, l.telsizTitle, '/telsiz', AppColors.emerald600),
            (Icons.storefront_rounded, l.homeQuickShops, '/dukkanlar', AppColors.emerald600),
            (Icons.support_agent_rounded, l.homeContactGuide, '/rehber_iletisim', AppColors.emerald800),
            (Icons.place_rounded, l.homeQuickPlaces, '/gezilecek-yerler', AppColors.emerald700),
            (Icons.calendar_month_rounded, l.homeProgramCalendar, '/takvim', AppColors.emerald600),
          ];
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.7, // iki satırlık başlıklar ("Anlaşmalı Dükkanlar") taşmasın
      padding: EdgeInsets.zero,
      children: [
        for (final it in items) QuickActionTile(icon: it.$1, title: it.$2, color: it.$4, onTap: () => _open(it.$3)),
      ],
    );
  }
}

/// Üst alandaki bildirim zili; okunmamış sayısı rozetle gösterilir.
class _BellButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  final IconData icon;
  final IconData activeIcon;

  const _BellButton({
    required this.count,
    required this.onTap,
    this.icon = Icons.notifications_none_rounded,
    this.activeIcon = Icons.notifications_active_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.18),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(count > 0 ? activeIcon : icon, color: Colors.white, size: 26),
              if (count > 0)
                PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      count > 9 ? '9+' : '$count',
                      style: const TextStyle(color: AppColors.onAccent, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  final DateTime? lastUpdate;

  const _OfflineBanner({this.lastUpdate});

  @override
  Widget build(BuildContext context) {
    final when = lastUpdate == null
        ? ''
        : ' • ${context.l10n.homeLastUpdate(DateFormat('d MMM HH:mm').format(lastUpdate!))}';
    return Container(
      width: double.infinity,
      color: AppColors.goldSoft,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 16, color: AppColors.goldDark),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${context.l10n.homeOfflineMode}$when',
              style: const TextStyle(fontSize: 12, color: AppColors.goldDark, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
