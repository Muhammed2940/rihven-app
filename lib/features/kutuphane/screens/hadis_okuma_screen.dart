import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/kutuphane_veri.dart';
import '../widgets/kutuphane_parcalari.dart';

/// Hadis okuma: Arapça asıl, tercüme, ravi, kaynak, açıklama.
/// Sağa-sola kaydırarak (veya alttaki düğmelerle) önceki/sonraki hadis; yazı boyutu kalıcı.
class HadisOkumaScreen extends StatefulWidget {
  const HadisOkumaScreen({super.key, required this.kitap, required this.icerik, required this.index});

  final Kitap kitap;
  final KitapIcerik icerik;

  /// Kitabın tüm hadisleri içindeki sıra.
  final int index;

  /// SharedPreferences anahtarı: yazı ölçeği.
  static const yaziAnahtari = 'kutuphane_yazi';
  static const enKucuk = 0.8;
  static const enBuyuk = 1.6;

  @override
  State<HadisOkumaScreen> createState() => _HadisOkumaScreenState();
}

class _HadisOkumaScreenState extends State<HadisOkumaScreen> {
  late final List<(Bab, Hadis)> _sira = [
    for (final b in widget.icerik.bablar)
      for (final h in b.hadisler) (b, h),
  ];
  late final PageController _sayfa = PageController(initialPage: widget.index);
  late int _i = widget.index;
  double _olcek = 1;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final v = p.getDouble(HadisOkumaScreen.yaziAnahtari);
      if (v != null && mounted) {
        setState(() => _olcek = v.clamp(HadisOkumaScreen.enKucuk, HadisOkumaScreen.enBuyuk));
      }
    });
  }

  @override
  void dispose() {
    _sayfa.dispose();
    super.dispose();
  }

  Future<void> _yazi(double fark) async {
    final yeni = double.parse(
      (_olcek + fark).clamp(HadisOkumaScreen.enKucuk, HadisOkumaScreen.enBuyuk).toStringAsFixed(1),
    );
    if (yeni == _olcek) return;
    setState(() => _olcek = yeni);
    final p = await SharedPreferences.getInstance();
    await p.setDouble(HadisOkumaScreen.yaziAnahtari, yeni);
  }

  String _numara(Hadis h) {
    final l = context.l10n;
    return widget.kitap.numarali && h.no != null ? l.kutuphaneHadithNo(h.no!) : l.kutuphaneNarration;
  }

  /// Paylaşım/kopya metni: Arapça, tercüme, ravi, kaynak ve uygulama adı.
  String _metin() {
    final l = context.l10n;
    final (_, h) = _sira[_i];
    final k = widget.kitap;
    final yer = k.numarali && h.no != null ? '${k.ad}, ${h.no}' : k.ad;
    return [
      if (h.baslik.isNotEmpty) h.baslik,
      h.ar,
      h.tr,
      if (h.ravi.isNotEmpty) '${l.kutuphaneNarrator}: ${h.ravi}',
      '${l.kutuphaneSource}: $yer${h.kaynak.isEmpty ? '' : ' · ${h.kaynak}'}',
      '— ${l.kutuphaneShareFooter}',
    ].join('\n\n');
  }

  Future<void> _kopyala() async {
    final mesaj = context.l10n.kutuphaneCopied;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _metin()));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mesaj)));
  }

  void _git(int i) => _sayfa.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.kitap.ad),
        actions: [
          IconButton(
            tooltip: l.kutuphaneSmaller,
            onPressed: _olcek > HadisOkumaScreen.enKucuk ? () => _yazi(-0.1) : null,
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: l.kutuphaneLarger,
            onPressed: _olcek < HadisOkumaScreen.enBuyuk ? () => _yazi(0.1) : null,
            icon: const Icon(Icons.text_increase_rounded),
          ),
          IconButton(tooltip: l.kutuphaneCopy, onPressed: _kopyala, icon: const Icon(Icons.copy_rounded)),
          IconButton(
            tooltip: l.kutuphaneShare,
            onPressed: () => SharePlus.instance.share(ShareParams(text: _metin())),
            icon: const Icon(Icons.share_rounded),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _sayfa,
        itemCount: _sira.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (context, i) {
          final (bab, h) = _sira[i];
          return _HadisSayfasi(
            kitap: widget.kitap,
            bab: widget.icerik.bablar.length > 1 ? bab : null,
            hadis: h,
            numara: _numara(h),
            olcek: _olcek,
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _i > 0 ? () => _git(_i - 1) : null,
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: Text(l.kutuphanePrev),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  l.kutuphanePosition(_i + 1, _sira.length),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textMuted),
                ),
              ),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _i < _sira.length - 1 ? () => _git(_i + 1) : null,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(l.kutuphaneNext),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HadisSayfasi extends StatelessWidget {
  const _HadisSayfasi({
    required this.kitap,
    required this.bab,
    required this.hadis,
    required this.numara,
    required this.olcek,
  });

  final Kitap kitap;
  final Bab? bab;
  final Hadis hadis;
  final String numara;
  final double olcek;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final h = hadis;
    final renk = KitapRengi.cilt(kitap.renk);
    final etiket = TextStyle(fontSize: 12.5 * olcek, fontWeight: FontWeight.w800, color: AppColors.goldDark);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const KutuphaneTurkceNotu(),
        if (bab != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              kitap.numarali && bab!.no != null ? '${l.kutuphaneChapterNo(bab!.no!)} · ${bab!.ad}' : bab!.ad,
              style: TextStyle(fontSize: 14 * olcek, color: AppColors.textMuted, fontWeight: FontWeight.w700),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.paper,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.paperGold.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: renk),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      numara,
                      style: TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w800, fontSize: 14 * olcek),
                    ),
                    if (h.baslik.isNotEmpty)
                      Text(
                        h.baslik,
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17 * olcek),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: SelectableText(
                    h.ar,
                    textAlign: TextAlign.start,
                    style: TextStyle(fontFamily: 'Amiri', fontSize: 24 * olcek, height: 2.0, color: AppColors.paperInk),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(l.kutuphaneTranslation, style: etiket),
        const SizedBox(height: 4),
        SelectableText(
          h.tr,
          style: TextStyle(fontSize: 17.5 * olcek, height: 1.65, color: AppColors.text),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (h.ravi.isNotEmpty) ...[
                _Bilgi(ikon: Icons.person_outline_rounded, baslik: l.kutuphaneNarrator, metin: h.ravi, olcek: olcek),
                const Divider(height: 20, color: AppColors.divider),
              ],
              _Bilgi(
                ikon: Icons.menu_book_rounded,
                baslik: l.kutuphaneSource,
                metin: h.kaynak.isEmpty ? kitap.ad : h.kaynak,
                olcek: olcek,
              ),
            ],
          ),
        ),
        if (h.aciklama.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.goldSoft,
              borderRadius: BorderRadius.circular(16),
              border: const Border(left: BorderSide(color: AppColors.gold, width: 4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.lightbulb_outline_rounded, color: AppColors.goldDark, size: 20),
                    const SizedBox(width: 8),
                    Text(l.kutuphaneExplanation, style: etiket.copyWith(fontSize: 14 * olcek)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  h.aciklama,
                  style: TextStyle(fontSize: 16 * olcek, height: 1.6, color: AppColors.text),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Bilgi extends StatelessWidget {
  const _Bilgi({required this.ikon, required this.baslik, required this.metin, required this.olcek});

  final IconData ikon;
  final String baslik;
  final String metin;
  final double olcek;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(ikon, color: AppColors.primary, size: 21),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                baslik,
                style: TextStyle(fontSize: 12.5 * olcek, fontWeight: FontWeight.w800, color: AppColors.textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                metin,
                style: TextStyle(fontSize: 15.5 * olcek, height: 1.5, color: AppColors.text),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
