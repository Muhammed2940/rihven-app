import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../../info_screen/data/l10n_text.dart';
import '../../info_screen/widgets/info_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/cumle_olusturucu.dart';
import '../data/hazir_cumleler.dart';
import '../services/ceviri_motoru.dart';

/// İnternetsiz Tercüman (şartname §5): TR ↔ AR (ve EN) yazılı çeviri, cihazda (ML Kit).
/// Model yoksa paket indirme kartı; otomatik bulut çevirisi yok. Kullanıcı metni saklanmaz.
class TercumanScreen extends StatefulWidget {
  const TercumanScreen({super.key});

  @override
  State<TercumanScreen> createState() => _TercumanScreenState();
}

class _TercumanScreenState extends State<TercumanScreen> {
  static const _diller = ['tr', 'ar', 'en'];
  static const _enFazla = 3000;

  final _girdi = TextEditingController();
  final _tts = FlutterTts();
  final _stt = SpeechToText();
  String _kaynak = 'tr';
  String _hedef = 'ar';
  String _sonuc = '';
  bool _cihazda = false; // sonuç ML Kit'ten mi (Google atfı)
  bool? _hazir;
  bool _indiriliyor = false;
  bool _cevriliyor = false;
  bool _dinliyor = false;
  Timer? _gecikme;
  Niyet _niyet = Niyet.nerede;
  Nesne _nesne = Nesne.otel;
  String _cumleAra = '';
  Set<String> _fav = {};
  Cinsiyet _konusan = Cinsiyet.erkek;
  Cinsiyet _muhatap = Cinsiyet.erkek;

