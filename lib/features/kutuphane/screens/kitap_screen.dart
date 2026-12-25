import 'package:flutter/material.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../data/kutuphane_veri.dart';
import '../widgets/kutuphane_parcalari.dart';
import 'hadis_okuma_screen.dart';

/// Kitap: tanıtım, bab listesi (tek bablı kitapta doğrudan hadisler) ve metin notu.
class KitapScreen extends StatefulWidget {
  const KitapScreen({super.key, required this.kitap});

  final Kitap kitap;

  @override
  State<KitapScreen> createState() => _KitapScreenState();
}

class _KitapScreenState extends State<KitapScreen> {
  late Future<KitapIcerik> _gelecek = KutuphaneVeri.kitap(widget.kitap);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final kitap = widget.kitap;
    return Scaffold(
      appBar: AppBar(title: Text(kitap.ad)),
      body: FutureBuilder<KitapIcerik>(
        future: _gelecek,
        builder: (context, snap) {
          if (snap.hasError) {
            return KutuphaneHata(onRetry: () => setState(() => _gelecek = KutuphaneVeri.kitap(kitap)));
          }
          final icerik = snap.data;
          if (icerik == null) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          final tekBab = icerik.bablar.length == 1;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              KitapKapagi(kitap: kitap, kucuk: true),
              const SizedBox(height: 14),
              const KutuphaneTurkceNotu(),
              if (kitap.tanitim.isNotEmpty) KutuphaneBilgiKutusu(baslik: l.kutuphaneAbout, metin: kitap.tanitim),
              const SizedBox(height: 18),
              _BolumBasligi(
                metin: tekBab ? l.kutuphaneHadiths : l.kutuphaneChapters,
                sayi: tekBab
                    ? l.kutuphaneHadithCount(icerik.hadisler.length)
                    : l.kutuphaneChapterCount(icerik.bablar.length),
              ),
              const SizedBox(height: 10),
              if (tekBab)
                for (var i = 0; i < icerik.hadisler.length; i++) ...[
                  HadisSatiri(
                    kitap: kitap,
                    hadis: icerik.hadisler[i],
                    sira: i + 1,
                    onTap: () => _ac(context, icerik, i),
                  ),
                  const SizedBox(height: 10),
                ]
              else
                for (final b in icerik.bablar) ...[
                  _BabSatiri(
                    kitap: kitap,
                    bab: b,
                    sira: icerik.bablar.indexOf(b) + 1,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => KitapBabScreen(kitap: kitap, icerik: icerik, bab: b),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 10),
              if (kitap.kaynakNotu.isNotEmpty)
                KutuphaneBilgiKutusu(
                  baslik: l.kutuphaneSourceNote,
                  metin: kitap.kaynakNotu,
                  ikon: Icons.verified_outlined,
                  soluk: true,
                ),
            ],
          );
        },
      ),
    );
  }

  void _ac(BuildContext context, KitapIcerik icerik, int index) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => HadisOkumaScreen(kitap: widget.kitap, icerik: icerik, index: index),
    ),
  );
}

/// Bir babın ayetleri ve hadis listesi.
class KitapBabScreen extends StatelessWidget {
  const KitapBabScreen({super.key, required this.kitap, required this.icerik, required this.bab});

  final Kitap kitap;
  final KitapIcerik icerik;
  final Bab bab;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tumu = icerik.hadisler;
    return Scaffold(
      appBar: AppBar(title: Text(bab.ad)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _BabBasligi(kitap: kitap, bab: bab),
          const SizedBox(height: 14),
          for (final a in bab.ayetler) ...[AyetKarti(ayet: a), const SizedBox(height: 14)],
          _BolumBasligi(metin: l.kutuphaneHadiths, sayi: l.kutuphaneHadithCount(bab.hadisler.length)),
          const SizedBox(height: 10),
          for (var i = 0; i < bab.hadisler.length; i++) ...[
            HadisSatiri(
              kitap: kitap,
              hadis: bab.hadisler[i],
              sira: i + 1,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => HadisOkumaScreen(kitap: kitap, icerik: icerik, index: tumu.indexOf(bab.hadisler[i])),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _BolumBasligi extends StatelessWidget {
  const _BolumBasligi({required this.metin, required this.sayi});

  final String metin;
  final String sayi;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            metin,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
          ),
        ),
        Text(
          sayi,
          style: const TextStyle(fontSize: 14, color: AppColors.textMuted, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// Numara rozeti (kitabın kendi numarası; numarasız kitapta sıra).
class _NoRozeti extends StatelessWidget {
  const _NoRozeti({required this.metin, required this.renk});

  final String metin;
  final Color renk;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 50),
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(15)),
      child: Text(
        metin,
        style: const TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w800, fontSize: 16),
      ),
    );
  }
}

class _BabSatiri extends StatelessWidget {
  const _BabSatiri({required this.kitap, required this.bab, required this.sira, required this.onTap});

