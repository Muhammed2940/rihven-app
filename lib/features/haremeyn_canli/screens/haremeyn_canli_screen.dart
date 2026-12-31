import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../core/config/site_config.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../cuma/data/content_repository.dart';
import '../../info_screen/widgets/info_widgets.dart';

/// Haremeyn Canlı: Mekke ve Medine'nin resmî 24 saat yayını, uygulamanın İÇİNDE oynatılır.
///
/// YouTube'un resmî IFrame oynatıcısı WebView'de açılır (YouTube politikası: resmî oynatıcı,
/// ses ayırma/arka plan oynatma yok). Kilit: oynatıcıdan YouTube'a ya da başka sayfaya geçiş
/// engellenir (ana çerçevede yalnız kendi sayfamız). Tam ekran kendi düğmemizle (yatay).
/// Gömülü görünüm: YouTube kontrolleri kapalı (`controls:0`), dokunuşlar oynatıcıya gitmez,
/// başlık/logo şeridi kutunun dışında kalır; oynat/duraklat ve ses kendi düğmelerimizle.
/// Kayıtlı video canlı değilse (`isLive == false`) kanalın o anki canlı yayınına geçilir.
///
/// Kanallar (11 Ara 2026 doğrulandı, ikisi de gömülmeye açık): KSA Qur'an TV
/// (UCos52azQNBgW63_9uDJoPDA) ve Sunnah TV (UCROKYPep-UuODNwyipe6JMw).
/// Yönetim: `content/canli` (Firestore ya da API, ContentRepository) = {mekke|medine: {enabled, videoId, channelId}}.
/// `enabled: false` yayını kapatır; `videoId` yayın değişince güncellenir. Video açılmazsa
/// kanalın o anki canlı yayını (`live_stream?channel=`) denenir.
class HaremeynCanliScreen extends StatefulWidget {
  const HaremeynCanliScreen({super.key});

  @override
  State<HaremeynCanliScreen> createState() => _HaremeynCanliScreenState();
}

class _Yayin {
  const _Yayin({required this.acik, required this.videoId, required this.kanalId});

  final bool acik;
  final String videoId;
  final String kanalId;
}

const _varsayilan = {
  'mekke': _Yayin(acik: true, videoId: 'IsJTAdC3-Jw', kanalId: 'UCos52azQNBgW63_9uDJoPDA'),
  // 26 Ara 2026: Sunnah TV'nin 24 saat canlı yayını (eski 27cln-IxOGo bitmiş 5 dk'lık kayıttı).
  'medine': _Yayin(acik: true, videoId: 'lsOqkXH9reI', kanalId: 'UCROKYPep-UuODNwyipe6JMw'),
};

class _HaremeynCanliScreenState extends State<HaremeynCanliScreen> {
  static const _sehirler = ['mekke', 'medine'];

  int _secili = 0;
  bool _tamEkran = false;
  Map<String, _Yayin> _yayinlar = Map.of(_varsayilan);

  @override
  void initState() {
    super.initState();
    _ayarlariOku();
  }

  Future<void> _ayarlariOku() async {
    try {
      final d = await ContentRepository.instance.get('canli');
      if (d == null || !mounted) return;
      setState(() {
        _yayinlar = {
          for (final s in _sehirler)
            s: () {
              final m = (d[s] as Map?)?.cast<String, dynamic>() ?? const {};
              final v = _varsayilan[s]!;
              String al(String k, String yedek) {
                final x = (m[k] as String?)?.trim();
                return (x == null || x.isEmpty) ? yedek : x;
              }

              return _Yayin(
                acik: m['enabled'] != false,
                videoId: al('videoId', v.videoId),
                kanalId: al('channelId', v.kanalId),
              );
            }(),
        };
      });
    } catch (_) {
      /* girişsiz kullanım / ağ yok: varsayılanlar */
    }
  }

