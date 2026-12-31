import 'package:flutter/material.dart';

import '../../../common/widgets/empty_state_widget.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/ilmihal_veri.dart';
import '../widgets/ilmihal_bloklari.dart';

/// Dört mezhebin renkleri (karşılaştırma kartlarında aynı renk = aynı mezhep).
const _mezhepRenk = {'h': Color(0xFF235347), 'm': Color(0xFF8A6A24), 's': Color(0xFF2F6688), 'hb': Color(0xFF6E1823)};

/// 4 Mezhep Fıkhı: mezhepleri tanıtma + konu konu karşılaştırma.
class MezhepScreen extends StatefulWidget {
  const MezhepScreen({super.key});

  @override
  State<MezhepScreen> createState() => _MezhepScreenState();
}

class _MezhepScreenState extends State<MezhepScreen> {
  late Future<MezhepVeri> _veri = MezhepVeri.yukle();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return FutureBuilder<MezhepVeri>(
      future: _veri,
      builder: (context, snap) {
        final v = snap.data;
        if (snap.hasError && snap.connectionState == ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(title: Text(l.ilmihalMezhepTitle)),
            body: EmptyStateWidget(
              icon: Icons.error_outline_rounded,
              message: l.magazaContentLoadFailed,
              action: ElevatedButton.icon(
                onPressed: () => setState(() {
                  _veri = MezhepVeri.yukle();
                }),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l.commonRetry),
              ),
            ),
          );
        }
        if (v == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l.ilmihalMezhepTitle)),
            body: const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          );
        }
        return DefaultTabController(
          length: v.konular.length + 1,
          child: Scaffold(
            appBar: AppBar(
              title: Text(l.ilmihalMezhepTitle),
              bottom: TabBar(
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: AppColors.goldLight,
                indicatorWeight: 3,
                dividerColor: Colors.transparent,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(text: l.ilmihalMezhepIntroTab),
                  for (final k in v.konular) Tab(text: k.baslik),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _Tanitim(veri: v),
                for (final k in v.konular) _KonuSayfasi(veri: v, konu: k),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Tanitim extends StatelessWidget {
  const _Tanitim({required this.veri});

  final MezhepVeri veri;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        const IlmihalTurkceNotu(),
        Text(l.ilmihalMezhepIntro, style: const TextStyle(fontSize: 16, height: 1.55, color: AppColors.text)),
        const SizedBox(height: 16),
        for (final m in veri.mezhepler)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.divider),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: _mezhepRenk[m.id],
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Text(
                    m.ad,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Satir(ikon: Icons.person_rounded, metin: m.imam),
                      const SizedBox(height: 8),
                      _Satir(ikon: Icons.public_rounded, metin: m.yayginlik),
                      const SizedBox(height: 10),
                      Text(m.ozet, style: const TextStyle(fontSize: 15, height: 1.5, color: AppColors.text)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        IlmihalKaynakKutusu(metin: veri.kaynak),
      ],
    );
  }
}

class _Satir extends StatelessWidget {
  const _Satir({required this.ikon, required this.metin});
  final IconData ikon;
  final String metin;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(ikon, size: 18, color: AppColors.goldDark),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          metin,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.text),
        ),
      ),
    ],
  );
}

class _KonuSayfasi extends StatelessWidget {
  const _KonuSayfasi({required this.veri, required this.konu});

  final MezhepVeri veri;
  final MezhepKonu konu;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        for (final md in konu.maddeler)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.divider),
              boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 3))],
            ),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  md.soru,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                ),
                const SizedBox(height: 10),
                for (final m in veri.mezhepler)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 78,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _mezhepRenk[m.id]!.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            m.ad,
                            style: TextStyle(color: _mezhepRenk[m.id], fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            md.gorusler[m.id] ?? '',
                            style: const TextStyle(fontSize: 15, height: 1.45, color: AppColors.text),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        IlmihalKaynakKutusu(metin: veri.kaynak),
      ],
    );
  }
}
