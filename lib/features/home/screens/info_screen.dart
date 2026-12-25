import '../../kutuphane/screens/kutuphane_screen.dart';
import '../../sahabe/screens/sahabeler_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../info_screen/data/l10n_text.dart';
import '../../info_screen/widgets/yakinda_widgets.dart';
import '../../vakitler/widgets/vakit_cami_kisayollari.dart';

class InfoCardData {
  const InfoCardData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

/// "Keşfet" sekmesi (eski adı Genel Bilgiler). İbadetle ilgili rehberler (ihram, tavaf, mikat,
/// umre rotası) İbadet sekmesine taşındı; burada bilgi ve keşif alanları ferah bir ızgarada.
class GeneralInfoScreen extends StatefulWidget {
  const GeneralInfoScreen({super.key});

  @override
  State<GeneralInfoScreen> createState() => _GeneralInfoScreenState();
}

class _GeneralInfoScreenState extends State<GeneralInfoScreen> {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    // Bireysel kullanıcının rehberi yok: "Rehber İletişim" kartı gösterilmez.
    final bireysel = context.select<AppStateProvider, bool>((a) => (a.currentUser?.isBireysel ?? false) || a.isGuest);

    final haremeyn = <InfoCardData>[
      InfoCardData(
        title: t.infoCardPlaces,
        subtitle: t.kesfetPlacesSub,
        icon: FlutterIslamicIcons.solidMosque,
        color: AppColors.emerald700,
        onTap: () => Navigator.pushNamed(context, '/general/places'),
      ),
      InfoCardData(
        title: const L10nText(
          tr: 'Harem Kapıları',
          en: 'Gates of the Two Holy Mosques',
          ar: 'أبواب الحرمين',
        ).of(context),
        subtitle: const L10nText(
          tr: 'Kapılar, yerleri ve tarihçesi',
          en: 'Gates, locations and history',
          ar: 'الأبواب ومواقعها وتاريخها',
        ).of(context),
        icon: Icons.door_front_door_rounded,
        color: AppColors.goldDark,
        onTap: () => Navigator.pushNamed(context, '/harem-kapilari'),
      ),
      InfoCardData(
        title: t.infoCardHotels,
        subtitle: t.kesfetHotelsSub,
        icon: Icons.hotel_rounded,
        color: AppColors.emerald800,
        onTap: () => Navigator.pushNamed(context, '/otel-restoran'),
      ),
      InfoCardData(
        title: const L10nText(tr: 'Ulaşım Rehberi', en: 'Transport Guide', ar: 'دليل المواصلات').of(context),
        subtitle: const L10nText(
          tr: 'Otobüs, tren, taksi',
          en: 'Bus, train, taxi',
          ar: 'الحافلات والقطار وسيارات الأجرة',
        ).of(context),
        icon: Icons.directions_bus_rounded,
        color: AppColors.emerald600,
        onTap: () => Navigator.pushNamed(context, '/ulasim'),
      ),
    ];

    final yolculuk = <InfoCardData>[
      InfoCardData(
        title: t.infoCardTravelGuide,
        subtitle: t.kesfetTravelGuideSub,
        icon: Icons.luggage_rounded,
        color: AppColors.primary,
        onTap: () => Navigator.pushNamed(context, '/seyahat-rehberi'),
      ),
      InfoCardData(
        title: t.infoCardNeedList,
        subtitle: t.kesfetNeedListSub,
        icon: Icons.checklist_rounded,
        color: AppColors.goldDark,
        onTap: () => Navigator.pushNamed(context, '/ihtiyac-listesi'),
      ),
      InfoCardData(
        title: t.infoCardPedometer,
        subtitle: t.kesfetPedometerSub,
        icon: Icons.directions_walk_rounded,
        color: AppColors.emerald700,
        onTap: () => Navigator.pushNamed(context, '/adim-sayar'),
      ),
    ];

    final yardim = <InfoCardData>[
      if (!bireysel)
        InfoCardData(
          title: t.infoCardContactGuide,
          subtitle: t.kesfetContactGuideSub,
          icon: Icons.support_agent_rounded,
          color: AppColors.emerald700,
          onTap: () => Navigator.pushNamed(context, '/rehber_iletisim'),
        ),
      InfoCardData(
        title: t.infoCardTechSupport,
        subtitle: t.kesfetTechSupportSub,
        icon: Icons.headset_mic_rounded,
        color: AppColors.emerald600,
        onTap: () => Navigator.pushNamed(context, '/technical-support'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: Text(t.kesfetTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          _SiyerAfisi(onTap: () => Navigator.pushNamed(context, '/siyer-atlasi')),
          const SizedBox(height: 12),
          _FotoAfis(
            foto: 'assets/images/gezi/baki.webp',
            arapca: 'رَضِيَ اللَّهُ عَنْهُمْ',
            baslik: context.l10n.sahabeKesfetTitle,
            alt: context.l10n.sahabeKesfetSub,
            ikon: Icons.groups_rounded,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SahabelerScreen())),
          ),
          const SizedBox(height: 12),
          _FotoAfis(
            foto: 'assets/images/gezi/kuran_basim_kompleksi.webp',
            arapca: 'اقْرَأْ بِاسْمِ رَبِّكَ',
            baslik: context.l10n.kutuphaneTitle,
            alt: context.l10n.kutuphaneSub,
            ikon: Icons.local_library_rounded,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KutuphaneScreen())),
          ),
          const SizedBox(height: 16),
          const VakitAyetiAfisi(),
          const SizedBox(height: 28),
          _Bolum(baslik: t.kesfetSectionHaremeyn, icon: FlutterIslamicIcons.kaaba, kartlar: haremeyn),
          _Bolum(baslik: t.kesfetSectionTrip, icon: Icons.flight_takeoff_rounded, kartlar: yolculuk),
          _Bolum(baslik: t.kesfetSectionHelp, icon: Icons.volunteer_activism_rounded, kartlar: yardim),
          const YakindaBolumu(),
        ],
      ),
    );
  }
}

