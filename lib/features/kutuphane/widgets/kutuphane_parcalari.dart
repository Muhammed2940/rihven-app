import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/kutuphane_veri.dart';

/// Kitap kapağı renkleri (cilt rengi ve koyu tonu).
class KitapRengi {
  KitapRengi._();

  static List<Color> cilt(String renk) => switch (renk) {
    'bordo' => const [Color(0xFF8A2430), AppColors.bordo],
    'zumrut' => const [AppColors.emerald600, AppColors.emerald800],
    _ => const [AppColors.petrol500, AppColors.petrol900],
  };
}

/// Kitap kapağı: cilt rengi, altın çerçeve, ortada Arapça ad.
class KitapKapagi extends StatelessWidget {
  const KitapKapagi({super.key, required this.kitap, this.onTap, this.kucuk = false});

  final Kitap kitap;
  final VoidCallback? onTap;

  /// Kitap ekranının üstünde daha alçak gösterim.
  final bool kucuk;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final renk = KitapRengi.cilt(kitap.renk);
    final kapak = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(colors: renk, begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [BoxShadow(color: renk.last.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cilt sırtı
          Container(
            width: 16,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(18)),
              border: Border(right: BorderSide(color: AppColors.goldLight.withValues(alpha: 0.6), width: 1.5)),
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(10),
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: kucuk ? 12 : 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.75), width: 1.2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    kitap.arapcaAd,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: kucuk ? 26 : 30,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldLight,
                    ),
                  ),
                  Container(
                    width: 64,
                    height: 1.2,
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    color: AppColors.goldLight.withValues(alpha: 0.7),
                  ),
                  Text(
                    kitap.ad,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    kitap.vefat.isEmpty ? kitap.muellif : '${kitap.muellif} (${kitap.vefat})',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.goldSoft, fontSize: 14.5, fontWeight: FontWeight.w600),
                  ),
                  if (!kucuk && kitap.ozet.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      kitap.ozet,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14, height: 1.4),
                    ),
                  ],
                  if (!kucuk) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.goldLight.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        kitap.secme ? l.kutuphaneSelections : l.kutuphaneComplete,
                        style: const TextStyle(color: AppColors.goldLight, fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return kapak;
    return Material(
      color: Colors.transparent,
      child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: kapak),
    );
  }
}

/// Başlıklı beyaz bilgi kutusu (kitap tanıtımı, metin ve tercüme notu).
class KutuphaneBilgiKutusu extends StatelessWidget {
  const KutuphaneBilgiKutusu({
    super.key,
    required this.baslik,
    required this.metin,
    this.ikon = Icons.menu_book_rounded,
    this.soluk = false,
  });

  final String baslik;
  final String metin;
  final IconData ikon;

  /// Küçük, gri yazı (kaynak notu için).
  final bool soluk;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, color: AppColors.goldDark, size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  baslik,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            metin,
            style: soluk
                ? const TextStyle(fontSize: 13.5, height: 1.55, color: AppColors.textMuted)
                : const TextStyle(fontSize: 16, height: 1.6, color: AppColors.text),
          ),
        ],
      ),
    );
  }
}

/// Uygulama Türkçe değilse "tercümeler yalnız Türkçe" notu.
class KutuphaneTurkceNotu extends StatelessWidget {
  const KutuphaneTurkceNotu({super.key});

  @override
  Widget build(BuildContext context) {
    if (Localizations.localeOf(context).languageCode == 'tr') return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const Icon(Icons.translate_rounded, color: AppColors.goldDark, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.l10n.kutuphaneTurkishOnly, style: const TextStyle(fontSize: 14, color: AppColors.text)),
          ),
        ],
      ),
    );
  }
}

/// Yükleme hatası: mesaj ve "Tekrar dene".
class KutuphaneHata extends StatelessWidget {
  const KutuphaneHata({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.menu_book_rounded, size: 48, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(l.kutuphaneLoadError, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l.kutuphaneRetry),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
            ),
          ],
        ),
      ),
    );
  }
}