  final Kitap kitap;
  final Bab bab;
  final int sira;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return _Satir(
      onTap: onTap,
      rozet: _NoRozeti(metin: '${kitap.numarali ? (bab.no ?? sira) : sira}', renk: KitapRengi.cilt(kitap.renk).last),
      ust: kitap.numarali && bab.no != null ? l.kutuphaneChapterNo(bab.no!) : null,
      baslik: bab.ad,
      arapca: bab.arapcaAd,
      alt: l.kutuphaneHadithCount(bab.hadisler.length),
    );
  }
}

/// Hadis listesindeki satır: numara, başlık (yoksa tercümenin başı), ravi.
class HadisSatiri extends StatelessWidget {
  const HadisSatiri({super.key, required this.kitap, required this.hadis, required this.sira, required this.onTap});

  final Kitap kitap;
  final Hadis hadis;
  final int sira;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final no = kitap.numarali ? (hadis.no ?? sira) : sira;
    return _Satir(
      onTap: onTap,
      rozet: _NoRozeti(metin: '$no', renk: KitapRengi.cilt(kitap.renk).last),
      baslik: hadis.baslik.isNotEmpty ? hadis.baslik : hadis.tr,
      baslikSatir: hadis.baslik.isNotEmpty ? 2 : 3,
      alt: hadis.ravi,
    );
  }
}

class _Satir extends StatelessWidget {
  const _Satir({
    required this.onTap,
    required this.rozet,
    required this.baslik,
    this.ust,
    this.arapca,
    this.alt,
    this.baslikSatir = 2,
  });

  final VoidCallback onTap;
  final Widget rozet;
  final String? ust;
  final String baslik;
  final int baslikSatir;
  final String? arapca;
  final String? alt;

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
              rozet,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (ust != null)
                      Text(
                        ust!,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.goldDark, fontWeight: FontWeight.w800),
                      ),
                    Text(
                      baslik,
                      maxLines: baslikSatir,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                        height: 1.35,
                      ),
                    ),
                    if (arapca != null && arapca!.isNotEmpty)
                      Text(
                        arapca!,
                        textDirection: TextDirection.rtl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 16,
                          color: AppColors.textMuted,
                          height: 1.6,
                        ),
                      ),
                    if (alt != null && alt!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(alt!, style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted)),
                      ),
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

class _BabBasligi extends StatelessWidget {
  const _BabBasligi({required this.kitap, required this.bab});

  final Kitap kitap;
  final Bab bab;

  @override
  Widget build(BuildContext context) {
    final renk = KitapRengi.cilt(kitap.renk);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: renk, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          if (bab.arapcaAd.isNotEmpty)
            Text(
              bab.arapcaAd,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: const TextStyle(fontFamily: 'Amiri', fontSize: 23, height: 1.6, color: AppColors.goldLight),
            ),
          const SizedBox(height: 6),
          Text(
            kitap.numarali && bab.no != null ? '${context.l10n.kutuphaneChapterNo(bab.no!)} · ${bab.ad}' : bab.ad,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Bab başındaki ayet: mushaf yazısı ve tercüme.
class AyetKarti extends StatelessWidget {
  const AyetKarti({super.key, required this.ayet, this.olcek = 1});

  final KitapAyet ayet;
  final double olcek;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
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
              '${l.kutuphaneVerses} · ${ayet.yer}',
              style: const TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w800, fontSize: 15),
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
                    ayet.ar,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 23 * olcek,
                      height: 2.1,
                      color: AppColors.paperInk,
                    ),
                  ),
                ),
                const Divider(height: 22, color: AppColors.paperDark),
                Text(
                  ayet.tr,
                  style: TextStyle(fontSize: 16 * olcek, height: 1.55, color: AppColors.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
