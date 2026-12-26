import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../protocol/friend_packet.dart';

/// Konum düz metni.
class FixPlain {
  final double lat;
  final double lon;

  /// Hata payı (metre).
  final int accuracy;

  /// Paylaşım duraklatıldı: arkadaş son konumu "durdurdu" olarak görür.
  final bool paused;
  final bool moving;

  const FixPlain({required this.lat, required this.lon, this.accuracy = 0, this.paused = false, this.moving = false});

  Uint8List encode() {
    final b = Uint8List(FriendPacket.fixPlainBytes);
    final d = ByteData.sublistView(b);
    d.setInt32(0, (lat * 1e7).round());
    d.setInt32(4, (lon * 1e7).round());
    d.setUint16(8, accuracy.clamp(0, 65535));
    b[10] = (paused ? 1 : 0) | (moving ? 2 : 0);
    return b;
  }

  static FixPlain? decode(List<int> raw) {
    if (raw.length != FriendPacket.fixPlainBytes) return null;
    final d = ByteData.sublistView(Uint8List.fromList(raw));
    final lat = d.getInt32(0) / 1e7;
    final lon = d.getInt32(4) / 1e7;
    if (lat.abs() > 90 || lon.abs() > 180) return null;
    return FixPlain(lat: lat, lon: lon, accuracy: d.getUint16(8), paused: raw[10] & 1 != 0, moving: raw[10] & 2 != 0);
  }
}

/// Kimlik anahtar çifti (X25519). [seed] gizli, [pub] QR ile paylaşılır.
class IdentityKeys {
  final Uint8List seed;
  final Uint8List pub;
  const IdentityKeys(this.seed, this.pub);
}

/// İmza anahtarı (Ed25519). Kimlik tohumundan HKDF ile ayrı türetilir; açık anahtarı
/// arkadaşlara gönderen anahtarı zarfıyla gider.
class SigningKeys {
  final SimpleKeyPair pair;
  final Uint8List pub;
  const SigningKeys(this.pair, this.pub);
}

/// Bir gönderen anahtarından HKDF ile ayrılan şifreleme ve etiket anahtarları.
/// Ham anahtar hiçbir zaman doğrudan AES ya da HMAC anahtarı olarak kullanılmaz.
class SenderKeyMaterial {
  final int epoch;
  final Uint8List raw;
  final SecretKey enc;
  final SecretKey tag;
  const SenderKeyMaterial._(this.epoch, this.raw, this.enc, this.tag);
}

/// İkili (iki arkadaş arası) anahtar malzemesi.
class PairKeyMaterial {
  final SecretKey enc;
  final SecretKey tag;
  const PairKeyMaterial._(this.enc, this.tag);
}

/// Standart yapı taşları: X25519 (anahtar anlaşması), HKDF-SHA256 (türetme),
/// AES-256-GCM (doğrulanmış şifreleme), HMAC-SHA256 (döner etiket, PRF olarak).
class FriendCrypto {
  FriendCrypto._();

  static final _x25519 = X25519();
  static final _aead = AesGcm.with256bits();
  static final _hmac = Hmac.sha256();
  static final _ed25519 = Ed25519();
  static final _rnd = Random.secure();

  static const _info = 'rihven-arkadas-v1';

  /// Saatlik dönen etiket penceresi (sn). Yabancı biri aynı kişiyi saatler boyunca izleyemez.
  static const int tagPeriod = 3600;
  static int periodOf(int unixSec) => unixSec ~/ tagPeriod;

  static Uint8List randomBytes(int n) {
    final b = Uint8List(n);
    for (var i = 0; i < n; i++) {
      b[i] = _rnd.nextInt(256);
    }
    return b;
  }

  static Future<IdentityKeys> newIdentity() => identityFromSeed(randomBytes(32));

  static Future<IdentityKeys> identityFromSeed(Uint8List seed) async {
    final kp = await _x25519.newKeyPairFromSeed(seed);
    final pub = await kp.extractPublicKey();
    return IdentityKeys(seed, Uint8List.fromList(pub.bytes));
  }

