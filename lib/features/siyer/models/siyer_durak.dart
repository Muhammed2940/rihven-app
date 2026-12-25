import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

/// Siyer Atlası'nın bir dönemi (yol haritasında bölüm başlığı).
class SiyerDonem {
  const SiyerDonem({required this.id, required this.baslik, required this.alt, required this.renk});

  final String id;
  final String baslik;
  final String alt;

  /// Tema anahtarı: fecr, gece, col, vaha.
  final String renk;

  factory SiyerDonem.fromJson(Map<String, dynamic> j) => SiyerDonem(
    id: j['id'] as String,
    baslik: j['baslik'] as String,
    alt: j['alt'] as String,
    renk: j['renk'] as String,
  );
}

/// Durakla ilgili ayet (Arapça + Diyanet meali).
class SiyerAyet {
  const SiyerAyet({required this.anahtar, required this.ar, required this.meal, required this.kesit});

  /// "9:40", "96:1-5".
  final String anahtar;
  final String ar;
  final String meal;

  /// Ayetin yalnız bir bölümü alındıysa true ("… " ile gösterilir).
  final bool kesit;

  int get sure => int.parse(anahtar.split(':').first);
  String get ayetNo => anahtar.split(':').last.replaceAll('-', '–');
}

/// Yol haritasındaki bir durak (olay).
class SiyerDurak {
  const SiyerDurak({
    required this.id,
    required this.donem,
    required this.miladi,
    required this.hicri,
    required this.yas,
    required this.baslik,
    required this.yer,
    required this.gorsel,
    required this.ikon,
    required this.anlatim,
    required this.ibret,
    required this.ayet,
    this.dil = 'tr',
  });

  final String id;

  /// İçerik dili: tr, en, ar.
  final String dil;
  final String donem;
  final String miladi;
  final String hicri;
  final String yas;
  final String baslik;
  final String yer;

  /// `gezi_gorselleri` kimliği; boşsa dönem temalı çizim kullanılır.
  final String gorsel;
  final String ikon;
  final List<String> anlatim;
  final String ibret;
  final SiyerAyet? ayet;

  /// Sesli anlatım dosyası (ElevenLabs ile üretilir: tool/siyer_ses_uret.js).
  /// Türkçe: `assets/siyer/ses/<id>.mp3`, diğer diller: `assets/siyer/ses/<dil>/<id>.mp3`
  String get sesAsset => dil == 'tr' ? 'assets/siyer/ses/$id.mp3' : 'assets/siyer/ses/$dil/$id.mp3';

  /// Seslendirilecek tam metin: başlık, anlatım ve ibret.
  String get sesMetni => [baslik, ...anlatim, ibret].join('\n\n');
}

/// `assets/siyer/siyer_<dil>.json` + `siyer_ayetler.json` yükleyicisi (her dil bir kez okunur).
class SiyerVeri {
  SiyerVeri._(this.donemler, this.duraklar, this.dil);

  final List<SiyerDonem> donemler;
  final List<SiyerDurak> duraklar;
  final String dil;

  static const diller = ['tr', 'en', 'ar'];
  static final _onbellek = <String, SiyerVeri>{};

  static Future<SiyerVeri> yukle([String dil = 'tr']) async {
    if (!diller.contains(dil)) dil = 'tr';
    final hazir = _onbellek[dil];
    if (hazir != null) return hazir;
    final ana = jsonDecode(await rootBundle.loadString('assets/siyer/siyer_$dil.json')) as Map<String, dynamic>;
    final ayetler = jsonDecode(await rootBundle.loadString('assets/siyer/siyer_ayetler.json')) as Map<String, dynamic>;
    return _onbellek[dil] = coz(ana, ayetler, dil: dil);
  }

  /// Ayet meali: tr Diyanet, en Saheeh International; ar'da meal yok (ayetin kendisi).
  @visibleForTesting
  static SiyerVeri coz(Map<String, dynamic> ana, Map<String, dynamic> ayetler, {String dil = 'tr'}) {
    final donemler = [for (final d in ana['donemler'] as List) SiyerDonem.fromJson(d as Map<String, dynamic>)];
    final duraklar = <SiyerDurak>[];
    for (final raw in ana['duraklar'] as List) {
      final d = raw as Map<String, dynamic>;
      final key = (d['ayet'] as String?) ?? '';
      final a = ayetler[key] as Map<String, dynamic>?;
      duraklar.add(
        SiyerDurak(
          id: d['id'] as String,
          donem: d['donem'] as String,
          miladi: d['miladi'] as String,
          hicri: (d['hicri'] as String?) ?? '',
          yas: (d['yas'] as String?) ?? '',
          baslik: d['baslik'] as String,
          yer: d['yer'] as String,
          gorsel: (d['gorsel'] as String?) ?? '',
          ikon: d['ikon'] as String,
          anlatim: [for (final p in d['anlatim'] as List) p as String],
          ibret: d['ibret'] as String,
          ayet: (key.isEmpty || a == null)
              ? null
              : SiyerAyet(
                  anahtar: key,
                  ar: a['ar'] as String,
                  meal: dil == 'ar' ? '' : ((a[dil] ?? a['tr']) as String),
                  kesit: a['kesit'] == true,
                ),
          dil: dil,
        ),
      );
    }
    return SiyerVeri._(donemler, duraklar, dil);
  }

  List<SiyerDurak> donemDuraklari(String donemId) => duraklar.where((d) => d.donem == donemId).toList();
}

/// Siyer Atlası içerik dili (uygulama dilinden bağımsız seçilebilir; `siyer_dil`).
class SiyerDil {
  SiyerDil._();
  static final SiyerDil instance = SiyerDil._();

  static const _k = 'siyer_dil';
  final dil = ValueNotifier<String?>(null);

  /// Kayıtlı seçim yoksa uygulama dili (desteklenmiyorsa Türkçe).
  Future<String> yukle(String uygulamaDili) async {
    if (dil.value != null) return dil.value!;
    final p = await SharedPreferences.getInstance();
    final k = p.getString(_k);
    final d = SiyerVeri.diller.contains(k) ? k! : (SiyerVeri.diller.contains(uygulamaDili) ? uygulamaDili : 'tr');
    dil.value = d;
    return d;
  }

  Future<void> sec(String d) async {
    dil.value = d;
    final p = await SharedPreferences.getInstance();
    await p.setString(_k, d);
  }
}

/// Tamamlanan duraklar (SharedPreferences `siyer_tamamlanan`).
class SiyerIlerleme {
  SiyerIlerleme._();
  static final SiyerIlerleme instance = SiyerIlerleme._();

  static const _k = 'siyer_tamamlanan';
  final tamamlanan = ValueNotifier<Set<String>>(const {});
  bool _yuklendi = false;

  Future<void> yukle() async {
    if (_yuklendi) return;
    _yuklendi = true;
    final p = await SharedPreferences.getInstance();
    tamamlanan.value = (p.getStringList(_k) ?? const []).toSet();
  }

  Future<void> tamamla(String id) async {
    if (tamamlanan.value.contains(id)) return;
    tamamlanan.value = {...tamamlanan.value, id};
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_k, tamamlanan.value.toList());
  }

  Future<void> sifirla() async {
    tamamlanan.value = const {};
    final p = await SharedPreferences.getInstance();
    await p.remove(_k);
  }
}