/// Bölüm başlığı + iki sütunlu ferah kart ızgarası.
class _Bolum extends StatelessWidget {
  const _Bolum({required this.baslik, required this.icon, required this.kartlar});

  final String baslik;
  final IconData icon;
  final List<InfoCardData> kartlar;

  @override
  Widget build(BuildContext context) {
    if (kartlar.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 14),
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppColors.goldDark),
                const SizedBox(width: 8),
                Text(
                  baslik,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, c) {
              const ara = 14.0;
              final w = (c.maxWidth - ara) / 2;
              return Wrap(
                spacing: ara,
                runSpacing: ara,
                children: [
                  for (final k in kartlar)
                    SizedBox(
                      width: w,
                      child: KesfetKarti(data: k),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Izgaradaki kart: üstte renkli ikon, altta başlık ve kısa açıklama.
class KesfetKarti extends StatelessWidget {
  const KesfetKarti({super.key, required this.data});

  final InfoCardData data;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: data.onTap,
        child: Ink(
          height: 148,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: data.color.withValues(alpha: 0.12)),
            boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [data.color, data.color.withValues(alpha: 0.72)],
                  ),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(data.icon, color: Colors.white, size: 24),
              ),
              const Spacer(),
              Text(
                data.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w800, color: AppColors.text),
              ),
              const SizedBox(height: 3),
              Text(
                data.subtitle,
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

/// Keşfet'in başındaki büyük Siyer Atlası afişi (gece gökyüzü + hilal).
class _SiyerAfisi extends StatelessWidget {
  const _SiyerAfisi({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Ink(
          height: 172,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0D0F2B), Color(0xFF2B1F4A), Color(0xFF5B3557)],
            ),
            boxShadow: const [BoxShadow(color: Color(0x332B1F4A), blurRadius: 20, offset: Offset(0, 8))],
          ),
          child: Stack(
            children: [
              for (final (x, y, r) in const [
                (0.62, 0.14, 1.6),
                (0.74, 0.32, 1.1),
                (0.88, 0.12, 1.4),
                (0.55, 0.42, 0.9),
                (0.93, 0.5, 1.2),
                (0.7, 0.62, 0.8),
                (0.82, 0.78, 1.0),
              ])
                Positioned.fill(
                  child: Align(
                    alignment: Alignment(x * 2 - 1, y * 2 - 1),
                    child: Container(
                      width: r * 2.4,
                      height: r * 2.4,
                      decoration: const BoxDecoration(color: Color(0xCCFFF1C9), shape: BoxShape.circle),
                    ),
                  ),
                ),
              const Positioned(
                right: 22,
                top: 22,
                child: Icon(FlutterIslamicIcons.solidCrescentMoon, color: Color(0xFFE2C27F), size: 54),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFE2C27F), borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        t.kesfetNew,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF14102E)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      t.siyerTitle,
                      style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            t.siyerCardSub,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13.5, height: 1.4),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(color: Color(0xFFE2C27F), shape: BoxShape.circle),
                          child: const Icon(Icons.arrow_forward_rounded, color: Color(0xFF14102E)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fotoğraflı keşfet afişi (Sahabeler, Kütüphane): koyu yeşil perde, Arapça hat, başlık.
class _FotoAfis extends StatelessWidget {
  const _FotoAfis({
    required this.foto,
    required this.arapca,
    required this.baslik,
    required this.alt,
    required this.ikon,
    required this.onTap,
  });

  final String foto;
  final String arapca;
  final String baslik;
  final String alt;
  final IconData ikon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Ink(
          height: 150,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            image: DecorationImage(image: AssetImage(foto), fit: BoxFit.cover),
            boxShadow: const [BoxShadow(color: Color(0x33052E35), blurRadius: 18, offset: Offset(0, 8))],
          ),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0x33052E35), Color(0xE6052E35)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: Text(
                    arapca,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(fontFamily: 'Amiri', fontSize: 22, color: AppColors.goldLight),
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Icon(ikon, color: AppColors.goldLight, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        baslik,
                        style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                  ],
                ),
                const SizedBox(height: 4),
                Text(alt, maxLines: 2, style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 13.5, height: 1.3)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