  static Future<SigningKeys> signingKeys(IdentityKeys id) async {
    final seed = await (await _hkdf(id.seed, const [], 'sign-ed25519')).extractBytes();
    final kp = await _ed25519.newKeyPairFromSeed(seed);
    final pub = await kp.extractPublicKey();
    return SigningKeys(kp, Uint8List.fromList(pub.bytes));
  }

  /// İmzalanan bayt dizisi: AAD (sıçrama hariç başlık) + şifreli metin + mac.
  static Uint8List _signedPart(Uint8List packet) {
    final type = FriendPacket.typeOf(packet);
    final body = packet.sublist(FriendPacket.headerBytesFor(type), packet.length - FriendPacket.trailerBytesFor(type));
    return Uint8List.fromList([...FriendPacket.aadOf(packet), ...body]);
  }

  /// Paketin imzası [pub] ile doğru mu (imzasız türlerde false).
  static Future<bool> verifySignature(Uint8List packet, Uint8List pub) async {
    final type = FriendPacket.typeOf(packet);
    if (FriendPacket.trailerBytesFor(type) == 0 || pub.length != 32) return false;
    final sig = packet.sublist(packet.length - FriendPacket.sigBytes);
    try {
      return await _ed25519.verify(_signedPart(packet),
          signature: Signature(sig, publicKey: SimplePublicKey(pub, type: KeyPairType.ed25519)));
    } catch (_) {
      return false;
    }
  }

  /// Genel amaçlı (SOS katmanı için): başlık + düz metin → şifreli ve gerekirse imzalı paket.
  static Future<Uint8List> seal(Uint8List header, Uint8List plain, SecretKey key, {SigningKeys? signer}) =>
      _seal(header, plain, key, signer: signer);

  static Future<List<int>?> open(Uint8List packet, SecretKey key) => _open(packet, key);

  static Future<SecretKey> _hkdf(List<int> ikm, List<int> salt, String info) async {
    final k = await Hkdf(hmac: _hmac, outputLength: 32)
        // RFC 5869: tuz verilmezse hash uzunluğunda sıfır bayt.
        .deriveKey(secretKey: SecretKey(ikm), nonce: salt.isEmpty ? List.filled(32, 0) : salt, info: utf8.encode('$_info/$info'));
    return SecretKey(await k.extractBytes());
  }

  static Future<SenderKeyMaterial> senderKey(int epoch, Uint8List raw) async {
    if (raw.length != 32) throw ArgumentError('gönderen anahtarı 32 bayt olmalı');
    return SenderKeyMaterial._(
      epoch,
      raw,
      await _hkdf(raw, const [], 'sender-enc'),
      await _hkdf(raw, const [], 'sender-tag'),
    );
  }

  /// Ortak kitle anahtarı (ör. acentenin SOS anahtarı): ayrı alan etiketiyle türetilir,
  /// gönderen anahtarıyla karışmaz.
  static Future<SenderKeyMaterial> audienceKey(Uint8List raw, String label) async {
    if (raw.length != 32) throw ArgumentError('kitle anahtarı 32 bayt olmalı');
    return SenderKeyMaterial._(0, raw, await _hkdf(raw, const [], '$label-enc'), await _hkdf(raw, const [], '$label-tag'));
  }

  /// SOS kitle etiketi: arkadaş kitlesi (gönderen anahtarı) ya da acente kitlesi.
  static Future<Uint8List> sosTag(SenderKeyMaterial k, int period, {required bool agency}) =>
      _prf8(k.tag, [agency ? 5 : 4, ..._u32(period)]);

  /// X25519 + HKDF. Tuz: iki açık anahtarın sıralı birleşimi (iki taraf aynı anahtarı bulur).
  static Future<PairKeyMaterial> pairKey(IdentityKeys me, Uint8List theirPub) async {
    final kp = await _x25519.newKeyPairFromSeed(me.seed);
    final shared = await _x25519.sharedSecretKey(
      keyPair: kp,
      remotePublicKey: SimplePublicKey(theirPub, type: KeyPairType.x25519),
    );
    final s = await shared.extractBytes();
    if (s.every((v) => v == 0)) throw ArgumentError('geçersiz açık anahtar');
    final a = me.pub, b = theirPub;
    final salt = _compare(a, b) <= 0 ? [...a, ...b] : [...b, ...a];
    return PairKeyMaterial._(await _hkdf(s, salt, 'pair-enc'), await _hkdf(s, salt, 'pair-tag'));
  }

