import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart' show SecretKey;
import 'package:flutter/foundation.dart';

import '../../../core/providers/locale_provider.dart';
import '../../arkadas_takibi/crypto/friend_crypto.dart';
import '../../arkadas_takibi/data/friend_vault.dart';
import '../../arkadas_takibi/engine/friend_engine.dart';
import '../../arkadas_takibi/models/arkadas_models.dart';
import '../../arkadas_takibi/protocol/friend_packet.dart';
import '../data/mesaj_backend.dart';
import '../data/mesaj_models.dart';
import 'mesh_chat_keys.dart';
import 'mesh_chat_protocol.dart';

/// İnternetsiz gönderilemedi: neden ekranda söylenir.
enum MeshChatEksik {
  /// Ağ katmanı hazır değil (oturum yok ya da anahtar kasası açılamadı).
  ag,

  /// Acente grubunun ortak anahtarı bu telefona hiç inmedi (bir kez internetle açılmalı).
  grupAnahtari,

  /// Karşı tarafın açık anahtarı bilinmiyor (ikiniz de bir kez internetle açmalısınız).
  kisiAnahtari,
}

class MeshChatYok implements Exception {
  const MeshChatYok(this.neden);
  final MeshChatEksik neden;
  @override
  String toString() => 'MeshChatYok($neden)';
}

class _Kisi {
  _Kisi(this.ad, {this.pub, this.pubAt});
  String ad;
  String? pub;
  DateTime? pubAt;
}

/// İnternetsiz gönderilmiş, sunucuya henüz çıkmamış kendi mesajımız.
class _Giden {
  _Giden({required this.sohbetId, required this.mesaj, required this.onizleme, required this.paket});
  final String sohbetId;
  final Mesaj mesaj;
  final String onizleme;

  /// Ağ paketi (base64). Uygulama yeniden açılınca aktarma deposuna yeniden konur.
  final String paket;

  Map<String, Object?> toJson() => {'s': sohbetId, 'm': mesaj.toJson(), 'o': onizleme, 'p': paket};

  static _Giden? fromJson(Object? j) {
    if (j is! Map || j['m'] is! Map) return null;
    return _Giden(
      sohbetId: '${j['s']}',
      mesaj: Mesaj.fromJson(Map<String, dynamic>.from(j['m'] as Map)),
      onizleme: '${j['o'] ?? ''}',
      paket: '${j['p'] ?? ''}',
    );
  }
}

/// Sunucuya yükleme (testte değiştirilir).
typedef MeshChatYukleyici =
    Future<void> Function({
      required String sohbetId,
      required String ben,
      required String benAd,
      required String metin,
      double? lat,
      double? lng,
      required String onizleme,
      String? id,
      DateTime? yazildi,
    });

/// İnternetsiz mesajlaşma: Arkadaş Takibi'nin ağı (Bluetooth + yerel ağ, kafilede aktarma) üzerinden.
///
/// - Grup (`ag_<acente>`): acentenin ortak anahtarından (SOS ile aynı ham anahtar, ayrı etiket)
///   türetilen anahtarla şifrelenir, gönderenin Ed25519 imzasını taşır. İmza anahtarı sunucudan
///   ([MeshChatKeys.signPubOf]) bilinmiyorsa mesaj "doğrulanmadı" görünür; internet gelince
///   doğrulanır ya da atılır.
/// - Birebir/arkadaş (`dm_…`, `ar_…`): iki kişinin X25519 kimlik anahtarlarından ikili anahtar.
///   Anahtarı yalnız iki kişi bilir; aktaran telefonlar içeriği okuyamaz.
/// - Mesaj kimliği `x` + 16 hex. İnternet gelince gönderen mesajı bu kimlikle sunucuya yazar;
///   alıcıda ağdan gelen kopya ile sunucudaki kopya aynı kimliği taşır, iki kez görünmez.
/// - İnternet kesilince ağ kendiliğinden açılır ([attach] hold/release), gelince kapanır.
class MeshChat extends ChangeNotifier {
  MeshChat({FriendVaultStorage? storage, DateTime Function()? clock, MeshChatKeys? keys, this.yukleyici})
    : _storage = storage ?? const SecureFriendVaultStorage(key: 'mesh_chat_v1'),
      _now = clock ?? DateTime.now,
      _keysOverride = keys;

