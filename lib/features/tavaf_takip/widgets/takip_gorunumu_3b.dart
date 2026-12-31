import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/takip_konumlari.dart';
import '../data/takip_metinleri.dart';
import '../services/takip_mantigi.dart';
import '../services/tavaf_takip_kontrolcu.dart';
import 'sahne_3b.dart';
import 'say_sahnesi.dart';
import 'tavaf_sahnesi.dart';

enum KameraAcisi {
  kusbakisi(Icons.grid_view_rounded),
  izometrik(Icons.view_in_ar_rounded),
  takip(Icons.navigation_rounded),
  yandan(Icons.panorama_horizontal_rounded);

  const KameraAcisi(this.ikon);
  final IconData ikon;

  String get ad => switch (this) {
        KameraAcisi.kusbakisi => TakipMetin.kusbakisi,
        KameraAcisi.izometrik => TakipMetin.izometrik,
        KameraAcisi.takip => TakipMetin.takip,
        KameraAcisi.yandan => TakipMetin.yandan,
      };
}

/// 3B tavaf / sa'y görünümü: kamera açıları (animasyonlu geçiş), parmakla
/// döndürme ve iki parmakla yakınlaştırma. Çift dokunuş açıyı sıfırlar.
class TakipGorunumu3B extends StatefulWidget {
  const TakipGorunumu3B({super.key, required this.kontrolcu, this.katmanlar = const []});

  final TavafTakipKontrolcu kontrolcu;

  /// Görünümün üstüne bindirilecek katmanlar (durum, hız seçici vb.).
  final List<Widget> katmanlar;

  @override
  State<TakipGorunumu3B> createState() => _TakipGorunumu3BState();
}

class _TakipGorunumu3BState extends State<TakipGorunumu3B> with TickerProviderStateMixin {
  late final Sahne3B _tavafSahne = tavafSahnesiOlustur();
  late final Sahne3B _saySahne = saySahnesiOlustur();
  final _hg = HaremGeometrisi.varsayilan;
  final _tg = TavafGeometri.varsayilan;
  final _sg = SayGeometri.varsayilan;