  static int _compare(List<int> a, List<int> b) {
    for (var i = 0; i < min(a.length, b.length); i++) {
      if (a[i] != b[i]) return a[i] - b[i];
    }
    return a.length - b.length;
  }

  static Future<Uint8List> _prf8(SecretKey key, List<int> data) async {
    final mac = await _hmac.calculateMac(data, secretKey: key);
    return Uint8List.fromList(mac.bytes.sublist(0, FriendPacket.tagBytes));
  }

  static List<int> _u32(int v) => [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255];

  /// Gönderenin o saatteki konum etiketi.
  static Future<Uint8List> fixTag(SenderKeyMaterial k, int period) => _prf8(k.tag, [1, ..._u32(period)]);

  /// Alıcıya yönelik ikili mesaj etiketi (yöne özel: alıcının açık anahtarı karışır).
  static Future<Uint8List> msgTag(PairKeyMaterial k, Uint8List recipientPub, int period) =>
      _prf8(k.tag, [2, ...recipientPub, ..._u32(period)]);

  /// İnternetsiz sohbet, acente grubu kitle etiketi (grup sohbet anahtarından).
  static Future<Uint8List> chatGroupTag(SenderKeyMaterial k, int period) => _prf8(k.tag, [7, ..._u32(period)]);

  /// İnternetsiz sohbet, birebir: alıcıya yönelik etiket (arkadaş takibi mesaj etiketinden ayrı alan).
  static Future<Uint8List> chatDmTag(PairKeyMaterial k, Uint8List recipientPub, int period) =>
      _prf8(k.tag, [8, ...recipientPub, ..._u32(period)]);

  /// Arkadaşlık isteği etiketi: QR'daki açık anahtarı bilen herkes hesaplayabilir
  /// (QR zaten yalnız yüz yüze gösterilir); içerik yine ikili anahtarla şifrelidir.
  static Future<Uint8List> reqTag(Uint8List recipientPub, int period) async {
    final h = await Sha256().hash([3, ...utf8.encode(_info), ...recipientPub, ..._u32(period)]);
    return Uint8List.fromList(h.bytes.sublist(0, FriendPacket.tagBytes));
  }

  static Future<Uint8List> _seal(Uint8List header, Uint8List plain, SecretKey key, {SigningKeys? signer}) async {
    final aad = FriendPacket.aadOf(header);
    final nonce = header.sublist(header.length - FriendPacket.nonceBytes);
    final box = await _aead.encrypt(plain, secretKey: key, nonce: nonce, aad: aad);
    final type = FriendPacket.typeOf(header);
    final needSig = FriendPacket.trailerBytesFor(type) > 0;
    if (needSig && signer == null) throw ArgumentError('bu paket türü imza ister');
    final unsigned = Uint8List.fromList([
      ...header,
      ...box.cipherText,
      ...box.mac.bytes,
      if (needSig) ...List.filled(FriendPacket.sigBytes, 0),
    ]);
    if (!needSig) return unsigned;
    final sig = await _ed25519.sign(_signedPart(unsigned), keyPair: signer!.pair);
    unsigned.setRange(unsigned.length - FriendPacket.sigBytes, unsigned.length, sig.bytes);
    return unsigned;
  }

  static Future<List<int>?> _open(Uint8List packet, SecretKey key) async {
    final type = FriendPacket.typeOf(packet);
    final h = FriendPacket.headerBytesFor(type);
    final end = packet.length - FriendPacket.trailerBytesFor(type);
    if (h < 0 || end < h + FriendPacket.macBytes) return null;
    final nonce = packet.sublist(h - FriendPacket.nonceBytes, h);
    final ct = packet.sublist(h, end - FriendPacket.macBytes);
    final mac = packet.sublist(end - FriendPacket.macBytes, end);
    try {
      return await _aead.decrypt(SecretBox(ct, nonce: nonce, mac: Mac(mac)),
          secretKey: key, aad: FriendPacket.aadOf(packet));
    } on SecretBoxAuthenticationError {
      return null;
    } catch (_) {
      return null;
    }
  }