  /// Uygulamadaki tek örnek (ArkadasTakibiProvider bağlar).
  static MeshChat instance = MeshChat();

  /// Sohbet anahtarı etiketi (SOS kitle anahtarıyla karışmaz).
  static const grupEtiketi = 'chat-grup';

  /// Gelen mesajlar bu kadar gün telefonda kalır (sunucuya çıkan kopya ayrıca görünür).
  static const saklamaSuresi = Duration(days: 7);
  static const _sohbetBasinaEnCok = 100;

  /// İnternet bu kadar süre yoksa ağ açılır (anlık kopmalarda Bluetooth taraması başlamasın).
  static const kesintiBekleme = Duration(seconds: 10);

  final FriendVaultStorage _storage;
  final DateTime Function() _now;
  final MeshChatKeys? _keysOverride;
  MeshChatKeys? _keys;
  MeshChatKeys get keys => _keys ??= _keysOverride ?? MeshChatKeys.create();

  MeshChatYukleyici? yukleyici;

  FriendEngine? _engine;
  VoidCallback? _nudge;
  Future<void> Function()? _hold;
  Future<void> Function()? _release;
  StreamSubscription<bool>? _connSub;
  Timer? _kesintiTimer;
  Timer? _saveTimer;

  bool _internet = true;

  /// Sunucu bağlantısı var mı (yoksa mesajlar ağdan gider).
  bool get internet => _internet;

  bool _agAcik = false;

  /// İnternet yokken ağ (Bluetooth/yerel ağ) açık tutuluyor mu.
  bool get agAcik => _agAcik;

  String _uid = '', _ad = '', _agencyId = '';
  SenderKeyMaterial? _grup;
  final Map<String, _Kisi> _kisiler = {};
  final Map<String, String> _imza = {};
  final Map<String, List<Mesaj>> _gelen = {};
  final Map<String, String> _ham = {};
  final List<_Giden> _giden = [];
  final Map<String, DateTime> _okundu = {};
  final Map<String, int> _gorulen = {};
  String? _yayinlananPub, _yayinlananImza;
  bool _loaded = false;

  final Map<int, String> _grupTag = {};
  final Map<int, Map<String, String>> _dmTags = {};
  final Map<String, PairKeyMaterial> _pair = {};

  int get _nowSec => _now().millisecondsSinceEpoch ~/ 1000;

  /// Grup anahtarı bu telefonda var mı (yoksa grup internetsiz yazılamaz).
  bool get grupHazir => _grup != null;

  /// Bu sohbet internetsiz yazılabilir mi.
  bool yazilabilir(String sohbetId) {
    if (_engine?.loaded != true || _uid.isEmpty) return false;
    if (sohbetId == 'ag_$_agencyId') return _grup != null;
    final d = _digeri(sohbetId);
    return d != null && _kisiler[d]?.pub != null;
  }

  /// Henüz sunucuya çıkmamış kendi mesajlarımızın sayısı.
  int get bekleyenSayisi => _giden.length;

  // ---------------------------------------------------------------- bağlama

  /// ArkadasTakibiProvider motoru yükledikten sonra çağırır.
  void attach({
    required FriendEngine engine,
    required VoidCallback nudge,
    required Future<void> Function() hold,
    required Future<void> Function() release,
  }) {
    _engine = engine;
    _nudge = nudge;
    _hold = hold;
    _release = release;
    engine.chatHandler = ingest;
    _dmTags.clear();
    _pair.clear();
    _yenidenKoy();
  }

  /// Sunucu bağlantı durumu (oturum değişince yeni akış verilir).
  void baglanti(Stream<bool> connected) {
    _connSub?.cancel();
    _connSub = connected.listen(_baglantiDegisti, onError: (Object _) {});
  }

  void _baglantiDegisti(bool c) {
    // Kesinti sayacı zaten kurulu ya da ağ zaten açıksa aynı "yok" haberi bir şey değiştirmez.
    if (!c && !_internet && (_kesintiTimer != null || _agAcik)) return;
    final once = _internet;
    _internet = c;
    _kesintiTimer?.cancel();
    _kesintiTimer = null;
    if (c) {
      if (_agAcik) {
        _agAcik = false;
        unawaited(_release?.call());
      }
      unawaited(cevrimici());
    } else {
      _kesintiTimer = Timer(kesintiBekleme, () {
        _kesintiTimer = null;
        if (_internet || _uid.isEmpty || _agAcik) return;
        _agAcik = true;
        unawaited(_hold?.call());
        notifyListeners();
      });
    }
    if (once != c) notifyListeners();
  }

