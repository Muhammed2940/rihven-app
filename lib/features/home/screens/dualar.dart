import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/config/varlik_config.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../dualar/data/hadis_data.dart';
import '../../dualar/screens/kayitli_zikirlerim.dart';
import '../../dualar/screens/savt_dualari_page.dart';
import '../../dualar/screens/say_dualari_page.dart';
import '../../dualar/screens/zikirmatik.dart';
import '../../dualar/widgets/content_download_dialog.dart';
import '../../dualar/widgets/dualar_widgets.dart';
import '../../info_screen/screens/ihram_restrictions_screen.dart';
import '../../info_screen/widgets/info_widgets.dart' show InfoSectionLabel;

/// Dualar sekmesi: en üstte ayet, altında günün hadisi, sonra alt alta liste
/// (Kur'an, Ayet Ara, Hatim · Tavaf / Sa'y duaları, Sayaç · Zikirmatik,
/// Kayıtlı Zikirler · Esmâ, Hicri Takvim).
class Dualar extends StatefulWidget {
  const Dualar({super.key});

  @override
  State<Dualar> createState() => _DualarState();
}

class _DualarState extends State<Dualar> {
  /// Ayetler (metin, kaynak) seçili dilde.
  List<(String, String)> _quotes(BuildContext context) {
    final l = context.l10n;
    return [
      (l.homeDuaQuoteNear, l.homeSourceBaqarah186Short),
      (l.homeDuaQuoteCallUpon, l.homeSourceGhafir60Short),
      (l.homeDuaQuoteHearts, l.homeSourceRad28Short),
      (l.homeDuaQuoteRemember, l.homeSourceBaqarah152Short),
      (l.homeQuoteCompleteHajj, l.homeSourceBaqarah196Short),
    ];
  }

  late final int _selectedQuote;

  /// Gösterilen hadis: güne göre başlar, yenile düğmesiyle sıradakine geçer.
  late int _hadisIndex;

  @override
  void initState() {
    super.initState();
    _selectedQuote = Random().nextInt(5);
    _hadisIndex = hadisIndexOfTheDay();
  }

  void _push(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  void _nextHadis() => setState(() => _hadisIndex = (_hadisIndex + 1) % hadisler.length);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final quote = _quotes(context)[_selectedQuote];
    final hadis = hadisler[_hadisIndex];
    final isMerchant = context.watch<AppStateProvider>().currentUser?.isMerchant == true;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l.ibadetTabTitle),
        actions: [
          if (kDuaIndirmeAcik) IconButton(
            tooltip: l.homeDownloadContent,
            icon: const Icon(Icons.cloud_download_outlined),
            onPressed: () => ContentDownloadDialog.show(context),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            DualarAyetCard(title: DualarTexts.ayetTitle(lang), text: quote.$1, source: quote.$2),
            const SizedBox(height: 12),
            DualarHadisCard(
              title: DualarTexts.hadisTitle(lang),
              text: hadis.text(lang),
              source: hadis.source(lang),
              arabic: lang == 'ar',
              onNext: _nextHadis,
              nextTooltip: DualarTexts.nextHadis(lang),
            ),

            const SizedBox(height: 12),
            DualarMenuRow(
              icon: Icons.ios_share_rounded,
              title: l.sozTitle,
              subtitle: l.sozCardSub,
              tone: DualarTone.gold,
              onTap: () => Navigator.pushNamed(context, '/soz-kartlari'),
            ),

            // Namaz ve ilmihal
            InfoSectionLabel(l.ilmihalSection, icon: FlutterIslamicIcons.prayer),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidPrayer,
              title: l.ilmihalNamazTitle,
              subtitle: l.ilmihalNamazSub,
              onTap: () => Navigator.pushNamed(context, '/namaz-rehberi'),
            ),
            DualarMenuRow(
              icon: Icons.account_balance_rounded,
              title: l.ilmihalMezhepTitle,
              subtitle: l.ilmihalMezhepSub,
              tone: DualarTone.gold,
              onTap: () => Navigator.pushNamed(context, '/dort-mezhep'),
            ),

            // Kur'an
            InfoSectionLabel(l.homeQuickQuran, icon: FlutterIslamicIcons.quran2),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidQuran2,
              title: l.homeQuickQuran,
              subtitle: l.homeDuasQuranSubtitle,
              onTap: () => Navigator.pushNamed(context, '/kuran'),
            ),
            DualarMenuRow(
              icon: Icons.manage_search_rounded,
              title: l.ayetAraTitle,
              subtitle: l.ayetAraCardSubtitle,
              onTap: () => Navigator.pushNamed(context, '/ayet-ara'),
            ),
            // Toplu Hatim (esnaf hesapları bu ekranı görmez).
            if (!isMerchant)
              DualarMenuRow(
                icon: Icons.groups_rounded,
                title: l.hatimTitle,
                subtitle: l.hatimCardSubtitle,
                tone: DualarTone.gold,
                onTap: () => Navigator.pushNamed(context, '/hatim'),
              ),

