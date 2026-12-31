import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../admin/data/agency_repository.dart';
import '../../admin/models/agency_model.dart';
import '../shared/cc_api.dart';
import '../../../common/services/auth_api_service.dart';
import '../../../common/widgets/auth_access_widgets.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/firestore_utils.dart';
import '../../admin/widgets/no_access_screen.dart';
import '../../auth/models/user_model.dart';
import '../../info_screen/widgets/info_widgets.dart';
import '../../konaklama/data/konaklama_repository.dart';
import '../../konaklama/models/konaklama_model.dart';
import '../../paketler/widgets/paket_sec_card.dart';
import '../audit/audit_labels.dart';
import '../packages/cc_packages_screen.dart';
import '../packages/grant_package_dialog.dart';
import '../packages/package_service.dart';
import '../shared/cc_widgets.dart';

/// Hangi filtreyle açılacağı (Genel Bakış kartından gelir).
enum CcUserFilter { all, active24, active30 }

/// Tüm platformun kullanıcıları (süper admin, destek, muhasebe).
/// Rol çipleri, aktiflik filtresi, arama; dokununca ayrıntı kartı.
class CcUsersScreen extends StatefulWidget {
  final CcUserFilter initialFilter;
  const CcUsersScreen({super.key, this.initialFilter = CcUserFilter.all});

  @override
  State<CcUsersScreen> createState() => _CcUsersScreenState();
}

class _Row {
  final UserModel user;
  final DateTime? lastActive;
  const _Row(this.user, this.lastActive);
}

class _CcUsersScreenState extends State<CcUsersScreen> {
  late CcUserFilter _filter = widget.initialFilter;
  String? _role; // null = tüm roller
  bool _bireyselOnly = false;
  String _query = '';
  Timer? _debounce;

  /// Sayfa boyutu (Spark kotası: tüm `users` hiçbir zaman tek seferde okunmaz).
  static const _pageSize = 50;

  final List<_Row> _rows = [];
  Map<String, String> _agencies = const {};
  ({int total, int dau, int mau, int new30})? _counts;
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  List<_Row>? _apiAll; // API kipi: sunucu listesi bir kez alınır, istemcide sayfalanır
  int _apiShown = _pageSize;
  bool _hasMore = false;
  bool _loading = true;
  bool _failed = false;
  int _generation = 0; // süzgeç değişince eski yanıtlar atılır

  CollectionReference<Map<String, dynamic>> get _usersCol => FirebaseFirestore.instance.collection('users');

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  static int _byActivity(_Row a, _Row b) {
    final x = a.lastActive, y = b.lastActive;
    if (x == null && y == null) return a.user.userName.compareTo(b.user.userName);
    if (x == null) return 1;
    if (y == null) return -1;
    return y.compareTo(x);
  }

  static _Row _rowOf(DocumentSnapshot<Map<String, dynamic>> d) =>
      _Row(UserModel.fromFirestore(d), toDateTime(d.data()?['last_active_at']));

  Future<int> _count(Query<Map<String, dynamic>> q) async => (await q.count().get()).count ?? 0;

  /// Sayaçlar, acente adları ve ilk sayfa.
  Future<void> _refresh() async {
    _apiAll = null;
    await Future.wait([_loadMeta(), _reload()]);
  }

  Future<void> _loadMeta() async {
    if (CcApi.on) return; // API kipinde sayaçlar listeden hesaplanır
    try {
      final now = DateTime.now();
      Timestamp ago(Duration d) => Timestamp.fromDate(now.subtract(d));
      final agencies = await FirebaseFirestore.instance.collection('agencies').get();
      final c = await Future.wait([
        _count(_usersCol),
        _count(_usersCol.where('last_active_at', isGreaterThanOrEqualTo: ago(const Duration(hours: 24)))),
        _count(_usersCol.where('last_active_at', isGreaterThanOrEqualTo: ago(const Duration(days: 30)))),
        _count(_usersCol.where('created_at', isGreaterThan: ago(const Duration(days: 30)))),
      ]);
      if (!mounted) return;
      setState(() {
        _agencies = {for (final d in agencies.docs) d.id: toStr(d.data()['name'], d.id)};
        _counts = (total: c[0], dau: c[1], mau: c[2], new30: c[3]);
      });
    } catch (e) {
      debugPrint('CcUsers sayaç: $e');
    }
  }