  // ---- Konum ----

  static Future<Uint8List> sealFix(SenderKeyMaterial k,
      {required int ts, required int seq, required FixPlain fix, required SigningKeys signer}) async {
    final h = BytesBuilder(copy: false)
      ..add(FriendPacket.header(FriendPacket.typeFix))
      ..add(await fixTag(k, periodOf(ts)))
      ..add([(k.epoch >> 8) & 255, k.epoch & 255])
      ..add(_u32(ts))
      ..add([(seq >> 8) & 255, seq & 255])
      ..add(randomBytes(FriendPacket.nonceBytes));
    return _seal(h.toBytes(), fix.encode(), k.enc, signer: signer);
  }

  static int fixEpochOf(Uint8List p) => ByteData.sublistView(p).getUint16(FriendPacket.commonHeader + FriendPacket.tagBytes);
  static int fixSeqOf(Uint8List p) => ByteData.sublistView(p).getUint16(FriendPacket.commonHeader + FriendPacket.tagBytes + 6);

  static Future<FixPlain?> openFix(Uint8List p, SenderKeyMaterial k) async {
    if (FriendPacket.typeOf(p) != FriendPacket.typeFix || p.length != FriendPacket.fixBytes) return null;
    if (fixEpochOf(p) != k.epoch) return null;
    final plain = await _open(p, k.enc);
    return plain == null ? null : FixPlain.decode(plain);
  }

  // ---- İkili mesaj ----

  static Future<Uint8List> sealMsg(PairKeyMaterial k, Uint8List recipientPub, {required int ts, required Uint8List plain}) async {
    final h = BytesBuilder(copy: false)
      ..add(FriendPacket.header(FriendPacket.typeMsg))
      ..add(await msgTag(k, recipientPub, periodOf(ts)))
      ..add(_u32(ts))
      ..add(randomBytes(FriendPacket.nonceBytes));
    return _seal(h.toBytes(), plain, k.enc);
  }

  static Future<Uint8List?> openMsg(Uint8List p, PairKeyMaterial k) async {
    if (FriendPacket.typeOf(p) != FriendPacket.typeMsg) return null;
    final r = await _open(p, k.enc);
    return r == null ? null : Uint8List.fromList(r);
  }

  // ---- Arkadaşlık isteği ----

  static Future<Uint8List> sealReq(IdentityKeys me, Uint8List recipientPub, {required int ts, required Uint8List plain}) async {
    final k = await pairKey(me, recipientPub);
    final h = BytesBuilder(copy: false)
      ..add(FriendPacket.header(FriendPacket.typeReq))
      ..add(await reqTag(recipientPub, periodOf(ts)))
      ..add(me.pub)
      ..add(_u32(ts))
      ..add(randomBytes(FriendPacket.nonceBytes));
    return _seal(h.toBytes(), plain, k.enc);
  }

  static Uint8List reqSenderPub(Uint8List p) => Uint8List.fromList(
      p.sublist(FriendPacket.commonHeader + FriendPacket.tagBytes, FriendPacket.commonHeader + FriendPacket.tagBytes + FriendPacket.pubBytes));

  static Future<({Uint8List senderPub, Uint8List plain})?> openReq(Uint8List p, IdentityKeys me) async {
    if (FriendPacket.typeOf(p) != FriendPacket.typeReq || p.length < FriendPacket.reqHeaderBytes + FriendPacket.macBytes) return null;
    final senderPub = reqSenderPub(p);
    try {
      final k = await pairKey(me, senderPub);
      final r = await _open(p, k.enc);
      return r == null ? null : (senderPub: senderPub, plain: Uint8List.fromList(r));
    } catch (_) {
      return null;
    }
  }
}
