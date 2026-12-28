import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HazirlikMadde {
  const HazirlikMadde(this.id, this.metin);
  final String id;
  final String metin;
}

class HazirlikGrup {
  const HazirlikGrup(this.baslik, this.ikon, this.maddeler);
  final String baslik;

  /// evrak, saglik, bavul, manevi
  final String ikon;
  final List<HazirlikMadde> maddeler;
}

/// Hacca gitmeden önce yapılacaklar (içerik şimdilik Türkçe, ilmihal gibi).
const kHacHazirlik = <HazirlikGrup>[
  HazirlikGrup('Evrak', 'evrak', [
    HazirlikMadde('pasaport', 'Pasaport (dönüş tarihinden sonra en az 6 ay geçerli)'),
    HazirlikMadde('vize', 'Hac vizesi ve kafile kayıt belgesi'),
    HazirlikMadde('kimlik', 'Nüfus cüzdanı ve fotokopileri'),
    HazirlikMadde('kafile_kart', 'Kafile kartı ve bilekliği (her an üzerinizde)'),
    HazirlikMadde('saglik_rapor', 'Sağlık raporu ve aşı kartı'),
    HazirlikMadde('acil_numara', 'Kafile başkanı, rehber ve konsolosluk numaraları'),
  ]),
  HazirlikGrup('Sağlık', 'saglik', [
    HazirlikMadde('menenjit', 'Menenjit aşısı (zorunlu)'),
    HazirlikMadde('grip', 'Grip ve doktorun önerdiği diğer aşılar'),
    HazirlikMadde('ilac', 'Düzenli ilaçlar ve reçeteleri (yedekli)'),
    HazirlikMadde('olcum', 'Şeker / tansiyon ölçüm cihazı (gerekiyorsa)'),
    HazirlikMadde('yara_bandi', 'Yara bandı, pişik kremi, ağrı kesici'),
    HazirlikMadde('doktor', 'Gitmeden önce genel sağlık kontrolü'),
  ]),
  HazirlikGrup('Bavul', 'bavul', [
    HazirlikMadde('ihram', '2 takım ihram ve ihram kemeri (erkek)'),
    HazirlikMadde('tesettur', 'Rahat, açık renkli tesettür kıyafetleri (kadın)'),
    HazirlikMadde('terlik', 'Topuğu ve üst kemiği açık terlik / sandalet'),
    HazirlikMadde('semsiye', 'Güneş şemsiyesi ve şapka (ihram dışı)'),
    HazirlikMadde('canta', 'Mina–Arafat için küçük sırt çantası ve taş kesesi'),
    HazirlikMadde('kokusuz', 'Kokusuz sabun, şampuan, ıslak mendil'),
    HazirlikMadde('powerbank', 'Telefon şarj aleti ve powerbank'),
    HazirlikMadde('gozluk', 'Yedek gözlük, güneş gözlüğü'),
    HazirlikMadde('battaniye', 'İnce battaniye veya şişme yastık'),
  ]),
  HazirlikGrup('Manevi hazırlık', 'manevi', [
    HazirlikMadde('helallesme', 'Aile, akraba ve komşularla helalleşme'),
    HazirlikMadde('borc', 'Borçları ödeme veya yazıya geçirme'),
    HazirlikMadde('vasiyet', 'Vasiyet ve emanetleri düzenleme'),
    HazirlikMadde('ogrenme', 'Haccın aşamalarını ve dualarını öğrenme'),
    HazirlikMadde('niyet', 'Niyeti ve gönlü yalnız Allah rızası için arındırma'),
  ]),
];

/// İşaretlenen maddeler cihazda saklanır.
class HacHazirlikDeposu {
  HacHazirlikDeposu._();
  static final instance = HacHazirlikDeposu._();

  static const _anahtar = 'hac_hazirlik';

  final isaretli = ValueNotifier<Set<String>>({});
  bool _yuklendi = false;

  int get toplam => kHacHazirlik.fold(0, (t, g) => t + g.maddeler.length);

  Future<void> yukle() async {
    if (_yuklendi) return;
    _yuklendi = true;
    try {
      final p = await SharedPreferences.getInstance();
      isaretli.value = (p.getStringList(_anahtar) ?? const []).toSet();
    } catch (_) {}
  }

  Future<void> degistir(String id) async {
    final s = {...isaretli.value};
    if (!s.remove(id)) s.add(id);
    isaretli.value = s;
    await _kaydet();
  }

  Future<void> sifirla() async {
    isaretli.value = {};
    await _kaydet();
  }

  Future<void> _kaydet() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_anahtar, isaretli.value.toList());
    } catch (_) {}
  }
}
