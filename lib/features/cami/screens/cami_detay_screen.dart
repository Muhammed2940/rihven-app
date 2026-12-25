import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../auth/data/api_auth_service.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../home/widgets/basliklar.dart';
import '../models/cami.dart';
import '../services/cami_service.dart';
import '../widgets/cami_bilgi_formu.dart';
import 'yakin_camiler_screen.dart' show mesafeMetni;

/// Cami ayrıntısı: adres ve yol tarifi, cami özellikleri, vakıf/dernek, çevredeki otopark,
/// Kur'an kursu, gençlik merkezi, kütüphane/okuma salonu, Vikipedi özeti ve topluluk bilgisi.
class CamiDetayScreen extends StatefulWidget {
  const CamiDetayScreen({super.key, required this.cami});
  final Cami cami;

  @override
  State<CamiDetayScreen> createState() => _CamiDetayScreenState();
}

class _CamiDetayScreenState extends State<CamiDetayScreen> {
  final _svc = CamiService.instance;
  late final Future<List<CamiTesis>> _tesisler = _svc
      .cevreTesisleri(widget.cami)
      .catchError((Object _) => <CamiTesis>[]);
  late final Future<WikiOzet?> _wiki = _svc.wikipedia(widget.cami);
  late final Stream<CamiBilgisi?> _bilgi = _svc.bilgiIzle(widget.cami.id).handleError((Object _) {});

  Cami get c => widget.cami;