            // Hacı adayları
            InfoSectionLabel(l.hacSection, icon: FlutterIslamicIcons.hadji),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidHadji,
              title: l.hacTitle,
              subtitle: l.hacCardSub,
              tone: DualarTone.gold,
              onTap: () => Navigator.pushNamed(context, '/hac-rehberi'),
            ),

            // Umre ibadeti rehberleri (Keşfet'ten taşındı)
            InfoSectionLabel(l.ibadetUmrahGuideSection, icon: FlutterIslamicIcons.hadji),
            DualarMenuRow(
              icon: Icons.checkroom_rounded,
              title: l.ibadetEnterIhram,
              subtitle: l.ibadetEnterIhramSub,
              tone: DualarTone.gold,
              onTap: () => Navigator.pushNamed(context, '/ihrama-girme'),
            ),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidHadji,
              title: l.infoCardIhram,
              subtitle: l.ibadetIhramRulesSub,
              onTap: () => _push(const IhramRestrictionsScreen()),
            ),
            DualarMenuRow(
              icon: Icons.place_rounded,
              title: l.infoCardMiqat,
              subtitle: l.infoCardMiqatSub,
              tone: DualarTone.gold,
              onTap: () => Navigator.pushNamed(context, '/mikat'),
            ),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidKaaba,
              title: l.infoCardTawafSim,
              subtitle: l.infoCardTawafSimSub,
              onTap: () => Navigator.pushNamed(context, '/tavaf-simulasyonu'),
            ),
            DualarMenuRow(
              icon: Icons.route_rounded,
              title: l.infoCardRouteSim,
              subtitle: l.infoCardRouteSimSub,
              tone: DualarTone.gold,
              onTap: () => Navigator.pushNamed(context, '/rota-simulasyonu'),
            ),

            // Umre duaları
            InfoSectionLabel(l.homeDuasUmrahSection, icon: FlutterIslamicIcons.kaaba),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidKaaba,
              title: l.homeDuasTawaf,
              subtitle: l.homeTapToRead,
              onTap: () => _push(const SavtDualariPage()),
            ),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidHadji,
              title: l.homeDuasSai,
              subtitle: l.homeDuasSaiSubtitle,
              onTap: () => _push(const SayDualariPage()),
            ),
            DualarMenuRow(
              icon: Icons.touch_app_rounded,
              title: l.sayacTitle,
              subtitle: l.sayacCardSubtitle,
              tone: DualarTone.gold,
              onTap: () => Navigator.pushNamed(context, '/sayac'),
            ),

            // Zikir
            InfoSectionLabel(l.homeDhikrSection, icon: FlutterIslamicIcons.tasbih2),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidTasbih2,
              title: l.homeTasbihCounter,
              subtitle: l.homeTasbihSubtitle,
              onTap: () => _push(const ZikirCek()),
            ),
            DualarMenuRow(
              icon: Icons.bookmarks_rounded,
              title: l.homeSavedDhikrs,
              subtitle: l.homeSavedDhikrsSubtitle,
              tone: DualarTone.gold,
              onTap: () => _push(const Zikirlerim()),
            ),

            // İbadet
            InfoSectionLabel(l.ibadetSection, icon: FlutterIslamicIcons.allah),
            DualarMenuRow(
              icon: FlutterIslamicIcons.solidAllah,
              title: l.esmaTitle,
              subtitle: l.esmaCardSubtitle,
              onTap: () => Navigator.pushNamed(context, '/esma'),
            ),
            DualarMenuRow(
              icon: Icons.calendar_month_rounded,
              title: l.hicriTitle,
              subtitle: l.hicriCardSubtitle,
              tone: DualarTone.gold,
              onTap: () => Navigator.pushNamed(context, '/hicri-takvim'),
            ),
          ],
        ),
      ),
    );
  }
}
