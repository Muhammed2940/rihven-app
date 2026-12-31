import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../common/widgets/login_required.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../auth/models/user_model.dart';
import '../data/mesaj_service.dart';
import 'arkadaslar_view.dart';
import 'sohbet_screen.dart';

/// Mesajlar: acenteli kullanıcıda "Acente" (grup + birebir) ve "Arkadaşlar" sekmeleri,
/// acentesiz kullanıcıda yalnız arkadaşlar.
class SohbetlerScreen extends StatefulWidget {
  const SohbetlerScreen({super.key});

  @override
  State<SohbetlerScreen> createState() => _SohbetlerScreenState();
}

class _SohbetlerScreenState extends State<SohbetlerScreen> {
  @override
  void initState() {
    super.initState();
    final u = context.read<AppStateProvider>().currentUser;
    final ag = u?.agencyId ?? '';
    if (ag.isNotEmpty) {
      MesajService.instance.grubuHazirla(ag).catchError((Object e) => debugPrint('Grup hazırlanamadı: $e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final u = context.watch<AppStateProvider>().currentUser;
    final ag = u?.agencyId ?? '';
    if (u == null) return LoginRequiredScreen(title: l.mesajTitle, icon: Icons.forum_outlined);
    // Esnaf mesajlaşamaz.
    if (u.isMerchant) {
      return Scaffold(
        appBar: AppBar(title: Text(l.mesajTitle)),
        body: MesajBos(icon: Icons.forum_outlined, text: l.mesajNoAgency),
      );
    }
    // Acentesiz (bireysel) kullanıcı: yalnız arkadaşlar.
    if (ag.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l.mesajTitle)),
        body: ArkadaslarView(key: ValueKey(u.id), uid: u.id),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Builder(
        builder: (context) {
          final tabs = DefaultTabController.of(context);
          return Scaffold(
            appBar: AppBar(
              title: Text(l.mesajTitle),
              bottom: TabBar(
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: AppColors.goldLight,
                labelStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                tabs: [
                  Tab(text: l.mesajTabAgency),
                  Tab(text: l.mesajTabFriends),
                ],
              ),
            ),
            // "Yeni sohbet" yalnız acente sekmesinde.
            floatingActionButton: AnimatedBuilder(
              animation: tabs,
              builder: (context, _) => tabs.index != 0
                  ? const SizedBox.shrink()
                  : FloatingActionButton.extended(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      onPressed: () => _yeniSohbet(u),
                      icon: const Icon(Icons.edit_rounded),
                      label: Text(l.mesajNew),
                    ),
            ),
            body: TabBarView(
              children: [
                _acenteListesi(u, ag),
                ArkadaslarView(key: ValueKey(u.id), uid: u.id),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _acenteListesi(UserModel u, String ag) {
    final l = context.l10n;
    final svc = MesajService.instance;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        StreamBuilder<Sohbet?>(
          stream: svc.grup(ag),
          builder: (context, snap) => _GrupKarti(
            sohbet: snap.data,
            ben: u.id,
            onTap: () => _ac(MesajService.grupId(ag), l.mesajGroupName, grup: true),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
          child: Text(
            l.mesajDirect,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
          ),
        ),
        StreamBuilder<List<Sohbet>>(
          stream: svc.dmler(u.id),
          builder: (context, snap) {
            if (snap.hasError) return MesajBos(icon: Icons.wifi_off_rounded, text: l.mesajLoadError);
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
            final l2 = snap.data!;
            if (l2.isEmpty) return MesajBos(icon: Icons.chat_bubble_outline_rounded, text: l.mesajNoDirect);
            return MesajKutusu(
              children: [
                for (var i = 0; i < l2.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 74),
                  SohbetSatiri(
                    sohbet: l2[i],
                    ben: u.id,
                    onTap: () => _ac(l2[i].id, l2[i].baslik(u.id, ''), grup: false),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  void _ac(String id, String baslik, {required bool grup}) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SohbetScreen(sohbetId: id, baslik: baslik, grup: grup),
    ),
  );

  Future<void> _yeniSohbet(UserModel ben) async {
    final secilen = await showModalBottomSheet<UserModel>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _KisiSec(ben: ben),
    );
    if (secilen == null || !mounted) return;
    final hata = context.l10n.mesajOpenFailed;
    try {
      final id = await MesajService.instance.dmAc(
        ben: ben.id,
        benAd: ben.userName,
        diger: secilen.id,
        digerAd: secilen.userName,
        agencyId: ben.agencyId ?? '',
      );
      _ac(id, secilen.userName, grup: false);
    } catch (e) {
      debugPrint('Sohbet açılamadı: $e');
      GlobalSnackbar.showError(hata);
    }
  }
}

/// Yeni sohbet için kişi seçimi. Yönetici acentedeki herkesi, rehber kendi hacılarını,
/// hacı ise rehberini görür (diğer hacılara gruptaki adlarına dokunarak yazılır).
class _KisiSec extends StatefulWidget {
  const _KisiSec({required this.ben});

  final UserModel ben;

  @override
  State<_KisiSec> createState() => _KisiSecState();
}

class _KisiSecState extends State<_KisiSec> {
  List<UserModel>? _kisiler;
  String _ara = '';

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final b = widget.ben;
    final sonuc = <UserModel>[];
    try {
      sonuc.addAll(await MesajService.instance.kisiler(b));
    } catch (e) {
      debugPrint('Kişiler okunamadı: $e');
    }
    sonuc.removeWhere((x) => x.id == b.id || x.isMerchant);
    sonuc.sort((a, c) => a.userName.toLowerCase().compareTo(c.userName.toLowerCase()));
    if (mounted) setState(() => _kisiler = sonuc);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final k = _kisiler;
    final liste = k?.where((x) => x.userName.toLowerCase().contains(_ara.toLowerCase())).toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: Column(
        children: [
          Text(l.mesajPickPerson, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _ara = v),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: l.mesajSearch,
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: liste == null
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : liste.isEmpty
                ? MesajBos(icon: Icons.person_search_rounded, text: l.mesajNoContacts)
                : ListView.builder(
                    itemCount: liste.length,
                    itemBuilder: (context, i) {
                      final x = liste[i];
                      return ListTile(
                        leading: Avatar(ad: x.userName),
                        title: Text(x.userName, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(rolAdi(context, x)),
                        onTap: () => Navigator.pop(context, x),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

String rolAdi(BuildContext context, UserModel u) {
  final l = context.l10n;
  if (u.isRehber) return l.mesajRoleGuide;
  if (u.isAgencyAdmin || u.isGlobalAdmin) return l.mesajRoleAgency;
  return l.mesajRolePilgrim;
}

class _GrupKarti extends StatelessWidget {
  const _GrupKarti({required this.sohbet, required this.ben, required this.onTap});

  final Sohbet? sohbet;
  final String ben;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = sohbet;
    final yeni = s?.okunmadi(ben) ?? false;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [BoxShadow(color: Color(0x22051F20), blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.groups_rounded, color: AppColors.goldLight, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.mesajGroupName,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (s == null || s.sonMetin.isEmpty) ? l.mesajGroupSub : s.sonMetin,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: yeni ? 1 : 0.78),
                        fontSize: 13.5,
                        fontWeight: yeni ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (s?.guncellendi != null)
                    Text(
                      zamanKisa(context, s!.guncellendi!),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11.5),
                    ),
                  const SizedBox(height: 6),
                  if (yeni)
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(color: AppColors.goldLight, shape: BoxShape.circle),
                    )
                  else
                    Icon(Icons.chevron_right_rounded, color: Colors.white.withValues(alpha: 0.7)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SohbetSatiri extends StatelessWidget {
  const SohbetSatiri({super.key, required this.sohbet, required this.ben, required this.onTap});

  final Sohbet sohbet;
  final String ben;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ad = sohbet.baslik(ben, '');
    final yeni = sohbet.okunmadi(ben);
    final ben2 = sohbet.sonGonderen == ben;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Avatar(ad: ad),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ad.isEmpty ? '—' : ad,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sohbet.sonMetin.isEmpty
                        ? l.mesajStartHint
                        : (ben2 ? '${l.mesajYou}: ${sohbet.sonMetin}' : sohbet.sonMetin),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: yeni ? AppColors.text : AppColors.textMuted,
                      fontWeight: yeni ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (sohbet.guncellendi != null)
                  Text(
                    zamanKisa(context, sohbet.guncellendi!),
                    style: TextStyle(fontSize: 11.5, color: yeni ? AppColors.emerald600 : AppColors.textMuted),
                  ),
                const SizedBox(height: 6),
                if (yeni)
                  Container(
                    width: 11,
                    height: 11,
                    decoration: const BoxDecoration(color: AppColors.emerald600, shape: BoxShape.circle),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Ad baş harfli yuvarlak avatar (renk adtan türetilir).
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.ad, this.boyut = 48});

  final String ad;
  final double boyut;

  static const _renkler = [
    AppColors.emerald600,
    AppColors.goldDark,
    AppColors.emerald800,
    Color(0xFF2F7DB0),
    Color(0xFF7D6AA8),
    Color(0xFFB8485A),
  ];

  @override
  Widget build(BuildContext context) {
    final p = ad.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final harf = p.isEmpty ? '?' : (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
    final r = _renkler[ad.codeUnits.fold<int>(0, (a, c) => a + c) % _renkler.length];
    return Container(
      width: boyut,
      height: boyut,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: r.withValues(alpha: 0.14), shape: BoxShape.circle),
      child: Text(
        harf,
        style: TextStyle(color: r, fontWeight: FontWeight.w800, fontSize: boyut * 0.36),
      ),
    );
  }
}

/// Listeleri saran beyaz, yuvarlak köşeli kutu.
class MesajKutusu extends StatelessWidget {
  const MesajKutusu({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 14, offset: Offset(0, 4))],
    ),
    // Satırların dokunma efekti beyaz zeminin üstünde görünsün.
    child: Material(
      type: MaterialType.transparency,
      child: Column(children: children),
    ),
  );
}

/// Bugünse saat, dün "Dün", bu yılsa gün ay, değilse tam tarih.
String zamanKisa(BuildContext context, DateTime t) {
  final n = DateTime.now();
  final bugun = DateTime(n.year, n.month, n.day);
  final g = DateTime(t.year, t.month, t.day);
  final fark = bugun.difference(g).inDays;
  if (fark == 0) return DateFormat('HH:mm').format(t);
  if (fark == 1) return context.l10n.mesajYesterday;
  if (t.year == n.year) return DateFormat('d MMM').format(t);
  return DateFormat('d.MM.y').format(t);
}

class MesajBos extends StatelessWidget {
  const MesajBos({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
    child: Column(
      children: [
        Icon(icon, size: 44, color: AppColors.sage),
        const SizedBox(height: 12),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted, height: 1.4),
        ),
      ],
    ),
  );
}
