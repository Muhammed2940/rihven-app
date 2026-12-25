import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/global_snackbar.dart';
import '../data/arkadas_backend.dart';
import '../data/mesaj_service.dart';
import 'sohbet_screen.dart';
import 'sohbetler_screen.dart';

/// Arkadaşlar: arkadaş kodum, kodla ekleme, istekler ve arkadaş sohbetleri.
class ArkadaslarView extends StatefulWidget {
  const ArkadaslarView({super.key, required this.uid});

  final String uid;

  @override
  State<ArkadaslarView> createState() => _ArkadaslarViewState();
}

class _ArkadaslarViewState extends State<ArkadaslarView> {
  final _svc = ArkadasBackend.instance;
  late final Stream<List<Arkadaslik>> _arkadasliklar = _svc.arkadasliklar(widget.uid);
  late final Stream<List<Sohbet>> _sohbetler = _svc.sohbetler(widget.uid);

  String get _ben => widget.uid;

  /// Kabul/sil gibi tek adımlık işlemler; hata olursa uyarır.
  Future<void> _dene(Future<void> Function() is_) async {
    final hata = context.l10n.mesajActionFailed;
    try {
      await is_();
    } catch (e) {
      debugPrint('Arkadaş işlemi: $e');
      GlobalSnackbar.showError(hata);
    }
  }

  void _sohbeteGit(String id, String ad) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SohbetScreen(sohbetId: id, baslik: ad, grup: false),
    ),
  );

  Future<void> _ac(Arkadaslik a) async {
    final hata = context.l10n.mesajOpenFailed;
    try {
      final id = await _svc.sohbetAc(_ben, a);
      if (mounted) _sohbeteGit(id, a.digerAd(_ben));
    } catch (e) {
      debugPrint('Arkadaş sohbeti açılamadı: $e');
      GlobalSnackbar.showError(hata);
    }
  }

  Future<void> _cikar(Arkadaslik a) async {
    final l = context.l10n;
    final evet = await _onayla(context, l.mesajRemoveFriendConfirm(a.digerAd(_ben)), l.mesajRemoveFriend);
    if (evet && mounted) await _dene(() => _svc.sil(a.id));
  }

  Future<void> _ekle() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _KodlaEkle(uid: _ben),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _KodKarti(uid: _ben),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          onPressed: _ekle,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: Text(l.mesajAddFriend),
        ),
        StreamBuilder<List<Arkadaslik>>(
          stream: _arkadasliklar,
          builder: (context, as_) => StreamBuilder<List<Sohbet>>(
            stream: _sohbetler,
            builder: (context, ss) {
              if (as_.hasError || ss.hasError) {
                return MesajBos(icon: Icons.wifi_off_rounded, text: l.mesajLoadError);
              }
              if (!as_.hasData || !ss.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                );
              }
              return _listeler(context, as_.data!, ss.data!);
            },
          ),
        ),
      ],
    );
  }

  Widget _listeler(BuildContext context, List<Arkadaslik> hepsi, List<Sohbet> sohbetler) {
    final l = context.l10n;
    final gelen = hepsi.where((a) => a.gelenIstek(_ben)).toList();
    final giden = hepsi.where((a) => !a.kabul && a.isteyen == _ben).toList();
    final arkadaslar = {
      for (final a in hepsi)
        if (a.kabul) ArkadasBackend.sohbetId(_ben, a.digeri(_ben)): a,
    };
    final sohbetIdleri = {for (final s in sohbetler) s.id};
    // Henüz mesajlaşılmamış arkadaşlar listenin üstünde.
    final yeniler = arkadaslar.entries.where((e) => !sohbetIdleri.contains(e.key)).map((e) => e.value).toList()
      ..sort((a, b) => a.digerAd(_ben).toLowerCase().compareTo(b.digerAd(_ben).toLowerCase()));

    final satirlar = <Widget>[
      for (final a in yeniler)
        _KisiSatiri(
          ad: a.digerAd(_ben),
          alt: l.mesajStartHint,
          onTap: () => _ac(a),
          sag: _CikarMenusu(onCikar: () => _cikar(a)),
        ),
      // Arkadaşlıktan çıkarılanların eski sohbetleri de okunabilir.
      for (final s in sohbetler)
        Row(
          children: [
            Expanded(
              child: SohbetSatiri(sohbet: s, ben: _ben, onTap: () => _sohbeteGit(s.id, s.baslik(_ben, ''))),
            ),
            if (arkadaslar[s.id] case final a?) _CikarMenusu(onCikar: () => _cikar(a)),
          ],
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (gelen.isNotEmpty) ...[
          _Baslik(l.mesajIncoming),
          for (final a in gelen)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MesajKutusu(
                children: [
                  _KisiSatiri(ad: a.digerAd(_ben), alt: l.mesajFriendRequestTitle),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => _dene(() => _svc.sil(a.id)),
                            child: Text(l.mesajReject),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => _dene(() => _svc.kabulEt(a.id)),
                            child: Text(l.mesajAccept),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (giden.isNotEmpty) ...[
          _Baslik(l.mesajOutgoing),
          MesajKutusu(
            children: [
              for (final a in giden)
                _KisiSatiri(
                  ad: a.digerAd(_ben),
                  alt: l.mesajWaiting,
                  sag: TextButton(onPressed: () => _dene(() => _svc.sil(a.id)), child: Text(l.mesajCancel)),
                ),
            ],
          ),
        ],
        _Baslik(l.mesajFriends),
        if (satirlar.isEmpty)
          MesajBos(icon: Icons.people_outline_rounded, text: l.mesajNoFriends)
        else
          MesajKutusu(
            children: [
              for (var i = 0; i < satirlar.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 74),
                satirlar[i],
              ],
            ],
          ),
      ],
    );
  }
}

Future<bool> _onayla(BuildContext context, String metin, String evet) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(metin, style: const TextStyle(fontSize: 16, height: 1.4)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.mesajGiveUp)),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(evet)),
      ],
    ),
  );
  return r ?? false;
}

