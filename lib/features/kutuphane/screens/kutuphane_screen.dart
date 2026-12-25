import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/kutuphane_veri.dart';
import '../widgets/kutuphane_parcalari.dart';
import 'kitap_screen.dart';

/// Kütüphane: telif hakkı bulunmayan klasik eserlerin rafı.
class KutuphaneScreen extends StatefulWidget {
  const KutuphaneScreen({super.key});

  @override
  State<KutuphaneScreen> createState() => _KutuphaneScreenState();
}

class _KutuphaneScreenState extends State<KutuphaneScreen> {
  late Future<List<Kitap>> _gelecek = KutuphaneVeri.kitaplar();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.kutuphaneTitle)),
      body: FutureBuilder<List<Kitap>>(
        future: _gelecek,
        builder: (context, snap) {
          if (snap.hasError) {
            return KutuphaneHata(onRetry: () => setState(() => _gelecek = KutuphaneVeri.kitaplar()));
          }
          final kitaplar = snap.data;
          if (kitaplar == null) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              const _RafBasligi(),
              const SizedBox(height: 14),
              const KutuphaneTurkceNotu(),
              for (final k in kitaplar) ...[
                KitapKapagi(
                  kitap: k,
                  onTap: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => KitapScreen(kitap: k))),
                ),
                const SizedBox(height: 16),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Üst başlık: petrol zemin, altın raf çizgisi.
class _RafBasligi extends StatelessWidget {
  const _RafBasligi();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
      decoration: BoxDecoration(gradient: AppColors.petrolGradient, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.kutuphaneHeader,
                      style: const TextStyle(color: AppColors.goldLight, fontSize: 19, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(l.kutuphaneNote, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.45)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(Icons.auto_stories_rounded, size: 50, color: AppColors.goldLight.withValues(alpha: 0.9)),
            ],
          ),
          const SizedBox(height: 14),
          // Raf: kitap sırtları ve altın raf tahtası
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (r, h) in const [
                (Color(0xFF8A2430), 34.0),
                (AppColors.emerald600, 40.0),
                (AppColors.gold, 30.0),
                (AppColors.petrol500, 38.0),
                (Color(0xFF8A2430), 28.0),
                (AppColors.emerald600, 36.0),
              ])
                Container(
                  width: 14,
                  height: h,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    color: r,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                    border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.45), width: 0.8),
                  ),
                ),
            ],
          ),
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: AppColors.goldLight.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}