  late final AnimationController _gecis =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 750), value: 1);
  late final AnimationController _nabiz =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  KameraAcisi _aci = KameraAcisi.izometrik;
  Kamera3B? _baslangic;
  TakipTuru? _sonTur;

  // Parmak ofsetleri
  double _dAz = 0, _dEgim = 0, _zoom = 1;
  double _bZoom = 1;

  @override
  void dispose() {
    _gecis.dispose();
    _nabiz.dispose();
    super.dispose();
  }

  TavafTakipKontrolcu get _k => widget.kontrolcu;

  /// Elle modda konum yok: sayıdan temsili bir nokta gösterilir.
  Vec2 _gosterilenKonum() {
    final k = _k.konum;
    if (k != null) return k;
    if (_k.tur == TakipTuru.tavaf) {
      return _k.bitti ? _hg.makam + (_hg.makam - _hg.merkez).birim * 3.5 : _tg.noktaPhi(-4, 20);
    }
    final n = _k.mevcut;
    return n.isOdd ? _sg.nokta(_sg.uzunluk - 4) : _sg.nokta(4);
  }

  /// Hareket yönü (pusula derecesi).
  double _yon(Vec2 p) {
    if (_k.tur == TakipTuru.tavaf) return pusulaYonu(matAci(p - _hg.merkez) + 90);
    final eksen = pusulaYonu(matAci(_sg.eksen));
    return _k.mevcut.isEven ? eksen : eksen + 180;
  }

  Kamera3B _temelKamera() {
    final p = _gosterilenKonum();
    if (_k.tur == TakipTuru.tavaf) {
      final c = _hg.merkez;
      final hacerYon = pusulaYonu(matAci(_hg.hacer - c));
      return switch (_aci) {
        KameraAcisi.kusbakisi => Kamera3B(hedef: v3(c), azimut: 180, egim: 89, mesafe: 82),
        KameraAcisi.izometrik => Kamera3B(hedef: v3(c, 3), azimut: hacerYon - 30, egim: 34, mesafe: 74),
        KameraAcisi.takip => Kamera3B(hedef: v3(p, 1.5), azimut: _yon(p) + 180, egim: 24, mesafe: 24),
        KameraAcisi.yandan => Kamera3B(hedef: v3(c, 5), azimut: hacerYon, egim: 5, mesafe: 64),
      };
    }
    final L = _sg.uzunluk;
    final eksen = pusulaYonu(matAci(_sg.eksen));
    // Kullanıcının koridordaki yeri (yandan görünüm onu izler).
    final tKul = _sg.izdusum(p).$1.clamp(0.0, L);
    return switch (_aci) {
      KameraAcisi.kusbakisi =>
        Kamera3B(hedef: v3(_sg.nokta(L / 2 - 60)), azimut: eksen + 180, egim: 89, mesafe: 600),
      KameraAcisi.izometrik =>
        Kamera3B(hedef: v3(_sg.nokta(L * 0.42)), azimut: eksen + 215, egim: 27, mesafe: 250),
      KameraAcisi.takip => Kamera3B(hedef: v3(p, 1.5), azimut: _yon(p) + 180, egim: 18, mesafe: 34),
      KameraAcisi.yandan =>
        Kamera3B(hedef: v3(_sg.nokta(tKul), 4), azimut: eksen + 90, egim: 10, mesafe: 110),
    };
  }

  Kamera3B _kamera() {
    final t = _temelKamera();
    final hedef = t.copyWith(
      azimut: t.azimut + _dAz,
      egim: (t.egim + _dEgim).clamp(2.0, 89.5),
      mesafe: t.mesafe * _zoom,
    );
    final b = _baslangic;
    if (b == null || _gecis.value >= 1) return hedef;
    return Kamera3B.lerp(b, hedef, Curves.easeInOutCubic.transform(_gecis.value));
  }

  void _aciSec(KameraAcisi a) {
    _baslangic = _kamera();
    setState(() {
      _aci = a;
      _dAz = 0;
      _dEgim = 0;
      _zoom = 1;
    });
    _gecis.forward(from: 0);
  }

  String? _vurgu() => switch (_k.konumDuasi?.id) {
        'safa_ilk' => 'safa',
        final String id => id,
        null => null,
      };

  @override
  Widget build(BuildContext context) {
    final tur = _k.tur;
    if (_sonTur != null && _sonTur != tur) {
      _baslangic = null;
      _dAz = 0;
      _dEgim = 0;
      _zoom = 1;
    }
    _sonTur = tur;

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onDoubleTap: () => _aciSec(_aci),
            onScaleStart: (_) {
              _bZoom = _zoom;
              _baslangic = null;
            },
            onScaleUpdate: (d) {
              setState(() {
                if (d.pointerCount == 1) {
                  _dAz -= d.focalPointDelta.dx * 0.45;
                  _dEgim += d.focalPointDelta.dy * 0.3;
                  _dEgim = _dEgim.clamp(-90.0, 90.0);
                } else {
                  _zoom = (_bZoom / d.scale).clamp(0.25, 3.0);
                  _dAz -= d.focalPointDelta.dx * 0.2;
                }
              });
            },
            child: AnimatedBuilder(
              animation: Listenable.merge([_gecis, _nabiz, _k]),
              builder: (context, _) {
                final p = _gosterilenKonum();
                return CustomPaint(
                  painter: Sahne3BPainter(
                    sahne: tur == TakipTuru.tavaf ? _tavafSahne : _saySahne,
                    kamera: _kamera(),
                    iz: [for (final q in _k.iz) v3(q, 0.08)],
                    kullanici: v3(p),
                    nabiz: _nabiz.value,
                    vurgu: _vurgu(),
                    dogrulukYaricap: _k.konum != null ? _k.dogruluk : null,
                  ),
                );
              },
            ),
          ),
          ...widget.katmanlar,
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: _KameraSecici(secili: _aci, onSec: _aciSec),
          ),
        ],
      ),
    );
  }
}

class _KameraSecici extends StatelessWidget {
  const _KameraSecici({required this.secili, required this.onSec});

  final KameraAcisi secili;
  final ValueChanged<KameraAcisi> onSec;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Row(
        children: [
          for (final a in KameraAcisi.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onSec(a),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    gradient: a == secili ? AppColors.primaryGradient : null,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(a.ikon, size: 16, color: a == secili ? AppColors.goldLight : AppColors.primary),
                      const SizedBox(height: 2),
                      FittedBox(
                        child: Text(
                          a.ad,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: a == secili ? Colors.white : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Görünüm üstünde küçük hap biçimli bilgi.
class TakipHap extends StatelessWidget {
  const TakipHap({super.key, required this.metin, this.ikon, this.vurgu = false});

  final String metin;
  final IconData? ikon;
  final bool vurgu;

  @override
  Widget build(BuildContext context) {
    final fg = vurgu ? AppColors.onAccent : AppColors.primaryDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: vurgu ? AppColors.gold : Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ikon != null) ...[Icon(ikon, size: 14, color: fg), const SizedBox(width: 4)],
          Flexible(
            child: Text(metin,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
          ),
        ],
      ),
    );
  }
}