  Future<void> _yolTarifi(double lat, double lng) async {
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=walking');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      await launchUrl(Uri.parse('geo:$lat,$lng?q=$lat,$lng'), mode: LaunchMode.externalApplication);
    }
  }

  void _paylas() {
    final ad = c.ad.isEmpty ? context.l10n.camiUnnamed : c.ad;
    SharePlus.instance.share(
      ShareParams(
        text: '$ad\n${c.adres ?? ''}\nhttps://www.google.com/maps/search/?api=1&query=${c.lat},${c.lng}'.trim(),
      ),
    );
  }

  Future<void> _duzenle(CamiBilgisi? mevcut) async {
    final l = context.l10n;
    final user = context.read<AppStateProvider>().currentUser;
    if (user == null || (!ApiAuthService.enabled && FirebaseAuth.instance.currentUser == null)) {
      GlobalSnackbar.showError(l.camiLoginRequired);
      return;
    }
    final yonetici = user.isGlobalAdmin;
    final yeni = await showModalBottomSheet<CamiBilgisi>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => CamiBilgiFormu(baslangic: mevcut ?? const CamiBilgisi(), yonetici: yonetici),
    );
    if (yeni == null) return;
    try {
      if (yonetici) {
        await _svc.bilgiKaydet(c, yeni);
        GlobalSnackbar.showSuccess(l.camiInfoPublished);
      } else {
        await _svc.oneriGonder(c, yeni);
        GlobalSnackbar.showSuccess(l.camiSuggestionSent);
      }
    } catch (_) {
      GlobalSnackbar.showError(l.camiSaveError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final yonetici = context.watch<AppStateProvider>().currentUser?.isGlobalAdmin ?? false;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(c.ad.isEmpty ? l.camiUnnamed : c.ad, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [IconButton(tooltip: l.camiShare, icon: const Icon(Icons.share_rounded), onPressed: _paylas)],
      ),
      body: StreamBuilder<CamiBilgisi?>(
        stream: _bilgi,
        builder: (context, snap) {
          final bilgi = snap.data;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              _ustKart(),
              FutureBuilder<WikiOzet?>(
                future: _wiki,
                builder: (_, s) => s.data == null ? const SizedBox.shrink() : _wikiKart(s.data!),
              ),
              SectionHeader(title: l.camiFeatures, icon: FlutterIslamicIcons.solidMosque),
              _ozellikler(bilgi),
              SectionHeader(title: l.camiFoundation, icon: Icons.volunteer_activism_rounded),
              FutureBuilder<List<CamiTesis>>(
                future: _tesisler,
                builder: (_, s) =>
                    _vakif(bilgi, s.data?.where((t) => t.tur == TesisTuru.vakifDernek).toList() ?? const []),
              ),
              SectionHeader(title: l.camiNearby, icon: Icons.near_me_rounded),
              FutureBuilder<List<CamiTesis>>(
                future: _tesisler,
                builder: (_, s) {
                  if (s.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                    );
                  }
                  return _cevre(bilgi, s.data ?? const []);
                },
              ),
              if (bilgi != null && bilgi.aciklama.isNotEmpty) ...[
                SectionHeader(title: l.camiNotes, icon: Icons.notes_rounded),
                _kart(
                  child: Text(
                    bilgi.aciklama,
                    style: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.text),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _duzenle(bilgi),
                icon: const Icon(Icons.edit_note_rounded),
                label: Text(yonetici ? l.camiEditInfo : l.camiSuggestInfo),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              if (yonetici) _oneriler(),
              const SizedBox(height: 14),
              Text(
                l.camiSourceNote,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.4),
              ),
            ],
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------ parçalar

  Widget _kart({required Widget child, EdgeInsets padding = const EdgeInsets.all(14)}) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 3))],
    ),
    child: child,
  );

  Widget _ustKart() {
    final l = context.l10n;
    final adres = c.adres;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.55), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  c.ad.isEmpty ? l.camiUnnamed : c.ad,
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              if (c.mesafe > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.accent.withValues(alpha: 0.8)),
                  ),
                  child: Text(
                    mesafeMetni(c.mesafe),
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          if (adres != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_rounded, size: 16, color: AppColors.goldLight),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(adres, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _yolTarifi(c.lat, c.lng),
                  icon: const Icon(Icons.directions_walk_rounded, size: 18),
                  label: Text(l.camiDirections),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.onAccent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              if (c.tag('phone') ?? c.tag('contact:phone') case final tel?) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: l.camiCall,
                  onPressed: () => launchUrl(Uri.parse('tel:${tel.replaceAll(' ', '')}')),
                  icon: const Icon(Icons.call_rounded),
                ),
              ],
              if (c.tag('website') ?? c.tag('contact:website') case final web?) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: l.camiWebsite,
                  onPressed: () => launchUrl(
                    Uri.parse(web.startsWith('http') ? web : 'https://$web'),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.language_rounded),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _wikiKart(WikiOzet w) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: _kart(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (w.gorsel != null)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: Image.network(
                  w.gorsel!,
                  height: 170,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.history_edu_rounded, size: 18, color: AppColors.goldDark),
                      const SizedBox(width: 6),
                      Text(
                        l.camiHistory,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: AppColors.text),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    w.ozet,
                    maxLines: 8,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.text),
                  ),
                  if (w.url != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => launchUrl(Uri.parse(w.url!), mode: LaunchMode.externalApplication),
                        child: Text(l.camiReadMore),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ozellikler(CamiBilgisi? b) {
    final l = context.l10n;
    final oz = b?.ozellikler ?? const <String, bool>{};
    // OSM etiketi ve topluluk bilgisi birleşir; topluluk bilgisi önceliklidir.
    bool? var_(String anahtar, bool? osm) => oz[anahtar] ?? osm;
    final kadin = var_('kadin_bolumu', c.evetMi('female'));
    final engelli = var_('engelli_erisim', c.evetMi('wheelchair'));
    final abdest = var_('abdesthane', c.evetMi('toilets'));
    final satirlar = <(IconData, String, bool?)>[
      (Icons.woman_rounded, l.camiFeatWomen, kadin),
      (Icons.wash_rounded, l.camiFeatAblution, abdest),
      (Icons.accessible_rounded, l.camiFeatAccessible, engelli),
      (Icons.local_parking_rounded, l.camiFeatParking, oz['otopark']),
      (FlutterIslamicIcons.solidQuran, l.camiFeatQuranCourse, oz['kuran_kursu']),
      (Icons.groups_rounded, l.camiFeatYouth, oz['genclik_merkezi']),
      (Icons.menu_book_rounded, l.camiFeatLibrary, oz['kutuphane']),
      (Icons.child_care_rounded, l.camiFeatKids, oz['cocuk_alani']),
      (Icons.ac_unit_rounded, l.camiFeatAc, oz['klima']),
      (Icons.local_florist_rounded, l.camiFeatFuneral, oz['gasilhane']),
    ];
    final bilinen = satirlar.where((s) => s.$3 != null).toList();
    final digerleri = <(IconData, String, String)>[
      if (c.tag('capacity') case final v?) (Icons.people_alt_rounded, l.camiCapacity, l.camiCapacityValue(v)),
      if (c.tag('start_date') case final v?) (Icons.event_rounded, l.camiBuilt, v),
      if (c.tag('architect') case final v?) (Icons.architecture_rounded, l.camiArchitect, v),
      if (c.tag('denomination') case final v?) (Icons.mosque_rounded, l.camiDenomination, _mezhep(v)),
    ];
    if (bilinen.isEmpty && digerleri.isEmpty) {
      return _kart(
        child: Text(l.camiNoFeatureInfo, style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5)),
      );
    }
    return _kart(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bilinen.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in bilinen)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: s.$3! ? AppColors.mint : AppColors.bordoSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(s.$1, size: 16, color: s.$3! ? AppColors.emerald700 : AppColors.bordo),
                        const SizedBox(width: 5),
                        Text(
                          s.$2,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: s.$3! ? AppColors.emerald800 : AppColors.bordo,
                            decoration: s.$3! ? null : TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          if (bilinen.isNotEmpty && digerleri.isNotEmpty) const SizedBox(height: 12),
          for (final d in digerleri)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(d.$1, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text('${d.$2}: ', style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5)),
                  Expanded(
                    child: Text(
                      d.$3,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _mezhep(String v) => switch (v) {
    'sunni' => 'Sünni',
    'shia' => 'Şii',
    _ => v,
  };

  Widget _vakif(CamiBilgisi? b, List<CamiTesis> osmVakiflar) {
    final l = context.l10n;
    final operator = c.tag('operator');
    final satirlar = <Widget>[
      if (b != null && b.vakifAdi.isNotEmpty)
        _bilgiSatiri(Icons.account_balance_rounded, l.camiFoundationName, b.vakifAdi),
      if ((b == null || b.vakifAdi.isEmpty) && operator != null)
        _bilgiSatiri(Icons.account_balance_rounded, l.camiOperator, operator),
      if (b != null && b.vakifTelefon.isNotEmpty)
        _bilgiSatiri(
          Icons.call_rounded,
          l.camiPhone,
          b.vakifTelefon,
          onTap: () => launchUrl(Uri.parse('tel:${b.vakifTelefon.replaceAll(' ', '')}')),
        ),
      if (b != null && b.vakifIban.isNotEmpty)
        _bilgiSatiri(
          Icons.credit_card_rounded,
          'IBAN',
          b.vakifIban,
          onTap: () {
            Clipboard.setData(ClipboardData(text: b.vakifIban.replaceAll(' ', '')));
            GlobalSnackbar.showSuccess(l.camiIbanCopied);
          },
          trailing: Icons.copy_rounded,
        ),
      if (b != null && b.vakifWeb.isNotEmpty)
        _bilgiSatiri(
          Icons.language_rounded,
          l.camiWebsite,
          b.vakifWeb,
          onTap: () => launchUrl(
            Uri.parse(b.vakifWeb.startsWith('http') ? b.vakifWeb : 'https://${b.vakifWeb}'),
            mode: LaunchMode.externalApplication,
          ),
        ),
    ];
    return _kart(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (satirlar.isEmpty)
            Text(l.camiNoFoundationInfo, style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5)),
          ...satirlar,
          if (osmVakiflar.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              l.camiNearbyFoundations,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
            ),
            for (final t in osmVakiflar.take(4)) _tesisSatiri(t),
          ],
        ],
      ),
    );
  }

  Widget _bilgiSatiri(IconData icon, String baslik, String deger, {VoidCallback? onTap, IconData? trailing}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.primary, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(baslik, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  const SizedBox(height: 2),
                  Text(
                    deger,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text),
                  ),
                ],
              ),
            ),
            if (onTap != null) Icon(trailing ?? Icons.chevron_right_rounded, color: AppColors.primary, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _tesisSatiri(CamiTesis t) {
    final l = context.l10n;
    return InkWell(
      onTap: () => _yolTarifi(t.lat, t.lng),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.subdirectory_arrow_right_rounded, size: 18, color: AppColors.sage),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.ad ?? _turAdi(t.tur),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.text),
                  ),
                  if (t.ek != null) Text(t.ek!, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
            ),
            Text(
              l.camiAway(mesafeMetni(t.mesafe)),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.emerald700),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.directions_rounded, size: 18, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  String _turAdi(TesisTuru t) {
    final l = context.l10n;
    return switch (t) {
      TesisTuru.otopark => l.camiFeatParking,
      TesisTuru.kutuphane => l.camiFeatLibrary,
      TesisTuru.kuranKursu => l.camiFeatQuranCourse,
      TesisTuru.genclikMerkezi => l.camiFeatYouth,
      TesisTuru.vakifDernek => l.camiFoundation,
      TesisTuru.tuvalet => l.camiToilets,
      TesisTuru.cesme => l.camiWater,
    };
  }

  Widget _cevre(CamiBilgisi? b, List<CamiTesis> tesisler) {
    final l = context.l10n;
    final gruplar = <(TesisTuru, IconData, String, String, bool)>[
      // tür, ikon, başlık, topluluk notu, liste boşsa da göster
      (TesisTuru.otopark, Icons.local_parking_rounded, l.camiFeatParking, b?.otoparkBilgi ?? '', true),
      (TesisTuru.kuranKursu, FlutterIslamicIcons.solidQuran, l.camiFeatQuranCourse, b?.kuranKursuBilgi ?? '', true),
      (TesisTuru.genclikMerkezi, Icons.groups_rounded, l.camiFeatYouth, b?.genclikBilgi ?? '', true),
      (TesisTuru.kutuphane, Icons.menu_book_rounded, l.camiLibraryReading, b?.kutuphaneBilgi ?? '', true),
      (TesisTuru.tuvalet, Icons.wc_rounded, l.camiToilets, '', false),
      (TesisTuru.cesme, Icons.water_drop_rounded, l.camiWater, '', false),
    ];
    return Column(
      children: [
        for (final g in gruplar)
          if (tesisler.any((t) => t.tur == g.$1) || g.$4.isNotEmpty || g.$5)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _kart(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(g.$2, color: AppColors.primary, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            g.$3,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text),
                          ),
                        ),
                      ],
                    ),
                    if (g.$4.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(10)),
                          child: Text(g.$4, style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.text)),
                        ),
                      ),
                    for (final t in tesisler.where((t) => t.tur == g.$1).take(3)) _tesisSatiri(t),
                    if (g.$4.isEmpty && !tesisler.any((t) => t.tur == g.$1))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          l.camiNoNearbyRecord,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _oneriler() {
    final l = context.l10n;
    return StreamBuilder<List<CamiOnerisi>>(
      stream: _svc.onerileriIzle(c.id).handleError((Object _) {}),
      builder: (_, s) {
        final list = s.data ?? const [];
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: l.camiPendingSuggestions(list.length), icon: Icons.inbox_rounded),
            for (final o in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _kart(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e in o.bilgi.toMap().entries)
                        if (e.value is String && (e.value as String).isNotEmpty)
                          Text('${e.key}: ${e.value}', style: const TextStyle(fontSize: 12.5, color: AppColors.text)),
                      if (o.bilgi.ozellikler.isNotEmpty)
                        Text(
                          o.bilgi.ozellikler.entries.map((e) => '${e.key}=${e.value ? '✓' : '✗'}').join(', '),
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => _svc.oneriyiSil(o).catchError((Object _) {}),
                            child: Text(l.camiReject, style: const TextStyle(color: AppColors.error)),
                          ),
                          const SizedBox(width: 6),
                          FilledButton(
                            onPressed: () async {
                              try {
                                await _svc.oneriyiUygula(c, o);
                                GlobalSnackbar.showSuccess(l.camiInfoPublished);
                              } catch (_) {
                                GlobalSnackbar.showError(l.camiSaveError);
                              }
                            },
                            child: Text(l.camiApprove),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