  /// Süzgeç/arama değişince listeyi baştan yükler.
  Future<void> _reload() {
    _generation++;
    _cursor = null;
    _apiShown = _pageSize;
    setState(() {
      _rows.clear();
      _hasMore = false;
      _failed = false;
    });
    return _loadPage();
  }

  void _setFilter(VoidCallback change) {
    change();
    _reload();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || v.trim() == _query) return;
      _setFilter(() => _query = v.trim());
    });
  }

  Future<void> _loadPage() async {
    final gen = _generation;
    setState(() => _loading = true);
    try {
      if (CcApi.on) {
        await _loadApi(gen);
      } else if (_query.isNotEmpty) {
        final found = await _search(_query);
        if (!mounted || gen != _generation) return;
        _rows
          ..clear()
          ..addAll(found);
      } else {
        await _loadFirestorePage(gen);
      }
    } catch (e) {
      debugPrint('CcUsers: $e');
      if (gen == _generation) _failed = true;
    } finally {
      if (mounted && gen == _generation) setState(() => _loading = false);
    }
  }

  /// Aktiflik süzgecinde son etkinliğe, "tümü"nde ada göre sıralı bir sayfa.
  /// İndeksler: users (user_type|account_kind, user_name) ve (…, last_active_at DESC).
  Future<void> _loadFirestorePage(int gen) async {
    Query<Map<String, dynamic>> q = _usersCol;
    if (_role != null) q = q.where('user_type', isEqualTo: _role);
    if (_bireyselOnly) q = q.where('account_kind', isEqualTo: AccountKind.bireysel);
    final window = _filterWindow;
    if (window == null) {
      q = q.orderBy('user_name');
    } else {
      q = q
          .where('last_active_at', isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime.now().subtract(window)))
          .orderBy('last_active_at', descending: true);
    }
    final cursor = _cursor;
    if (cursor != null) q = q.startAfterDocument(cursor);
    final snap = await q.limit(_pageSize).get();
    if (!mounted || gen != _generation) return;
    _rows.addAll(snap.docs.map(_rowOf));
    if (snap.docs.isNotEmpty) _cursor = snap.docs.last;
    _hasMore = snap.docs.length == _pageSize;
  }

  Duration? get _filterWindow => switch (_filter) {
        CcUserFilter.all => null,
        CcUserFilter.active24 => const Duration(hours: 24),
        CcUserFilter.active30 => const Duration(days: 30),
      };

  bool _matchesFilters(_Row r) {
    final window = _filterWindow;
    if (_role != null && r.user.userType != _role) return false;
    if (_bireyselOnly && r.user.accountKind != AccountKind.bireysel) return false;
    return window == null || _activeWithin(r.lastActive, window);
  }

  static String _trUpper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
  static String _trLower(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  /// Sunucu tarafı ön ek araması (Firestore'da "içinde geçen" araması yok): ad, TC, telefon,
  /// kullanıcı ID, e-posta ve acente adı. Her sorgu en çok [_pageSize] belge okur.
  Future<List<_Row>> _search(String q) async {
    Future<QuerySnapshot<Map<String, dynamic>>> prefix(String field, String value) =>
        _usersCol.orderBy(field).startAt([value]).endAt(['$value\uf8ff']).limit(_pageSize).get();

    final queries = <Future<QuerySnapshot<Map<String, dynamic>>>>[];
    final digits = q.replaceAll(RegExp(r'[\s()-]'), '');
    if (q.contains('@')) {
      queries.add(prefix('email', q.toLowerCase()));
    } else if (RegExp(r'^\+?\d+$').hasMatch(digits)) {
      queries.add(prefix('user_tc', digits));
      queries.add(prefix('login_id', digits));
      for (final tel in {digits, '0$digits', '+90$digits'}) {
        queries.add(prefix('user_tel', tel));
      }
    } else {
      final title = q.split(' ').map((w) => w.isEmpty ? w : _trUpper(w[0]) + _trLower(w.substring(1))).join(' ');
      for (final name in {q, title, _trUpper(q)}) {
        queries.add(prefix('user_name', name));
      }
      queries.add(prefix('email', q.toLowerCase()));
      final lower = _trLower(q);
      for (final a in _agencies.entries.where((a) => _trLower(a.value).contains(lower)).take(3)) {
        queries.add(_usersCol.where('agency_id', isEqualTo: a.key).limit(_pageSize).get());
      }
    }
    final byId = <String, _Row>{};
    for (final s in await Future.wait(queries)) {
      for (final d in s.docs) {
        byId[d.id] = _rowOf(d);
      }
    }
    return byId.values.where(_matchesFilters).toList()..sort(_byActivity);
  }

  Future<void> _loadApi(int gen) async {
    var all = _apiAll;
    if (all == null) {
      final r = await Future.wait<Object>([
        CcApi.items('/users', query: {'limit': '5000'}),
        AgencyRepository.instance.getAgencies(),
      ]);
      all = [
        for (final m in r[0] as List<Map<String, dynamic>>)
          _Row(UserModel.fromMap('${m['id']}', m), toDateTime(m['last_active_at'])),
      ]..sort(_byActivity);
      if (!mounted) return;
      _apiAll = all;
      _agencies = {for (final a in r[1] as List<AgencyModel>) a.id: a.name};
      final now = DateTime.now();
      _counts = (
        total: all.length,
        dau: all.where((r) => _activeWithin(r.lastActive, const Duration(hours: 24))).length,
        mau: all.where((r) => _activeWithin(r.lastActive, const Duration(days: 30))).length,
        new30: all.where((r) => r.user.createdAt != null && now.difference(r.user.createdAt!).inDays < 30).length,
      );
    }
    if (gen != _generation) return;
    final q = _query.toLowerCase();
    final list = all.where((r) {
      if (!_matchesFilters(r)) return false;
      if (q.isEmpty) return true;
      final u = r.user;
      return u.userName.toLowerCase().contains(q) ||
          u.userTc.contains(q) ||
          u.userTel.contains(q) ||
          (u.email ?? '').toLowerCase().contains(q) ||
          (_agencies[u.agencyId] ?? '').toLowerCase().contains(q);
    }).toList();
    _rows
      ..clear()
      ..addAll(list.take(_apiShown));
    _hasMore = list.length > _apiShown;
  }

  void _loadMore() {
    if (CcApi.on) _apiShown += _pageSize;
    _loadPage();
  }

  bool _activeWithin(DateTime? d, Duration w) => d != null && DateTime.now().difference(d) <= w;

  static const _roles = [
    UserType.misafir,
    UserType.rehber,
    UserType.acenteAdmin,
    UserType.yonetici,
    UserType.superAdmin,
    UserType.destek,
    UserType.muhasebe,
    UserType.esnaf,
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final me = context.watch<AppStateProvider>().currentUser;
    if (me == null || !(me.usesControlCenter)) return NoAccessScreen(title: t.ccUsrTitle);

    final counts = _counts;
    String num(int? v) => v == null ? '…' : CcFmt.num0(v);
    return CcPage(
      title: t.ccUsrTitle,
      subtitle: t.ccUsrSubtitle,
      onRefresh: _refresh,
      body: [
        CcKpiGrid(children: [
          CcKpiTile(
            icon: Icons.groups_rounded,
            value: num(counts?.total),
            label: t.ccUsrTotal,
            onTap: () => _setFilter(() => _filter = CcUserFilter.all),
          ),
          CcKpiTile(
            icon: Icons.bolt_rounded,
            color: CcColors.info,
            value: num(counts?.dau),
            label: t.ccUsrDau,
            onTap: () => _setFilter(() => _filter = CcUserFilter.active24),
          ),
          CcKpiTile(
            icon: Icons.calendar_month_rounded,
            color: CcColors.gold,
            value: num(counts?.mau),
            label: t.ccUsrMau,
            onTap: () => _setFilter(() => _filter = CcUserFilter.active30),
          ),
          CcKpiTile(
            icon: Icons.person_add_alt_1_rounded,
            color: CcColors.ok,
            value: num(counts?.new30),
            label: t.ccUsrNew30,
          ),
        ]),
        const SizedBox(height: 4),
        TextField(
          onChanged: _onSearch,
          decoration: InputDecoration(
            hintText: t.ccUsrSearch,
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 10),
        _chips([
          (t.ccUsrAll, _filter == CcUserFilter.all, () => _setFilter(() => _filter = CcUserFilter.all)),
          (t.ccUsrActive24, _filter == CcUserFilter.active24, () => _setFilter(() => _filter = CcUserFilter.active24)),
          (t.ccUsrActive30, _filter == CcUserFilter.active30, () => _setFilter(() => _filter = CcUserFilter.active30)),
        ]),
        const SizedBox(height: 6),
        _chips([
          (t.ccUsrAll, _role == null, () => _setFilter(() => _role = null)),
          for (final r in _roles) (ccRoleLabel(context, r), _role == r, () => _setFilter(() => _role = r)),
          (t.ccPkgFilterBireysel, _bireyselOnly, () => _setFilter(() => _bireyselOnly = !_bireyselOnly)),
        ]),
        const SizedBox(height: 12),
        CcSection(
          title: t.ccUsrCount(_rows.length),
          child: Column(
            children: [
              for (final r in _rows)
                _UserTile(
                  row: r,
                  agencyName: _agencies[r.user.agencyId],
                  onTap: () => _showDetail(r, _agencies[r.user.agencyId], me),
                ),
              if (_loading)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (_failed)
                CcEmpty(icon: Icons.cloud_off_rounded, message: t.ccUsrLoadFailed)
              else if (_rows.isEmpty)
                CcEmpty(icon: Icons.person_search_rounded, message: t.ccUsrEmpty),
              if (_hasMore && !_loading)
                TextButton.icon(
                  onPressed: _loadMore,
                  icon: const Icon(Icons.expand_more_rounded),
                  label: Text(t.ccAuditLoadMore),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chips(List<(String, bool, VoidCallback)> items) => SizedBox(
        height: 38,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final (label, selected, onTap) in items)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => onTap(),
                  showCheckmark: false,
                  selectedColor: CcColors.mid,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: CcColors.mint),
                  labelStyle: TextStyle(fontWeight: FontWeight.w600, color: selected ? Colors.white : CcColors.ink),
                ),
              ),
          ],
        ),
      );

  void _showDetail(_Row r, String? agencyName, UserModel me) {
    final t = context.l10n;
    final u = r.user;
    final hasAgency = (u.agencyId ?? '').isNotEmpty;
    final canReset = AuthApiService.canReset(me, u);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _Avatar(name: u.userName, role: u.userType, radius: 28),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(u.userName,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: CcColors.ink)),
                        const SizedBox(height: 4),
                        CcBadge(text: ccRoleLabel(context, u.userType), color: ccRoleColor(u.userType)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _info(Icons.badge_outlined, t.ccUsrTc, u.userTc.isEmpty ? '-' : u.userTc),
              // Kullanıcı ID (kopyalanabilir); PIN/şifre hiçbir zaman gösterilmez.
              if (!u.isMerchant) LoginIdRow(loginId: u.loginId, iconColor: CcColors.mid, labelWidth: 110),
              _info(Icons.phone_outlined, t.ccUsrPhone, u.userTel.isEmpty ? '-' : u.userTel),
              _info(Icons.business_outlined, t.ccUsrAgency, hasAgency ? (agencyName ?? u.agencyId!) : t.ccUsrNoAgency),
              _info(Icons.bolt_rounded, t.ccUsrLastActive,
                  r.lastActive == null ? t.ccUsrNeverActive : CcFmt.dateTime(r.lastActive)),
              _info(Icons.event_outlined, t.ccUsrCreated, CcFmt.date(u.createdAt)),
              if (u.accountKind == AccountKind.bireysel) ...[
                if ((u.email ?? '').isNotEmpty) _info(Icons.alternate_email_rounded, t.ccPkgEmail, u.email!),
                _PackageInfo(uid: u.id, info: _info),
                // Konaklama/acil kişi: yalnız süper admin ve destek (kural da böyle).
                if ((me.isSuperAdmin || me.isSupport) && !CcApi.on) _KonaklamaInfo(uid: u.id),
                if (me.isSuperAdmin) ...[
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: CcColors.gold),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final ok = await showGrantPackageDialog(context, actor: me, uid: u.id, name: u.userName);
                      if (ok && mounted) _refresh();
                    },
                    icon: const Icon(Icons.card_giftcard_rounded),
                    label: Text(t.ccPkgGrant),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => CcPackagesScreen(initialQuery: (u.email ?? '').isNotEmpty ? u.email! : u.userName),
                      ));
                    },
                    icon: const Icon(Icons.workspace_premium_rounded),
                    label: Text(t.ccPkgUserOpen),
                  ),
                ],
              ],
              if (hasAgency) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pushNamed(context, '/super-admin/agency', arguments: u.agencyId);
                  },
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(t.ccUsrOpenAgency),
                ),
              ],
              if (canReset) ...[
                const SizedBox(height: 10),
                ResetSecretButton(
                  target: u,
                  onIssued: (c) {
                    // Servis login_id üretmiş olabilir; liste yenilensin.
                    if ((u.loginId ?? '') != c.loginId && mounted) _refresh();
                  },
                ),
              ],
              // Süper admin: kullanıcının ekranını onun gözünden görme (henüz pasif).
              if (me.isSuperAdmin) ...[
                const SizedBox(height: 10),
                const ViewAsUserButton(),
              ],
            ],
          ),
          ),
        ),
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Icon(icon, size: 20, color: CcColors.mid),
            const SizedBox(width: 12),
            Text(label, style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600, color: CcColors.ink)),
            ),
          ],
        ),
      );
}