  /// Oturum (uid boşsa çıkış). Başka hesap açılırsa önceki hesabın ağ mesajları silinir.
  Future<void> kullanici({required String uid, required String ad, required String agencyId}) async {
    await _load();
    if (_uid.isNotEmpty && uid != _uid) await _temizle();
    _uid = uid;
    _ad = ad;
    if (agencyId != _agencyId) {
      _agencyId = agencyId;
      _grup = null;
      _grupTag.clear();
    }
    if (uid.isEmpty) {
      notifyListeners();
      return;
    }
    // Acente anahtarı internetsizken de son kayıtlı haliyle gelir.
    if (_agencyId.isNotEmpty && keys.available) {
      try {
        final raw = await keys.agencyKey(_agencyId);
        if (raw != null) {
          _grup = await FriendCrypto.audienceKey(raw, grupEtiketi);
          _grupTag.clear();
        }
      } catch (e) {
        debugPrint('MESH_CHAT acente anahtarı: $e');
      }
    }
    _yenidenKoy();
    notifyListeners();
    if (_internet) unawaited(cevrimici());
  }

  /// Birebir/arkadaş sohbetlerindeki karşı taraflar (MesajService listelerden verir).
  void kisiler(Iterable<({String uid, String ad})> l) {
    var degisti = false;
    for (final k in l) {
      if (k.uid.isEmpty || k.uid == _uid) continue;
      final e = _kisiler[k.uid];
      if (e == null) {
        _kisiler[k.uid] = _Kisi(k.ad);
        degisti = true;
      } else if (k.ad.isNotEmpty && e.ad != k.ad) {
        e.ad = k.ad;
      }
    }
    if (!degisti) return;
    _kaydetSonra();
    if (_internet) unawaited(cevrimici());
  }

  // ---------------------------------------------------------------- gönderme

  /// İnternetsiz gönderir (ağa bırakır, internet gelince sunucuya yazar).
  /// [MeshChatYok]: bu sohbet için anahtar yok.
  Future<Mesaj> gonder({
    required String sohbetId,
    required String metin,
    double? lat,
    double? lng,
    required String onizleme,
  }) async {
    final engine = _engine;
    if (engine == null || !engine.loaded || _uid.isEmpty) throw const MeshChatYok(MeshChatEksik.ag);
    final ts = _nowSec;
    final period = FriendCrypto.periodOf(ts);
    final grup = sohbetId == 'ag_$_agencyId' && _agencyId.isNotEmpty;
    late final Uint8List tag;
    late final int tur;
    late final int sohbetTuru;
    late final SecretKey anahtar;
    if (grup) {
      final k = _grup;
      if (k == null) throw const MeshChatYok(MeshChatEksik.grupAnahtari);
      tag = await FriendCrypto.chatGroupTag(k, period);
      tur = FriendPacket.typeChatGroup;
      sohbetTuru = ChatPlain.turGrup;
      anahtar = k.enc;
    } else {
      final d = _digeri(sohbetId);
      final pub = d == null ? null : _kisiler[d]?.pub;
      if (d == null || pub == null) throw const MeshChatYok(MeshChatEksik.kisiAnahtari);
      final pair = await _pairOf(d, pub);
      tag = await FriendCrypto.chatDmTag(pair, unb64u(pub), period);
      tur = FriendPacket.typeChatDm;
      sohbetTuru = sohbetId.startsWith('ar_') ? ChatPlain.turArkadas : ChatPlain.turDm;
      anahtar = pair.enc;
    }
    final id8 = FriendCrypto.randomBytes(FriendPacket.chatIdBytes);
    final header = Uint8List.fromList([
      ...FriendPacket.header(tur),
      ...tag,
      ...id8,
      (ts >> 24) & 255,
      (ts >> 16) & 255,
      (ts >> 8) & 255,
      ts & 255,
      ...FriendCrypto.randomBytes(FriendPacket.nonceBytes),
    ]);
    final konum = lat != null && lng != null;
    final kesik = ChatPlain.kes(metin);
    final plain = ChatPlain(
      konum: konum,
      sohbetTuru: sohbetTuru,
      uid: _uid,
      ad: _ad,
      metin: kesik,
      lat: lat,
      lng: lng,
    ).encode();
    final p = await FriendCrypto.seal(header, plain, anahtar, signer: grup ? engine.signing : null);
    engine.relay.add(p, own: true);
    _nudge?.call();
    final zaman = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    final m = Mesaj(
      id: '${Mesaj.agOneki}${_hex(id8)}',
      gonderen: _uid,
      gonderenAd: _ad,
      tur: konum ? 'konum' : 'yazi',
      metin: kesik,
      lat: konum ? lat : null,
      lng: konum ? lng : null,
      zaman: zaman,
      yazildi: zaman,
      bekliyor: true,
      internetsiz: true,
    );
    _gorulen[m.id] = ts;
    _giden.add(_Giden(sohbetId: sohbetId, mesaj: m, onizleme: onizleme, paket: base64.encode(p)));
    _kaydetSonra(hemen: true);
    notifyListeners();
    if (_internet) unawaited(cevrimici());
    return m;
  }