  Future<void> _tamEkranDegistir(bool ac) async {
    setState(() => _tamEkran = ac);
    if (ac) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    } else {
      await _yonuGeriAl();
    }
  }

  static Future<void> _yonuGeriAl() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(const []);
  }

  @override
  void dispose() {
    if (_tamEkran) _yonuGeriAl();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final sehir = _sehirler[_secili];
    final yayin = _yayinlar[sehir]!;
    final oynatici = yayin.acik
        ? _Oynatici(key: ValueKey('$sehir-${yayin.videoId}'), yayin: yayin)
        : _Kapali(metin: t.canliPausedLong);

    if (_tamEkran) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _tamEkranDegistir(false);
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(child: oynatici),
              PositionedDirectional(
                top: 12,
                end: 12,
                child: _YuvarlakDugme(icon: Icons.fullscreen_exit_rounded, onTap: () => _tamEkranDegistir(false)),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.canliTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              boxShadow: kInfoCardShadow,
            ),
            child: Row(
              children: [
                for (var i = 0; i < _sehirler.length; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _secili = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          gradient: _secili == i ? AppColors.primaryGradient : null,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          i == 0 ? t.cumaMosqueMecca : t.cumaMosqueMedina,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _secili == i ? Colors.white : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ColoredBox(color: Colors.black, child: oynatici),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: yayin.acik ? AppColors.bordo : AppColors.textMuted,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, size: 8, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      yayin.acik ? t.canliBadge : t.canliPaused,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _secili == 0 ? t.cumaMosqueMecca : t.cumaMosqueMedina,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
              ),
              if (yayin.acik)
                IconButton.filledTonal(
                  tooltip: t.canliFullscreen,
                  onPressed: () => _tamEkranDegistir(true),
                  icon: const Icon(Icons.fullscreen_rounded),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// YouTube IFrame oynatıcısı (kilitli WebView).
class _Oynatici extends StatefulWidget {
  const _Oynatici({super.key, required this.yayin});

  final _Yayin yayin;

  @override
  State<_Oynatici> createState() => _OynaticiState();
}

class _OynaticiState extends State<_Oynatici> {
  static const _koken = kAlanKoken;

  late final WebViewController _c;
  bool _yukleniyor = true;
  bool _kanalaGecildi = false;
  bool _hata = false;
  bool _oynuyor = false;
  bool _sessiz = false;
  bool _kontrolGorunur = false;
  Timer? _gizleZamani;

  bool get _kontrolAcik => (_kontrolGorunur || !_oynuyor) && !_yukleniyor;

  /// Dokununca kendi kontrollerimizi kısa süre göster (YouTube'unkiler kapalı).
  void _kontrolleriGoster() {
    _gizleZamani?.cancel();
    setState(() => _kontrolGorunur = true);
    _gizleZamani = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _kontrolGorunur = false);
    });
  }

  void _oynatDuraklat() {
    _c.runJavaScript(_oynuyor ? 'duraklat()' : 'oynat()');
    setState(() => _oynuyor = !_oynuyor);
    _kontrolleriGoster();
  }

  void _sesDegistir() {
    _c.runJavaScript(_sessiz ? 'sesAc()' : 'sesKapat()');
    setState(() => _sessiz = !_sessiz);
    _kontrolleriGoster();
  }

  @override
  void dispose() {
    _gizleZamani?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel('Rihven', onMessageReceived: (m) => _mesaj(m.message))
      ..setNavigationDelegate(
        NavigationDelegate(
          // Kilit: ana çerçevede yalnız kendi sayfamız; YouTube'a / başka siteye geçiş yok.
          onNavigationRequest: (r) {
            if (!r.isMainFrame) return NavigationDecision.navigate;
            final u = r.url;
            final izinli = u.startsWith(_koken) || u == 'about:blank' || u.startsWith('data:');
            return izinli ? NavigationDecision.navigate : NavigationDecision.prevent;
          },
        ),
      );
    final p = _c.platform;
    if (p is AndroidWebViewController) p.setMediaPlaybackRequiresUserGesture(false);
    _yukle();
  }

  void _yukle() {
    final y = widget.yayin;
    final kaynak = _kanalaGecildi
        ? "videoId: 'live_stream', playerVars: Object.assign({channel: '${y.kanalId}'}, pv)"
        : "videoId: '${y.videoId}', playerVars: pv";
    _c.loadHtmlString('''
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<style>
html,body{margin:0;height:100%;background:#000;overflow:hidden}
/* Oynatıcı kutudan uzun: üstteki başlık şeridi ve alttaki logo görünür alanın dışında kalır,
   görüntü ortada tam görünür. Dokunuşlar oynatıcıya gitmez (YouTube'a geçiş/menü yok). */
#k{position:absolute;inset:0;overflow:hidden}
#p{position:absolute;left:0;top:-70px;width:100%;height:calc(100% + 140px);pointer-events:none}
</style>
</head><body><div id="k"><div id="p"></div></div>
<script>
var pl;
var pv = {autoplay:1, controls:0, playsinline:1, rel:0, modestbranding:1, fs:0, iv_load_policy:3, disablekb:1, cc_load_policy:0, origin:'$_koken', widget_referrer:'$_koken'};
function oynat(){ if(pl){ pl.playVideo(); } }
function duraklat(){ if(pl){ pl.pauseVideo(); } }
function sesAc(){ if(pl){ pl.unMute(); pl.setVolume(100); } }
function sesKapat(){ if(pl){ pl.mute(); } }
function onYouTubeIframeAPIReady(){
  pl = new YT.Player('p', {width:'100%', height:'100%', $kaynak,
    events:{
      onReady:function(e){
        var d = e.target.getVideoData ? e.target.getVideoData() : null;
        if (!$_kanalaGecildi && d && d.isLive === false) { Rihven.postMessage('notlive'); return; }
        e.target.playVideo(); Rihven.postMessage('ready');
      },
      onError:function(e){ Rihven.postMessage('error:'+e.data); },
      onStateChange:function(e){ Rihven.postMessage('state:'+e.data); }
    }});
}
</script>
<script src="https://www.youtube.com/iframe_api"></script>
</body></html>''', baseUrl: _koken);
  }

  void _mesaj(String m) {
    if (!mounted) return;
    if (m == 'ready' || m.startsWith('state:1')) {
      setState(() {
        _yukleniyor = false;
        _oynuyor = true;
      });
    } else if (m.startsWith('state:2')) {
      setState(() => _oynuyor = false);
    } else if (m.startsWith('error:') || (m == 'notlive' && !_kanalaGecildi)) {
      // Video bitmiş/değişmiş ya da canlı değil: kanalın o anki canlı yayınını dene (bir kez).
      if (!_kanalaGecildi) {
        setState(() {
          _kanalaGecildi = true;
          _yukleniyor = true;
        });
        _yukle();
      } else {
        setState(() {
          _hata = true;
          _yukleniyor = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hata) {
      return _Kapali(
        metin: context.l10n.canliError,
        yenile: () {
          setState(() {
            _hata = false;
            _kanalaGecildi = false;
            _yukleniyor = true;
          });
          _yukle();
        },
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _c),
        // Dokunuşları WebView'e bırakma: YouTube menüsü/bağlantısı hiç açılmasın.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _kontrolleriGoster,
            child: AnimatedOpacity(
              opacity: _kontrolAcik ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_kontrolAcik,
                child: ColoredBox(
                  color: Colors.black26,
                  child: Stack(
                    children: [
                      Center(
                        child: _YuvarlakDugme(
                          icon: _oynuyor ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          onTap: _oynatDuraklat,
                        ),
                      ),
                      PositionedDirectional(
                        bottom: 10,
                        start: 10,
                        child: _YuvarlakDugme(
                          icon: _sessiz ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                          onTap: _sesDegistir,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_yukleniyor)
          const ColoredBox(
            color: Colors.black,
            child: Center(child: CircularProgressIndicator(color: AppColors.gold, strokeWidth: 2.5)),
          ),
      ],
    );
  }
}

class _Kapali extends StatelessWidget {
  const _Kapali({required this.metin, this.yenile});

  final String metin;
  final VoidCallback? yenile;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.emerald900,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.live_tv_rounded, size: 40, color: AppColors.goldLight),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                metin,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
            if (yenile != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: yenile,
                style: TextButton.styleFrom(foregroundColor: AppColors.goldLight),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.l10n.homeRefresh),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _YuvarlakDugme extends StatelessWidget {
  const _YuvarlakDugme({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 26),
        ),
      ),
    );
  }
}

/// Ana sayfada öne çıkan kart: Haremeyn Canlı.
class HaremeynCanliKarti extends StatelessWidget {
  const HaremeynCanliKarti({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: kInfoCardShadow),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).pushNamed('/haremeyn-canli'),
          child: Ink(
            height: 112,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),

              image: const DecorationImage(image: AssetImage('assets/images/kabe.webp'), fit: BoxFit.cover),
            ),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  colors: [Color(0xF2051F20), Color(0x99051F20), Color(0x33051F20)],
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: AppColors.bordo, borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            t.canliBadge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          t.canliTitle,
                          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          t.canliCardSubtitle,
                          maxLines: 2,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.play_circle_fill_rounded, size: 44, color: AppColors.gold),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