/// Bireysel kullanıcının kendi girdiği konaklama ve profil bilgileri (salt okunur).
class _KonaklamaInfo extends StatefulWidget {
  final String uid;
  const _KonaklamaInfo({required this.uid});

  @override
  State<_KonaklamaInfo> createState() => _KonaklamaInfoState();
}

class _KonaklamaInfoState extends State<_KonaklamaInfo> {
  late final Future<KonaklamaBilgisi?> _future = KonaklamaRepository.instance.getir(widget.uid);

  static String _birlestir(List<String> parcalar, [String ayrac = ' · ']) =>
      parcalar.where((s) => s.isNotEmpty).join(ayrac);

  static String _aralik(DateTime? a, DateTime? b) =>
      a == null && b == null ? '' : '${CcFmt.date(a)} – ${CcFmt.date(b)}';

  static String _otel(SehirKonaklama s) => _birlestir([
        s.ad,
        s.adres,
        s.telefon,
        if (s.oda.isNotEmpty) l10n.homeRoom(s.oda),
        _aralik(s.giris, s.cikis),
        if (s.konum != null) '${s.konum!.latitude.toStringAsFixed(5)}, ${s.konum!.longitude.toStringAsFixed(5)}',
      ], '\n');

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return FutureBuilder<KonaklamaBilgisi?>(
      future: _future,
      builder: (context, snap) {
        // Okunamazsa (yetki/bağlantı) bölüm sessizce gizlenir.
        if (snap.connectionState != ConnectionState.done || snap.hasError) return const SizedBox.shrink();
        final b = snap.data;
        final satirlar = <(IconData, String, String)>[
          if (b != null) ...[
            (Icons.phone_iphone_rounded, t.ccUsrPhone, b.telefon),
            (Icons.location_city_rounded, t.konaklamaCcResidence, _birlestir([b.sehir, b.ulke], ' / ')),
            (Icons.contact_emergency_rounded, t.konaklamaCcEmergency, _birlestir([b.acilAd, b.acilTelefon], '\n')),
            (Icons.flight_takeoff_rounded, t.konaklamaCcTravel, _aralik(b.gidis, b.donus)),
            (Icons.hotel_rounded, t.commonMecca, _otel(b.mekke)),
            (Icons.hotel_rounded, t.commonMedina, _otel(b.medine)),
          ],
        ].where((s) => s.$3.isNotEmpty).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoSectionLabel(t.konaklamaCcTitle, icon: Icons.hotel_rounded),
            if (satirlar.isEmpty)
              Text(t.konaklamaCcEmpty, style: const TextStyle(color: AppColors.textMuted))
            else
              for (final (ikon, etiket, deger) in satirlar)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(ikon, size: 20, color: CcColors.mid),
                      const SizedBox(width: 12),
                      SizedBox(width: 90, child: Text(etiket, style: const TextStyle(color: AppColors.textMuted))),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(
                          deger,
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontWeight: FontWeight.w600, color: CcColors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// Bireysel kullanıcının paket satırı (entitlements/{uid}); okunamazsa sessizce gizlenir.
class _PackageInfo extends StatelessWidget {
  final String uid;
  final Widget Function(IconData, String, String) info;
  const _PackageInfo({required this.uid, required this.info});

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return FutureBuilder<PackageRow?>(
      future: PackageService.instance.forUser(uid),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 4);
        if (snap.hasError) return const SizedBox.shrink();
        final p = snap.data;
        if (p == null) return info(Icons.workspace_premium_outlined, t.ccPkgUserPackage, t.ccPkgUserNoPackage);
        final status = switch (p.tabAt(DateTime.now())) {
          PackageTab.pending => t.ccPkgStatusPending,
          PackageTab.active => t.ccPkgStatusActive,
          PackageTab.expired => t.ccPkgStatusExpired,
        };
        return info(Icons.workspace_premium_rounded, t.ccPkgUserPackage,
            '${PaketSecCard.paketName(context, p.paket)} · $status · ${CcFmt.date(p.paidUntil)}');
      },
    );
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  final String role;
  final double radius;
  const _Avatar({required this.name, required this.role, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final c = ccRoleColor(role);
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.withValues(alpha: 0.14),
      child: Text(
        name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase(),
        style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: radius * 0.8),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final _Row row;
  final String? agencyName;
  final VoidCallback onTap;
  const _UserTile({required this.row, required this.agencyName, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final u = row.user;
    final active = row.lastActive != null && DateTime.now().difference(row.lastActive!).inHours < 24;
    return CcPanel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Stack(
            children: [
              _Avatar(name: u.userName, role: u.userType),
              if (active)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: CcColors.ok,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u.userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: CcColors.ink)),
                const SizedBox(height: 2),
                Text(
                  '${(u.agencyId ?? '').isEmpty ? t.ccUsrNoAgency : (agencyName ?? u.agencyId!)} · '
                  '${row.lastActive == null ? t.ccUsrNeverActive : ccRelativeTime(context, row.lastActive)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          CcBadge(text: ccRoleLabel(context, u.userType), color: ccRoleColor(u.userType)),
        ],
      ),
    );
  }
}
