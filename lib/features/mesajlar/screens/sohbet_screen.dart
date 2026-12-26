import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../data/arkadas_backend.dart';
import '../data/mesaj_service.dart';
import '../mesh/mesh_chat.dart';
import '../mesh/mesh_chat_protocol.dart';
import 'sohbetler_screen.dart' show Avatar;

/// Tek sohbet: balonlar, konum paylaşımı, birebirde okundu bilgisi.
/// Grupta bir gönderenin adına dokununca onunla birebir sohbet açılır.
class SohbetScreen extends StatefulWidget {
  const SohbetScreen({super.key, required this.sohbetId, required this.baslik, required this.grup});

  final String sohbetId;
  final String baslik;
  final bool grup;

  @override
  State<SohbetScreen> createState() => _SohbetScreenState();
}

class _SohbetScreenState extends State<SohbetScreen> with WidgetsBindingObserver {
  final _yazi = TextEditingController();
  final _svc = MesajService.instance;
  late final Stream<List<Mesaj>> _mesajlar = _svc.mesajlar(widget.sohbetId);
  late final Stream<Sohbet?> _sohbet = _svc.sohbet(widget.sohbetId);
  bool get _arkadas => widget.sohbetId.startsWith('ar_');
  // Arkadaşlık bittiyse sohbet okunur kalır, yazı alanı yerine uyarı gösterilir.
  late final Stream<bool>? _arkadasMi = _arkadas ? ArkadasBackend.instance.arkadasMi(widget.sohbetId) : null;
  bool _gonderiyor = false;
  bool _konumAliniyor = false;
  int _sonSayi = -1;