  // ---------------------------------------------------------------- alma

  /// Motor sohbet paketini buraya verir (her yoldan: Bluetooth, yerel ağ).
  Future<void> ingest(Uint8List p, FixSource source) async {
    final engine = _engine;
    if (!_loaded || engine == null || !engine.loaded || _uid.isEmpty) return;
    final type = FriendPacket.typeOf(p);
    final ts = FriendPacket.timeOf(p);
    final id = '${Mesaj.agOneki}${FriendPacket.chatIdOf(p)}';
    if (_gorulen.containsKey(id)) return;
    if (ts < _nowSec - saklamaSuresi.inSeconds) return;
    final period = FriendCrypto.periodOf(ts);
    final tagHex = _hex(FriendPacket.tagOf(p));
    ChatPlain? plain;
    String sohbetId;
    var dogrulanmadi = false;
    String gonderenAd;
    if (type == FriendPacket.typeChatGroup) {
      final k = _grup;
      if (k == null || tagHex != await _grupTagOf(k, period)) return;
      final raw = await FriendCrypto.open(p, k.enc);
      plain = raw == null ? null : ChatPlain.decode(raw);
      if (plain == null || plain.sohbetTuru != ChatPlain.turGrup || plain.uid == _uid) return;
      final pub = _imza[plain.uid];
      if (pub != null) {
        if (!await FriendCrypto.verifySignature(p, unb64u(pub))) return; // başkası adına
      } else {
        dogrulanmadi = true;
      }
      sohbetId = 'ag_$_agencyId';
      gonderenAd = plain.ad;
    } else if (type == FriendPacket.typeChatDm) {
      final from = (await _dmTable(period))[tagHex];
      final pub = from == null ? null : _kisiler[from]?.pub;
      if (from == null || pub == null) return;
      final raw = await FriendCrypto.open(p, (await _pairOf(from, pub)).enc);
      plain = raw == null ? null : ChatPlain.decode(raw);
      // İkili anahtarı bilen tek kişi o; yine de uid tutmalı.
      if (plain == null || plain.uid != from || plain.sohbetTuru == ChatPlain.turGrup) return;
      sohbetId = _ikiliId(plain.sohbetTuru == ChatPlain.turArkadas ? 'ar_' : 'dm_', _uid, from);
      gonderenAd = _kisiler[from]!.ad.isNotEmpty ? _kisiler[from]!.ad : plain.ad;
    } else {
      return;
    }
    final zaman = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    final m = Mesaj(
      id: id,
      gonderen: plain.uid,
      gonderenAd: gonderenAd,
      tur: plain.konum ? 'konum' : 'yazi',
      metin: plain.metin,
      lat: plain.lat,
      lng: plain.lng,
      zaman: zaman,
      yazildi: zaman,
      internetsiz: true,
      dogrulanmadi: dogrulanmadi,
    );
    _gorulen[id] = ts;
    final l = _gelen.putIfAbsent(sohbetId, () => [])
      ..add(m)
      ..sort(_yeniUstte);
    if (l.length > _sohbetBasinaEnCok) l.removeRange(_sohbetBasinaEnCok, l.length);
    if (dogrulanmadi) _ham[id] = base64.encode(p);
    _kaydetSonra();
    notifyListeners();
    if (dogrulanmadi && _internet) unawaited(cevrimici());
  }

  // ---------------------------------------------------------------- ekran