  @override
  void initState() {
    super.initState();
    // Kaynak dil arayüz diline göre açılır (ar: Arapçadan Türkçeye).
    final dil = localeProvider.locale.languageCode;
    if (dil == 'en') _kaynak = 'en';
    if (dil == 'ar') {
      _kaynak = 'ar';
      _hedef = 'tr';
    }
    _hazirlikKontrol();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _fav = (p.getStringList('cumle_fav') ?? const []).toSet();
        _konusan = p.getString('tercuman_konusan') == 'kadin' ? Cinsiyet.kadin : Cinsiyet.erkek;
        _muhatap = p.getString('tercuman_muhatap') == 'kadin' ? Cinsiyet.kadin : Cinsiyet.erkek;
      });
    }).catchError((_) {});
  }

  Future<void> _favDegistir(String tr) async {
    setState(() => _fav.contains(tr) ? _fav.remove(tr) : _fav.add(tr));
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('cumle_fav', _fav.toList());
    } catch (_) {}
  }

  Future<void> _cinsiyetSec({Cinsiyet? konusan, Cinsiyet? muhatap}) async {
    setState(() {
      if (konusan != null) _konusan = konusan;
      if (muhatap != null) _muhatap = muhatap;
    });
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('tercuman_konusan', _konusan.name);
      await p.setString('tercuman_muhatap', _muhatap.name);
    } catch (_) {}
  }

  String get _lang => Localizations.localeOf(context).languageCode;

  /// Hazır cümlenin altında gösterilen anlam + (Arapça arayüz dışında) okunuş.
  String _tamMetinAlti(HazirCumle c) => _lang == 'ar' ? c.tr : '${c.metin(_lang)}\n${c.okunus}';

  /// Hazır cümlenin seçili cinsiyetlere uygun kalıbı.
  HazirCumle _kalip(HazirCumle c) => c.icin(_konusan, _muhatap);

  @override
  void dispose() {
    _gecikme?.cancel();
    _girdi.dispose();
    _tts.stop();
    _stt.cancel();
    super.dispose();
  }

  /// Paket kartı yalnız internet yokken ve cihaz modeli de yokken (çeviri yapılamadığında) gösterilir.
  Future<void> _hazirlikKontrol() async {
    if (mounted) setState(() => _hazir = null);
    if (_girdi.text.trim().isNotEmpty) _cevir();
  }

  Future<void> _indir() async {
    setState(() => _indiriliyor = true);
    try {
      await CeviriMotoru.instance.hazirla(_kaynak, _hedef);
      if (!mounted) return;
      setState(() => _hazir = true);
      if (_girdi.text.trim().isNotEmpty) _cevir();
    } catch (_) {
      GlobalSnackbar.showError(l10n.tercumanDownloadFailed);
    } finally {
      if (mounted) setState(() => _indiriliyor = false);
    }
  }

  void _degisti(String _) {
    _gecikme?.cancel();
    if (_girdi.text.trim().isEmpty) {
      setState(() => _sonuc = '');
      return;
    }
    _gecikme = Timer(const Duration(milliseconds: 600), _cevir);
  }

  Future<void> _cevir() async {
    final metin = _girdi.text.trim();
    if (metin.isEmpty) return;
    setState(() => _cevriliyor = true);
    try {
      final s = await CeviriMotoru.instance.cevirAyrintili(metin.replaceAll(RegExp(r'[ \t]+'), ' '), _kaynak, _hedef);
      if (mounted && metin == _girdi.text.trim()) {
        setState(() {
          _sonuc = s.metin;
          _cihazda = s.kaynak == CeviriKaynagi.cihaz;
        });
      }
    } on CeviriPaketiYok {
      if (mounted) {
        setState(() {
          _hazir = false;
          _sonuc = '';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _sonuc = ''); // eski sonuç yeni metnin çevirisi sanılmasın
      GlobalSnackbar.showError(l10n.tercumanFailed);
    } finally {
      if (mounted) setState(() => _cevriliyor = false);
    }
  }

  void _degistir() {
    setState(() {
      final k = _kaynak;
      _kaynak = _hedef;
      _hedef = k;
      if (_sonuc.isNotEmpty) {
        _girdi.text = _sonuc;
        _sonuc = '';
      }
    });
    _hazirlikKontrol();
  }

  void _dilSec(bool kaynakMi, String d) {
    setState(() {
      if (kaynakMi) {
        if (d == _hedef) _hedef = _kaynak;
        _kaynak = d;
      } else {
        if (d == _kaynak) _kaynak = _hedef;
        _hedef = d;
      }
      _sonuc = '';
    });
    _hazirlikKontrol();
  }

  static String _ttsKodu(String d) => switch (d) {
        'ar' => 'ar-SA',
        'en' => 'en-US',
        _ => 'tr-TR',
      };

  Future<void> _seslendir(String metin, String dil) async {
    try {
      final r = await _tts.isLanguageAvailable(_ttsKodu(dil));
      if (!(r == true || r == 1)) {
        GlobalSnackbar.showInfo(l10n.esmaNoVoice);
        return;
      }
      await _tts.setLanguage(_ttsKodu(dil));
      await _tts.setSpeechRate(0.45);
      await _tts.stop();
      await _tts.speak(metin);
    } catch (_) {
      GlobalSnackbar.showInfo(l10n.esmaNoVoice);
    }
  }

  Future<void> _konus() async {
    if (_dinliyor) {
      await _stt.stop();
      setState(() => _dinliyor = false);
      return;
    }
    final ok = await _stt.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) setState(() => _dinliyor = false);
      },
      onError: (e) {
        if (mounted) setState(() => _dinliyor = false);
        if (e.errorMsg.contains('language')) GlobalSnackbar.showInfo(l10n.tercumanNoSpeech);
      },
    );
    if (!ok) {
      GlobalSnackbar.showError(l10n.dinleNoPermission);
      return;
    }
    // Listede olmasa da servis internetle tanıyabilir: dilin varsayılan bölge koduyla denenir.
    String dilId = _ttsKodu(_kaynak);
    try {
      final uygun = (await _stt.locales()).where((l) => l.localeId.toLowerCase().startsWith(_kaynak)).toList();
      if (uygun.isNotEmpty) dilId = uygun.first.localeId;
    } catch (_) {}
    setState(() => _dinliyor = true);
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) {
        _girdi.text = r.recognizedWords;
        if (r.finalResult) _degisti(_girdi.text);
      },
      listenOptions: SpeechListenOptions(localeId: dilId, partialResults: true),
    );
  }

  String _dilAdi(String d) => switch (d) {
        'ar' => context.l10n.tercumanLangAr,
        'en' => context.l10n.tercumanLangEn,
        _ => context.l10n.tercumanLangTr,
      };

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.tercumanTitle),
        actions: [
          IconButton(
            tooltip: t.offlineTitle,
            onPressed: () => Navigator.pushNamed(context, '/offline').then((_) => _hazirlikKontrol()),
            icon: const Icon(Icons.download_for_offline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          _dilCubugu(),
          const SizedBox(height: 12),
          if (_hazir == false) _paketKarti(),
          _girdiKarti(),
          const SizedBox(height: 10),
          _sonucKarti(),
          if (_hedef == 'ar' && _sonuc.isNotEmpty && (_konusan == Cinsiyet.kadin || _muhatap == Cinsiyet.kadin))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InfoNote(t.tercumanGenderFreeNote, icon: Icons.wc_rounded),
            ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/konusma'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            icon: const Icon(Icons.record_voice_over_rounded),
            label: Text(t.konusmaTitle),
          ),
          InfoSectionLabel(t.tercumanGenderTitle, icon: Icons.wc_rounded),
          _cinsiyetKarti(),
          InfoSectionLabel(t.olusturucuTitle, icon: Icons.construction_rounded),
          _olusturucu(),
          InfoSectionLabel(t.tercumanPhrases, icon: Icons.format_quote_rounded),
          TextField(
            onChanged: (v) => setState(() => _cumleAra = v.trim().toLowerCase()),
            decoration: InputDecoration(hintText: t.tercumanPhraseSearch, prefixIcon: const Icon(Icons.search_rounded)),
          ),
          const SizedBox(height: 10),
          ..._cumleListesi(),
        ],
      ),
    );
  }

  Widget _dilCubugu() {
    Widget secici(bool kaynakMi) {
      final secili = kaynakMi ? _kaynak : _hedef;
      return Expanded(
        child: PopupMenuButton<String>(
          onSelected: (d) => _dilSec(kaynakMi, d),
          itemBuilder: (_) => [for (final d in _diller) PopupMenuItem(value: d, child: Text(_dilAdi(d)))],
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), boxShadow: kInfoCardShadow),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(_dilAdi(secili), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
                const Icon(Icons.arrow_drop_down_rounded, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        secici(true),
        const SizedBox(width: 8),
        IconButton.filled(
          onPressed: _degistir,
          style: IconButton.styleFrom(backgroundColor: AppColors.primary),
          icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white),
        ),
        const SizedBox(width: 8),
        secici(false),
      ],
    );
  }

  Widget _paketKarti() {
    final t = context.l10n;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.download_for_offline_rounded, color: AppColors.goldDark, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Text(t.tercumanPackNeeded(_dilAdi(_kaynak), _dilAdi(_hedef)),
                style: const TextStyle(fontSize: 13.5, height: 1.35, color: AppColors.text)),
          ),
          const SizedBox(width: 8),
          _indiriliyor
              ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5))
              : ElevatedButton(onPressed: _indir, child: Text(t.tercumanDownload)),
        ],
      ),
    );
  }

  Widget _girdiKarti() {
    final t = context.l10n;
    final rtl = _kaynak == 'ar';
    return InfoCardBox(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      child: Column(
        children: [
          TextField(
            controller: _girdi,
            onChanged: _degisti,
            maxLength: _enFazla,
            minLines: 3,
            maxLines: 8,
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(fontSize: 18, fontFamily: rtl ? 'Amiri' : null),
            decoration: InputDecoration(
              hintText: t.tercumanHint,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              counterText: '',
            ),
          ),
          Row(
            children: [
              IconButton(
                tooltip: t.tercumanSpeak,
                onPressed: _konus,
                icon: Icon(_dinliyor ? Icons.stop_circle_rounded : Icons.mic_rounded,
                    color: _dinliyor ? AppColors.bordo : AppColors.primary),
              ),
              const Spacer(),
              if (_girdi.text.isNotEmpty)
                IconButton(
                  onPressed: () {
                    _girdi.clear();
                    setState(() => _sonuc = '');
                  },
                  icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sonucKarti() {
    final t = context.l10n;
    final rtl = _hedef == 'ar';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 6),
      decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(18), boxShadow: kInfoCardShadow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(_dilAdi(_hedef), style: const TextStyle(color: AppColors.goldLight, fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              if (_cevriliyor) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Text(
              _sonuc.isEmpty ? t.tercumanResultHint : _sonuc,
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              style: TextStyle(
                color: _sonuc.isEmpty ? Colors.white54 : Colors.white,
                fontSize: rtl ? 24 : 20,
                fontFamily: rtl ? 'Amiri' : null,
                height: 1.45,
              ),
            ),
          ),
          if (_sonuc.isNotEmpty && _cihazda)
            Text(t.tercumanGoogleCredit, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          if (_sonuc.isNotEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: t.tercumanCopy,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: _sonuc));
                    GlobalSnackbar.showSuccess(t.tercumanCopied);
                  },
                  icon: const Icon(Icons.copy_rounded, color: Colors.white),
                ),
                IconButton(
                  tooltip: t.esmaListen,
                  onPressed: () => _seslendir(_sonuc, _hedef),
                  icon: const Icon(Icons.volume_up_rounded, color: Colors.white),
                ),
                IconButton(
                  tooltip: t.tercumanFullscreen,
                  onPressed: () => _tamEkran(_sonuc, _hedef == 'ar', alt: _girdi.text.trim()),
                  icon: const Icon(Icons.open_in_full_rounded, color: Colors.white),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Arama varsa düz sonuç listesi; yoksa favoriler + kategoriler.
  List<Widget> _cumleListesi() {
    final hepsi = [for (final k in kHazirCumleler) ...k.cumleler];
    if (_cumleAra.isNotEmpty) {
      final l = hepsi.where((c) {
        final k = _kalip(c);
        return k.tr.toLowerCase().contains(_cumleAra) || k.en.toLowerCase().contains(_cumleAra) || k.okunus.toLowerCase().contains(_cumleAra) || k.ar.contains(_cumleAra);
      }).toList();
      return [
        InfoCardBox(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final c in l) _cumleSatiri(c)])),
      ];
    }
    final favs = hepsi.where((c) => _fav.contains(c.tr)).toList();
    return [
      if (favs.isNotEmpty)
        _kategori(CumleKategorisi(L10nText.same(context.l10n.esmaFavorites(favs.length)), Icons.star_rounded, favs), acik: true),
      for (final k in kHazirCumleler) _kategori(k),
    ];
  }

  Widget _cumleSatiri(HazirCumle kaynak) {
    final c = _kalip(kaynak);
    final fav = _fav.contains(c.tr);
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 12, right: 0),
      title: Text.rich(
        TextSpan(children: [
          TextSpan(text: c.metin(_lang)),
          if (kaynak.cinsiyetli)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Tooltip(
                  message: context.l10n.tercumanGenderBadge,
                  child: Icon(
                    Icons.wc_rounded,
                    size: 15,
                    color: (_konusan == Cinsiyet.kadin || _muhatap == Cinsiyet.kadin) ? AppColors.bordo : AppColors.goldDark,
                  ),
                ),
              ),
            ),
        ]),
        style: const TextStyle(fontSize: 14, color: AppColors.text),
      ),
      // Arapça arayüzde Latin harfli okunuşa gerek yok.
      subtitle: _lang == 'ar' ? null : Text(c.okunus, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(c.ar, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 19, color: AppColors.emerald800)),
          IconButton(
            onPressed: () => _favDegistir(c.tr),
            icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: fav ? AppColors.gold : AppColors.textMuted, size: 22),
          ),
        ],
      ),
      onTap: () => _tamEkran(c.ar, true, alt: _tamMetinAlti(c)),
    );
  }

  /// Niyet × nesne seçimi; tabloda olmayan kombinasyon seçilemez.
  Widget _olusturucu() {
    final tablo = kCumleTablosu[_niyet]!;
    if (!tablo.containsKey(_nesne)) _nesne = tablo.keys.first;
    final c = _kalip(tablo[_nesne]!);
    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final n in Niyet.values)
                ChoiceChip(
                  label: Text(kNiyetAdlari[n]!.of(context)),
                  selected: _niyet == n,
                  onSelected: (_) => setState(() => _niyet = n),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final e in kNesneler.entries)
                FilterChip(
                  avatar: Icon(e.value.$2, size: 18),
                  label: Text(e.value.$1.of(context)),
                  selected: _nesne == e.key,
                  onSelected: tablo.containsKey(e.key) ? (_) => setState(() => _nesne = e.key) : null,
                ),
            ],
          ),
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _tamEkran(c.ar, true, alt: _tamMetinAlti(c)),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  Text(c.ar,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: 'Amiri', fontSize: 28, color: AppColors.emerald900, height: 1.5)),
                  if (_lang != 'ar')
                    Text(c.okunus, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.goldDark)),
                  const SizedBox(height: 4),
                  Text(c.metin(_lang), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(onPressed: () => _seslendir(c.ar, 'ar'), icon: const Icon(Icons.volume_up_rounded, color: AppColors.primary)),
                      const Icon(Icons.open_in_full_rounded, size: 18, color: AppColors.textMuted),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "Ben" ve "Karşımdaki" için erkek/kadın seçimi (hazır cümlelerin Arapça kalıbını belirler).
  Widget _cinsiyetKarti() {
    final t = context.l10n;
    Widget satir(String etiket, Cinsiyet secili, void Function(Cinsiyet) sec) {
      return Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(etiket, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.text)),
          ),
          Expanded(
            child: SegmentedButton<Cinsiyet>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: Cinsiyet.erkek, icon: const Icon(Icons.man_rounded), label: Text(t.tercumanGenderMale)),
                ButtonSegment(value: Cinsiyet.kadin, icon: const Icon(Icons.woman_rounded), label: Text(t.tercumanGenderFemale)),
              ],
              selected: {secili},
              onSelectionChanged: (s) => sec(s.first),
            ),
          ),
        ],
      );
    }

    return InfoCardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.tercumanGenderSub, style: const TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.textMuted)),
          const SizedBox(height: 12),
          satir(t.tercumanGenderMe, _konusan, (c) => _cinsiyetSec(konusan: c)),
          const SizedBox(height: 8),
          satir(t.tercumanGenderOther, _muhatap, (c) => _cinsiyetSec(muhatap: c)),
        ],
      ),
    );
  }

  Widget _kategori(CumleKategorisi k, {bool acik = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InfoCardBox(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: acik,
            leading: InfoIconBadge(k.ikon, size: 38),
            title: Text(k.ad.of(context), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text)),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            children: [
              for (final c in k.cumleler) _cumleSatiri(c),
            ],
          ),
        ),
      ),
    );
  }

  void _tamEkran(String metin, bool arapca, {String alt = ''}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: AppColors.krem,
        appBar: AppBar(
          actions: [
            IconButton(
              onPressed: () => _seslendir(metin, arapca ? 'ar' : _hedef),
              icon: const Icon(Icons.volume_up_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text(
                    metin,
                    textAlign: TextAlign.center,
                    textDirection: arapca ? TextDirection.rtl : TextDirection.ltr,
                    style: TextStyle(
                      fontSize: arapca ? 46 : 38,
                      fontFamily: arapca ? 'Amiri' : null,
                      fontWeight: arapca ? FontWeight.w400 : FontWeight.w700,
                      height: 1.5,
                      color: AppColors.emerald900,
                    ),
                  ),
                  if (alt.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Container(height: 2, width: 60, color: AppColors.gold),
                    const SizedBox(height: 16),
                    Text(alt, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: AppColors.textMuted, height: 1.4)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ));
  }
}
