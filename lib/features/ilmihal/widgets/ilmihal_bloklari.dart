import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/ilmihal_veri.dart';

/// İlmihal blok çizicisi: yaşlı kullanıcı için büyük, rahat okunur yazı.
class IlmihalBlokWidget extends StatelessWidget {
  const IlmihalBlokWidget({super.key, required this.blok});

  final IlmihalBlok blok;

  static const _govde = TextStyle(fontSize: 16.5, height: 1.6, color: AppColors.text);

  @override
  Widget build(BuildContext context) {
    final b = blok;
    switch (b.tur) {
      case 'baslik':
        return Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 22,
                decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  b.metin,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                ),
              ),
            ],
          ),
        );
      case 'adim':
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(
            children: [
              for (var i = 0; i < b.maddeler.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(b.maddeler[i], style: _govde)),
                    ],
                  ),
                ),
            ],
          ),
        );
      case 'liste':
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(
            children: [
              for (final m in b.maddeler)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 9),
                        child: Icon(Icons.circle, size: 8, color: AppColors.accent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(m, style: _govde)),
                    ],
                  ),
                ),
            ],
          ),
        );
      case 'not':
        return _Kutu(
          renk: AppColors.goldSoft,
          kenar: AppColors.gold,
          ikon: Icons.info_outline_rounded,
          ikonRenk: AppColors.goldDark,
          metin: b.metin,
        );
      case 'safii':
        return _Kutu(
          renk: const Color(0xFFE8F1F6),
          kenar: const Color(0xFF5B8FB0),
          ikon: Icons.account_balance_rounded,
          ikonRenk: const Color(0xFF2F6688),
          baslik: context.l10n.ilmihalShafiiNote,
          metin: b.metin,
        );
      case 'tablo':
        return _Tablo(basliklar: b.basliklar, satirlar: b.satirlar);
      case 'dua':
        return _DuaKarti(blok: b);
      default:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(b.metin, style: _govde),
        );
    }
  }
}

class _Kutu extends StatelessWidget {
  const _Kutu({
    required this.renk,
    required this.kenar,
    required this.ikon,
    required this.ikonRenk,
    required this.metin,
    this.baslik,
  });

  final Color renk;
  final Color kenar;
  final IconData ikon;
  final Color ikonRenk;
  final String metin;
  final String? baslik;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: renk,
        borderRadius: BorderRadius.circular(16),
        border: Border(left: BorderSide(color: kenar, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, color: ikonRenk, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (baslik != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      baslik!,
                      style: TextStyle(fontWeight: FontWeight.w800, color: ikonRenk, fontSize: 14.5),
                    ),
                  ),
                Text(metin, style: const TextStyle(fontSize: 15.5, height: 1.55, color: AppColors.text)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tablo extends StatelessWidget {
  const _Tablo({required this.basliklar, required this.satirlar});

  final List<String> basliklar;
  final List<List<String>> satirlar;

  @override
  Widget build(BuildContext context) {
    Widget hucre(String s, {bool baslik = false, bool ilk = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      child: Text(
        s,
        textAlign: ilk ? TextAlign.start : TextAlign.center,
        style: TextStyle(
          fontSize: baslik ? 13 : 15,
          fontWeight: baslik || ilk ? FontWeight.w800 : FontWeight.w600,
          color: baslik ? Colors.white : AppColors.text,
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
        color: Colors.white,
      ),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.2)},
        border: const TableBorder(horizontalInside: BorderSide(color: AppColors.divider)),
        children: [
          TableRow(
            decoration: const BoxDecoration(color: AppColors.primary),
            children: [for (var i = 0; i < basliklar.length; i++) hucre(basliklar[i], baslik: true, ilk: i == 0)],
          ),
          for (final r in satirlar) TableRow(children: [for (var i = 0; i < r.length; i++) hucre(r[i], ilk: i == 0)]),
        ],
      ),
    );
  }
}

class _DuaKarti extends StatelessWidget {
  const _DuaKarti({required this.blok});

  final IlmihalBlok blok;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.paperGold.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.emerald700,
              borderRadius: BorderRadius.vertical(top: Radius.circular(19)),
            ),
            child: Text(
              blok.ad,
              style: const TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    blok.ar,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 23,
                      height: 2.1,
                      color: AppColors.paperInk,
                    ),
                  ),
                ),
                const Divider(height: 22, color: AppColors.paperDark),
                Text(
                  l.ilmihalReading,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.goldDark),
                ),
                const SizedBox(height: 2),
                Text(
                  blok.okunus,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.55,
                    fontStyle: FontStyle.italic,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l.ilmihalMeaning,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.goldDark),
                ),
                const SizedBox(height: 2),
                Text(blok.anlam, style: const TextStyle(fontSize: 15.5, height: 1.55, color: AppColors.text)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kaynak ve uyarı kutusu (konu listelerinin altında).
class IlmihalKaynakKutusu extends StatelessWidget {
  const IlmihalKaynakKutusu({super.key, required this.metin});

  final String metin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.menu_book_rounded, color: AppColors.goldDark, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(metin, style: const TextStyle(fontSize: 13, height: 1.5, color: AppColors.textMuted)),
          ),
        ],
      ),
    );
  }
}

/// İçerik yalnız Türkçe: uygulama başka dildeyse kısa not.
class IlmihalTurkceNotu extends StatelessWidget {
  const IlmihalTurkceNotu({super.key});

  @override
  Widget build(BuildContext context) {
    if (Localizations.localeOf(context).languageCode == 'tr') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(context.l10n.ilmihalTurkishOnly, style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
    );
  }
}