  /// Sunucudaki mesajlara ağdan gelenleri ve gönderilmeyi bekleyenleri ekler (en yeni üstte).
  List<Mesaj> birlestir(String sohbetId, List<Mesaj> sunucu) {
    final yerel = [
      ...?_gelen[sohbetId],
      for (final g in _giden)
        if (g.sohbetId == sohbetId) g.mesaj,
    ];
    if (yerel.isEmpty) return sunucu;
    final var_ = {for (final m in sunucu) m.tekilAnahtar};
    final ek = [
      for (final m in yerel)
        if (!var_.contains(m.id)) m,
    ];
    if (ek.isEmpty) return sunucu;
    return [...sunucu, ...ek]..sort(_yeniUstte);
  }

  /// Sohbet listesinde ağdan gelen son mesaj ve yerel okundu bilgisi.
  Sohbet uygula(Sohbet s, String ben) {
    Mesaj? son;
    for (final m in [
      ...?_gelen[s.id],
      for (final g in _giden)
        if (g.sohbetId == s.id) g.mesaj,
    ]) {
      if (son == null || _zaman(m).isAfter(_zaman(son))) son = m;
    }
    var out = s;
    if (son != null && (s.guncellendi == null || _zaman(son).isAfter(s.guncellendi!))) {
      out = out.copyWith(
        sonMetin: _onizleme(son, grup: s.grup),
        sonGonderen: son.gonderen,
        guncellendi: _zaman(son),
      );
    }
    final lr = _okundu[s.id];
    final sv = out.okundu[ben];
    if (lr != null && (sv == null || lr.isAfter(sv))) out = out.copyWith(okundu: {...out.okundu, ben: lr});
    return out;
  }

  /// Sohbet açıldı/okundu (internetsizken sunucu okundu bilgisi yazılamaz).
  void okunduYap(String sohbetId) {
    _okundu[sohbetId] = _now();
    _kaydetSonra();
  }

  String _onizleme(Mesaj m, {required bool grup}) {
    final metin = m.konum ? '📍 ${l10n.mesajLocationText}' : m.metin;
    if (!grup || m.gonderen == _uid) return metin;
    final ad = m.gonderenAd.split(' ').first;
    return ad.isEmpty ? metin : '$ad: $metin';
  }

  // ---------------------------------------------------------------- çevrimiçi eşitleme

  bool _esitleniyor = false;

  /// İnternet varken: açık anahtarları yayınla/al, bekleyen mesajları sunucuya yaz,
  /// doğrulanmamış grup mesajlarını doğrula.
  Future<void> cevrimici() async {
    final engine = _engine;
    if (_esitleniyor || !_loaded || engine == null || !engine.loaded || _uid.isEmpty || !keys.available) return;
    _esitleniyor = true;
    var degisti = false;
    try {
      final myPub = b64u(engine.identity.pub);
      if (_yayinlananPub != myPub) {
        await keys.publishPub(myPub);
        _yayinlananPub = myPub;
        degisti = true;
      }
      final mySign = b64u(engine.signing.pub);
      if (_yayinlananImza != mySign) {
        await keys.publishSignPub(mySign);
        _yayinlananImza = mySign;
        degisti = true;
      }
      if (_agencyId.isNotEmpty && _grup == null) {
        final raw = await keys.agencyKey(_agencyId);
        if (raw != null) {
          _grup = await FriendCrypto.audienceKey(raw, grupEtiketi);
          _grupTag.clear();
          degisti = true;
        }
      }
      final eski = _now().subtract(const Duration(days: 1));
      for (final e in _kisiler.entries.toList()) {
        final k = e.value;
        if (k.pub != null && k.pubAt != null && k.pubAt!.isAfter(eski)) continue;
        try {
          final pub = await keys.pubOf(e.key);
          if (pub != null && pub != k.pub) {
            k.pub = pub;
            _pair.remove(e.key);
            _dmTags.clear();
          }
          k.pubAt = _now();
          degisti = true;
        } catch (e) {
          debugPrint('MESH_CHAT açık anahtar: $e');
        }
      }
      degisti = await _dogrula() || degisti;
      degisti = await _yukle() || degisti;
    } catch (e) {
      debugPrint('MESH_CHAT eşitleme: $e');
    } finally {
      _esitleniyor = false;
    }
    if (degisti) {
      _kaydetSonra();
      notifyListeners();
    }
  }

