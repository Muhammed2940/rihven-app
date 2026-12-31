import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/config/magaza_config.dart';
import '../../acente_katilim/screens/acente_katil_screen.dart';
import '../../../common/widgets/change_secret_tile.dart';
import '../../../common/widgets/language_picker.dart';
import '../../../common/widgets/yasal_metinler_tile.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../admin/models/hotel_model.dart';
import '../../admin/models/room_model.dart';
import '../../admin/models/trip_model.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/login_provider.dart';
import '../../cuzdan/widgets/wallet_profile_card.dart';
import '../../konaklama/providers/konaklama_provider.dart';
import '../../paketler/providers/personal_plan_provider.dart';
import '../../paketler/widgets/paket_sec_card.dart';
import '../providers/home_provider.dart';
import '../widgets/basliklar.dart';
import '../widgets/doviz_kurlari.dart';
import '../widgets/location_button.dart';
import '../widgets/quick_action_card.dart';
import '../../otelim/services/otelim_service.dart';
import '../../otelim/widgets/otelim_widgets.dart';
import '../../../common/services/silme_talebi_service.dart';
import '../../rehber/rehber_strings.dart';
import '../../auth/data/user_repository.dart';

/// Kullanıcı profili: kişisel bilgiler, Mekke/Medine sefer-otel-oda bilgileri, çıkış.
class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key});

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  final _scroll = ScrollController();
  final _kaydi = ValueNotifier<bool>(false);
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
    _scroll.addListener(() => _kaydi.value = _scroll.offset > 8);
    // Döviz kartı burada: ana sayfa açılmadıysa da kurlar yüklensin (tekrar çağrı zararsız).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeProvider>().startRates();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    _kaydi.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Biçimlendirme
  // ---------------------------------------------------------------------------
  String _formatDate(DateTime? d) {
    if (d == null) return '-';
    return DateFormat('d MMMM y').format(d.toLocal());
  }

  /// Doğum tarihi metin olarak saklanıyor (ör. "01.02.1980" veya ISO).
  String _formatBirth(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '-';
    final iso = DateTime.tryParse(raw.trim());
    return iso != null ? _formatDate(iso) : raw.trim();
  }

  /// 12345678901 → 123******01
  String _maskTc(String tc) {
    final t = tc.trim();
    if (t.isEmpty) return '-';
    if (t.length < 6) return t;
    return '${t.substring(0, 3)}${'*' * (t.length - 5)}${t.substring(t.length - 2)}';
  }

  String _orDash(String? s) => (s == null || s.trim().isEmpty) ? '-' : s.trim();

  String _capitalize(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1).toLowerCase()}';

  /// Firestore'daki cinsiyet değeri (erkek/kadın) seçili dilde; bilinmeyen değer olduğu gibi.
  String _genderLabel(String raw) {
    final v = raw.trim().toLowerCase();
    if (v == 'erkek' || v == 'e' || v == 'male') return context.l10n.homeGenderMale;
    if (v == 'kadın' || v == 'kadin' || v == 'k' || v == 'female') return context.l10n.homeGenderFemale;
    return _capitalize(raw.trim());
  }

  String _tripText(TripModel? t) {
    if (t == null) return '-';
    final dates = (t.startDate != null || t.endDate != null)
        ? '${_formatDate(t.startDate)} - ${_formatDate(t.endDate)}'
        : '';
    final name = t.name.trim();
    if (name.isEmpty) return dates.isEmpty ? '-' : dates;
    return dates.isEmpty ? name : '$name\n$dates';
  }

  String _hotelText(HotelModel? h) {
    if (h == null) return '-';
    final addr = h.address?.trim() ?? '';
    return addr.isEmpty ? _orDash(h.name) : '${_orDash(h.name)} ($addr)';
  }

  String _roomText(RoomModel? r) {
    if (r == null) return '-';
    final l = context.l10n;
    final cap = r.capacity > 0 ? ' ${l.homeRoomCapacity(r.capacity)}' : '';
    return '${l.homeRoom(_orDash(r.roomNumber))}$cap';
  }

  String _userTypeLabel(UserModel u) {
    final l = context.l10n;
    if (u.isBireysel) return l.bireyselAccountBadge;
    switch (u.userType) {
      case UserType.superAdmin:
        return l.homeUserTypeSuperAdmin;
      case UserType.yonetici:
        return l.homeUserTypeAdmin;
      case UserType.acenteAdmin:
        return l.rolesAgencyAdmin;
      case UserType.esnaf:
        return l.rolesMerchant;
      case UserType.destek:
        return l.rolesSupport;
      case UserType.muhasebe:
        return l.rolesFinance;
      case UserType.rehber:
        return RehberStrings.roleLabel;
      default:
        return l.homeUserTypePilgrim;
    }
  }

  // ---------------------------------------------------------------------------
  // Eylemler
  // ---------------------------------------------------------------------------
  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.logout_rounded, color: AppColors.error, size: 32),
        title: Text(ctx.l10n.homeLogout),
        content: Text(ctx.l10n.homeLogoutConfirm, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.homeLogout),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _loggingOut = true);
    final home = context.read<HomeProvider>();
    try {
      await context.read<LoginProvider>().logout(context);
      home.reset();
    } catch (e) {
      debugPrint('logout: $e');
      GlobalSnackbar.showError(l10n.homeLogoutFailed);
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  /// Acenteye bağlı hesap: silme talebi (hesabı yönetim siler; App Store 5.1.1(v)).
  Future<void> _requestDeletion(UserModel user) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.person_remove_outlined, color: AppColors.error, size: 34),
        title: Text(ctx.l10n.homeDeletionRequestTitle, textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Text(ctx.l10n.homeDeletionRequestBody, style: const TextStyle(height: 1.4)),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.homeDeletionRequestSend),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await SilmeTalebiService.instance.talepEt(user);
      GlobalSnackbar.showSuccess(l.homeDeletionRequestSent);
    } catch (e) {
      debugPrint('Silme talebi: $e');
      GlobalSnackbar.showError(l.homeDeletionRequestFailed);
    }
  }

  /// Bireysel "Hesabımı sil": onay → LoginProvider.deleteBireyselAccount (yeniden Google
  /// doğrulaması ve silme sırası orada).
  Future<void> _confirmDeleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.delete_forever_rounded, color: AppColors.error, size: 34),
        title: Text(ctx.l10n.bireyselDeleteConfirmTitle, textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Text(ctx.l10n.bireyselDeleteConfirmBody, style: const TextStyle(height: 1.4)),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.commonCancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.bireyselDeleteConfirmButton),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _loggingOut = true);
    final home = context.read<HomeProvider>();
    final appState = context.read<AppStateProvider>();
    try {
      await context.read<LoginProvider>().deleteBireyselAccount(context);
    } finally {
      // Oturum kapandıysa (silindi ya da belge silinip Auth silinemedi) ana sayfa verisi de sıfırlanır.
      if (appState.currentUser == null) home.reset();
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  /// Bireysel: konum için açık rıza (`location_consent`) tercihini günceller.
  Future<void> _setLocationConsent(UserModel user, bool value) async {
    final appState = context.read<AppStateProvider>();
    try {
      await UserRepository.instance
          .updateUserFields(user.id, {'location_consent': value})
          .timeout(const Duration(seconds: 15));
      appState.setUser(user.copyWith(locationConsent: value));
    } catch (e) {
      debugPrint('location_consent: $e');
      GlobalSnackbar.showError(l10n.bireyselConsentSaveFailed);
    }
  }

  // ---------------------------------------------------------------------------
  // Arayüz
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppStateProvider>();
    final user = app.currentUser;
    final l = context.l10n;

    if (_loggingOut || user == null) {
      return Scaffold(
        body: Center(
          child: _loggingOut
              ? const CircularProgressIndicator(color: AppColors.primary)
              : Text(l.homeUserNotFound, style: const TextStyle(fontSize: 16, color: AppColors.textMuted)),
        ),
      );
    }

    final misafir = user.userType == UserType.misafir;
    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(
          children: [
            FadeTransition(
              opacity: _fade,
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.only(bottom: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(user),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (user.isBireysel)
                            ..._bireyselSections(user)
                          else ...[
                            _bilgiKutusu(l.homePersonalInfo, Icons.badge_rounded, [
                              (Icons.credit_card_rounded, l.homeTcNo, _maskTc(user.userTc)),
                              (Icons.phone_rounded, l.homePhone, _orDash(user.userTel)),
                              if ((user.cinsiyet ?? '').trim().isNotEmpty)
                                (Icons.wc_rounded, l.homeGender, _genderLabel(user.cinsiyet!)),
                              (Icons.cake_rounded, l.homeBirthDate, _formatBirth(user.dogumTarihi)),
                              (Icons.event_available_rounded, l.homeRegistrationDate, _formatDate(user.createdAt)),
                            ]),
                            if (user.isKisiselHesap) ...[const SizedBox(height: 14), _acenteKatilCard(user)],
                            SectionHeader(title: l.profilSectionShortcuts, icon: Icons.bolt_rounded),
                            _kisayolIzgara([
                              _ProfilKisayol(
                                icon: Icons.support_agent_rounded,
                                title: l.homeContactGuide,
                                color: AppColors.emerald800,
                                onTap: () => Navigator.of(context).pushNamed('/rehber_iletisim'),
                              ),
                              _otelimeGoturCard(),
                              _arkadasTakibiCard(),
                              if (misafir) _aileTakibiCard(),
                            ]),
                            if (misafir) ...[const SizedBox(height: 12), const WalletProfileCard()],
                            ..._otelBilgilerim(),
                            SectionHeader(title: l.homeUmrahInfo, icon: FlutterIslamicIcons.solidKaaba),
                            _tripCard(
                              city: l.commonMecca,
                              asset: 'assets/images/kabe.webp',
                              trip: app.mekkeTrip,
                              hotel: app.mekkeHotel,
                              room: app.mekkeOda,
                            ),
                            const SizedBox(height: 12),
                            _tripCard(
                              city: l.commonMedina,
                              asset: 'assets/images/medine.jpg',
                              trip: app.medineTrip,
                              hotel: app.medineHotel,
                              room: app.medineOda,
                            ),
                            ..._dovizBolumu(),
                            SectionHeader(title: l.profilSectionSettings, icon: Icons.tune_rounded),
                            const LanguageSettingTile(),
                            // Yeni giriş: PIN'imi değiştir / Şifremi değiştir (AUTH_API kapalıyken pasif).
                            if (!user.isMerchant) ...[
                              const SizedBox(height: 10),
                              ChangeSecretTile(userType: user.userType),
                            ],
                            SectionHeader(title: l.homeLocationTracking, icon: Icons.location_on_rounded),
                            const LocationSharingCard(),
                          ],
                          const SizedBox(height: 14),
                          const YasalMetinlerTile(),
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 54,
                            child: OutlinedButton.icon(
                              onPressed: _confirmLogout,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                side: const BorderSide(color: AppColors.error, width: 1.4),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                              ),
                              icon: const Icon(Icons.logout_rounded),
                              label: Text(l.homeLogout),
                            ),
                          ),
                          if (user.isKisiselHesap) ...[
                            const SizedBox(height: 10),
                            TextButton.icon(
                              onPressed: _confirmDeleteAccount,
                              style: TextButton.styleFrom(foregroundColor: AppColors.error),
                              icon: const Icon(Icons.delete_outline_rounded),
                              label: Text(l.bireyselDeleteAccount),
                            ),
                          ] else ...[
                            // Acenteye bağlı hesap: silme talebi (yönetim siler).
                            const SizedBox(height: 10),
                            StreamBuilder<bool>(
                              stream: SilmeTalebiService.instance.talepVarMi(user.id),
                              builder: (context, snap) => snap.data == true
                                  ? Text(
                                      l.homeDeletionRequestPending,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                                    )
                                  : TextButton.icon(
                                      onPressed: () => _requestDeletion(user),
                                      style: TextButton.styleFrom(foregroundColor: AppColors.error),
                                      icon: const Icon(Icons.person_remove_outlined),
                                      label: Text(l.homeDeletionRequest),
                                    ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Kaydırınca durum çubuğunun altı koyulaşır.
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
  }

  /// Başlıklı beyaz kutu: her satırda ikon, küçük etiket ve büyük değer (yaşlı kullanıcı için okunaklı).
  Widget _bilgiKutusu(String baslik, IconData ikon, List<(IconData, String, String)> satirlar) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(ikon, color: AppColors.accent, size: 22),
              const SizedBox(width: 8),
              Text(
                baslik,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < satirlar.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.divider),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(13)),
                    child: Icon(satirlar[i].$1, color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(satirlar[i].$2, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                        const SizedBox(height: 2),
                        Text(
                          satirlar[i].$3,
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: AppColors.text),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// İki sütunlu büyük kısayol kutucukları.
  Widget _kisayolIzgara(List<Widget> kutular) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final k in kutular) SizedBox(width: w, child: k)],
        );
      },
    );
  }

  /// Acenteme katıl / acenteye bağlı: AcenteKatilScreen (kod + acente onayı, ayrılma).
  Widget _acenteKatilCard(UserModel user) {
    final l = context.l10n;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: AppColors.primaryLight,
          child: Icon(Icons.group_add_rounded, color: AppColors.primary),
        ),
        title: Text(
          (user.agencyId ?? '').isEmpty ? l.bireyselJoinAgency : l.katilimLinkedTitle,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text((user.agencyId ?? '').isEmpty ? l.bireyselJoinAgencySub : l.katilimLinkedBody),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AcenteKatilScreen())),
      ),
    );
  }

  /// Aile Takibi girişi. Hakkı olmayan bireysel kullanıcı ekranda Paketler'e yönlendirilir.
  Widget _aileTakibiCard() {
    final l = context.l10n;
    return _ProfilKisayol(
      icon: Icons.family_restroom_rounded,
      title: l.aileTitle,
      color: AppColors.goldDark,
      onTap: () => Navigator.of(context).pushNamed('/aile-takibi'),
    );
  }

  /// Arkadaş Takibi: herkes için (rehber/acente/paketten bağımsız), internetsiz de çalışır.
  Widget _arkadasTakibiCard() {
    final l = context.l10n;
    return _ProfilKisayol(
      icon: Icons.share_location_rounded,
      title: l.arkadasTitle,
      color: AppColors.emerald600,
      onTap: () => Navigator.of(context).pushNamed('/arkadas-takibi'),
    );
  }

  /// Hızlı erişim: "Otelime Götür" (alt satırda şu anki otelin adı).
  Widget _otelimeGoturCard() {
    final l = context.l10n;
    final oteller = otellerim(context);
    final ad = oteller.isEmpty ? null : oteller.firstWhere((o) => o.suAn, orElse: () => oteller.first).ad;
    return _ProfilKisayol(
      icon: Icons.hotel_rounded,
      title: l.otelGoTitle,
      subtitle: ad,
      color: AppColors.emerald700,
      onTap: () => otelimeGotur(context),
    );
  }

  /// Canlı döviz kurları (ana sayfadan taşındı).
  List<Widget> _dovizBolumu() {
    final home = context.watch<HomeProvider>();
    return [
      SectionHeader(title: context.l10n.homeSectionCurrency, icon: Icons.currency_exchange_rounded),
      LiveCurrencyCard(
        rates: home.rates,
        loading: home.ratesLoading,
        error: home.ratesError,
        onRefresh: home.loadRates,
      ),
    ];
  }

  /// "Otel Bilgilerim": her otel için ad, adres, oda, tarih, telefon ve Götür/Ara/Taksi kartı.
  List<Widget> _otelBilgilerim() {
    final oteller = otellerim(context);
    if (oteller.isEmpty) return const [];
    return [
      SectionHeader(title: context.l10n.otelInfoTitle, icon: Icons.hotel_rounded),
      for (final o in oteller) ...[OtelBilgiKarti(otel: o), const SizedBox(height: 10)],
    ];
  }

  /// Bireysel kullanıcının profil bölümleri: Acenteme katıl (Yakında), kişisel bilgiler
  /// (Google e-postası), Umre bilgileri yerine acente kartı, dil, konum rızası.
  List<Widget> _bireyselSections(UserModel user) {
    final l = context.l10n;
    // Konaklama girilince otel kartları yenilensin.
    context.watch<KonaklamaProvider>().loadFor(user.id);
    return [
      _bilgiKutusu(l.homePersonalInfo, Icons.badge_rounded, [
        (Icons.mail_outline_rounded, l.bireyselEmail, _orDash(user.email)),
        (Icons.event_available_rounded, l.homeRegistrationDate, _formatDate(user.createdAt)),
      ]),
      const SizedBox(height: 14),
      QuickActionCard(
        icon: Icons.hotel_rounded,
        title: l.konaklamaTitle,
        subtitle: l.konaklamaSubtitle,
        onTap: () => Navigator.of(context).pushNamed('/konaklama-bilgilerim'),
      ),
      const SizedBox(height: 14),
      _acenteKatilCard(user),
      SectionHeader(title: l.profilSectionShortcuts, icon: Icons.bolt_rounded),
      _kisayolIzgara([
        if (kPaketSatisi)
          _ProfilKisayol(
            icon: Icons.workspace_premium_rounded,
            title: l.paketlerTitle,
            subtitle: l.paketlerQuickSub,
            color: AppColors.goldDark,
            onTap: () => Navigator.of(context).pushNamed('/paketler'),
          ),
        _otelimeGoturCard(),
        _aileTakibiCard(),
        _arkadasTakibiCard(),
      ]),
      // Harcamalarım ve Puanlarım: aktif ücretli pakette.
      ListenableBuilder(
        listenable: personalPlan,
        builder: (context, _) => personalPlan.canUseDiscounts
            ? const Padding(padding: EdgeInsets.only(top: 12), child: WalletProfileCard())
            : const SizedBox.shrink(),
      ),
      ListenableBuilder(
        listenable: personalPlan,
        builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _otelBilgilerim()),
      ),
      // Umre bilgileri yalnız paket seçiliyse (ücretsizde bölüm yok).
      ListenableBuilder(
        listenable: personalPlan,
        builder: (context, _) => personalPlan.hasPaidPackage
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(title: l.homeUmrahInfo, icon: FlutterIslamicIcons.solidKaaba),
                  const PaketSecCard(),
                ],
              )
            : const SizedBox.shrink(),
      ),
      ..._dovizBolumu(),
      SectionHeader(title: l.profilSectionSettings, icon: Icons.tune_rounded),
      const LanguageSettingTile(),
      SectionHeader(title: l.homeLocationTracking, icon: Icons.location_on_rounded),
      // LanguageSettingTile düzeni (beyaz, köşe 16, mint ikon kutusu); sağda anahtar.
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          onTap: () => _setLocationConsent(user, !(user.locationConsent ?? false)),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.location_on_outlined, color: AppColors.primary),
          ),
          title: Text(l.bireyselLocationConsentTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(l.bireyselLocationConsentBody),
          trailing: Switch(value: user.locationConsent ?? false, onChanged: (v) => _setLocationConsent(user, v)),
        ),
      ),
    ];
  }

  /// Umreci/hacı ayrımı: sefer adında "hac" geçiyorsa hacı, değilse umreci.
  String _rolEtiketi(UserModel u) {
    final l = context.l10n;
    if (u.userType != UserType.misafir || u.isBireysel) return _userTypeLabel(u);
    final app = context.read<AppStateProvider>();
    final adlar = '${app.mekkeTrip?.name ?? ''} ${app.medineTrip?.name ?? ''}'.toLowerCase();
    final hac = RegExp(r'(^|[^a-zçğıöşü])hac(c|ı|i)?([^a-zçğıöşü]|$)').hasMatch(adlar);
    return hac ? l.profilRolePilgrimHajj : l.profilRolePilgrimUmrah;
  }

  /// Üst alan: ana sayfadaki gibi durum çubuğundan aşağı inen yeşil degrade; Rıhven logosu,
  /// ad ve rol (Umreci / Hacı). Sağ üstte çıkış.
  Widget _header(UserModel user) {
    final l = context.l10n;
    final name = user.userName.trim().isEmpty ? l.homeGuest : user.userName.trim();
    final geri = Navigator.of(context).canPop();
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      child: Container(
        // Petrol yeşili degrade.
        decoration: const BoxDecoration(gradient: AppColors.petrolGradient),
        child: Stack(
          children: [
            const Positioned.fill(child: _RihvenDesen()),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (geri)
                          IconButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                          ),
                        Expanded(
                          child: Text(
                            l.homeProfileTitle,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Material(
                          color: Colors.white.withValues(alpha: 0.18),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: l.homeLogout,
                            onPressed: _confirmLogout,
                            icon: const Icon(Icons.logout_rounded, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 78,
                          height: 78,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.accent, width: 2.5),
                            boxShadow: const [
                              BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4)),
                            ],
                          ),
                          child: ClipOval(child: Image.asset('assets/images/play_store_512.png', fit: BoxFit.cover)),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppColors.accent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(FlutterIslamicIcons.solidHadji, color: AppColors.onAccent, size: 15),
                                    const SizedBox(width: 6),
                                    Text(
                                      _rolEtiketi(user),
                                      style: const TextStyle(
                                        color: AppColors.onAccent,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tripCard({
    required String city,
    required String asset,
    required TripModel? trip,
    required HotelModel? hotel,
    required RoomModel? room,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: SizedBox(
              height: 78,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    asset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(color: AppColors.primaryDark),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: [AppColors.primaryDark.withValues(alpha: 0.92), Colors.black.withValues(alpha: 0.10)],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_rounded, color: AppColors.accent, size: 22),
                        const SizedBox(width: 6),
                        Text(
                          city,
                          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
            child: Column(
              children: [
                _tripRow(Icons.flight_takeoff_rounded, context.l10n.homeTripOf(city), _tripText(trip)),
                _tripRow(Icons.hotel_rounded, context.l10n.homeHotelInfo, _hotelText(hotel)),
                _tripRow(Icons.meeting_room_rounded, context.l10n.homeRoomInfo, _roomText(room)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tripRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Profil kısayol kutucuğu: büyük renkli ikon, kalın başlık, isteğe bağlı alt satır.
class _ProfilKisayol extends StatelessWidget {
  const _ProfilKisayol({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 128,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, Color.lerp(color, Colors.black, 0.25)!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.2),
              ),
              if (subtitle != null && subtitle!.trim().isNotEmpty)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Profil üst alanı zemini: eğik satırlarda hafif tonlu "Rıhven" yazıları.
class _RihvenDesen extends StatelessWidget {
  const _RihvenDesen();

  @override
  Widget build(BuildContext context) {
    final stil = TextStyle(
      color: Colors.white.withValues(alpha: 0.055),
      fontSize: 30,
      fontWeight: FontWeight.w900,
      letterSpacing: 2,
    );
    return ClipRect(
      child: OverflowBox(
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: Transform.rotate(
          angle: -0.32,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 9; i++)
                Padding(
                  padding: EdgeInsetsDirectional.only(start: i.isEven ? 0 : 90, bottom: 14),
                  child: Text('Rıhven   ' * 6, maxLines: 1, softWrap: false, style: stil),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
