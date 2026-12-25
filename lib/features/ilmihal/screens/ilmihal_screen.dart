import 'package:flutter/material.dart';
import 'package:flutter_islamic_icons/flutter_islamic_icons.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/ilmihal_veri.dart';
import '../widgets/ilmihal_bloklari.dart';

/// Namaz Rehberi: konu listesi (abdest, gusül, namazın kılınışı, dualar…).
class IlmihalScreen extends StatelessWidget {
  const IlmihalScreen({super.key, this.kitap = 'namaz'});

  final String kitap;

  static IconData ikon(String ad) => switch (ad) {
    'namaz' => FlutterIslamicIcons.solidPrayer,
    'abdest' => Icons.water_drop_rounded,
    'gusul' => Icons.shower_rounded,
    'teyemmum' => Icons.landscape_rounded,
    'dua' => FlutterIslamicIcons.solidQuran2,
    'uyari' => Icons.do_not_disturb_on_rounded,
    'yolculuk' => Icons.flight_takeoff_rounded,
    'kadin' => Icons.woman_rounded,
    _ => Icons.checklist_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.ilmihalNamazTitle)),
      body: FutureBuilder<IlmihalKitap>(
        future: IlmihalKitap.yukle(kitap),
        builder: (context, snap) {
          final k = snap.data;
          if (k == null) {
            return snap.hasError
                ? Center(child: Text('${snap.error}'))
                : const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              const IlmihalTurkceNotu(),
              _Giris(metin: l.ilmihalNamazIntro),
              const SizedBox(height: 16),
              for (var i = 0; i < k.konular.length; i++) ...[
                _KonuSatiri(
                  no: i + 1,
                  konu: k.konular[i],
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => IlmihalKonuScreen(kitap: k, index: i),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              IlmihalKaynakKutusu(metin: k.kaynak),
            ],
          );
        },
      ),
    );
  }
}

class _Giris extends StatelessWidget {
  const _Giris({required this.metin});
  final String metin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: [
          Expanded(
            child: Text(metin, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.45)),
          ),
          const SizedBox(width: 12),
          Icon(FlutterIslamicIcons.solidPrayer, size: 54, color: AppColors.goldLight.withValues(alpha: 0.9)),
        ],
      ),
    );
  }
}

class _KonuSatiri extends StatelessWidget {
  const _KonuSatiri({required this.no, required this.konu, required this.onTap});

  final int no;
  final IlmihalKonu konu;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(15)),
                child: Icon(IlmihalScreen.ikon(konu.ikon), color: AppColors.primary, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$no. ${konu.baslik}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                    ),
                    if (konu.alt.isNotEmpty)
                      Text(konu.alt, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bir konunun okuma ekranı; altta önceki/sonraki konu düğmeleri.
class IlmihalKonuScreen extends StatefulWidget {
  const IlmihalKonuScreen({super.key, required this.kitap, required this.index});

  final IlmihalKitap kitap;
  final int index;

  @override
  State<IlmihalKonuScreen> createState() => _IlmihalKonuScreenState();
}

class _IlmihalKonuScreenState extends State<IlmihalKonuScreen> {
  late int _i = widget.index;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _git(int i) {
    setState(() => _i = i);
    _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final konular = widget.kitap.konular;
    final k = konular[_i];
    return Scaffold(
      appBar: AppBar(title: Text(k.baslik)),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          for (final b in k.bloklar) IlmihalBlokWidget(blok: b),
          const SizedBox(height: 16),
          Row(
            children: [
              if (_i > 0)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _git(_i - 1),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: Text(l.ilmihalPrev),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
                  ),
                ),
              if (_i > 0 && _i < konular.length - 1) const SizedBox(width: 10),
              if (_i < konular.length - 1)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _git(_i + 1),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(l.ilmihalNext),
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