  Future<bool> _dogrula() async {
    if (_ham.isEmpty) return false;
    var degisti = false;
    for (final e in _ham.entries.toList()) {
      final sohbet = _gelen.entries.where((x) => x.value.any((m) => m.id == e.key)).firstOrNull;
      if (sohbet == null) {
        _ham.remove(e.key);
        continue;
      }
      final m = sohbet.value.firstWhere((m) => m.id == e.key);
      var pub = _imza[m.gonderen];
      if (pub == null) {
        pub = await keys.signPubOf(m.gonderen);
        if (pub == null) continue; // henüz yayınlamamış: sonra yine denenir
        _imza[m.gonderen] = pub;
      }
      final ok = await FriendCrypto.verifySignature(base64.decode(e.value), unb64u(pub));
      final i = sohbet.value.indexOf(m);
      if (ok) {
        sohbet.value[i] = m.copyWith(dogrulanmadi: false);
      } else {
        sohbet.value.removeAt(i); // başkası adına üretilmiş
      }
      _ham.remove(e.key);
      degisti = true;
    }
    return degisti;
  }

  Future<bool> _yukle() async {
    if (_giden.isEmpty) return false;
    final up = yukleyici ?? MesajBackend.instance.gonder;
    var degisti = false;
    for (final g in _giden.toList()) {
      try {
        await up(
          sohbetId: g.sohbetId,
          ben: g.mesaj.gonderen,
          benAd: g.mesaj.gonderenAd,
          metin: g.mesaj.metin,
          lat: g.mesaj.lat,
          lng: g.mesaj.lng,
          onizleme: g.onizleme,
          id: g.mesaj.id,
          yazildi: g.mesaj.yazildi,
        ).timeout(const Duration(seconds: 20));
        _giden.remove(g);
        degisti = true;
      } catch (e) {
        debugPrint('MESH_CHAT bekleyen mesaj yüklenemedi: $e');
        break; // bağlantı yine koptu: sonra
      }
    }
    return degisti;
  }

  // ---------------------------------------------------------------- yardımcılar

  /// Uygulama yeniden açılınca bekleyen kendi paketlerimiz aktarma deposuna yeniden konur.
  void _yenidenKoy() {
    final engine = _engine;
    if (engine == null || !engine.loaded || !_loaded) return;
    for (final g in _giden) {
      try {
        engine.relay.add(base64.decode(g.paket), own: true);
      } catch (_) {}
    }
  }

  String? _digeri(String sohbetId) {
    if (_uid.isEmpty || sohbetId.length < 4) return null;
    if (!sohbetId.startsWith('dm_') && !sohbetId.startsWith('ar_')) return null;
    final r = sohbetId.substring(3);
    if (r.startsWith('${_uid}_')) return r.substring(_uid.length + 1);
    if (r.endsWith('_$_uid')) return r.substring(0, r.length - _uid.length - 1);
    return null;
  }

  static String _ikiliId(String onek, String a, String b) {
    final l = [a, b]..sort();
    return '$onek${l[0]}_${l[1]}';
  }

  Future<PairKeyMaterial> _pairOf(String uid, String pub) async =>
      _pair[uid] ??= await FriendCrypto.pairKey(_engine!.identity, unb64u(pub));

  Future<String> _grupTagOf(SenderKeyMaterial k, int period) async {
    final c = _grupTag[period];
    if (c != null) return c;
    while (_grupTag.length > 8) {
      _grupTag.remove(_grupTag.keys.first);
    }
    return _grupTag[period] = _hex(await FriendCrypto.chatGroupTag(k, period));
  }

  /// O saatin alıcı etiketleri: etiket → gönderen uid.
  Future<Map<String, String>> _dmTable(int period) async {
    final c = _dmTags[period];
    if (c != null) return c;
    final me = _engine!.identity.pub;
    final t = <String, String>{};
    for (final e in _kisiler.entries) {
      final pub = e.value.pub;
      if (pub == null) continue;
      try {
        t[_hex(await FriendCrypto.chatDmTag(await _pairOf(e.key, pub), me, period))] = e.key;
      } catch (_) {} // bozuk açık anahtar
    }
    while (_dmTags.length > 6) {
      _dmTags.remove(_dmTags.keys.first);
    }
    return _dmTags[period] = t;
  }

