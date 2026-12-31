import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../konaklama/providers/konaklama_provider.dart';
import '../services/otelim_service.dart';

/// "Otelime götür" akışı: tek otel → doğrudan yol tarifi; iki otel → seçim sayfası
/// (şu an kalınan üstte); otel yoksa bilgi.
Future<void> otelimeGotur(BuildContext context) async {
  final oteller = otellerim(context);
  if (oteller.isEmpty) {
    // Bireysel kullanıcı otelini kendisi ekler.
    if (context.read<AppStateProvider>().currentUser?.isBireysel ?? false) {
      await Navigator.of(context).pushNamed('/konaklama-bilgilerim');
      return;
    }
    GlobalSnackbar.showInfo(context.l10n.otelNone);
    return;
  }
  if (oteller.length == 1) return oteleYolTarifi(context, oteller.first);
  final aktif = await aktifOtel(oteller);
  if (!context.mounted) return;
  final sirali = [?aktif, ...oteller.where((o) => o != aktif)];
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            ctx.l10n.otelChooseTitle,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.text),
          ),
          const SizedBox(height: 12),
          for (final o in sirali) ...[OtelBilgiKarti(otel: o, vurgulu: o == aktif), const SizedBox(height: 12)],
        ],
      ),
    ),
  );
}

String _tarih(BuildContext context, DateTime d) =>
    DateFormat('d MMM y', Localizations.localeOf(context).toLanguageTag()).format(d);

/// Otel bilgi kartı: ad, adres, oda, tarihler, telefon; altında Götür / Ara / Taksiye göster / Kopyala.
class OtelBilgiKarti extends StatelessWidget {
  const OtelBilgiKarti({super.key, required this.otel, this.vurgulu = false});

  final OtelHedefi otel;

  /// Şu an kalınan otel: altın kenar ve rozet.
  final bool vurgulu;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final o = otel;
    final suAn = vurgulu || o.suAn;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: suAn ? Border.all(color: AppColors.gold, width: 1.5) : null,
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
            ),
            child: Row(
              children: [
                Icon(
                  o.mekke ? FlutterIslamicIcons.solidKaaba : FlutterIslamicIcons.solidMosque,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    o.mekke ? t.commonMecca : t.commonMedina,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                  ),
                ),
                if (suAn)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      t.otelCurrentBadge,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.onAccent),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.hotel_rounded, size: 22, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        o.ad,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
                if (o.adres.isNotEmpty) _satir(Icons.place_outlined, o.adres),
                if (o.oda.isNotEmpty) _satir(Icons.meeting_room_rounded, t.homeRoom(o.oda)),
                if (o.giris != null && o.cikis != null)
                  _satir(Icons.date_range_rounded, '${_tarih(context, o.giris!)} – ${_tarih(context, o.cikis!)}'),
                if (o.telefon.isNotEmpty) _satir(Icons.call_outlined, o.telefon),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => oteleYolTarifi(context, o),
                    style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
                    icon: const Icon(Icons.directions_rounded, size: 20),
                    label: Text(t.otelTakeMe),
                  ),
                ),
                if (o.telefon.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  _kare(context, Icons.call_rounded, t.otelCall, () => telefonAc(context, o.telefon)),
                ],
                const SizedBox(width: 8),
                _kare(context, Icons.local_taxi_rounded, t.otelShowDriver, () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TaksiEkrani(otel: o)));
                }),
                const SizedBox(width: 8),
                _kare(context, Icons.copy_rounded, t.otelCopyAddress, () async {
                  await Clipboard.setData(ClipboardData(text: [o.ad, o.adres].where((s) => s.isNotEmpty).join('\n')));
                  GlobalSnackbar.showSuccess(t.otelAddressCopied);
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _satir(IconData icon, String metin) => Padding(
    padding: const EdgeInsets.only(top: 8, left: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(metin, style: const TextStyle(fontSize: 13.5, color: AppColors.text, height: 1.35)),
        ),
      ],
    ),
  );

  Widget _kare(BuildContext context, IconData icon, String ipucu, VoidCallback onTap) => Tooltip(
    message: ipucu,
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44), padding: EdgeInsets.zero),
      child: Icon(icon, size: 20),
    ),
  );
}

/// Taksi şoförüne gösterilecek tam ekran: büyük otel adı, adres ve Arapça rica cümlesi.
class TaksiEkrani extends StatelessWidget {
  const TaksiEkrani({super.key, required this.otel});

  final OtelHedefi otel;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.krem,
      appBar: AppBar(title: Text(t.otelShowDriver)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              t.otelDriverHint,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
            const SizedBox(height: 24),
            const Text(
              'من فضلك، خذني إلى هذا الفندق',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: 'Amiri', fontSize: 30, height: 1.6, color: AppColors.emerald800),
            ),
            const SizedBox(height: 20),
            Container(height: 2, color: AppColors.gold),
            const SizedBox(height: 24),
            Text(
              otel.ad,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.25),
            ),
            if (otel.adres.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                otel.adres,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, color: AppColors.text, height: 1.4),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              otel.mekke ? 'مكة المكرمة · Makkah' : 'المدينة المنورة · Madinah',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.goldDark),
            ),
            if (otel.telefon.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                otel.telefon,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.primary),
              ),
            ],
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => oteleYolTarifi(context, otel),
              icon: const Icon(Icons.directions_rounded),
              label: Text(t.otelTakeMe),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ana sayfa hızlı erişim: [Otelime Götür] [Acil ve Önemli Yerler] yan yana.
class OtelVeAcilSatiri extends StatelessWidget {
  const OtelVeAcilSatiri({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    context.watch<KonaklamaProvider>();
    final oteller = otellerim(context);
    final altYazi = oteller.isEmpty
        ? t.otelGoSubtitle
        : (oteller.firstWhere((o) => o.suAn, orElse: () => oteller.first)).ad;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Kutu(
              icon: Icons.hotel_rounded,
              renk: AppColors.primary,
              baslik: t.otelGoTitle,
              altYazi: altYazi,
              onTap: () => otelimeGotur(context),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Kutu(
              icon: Icons.local_hospital_rounded,
              renk: AppColors.bordo,
              baslik: t.onemliTitle,
              altYazi: t.onemliCardSubtitle,
              onTap: () => Navigator.of(context).pushNamed('/onemli-yerler'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Kutu extends StatelessWidget {
  const _Kutu({
    required this.icon,
    required this.renk,
    required this.baslik,
    required this.altYazi,
    required this.onTap,
  });

  final IconData icon;
  final Color renk;
  final String baslik;
  final String altYazi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: renk.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [renk, renk.withValues(alpha: 0.75)]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(height: 10),
                Text(
                  baslik,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text, height: 1.2),
                ),
                const SizedBox(height: 3),
                Text(
                  altYazi,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