/// Büyük yazıyla arkadaş kodu; kopyala, paylaş, yeni kod.
class _KodKarti extends StatefulWidget {
  const _KodKarti({required this.uid});

  final String uid;

  @override
  State<_KodKarti> createState() => _KodKartiState();
}

class _KodKartiState extends State<_KodKarti> with AutomaticKeepAliveClientMixin {
  String? _kod;
  bool _calisiyor = false;
  String? _hata;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _yukle());
  }

  Future<void> _yukle({bool yeni = false}) async {
    if (_calisiyor || !mounted) return;
    final l = context.l10n;
    setState(() {
      _calisiyor = true;
      _hata = null;
    });
    final svc = ArkadasBackend.instance;
    try {
      _kod = yeni ? await svc.yeniKod(widget.uid) : await svc.kodum(widget.uid);
    } on AdEksik {
      _hata = l.mesajNameMissing;
    } catch (e) {
      debugPrint('Arkadaş kodu: $e');
      _hata = l.mesajCodeFailed;
      if (_kod != null) GlobalSnackbar.showError(l.mesajCodeFailed);
    }
    if (mounted) setState(() => _calisiyor = false);
  }

  Future<void> _yeniKod() async {
    final l = context.l10n;
    if (await _onayla(context, l.mesajNewCodeConfirm, l.mesajNewCode)) await _yukle(yeni: true);
  }

  Future<void> _kopyala(String kod) async {
    final mesaj = context.l10n.mesajCopied;
    await Clipboard.setData(ClipboardData(text: kod));
    GlobalSnackbar.showSuccess(mesaj);
  }

  Future<void> _paylas(BuildContext dugme, String kod) async {
    final kutu = dugme.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text: context.l10n.mesajShareText(kod),
        // iPad paylaşım penceresinin konumu.
        sharePositionOrigin: kutu == null ? null : kutu.localToGlobal(Offset.zero) & kutu.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = context.l10n;
    final kod = _kod;
    final dugmeStili = TextButton.styleFrom(
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 48),
      textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x22051F20), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Column(
        children: [
          Text(
            l.mesajMyCode,
            style: const TextStyle(color: AppColors.goldLight, fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (kod != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                ArkadasBackend.bicimle(kod),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                ),
              ),
            )
          else if (_hata != null) ...[
            Text(
              _hata!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.4),
            ),
            TextButton.icon(
              style: dugmeStili,
              onPressed: _yukle,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l.mesajRetry),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.all(10),
              child: CircularProgressIndicator(color: Colors.white),
            ),
          if (kod != null) ...[
            const SizedBox(height: 6),
            Text(
              l.mesajMyCodeHint,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              children: [
                TextButton.icon(
                  style: dugmeStili,
                  onPressed: () => _kopyala(kod),
                  icon: const Icon(Icons.copy_rounded, size: 20),
                  label: Text(l.mesajCopy),
                ),
                Builder(
                  builder: (dugme) => TextButton.icon(
                    style: dugmeStili,
                    onPressed: () => _paylas(dugme, kod),
                    icon: const Icon(Icons.share_rounded, size: 20),
                    label: Text(l.mesajShare),
                  ),
                ),
                TextButton.icon(
                  style: dugmeStili,
                  onPressed: _calisiyor ? null : _yeniKod,
                  icon: const Icon(Icons.autorenew_rounded, size: 20),
                  label: Text(l.mesajNewCode),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Alttan açılan sayfa: kodu yaz, kişiyi gör, istek gönder.
class _KodlaEkle extends StatefulWidget {
  const _KodlaEkle({required this.uid});

  final String uid;

  @override
  State<_KodlaEkle> createState() => _KodlaEkleState();
}

class _KodlaEkleState extends State<_KodlaEkle> {
  final _yazi = TextEditingController();
  KodSahibi? _kisi;
  String? _uyari;
  bool _calisiyor = false;

  @override
  void dispose() {
    _yazi.dispose();
    super.dispose();
  }

  Future<void> _bul() async {
    final l = context.l10n;
    final kod = ArkadasBackend.sadelestir(_yazi.text);
    setState(() {
      _calisiyor = true;
      _kisi = null;
      _uyari = null;
    });
    try {
      final k = await ArkadasBackend.instance.ara(kod);
      // Arama sürerken kod değiştiyse eski sonucu gösterme.
      if (!mounted || ArkadasBackend.sadelestir(_yazi.text) != kod) return;
      if (k == null) {
        _uyari = l.mesajCodeNotFound;
      } else if (k.uid == widget.uid) {
        _uyari = l.mesajOwnCode;
      } else {
        _kisi = k;
      }
    } catch (e) {
      debugPrint('Kod aranamadı: $e');
      _uyari = l.mesajActionFailed;
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  Future<void> _gonder(KodSahibi k) async {
    final l = context.l10n;
    setState(() => _calisiyor = true);
    try {
      final sonuc = await ArkadasBackend.instance.istekGonder(widget.uid, k);
      GlobalSnackbar.showSuccess(switch (sonuc) {
        IstekSonucu.gonderildi => l.mesajRequestSent,
        IstekSonucu.kabulEdildi => l.mesajNowFriends,
        IstekSonucu.zatenArkadas => l.mesajAlreadyFriends,
        IstekSonucu.zatenGonderildi => l.mesajRequestAlready,
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('İstek gönderilemedi: $e');
      if (mounted) {
        setState(() {
          _calisiyor = false;
          _uyari = e is AdEksik ? l.mesajNameMissing : l.mesajActionFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final k = _kisi;
    final tamam = ArkadasBackend.sadelestir(_yazi.text).length == ArkadasBackend.kodUzunlugu;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.mesajAddFriend,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _yazi,
            autofocus: true,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            maxLength: 12,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 3),
            onChanged: (_) => setState(() {
              _kisi = null;
              _uyari = null;
            }),
            onSubmitted: (_) => tamam ? _bul() : null,
            decoration: InputDecoration(
              counterText: '',
              helperText: l.mesajCodeInput,
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          if (_uyari != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _uyari!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.error, fontSize: 14.5),
              ),
            ),
          if (k != null) ...[const SizedBox(height: 8), _KisiSatiri(ad: k.ad)],
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            onPressed: _calisiyor || (k == null && !tamam) ? null : () => k == null ? _bul() : _gonder(k),
            child: _calisiyor
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(k == null ? l.mesajFind : l.mesajSendRequest),
          ),
        ],
      ),
    );
  }
}

class _Baslik extends StatelessWidget {
  const _Baslik(this.metin);

  final String metin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
    child: Text(
      metin,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
    ),
  );
}

class _KisiSatiri extends StatelessWidget {
  const _KisiSatiri({required this.ad, this.alt, this.sag, this.onTap});

  final String ad;
  final String? alt;
  final Widget? sag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsetsDirectional.only(start: 14, end: 8),
    onTap: onTap,
    leading: Avatar(ad: ad),
    title: Text(
      ad,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
    ),
    subtitle: alt == null ? null : Text(alt!),
    trailing: sag,
  );
}

class _CikarMenusu extends StatelessWidget {
  const _CikarMenusu({required this.onCikar});

  final VoidCallback onCikar;

  @override
  Widget build(BuildContext context) => PopupMenuButton<void>(
    icon: const Icon(Icons.more_vert_rounded, color: AppColors.textMuted),
    itemBuilder: (_) => [
      PopupMenuItem<void>(
        onTap: onCikar,
        child: Text(context.l10n.mesajRemoveFriend, style: const TextStyle(color: AppColors.error)),
      ),
    ],
  );
}