  static DateTime _zaman(Mesaj m) => m.gorunenZaman ?? DateTime.fromMillisecondsSinceEpoch(0);
  static int _yeniUstte(Mesaj a, Mesaj b) => _zaman(b).compareTo(_zaman(a));

  static String _hex(List<int> b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();

  // ---------------------------------------------------------------- kalıcılık

  Future<void> _load() async {
    if (_loaded) return;
    try {
      final raw = await _storage.read();
      if (raw != null && raw.isNotEmpty) _fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('MESH_CHAT okunamadı: $e');
    }
    _loaded = true;
    _temizleEski();
  }

  void _fromJson(Map<String, dynamic> j) {
    _uid = '${j['owner'] ?? ''}';
    _yayinlananPub = j['pub'] as String?;
    _yayinlananImza = j['sig'] as String?;
    final k = j['k'];
    if (k is Map) {
      for (final e in k.entries) {
        final v = e.value;
        if (v is! List || v.length < 3) continue;
        _kisiler['${e.key}'] = _Kisi(
          '${v[0] ?? ''}',
          pub: v[1] as String?,
          pubAt: v[2] == null ? null : DateTime.fromMillisecondsSinceEpoch((v[2] as num).toInt()),
        );
      }
    }
    final i = j['i'];
    if (i is Map) i.forEach((key, v) => _imza['$key'] = '$v');
    final g = j['g'];
    if (g is Map) {
      for (final e in g.entries) {
        _gelen['${e.key}'] = [
          for (final m in (e.value as List? ?? const []))
            if (m is Map) Mesaj.fromJson(Map<String, dynamic>.from(m)),
        ]..sort(_yeniUstte);
      }
    }
    final h = j['h'];
    if (h is Map) h.forEach((key, v) => _ham['$key'] = '$v');
    for (final o in (j['o'] as List? ?? const [])) {
      final x = _Giden.fromJson(o);
      if (x != null) _giden.add(x);
    }
    final r = j['r'];
    if (r is Map) r.forEach((key, v) => _okundu['$key'] = DateTime.fromMillisecondsSinceEpoch((v as num).toInt()));
    final s = j['s'];
    if (s is Map) s.forEach((key, v) => _gorulen['$key'] = (v as num).toInt());
  }

  Map<String, Object?> _toJson() => {
    'owner': _uid,
    'pub': _yayinlananPub,
    'sig': _yayinlananImza,
    'k': {
      for (final e in _kisiler.entries) e.key: [e.value.ad, e.value.pub, e.value.pubAt?.millisecondsSinceEpoch],
    },
    'i': _imza,
    'g': {
      for (final e in _gelen.entries) e.key: [for (final m in e.value) m.toJson()],
    },
    'h': _ham,
    'o': [for (final g in _giden) g.toJson()],
    'r': {for (final e in _okundu.entries) e.key: e.value.millisecondsSinceEpoch},
    's': _gorulen,
  };

  void _temizleEski() {
    final sinir = _now().subtract(saklamaSuresi);
    for (final l in _gelen.values) {
      l.removeWhere((m) => _zaman(m).isBefore(sinir));
    }
    _gelen.removeWhere((_, l) => l.isEmpty);
    _ham.removeWhere((id, _) => !_gelen.values.any((l) => l.any((m) => m.id == id)));
    final s = _nowSec - const Duration(days: 30).inSeconds;
    _gorulen.removeWhere((_, t) => t < s);
  }

  void _kaydetSonra({bool hemen = false}) {
    if (!_loaded) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(hemen ? Duration.zero : const Duration(seconds: 2), () => unawaited(flush()));
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (!_loaded) return;
    _temizleEski();
    try {
      await _storage.write(jsonEncode(_toJson()));
    } catch (e) {
      debugPrint('MESH_CHAT yazılamadı: $e');
    }
  }

  Future<void> _temizle() async {
    _kisiler.clear();
    _imza.clear();
    _gelen.clear();
    _ham.clear();
    _giden.clear();
    _okundu.clear();
    _gorulen.clear();
    _pair.clear();
    _dmTags.clear();
    _grupTag.clear();
    _grup = null;
    _yayinlananPub = _yayinlananImza = null;
    try {
      await _storage.wipe();
    } catch (_) {}
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _kesintiTimer?.cancel();
    unawaited(flush());
    if (_engine?.chatHandler == ingest) _engine?.chatHandler = null;
    super.dispose();
  }
}