  String get _ben => context.read<AppStateProvider>().currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _svc.acikSohbet = widget.sohbetId;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _svc.acikSohbet = state == AppLifecycleState.resumed ? widget.sohbetId : null;
    if (state == AppLifecycleState.resumed) _svc.okundu(widget.sohbetId, _ben);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_svc.acikSohbet == widget.sohbetId) _svc.acikSohbet = null;
    _yazi.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    var metin = _yazi.text.trim();
    if (metin.isEmpty || _gonderiyor) return;
    // İnternetsiz ağda paket sınırı: 140 harf.
    if (_svc.agdanGider(widget.sohbetId)) metin = ChatPlain.kes(metin);
    final u = context.read<AppStateProvider>().currentUser;
    if (u == null) return;
    setState(() => _gonderiyor = true);
    _yazi.clear();
    try {
      await _svc.gonder(
        sohbetId: widget.sohbetId,
        ben: u.id,
        benAd: u.userName,
        metin: metin.length > 2000 ? metin.substring(0, 2000) : metin,
        onizleme: widget.grup ? '${u.userName.split(' ').first}: $metin' : metin,
      );
    } catch (e) {
      debugPrint('Mesaj gönderilemedi: $e');
      _yazi.text = metin;
      if (mounted) GlobalSnackbar.showError(context.l10n.mesajSendFailed);
    } finally {
      if (mounted) setState(() => _gonderiyor = false);
    }
  }

  Future<void> _konumGonder() async {
    final l = context.l10n;
    final u = context.read<AppStateProvider>().currentUser;
    if (u == null || _konumAliniyor) return;
    setState(() => _konumAliniyor = true);
    try {
      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
      if (izin == LocationPermission.denied || izin == LocationPermission.deniedForever) {
        GlobalSnackbar.showError(l.mesajLocationDenied);
        return;
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      await _svc.gonder(
        sohbetId: widget.sohbetId,
        ben: u.id,
        benAd: u.userName,
        metin: l.mesajLocationText,
        lat: p.latitude,
        lng: p.longitude,
        onizleme: widget.grup
            ? '${u.userName.split(' ').first}: 📍 ${l.mesajLocationText}'
            : '📍 ${l.mesajLocationText}',
      );
    } catch (e) {
      debugPrint('Konum gönderilemedi: $e');
      GlobalSnackbar.showError(l.mesajLocationFailed);
    } finally {
      if (mounted) setState(() => _konumAliniyor = false);
    }
  }

  Future<void> _birebirAc(Mesaj m) async {
    final u = context.read<AppStateProvider>().currentUser;
    if (u == null || m.gonderen == u.id) return;
    try {
      final id = await _svc.dmAc(
        ben: u.id,
        benAd: u.userName,
        diger: m.gonderen,
        digerAd: m.gonderenAd,
        agencyId: u.agencyId ?? '',
      );
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SohbetScreen(sohbetId: id, baslik: m.gonderenAd, grup: false),
        ),
      );
    } catch (e) {
      debugPrint('Birebir açılamadı: $e');
      if (mounted) GlobalSnackbar.showError(context.l10n.mesajOpenFailed);
    }
  }

  Future<void> _secenekler(Mesaj m, bool benim) async {
    final l = context.l10n;
    final u = context.read<AppStateProvider>().currentUser;
    // Arkadaş sohbetinde acente yetkisi geçmez: herkes yalnız kendi mesajını siler.
    final yonetici = !_arkadas && ((u?.isAgencyAdmin ?? false) || (u?.isGlobalAdmin ?? false));
    if (!benim && !yonetici && !widget.grup) return;
    final secim = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.grup && !benim)
              ListTile(
                leading: const Icon(Icons.chat_rounded),
                title: Text(l.mesajReplyPrivately),
                onTap: () => Navigator.pop(ctx, 'dm'),
              ),
            if (benim || yonetici)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                title: Text(l.mesajDelete, style: const TextStyle(color: AppColors.error)),
                onTap: () => Navigator.pop(ctx, 'sil'),
              ),
          ],
        ),
      ),
    );
    if (secim == 'dm') {
      await _birebirAc(m);
    } else if (secim == 'sil') {
      try {
        await _svc.sil(widget.sohbetId, m.id);
      } catch (e) {
        debugPrint('Mesaj silinemedi: $e');
        GlobalSnackbar.showError(l.mesajDeleteFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ben = context.watch<AppStateProvider>().currentUser?.id ?? '';
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F2),
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            if (widget.grup)
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.groups_rounded, color: AppColors.goldLight, size: 22),
              )
            else
              Avatar(ad: widget.baslik, boyut: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.baslik,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<Sohbet?>(
              stream: _sohbet,
              builder: (context, ss) {
                final sohbet = ss.data;
                return StreamBuilder<List<Mesaj>>(
                  stream: _mesajlar,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Center(
                        child: Text(l.mesajLoadError, style: const TextStyle(color: AppColors.textMuted)),
                      );
                    }
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
                    }
                    final m = snap.data!;
                    if (m.length != _sonSayi) {
                      _sonSayi = m.length;
                      WidgetsBinding.instance.addPostFrameCallback((_) => _svc.okundu(widget.sohbetId, ben));
                    }
                    if (m.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            widget.grup ? l.mesajGroupEmpty : l.mesajEmpty,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.textMuted, height: 1.4),
                          ),
                        ),
                      );
                    }
                    // Birebirde karşı tarafın son okuma zamanı.
                    final digerOkudu = (!widget.grup && sohbet != null) ? sohbet.okundu[sohbet.digeri(ben)] : null;
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                      itemCount: m.length,
                      itemBuilder: (context, i) {
                        final x = m[i];
                        final onceki = i + 1 < m.length ? m[i + 1] : null;
                        final benim = x.gonderen == ben;
                        final xz = x.gorunenZaman, oz = onceki?.gorunenZaman;
                        final gunBasi = onceki == null || (xz != null && oz != null && !_ayniGun(xz, oz));
                        final ilkSeri = onceki == null || onceki.gonderen != x.gonderen || gunBasi;
                        final okundu = benim && digerOkudu != null && x.zaman != null && !digerOkudu.isBefore(x.zaman!);
                        return Column(
                          children: [
                            if (gunBasi && xz != null) _GunAyraci(zaman: xz),
                            _Balon(
                              mesaj: x,
                              benim: benim,
                              adGoster: widget.grup && !benim && ilkSeri,
                              okundu: widget.grup ? null : okundu,
                              onAdTap: () => _birebirAc(x),
                              onUzunBas: () => _secenekler(x, benim),
                            ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          StreamBuilder<bool>(
            stream: _arkadasMi,
            builder: (context, snap) => snap.data == false
                ? Container(
                    width: double.infinity,
                    color: Colors.white,
                    padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + MediaQuery.paddingOf(context).bottom),
                    child: Text(
                      l.mesajNotFriends,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15, color: AppColors.textMuted, height: 1.4),
                    ),
                  )
                : ListenableBuilder(
                    listenable: MeshChat.instance,
                    builder: (context, _) {
                      final ag = MeshChat.instance;
                      final agdan = _svc.agdanGider(widget.sohbetId);
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!ag.internet)
                            _AgBandi(
                              metin: agdan
                                  ? l.mesajOfflineBanner
                                  : (widget.grup ? l.mesajOfflineGroupNoKey : l.mesajOfflineNoKey),
                              hazir: agdan,
                            ),
                          _Giris(
                            controller: _yazi,
                            gonderiyor: _gonderiyor,
                            konumAliniyor: _konumAliniyor,
                            onGonder: _gonder,
                            onKonum: _konumGonder,
                            sinir: agdan ? ChatPlain.maxChars : 2000,
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  static bool _ayniGun(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

class _GunAyraci extends StatelessWidget {
  const _GunAyraci({required this.zaman});

  final DateTime zaman;

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final fark = DateTime(n.year, n.month, n.day).difference(DateTime(zaman.year, zaman.month, zaman.day)).inDays;
    final yazi = fark == 0
        ? context.l10n.mesajToday
        : fark == 1
        ? context.l10n.mesajYesterday
        : DateFormat('d MMMM y').format(zaman);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
        child: Text(
          yazi,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted),
        ),
      ),
    );
  }
}

class _Balon extends StatelessWidget {
  const _Balon({
    required this.mesaj,
    required this.benim,
    required this.adGoster,
    required this.okundu,
    required this.onAdTap,
    required this.onUzunBas,
  });

  final Mesaj mesaj;
  final bool benim;
  final bool adGoster;

  /// null: grup (okundu gösterilmez).
  final bool? okundu;
  final VoidCallback onAdTap;
  final VoidCallback onUzunBas;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final renk = benim ? AppColors.emerald700 : Colors.white;
    final yaziRengi = benim ? Colors.white : AppColors.text;
    final z = mesaj.gorunenZaman;
    final saat = z == null ? '' : DateFormat('HH:mm').format(z);
    final soluk = benim ? Colors.white70 : AppColors.textMuted;
    return Align(
      alignment: benim ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: GestureDetector(
          onLongPress: onUzunBas,
          child: Container(
            margin: EdgeInsets.only(top: adGoster ? 8 : 3),
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
            decoration: BoxDecoration(
              color: renk,
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(18),
                topEnd: const Radius.circular(18),
                bottomStart: Radius.circular(benim ? 18 : 5),
                bottomEnd: Radius.circular(benim ? 5 : 18),
              ),
              boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 4, offset: Offset(0, 1))],
            ),
            // IntrinsicWidth: balon metin kadar geniş, saat sağ altta.
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (adGoster)
                    GestureDetector(
                      onTap: onAdTap,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          mesaj.gonderenAd,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                    ),
                  if (mesaj.konum)
                    _KonumKutusu(mesaj: mesaj, benim: benim)
                  else
                    Text(mesaj.metin, style: TextStyle(color: yaziRengi, fontSize: 15, height: 1.35)),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (mesaj.dogrulanmadi) ...[
                        Tooltip(
                          message: l.mesajUnverified,
                          child: Icon(
                            Icons.gpp_maybe_outlined,
                            size: 14,
                            color: AppColors.goldDark,
                            semanticLabel: l.mesajUnverified,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      if (mesaj.internetsiz && !benim) ...[
                        Tooltip(
                          message: l.mesajViaMesh,
                          child: Icon(Icons.bluetooth_rounded, size: 13, color: soluk, semanticLabel: l.mesajViaMesh),
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(saat, style: TextStyle(fontSize: 11, color: soluk)),
                      if (mesaj.bekliyor) ...[
                        const SizedBox(width: 4),
                        Tooltip(
                          message: l.mesajPending,
                          child: Icon(Icons.schedule_rounded, size: 14, color: soluk, semanticLabel: l.mesajPending),
                        ),
                      ] else if (okundu != null) ...[
                        const SizedBox(width: 4),
                        Icon(
                          okundu! ? Icons.done_all_rounded : Icons.done_rounded,
                          size: 15,
                          color: okundu! ? AppColors.goldLight : Colors.white70,
                          semanticLabel: okundu! ? l.mesajSeen : l.mesajSent,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KonumKutusu extends StatelessWidget {
  const _KonumKutusu({required this.mesaj, required this.benim});

  final Mesaj mesaj;
  final bool benim;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => launchUrl(
        Uri.parse('https://www.google.com/maps/search/?api=1&query=${mesaj.lat},${mesaj.lng}'),
        mode: LaunchMode.externalApplication,
      ),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: benim ? Colors.white.withValues(alpha: 0.12) : AppColors.mint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(color: AppColors.goldLight, shape: BoxShape.circle),
              child: const Icon(Icons.location_on_rounded, color: AppColors.emerald900),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.mesajLocationText,
                    style: TextStyle(fontWeight: FontWeight.w800, color: benim ? Colors.white : AppColors.text),
                  ),
                  Text(
                    l.mesajOpenMap,
                    style: TextStyle(fontSize: 12, color: benim ? Colors.white70 : AppColors.emerald700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Giris extends StatelessWidget {
  const _Giris({
    required this.controller,
    required this.gonderiyor,
    required this.konumAliniyor,
    required this.onGonder,
    required this.onKonum,
    this.sinir = 2000,
  });

  /// Harf sınırı (internetsiz ağda 140).
  final int sinir;
  final TextEditingController controller;
  final bool gonderiyor;
  final bool konumAliniyor;
  final VoidCallback onGonder;
  final VoidCallback onKonum;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + MediaQuery.paddingOf(context).bottom),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            tooltip: l.mesajShareLocation,
            onPressed: konumAliniyor ? null : onKonum,
            icon: konumAliniyor
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.location_on_outlined, color: AppColors.emerald700),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 5,
              maxLength: sinir,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                // İnternetsizde kalan harf görünür; normalde sayaç gizli.
                counterText: sinir < 2000 ? null : '',
                hintText: l.mesajHint,
                filled: true,
                fillColor: const Color(0xFFF1F5F2),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Material(
            color: AppColors.primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: gonderiyor ? null : onGonder,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.send_rounded, color: Colors.white, size: 22),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// İnternet yokken yazı alanının üstündeki bilgi bandı.
class _AgBandi extends StatelessWidget {
  const _AgBandi({required this.metin, required this.hazir});

  final String metin;

  /// Ağdan gönderilebiliyor mu (değilse uyarı rengi).
  final bool hazir;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: hazir ? AppColors.mint : AppColors.goldSoft,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hazir ? Icons.bluetooth_searching_rounded : Icons.cloud_off_rounded,
            size: 18,
            color: hazir ? AppColors.emerald700 : AppColors.goldDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(metin, style: const TextStyle(fontSize: 12.5, color: AppColors.text, height: 1.35)),
          ),
        ],
      ),
    );
  }
}
