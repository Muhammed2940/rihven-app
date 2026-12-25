import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/arkadas_takibi/crypto/friend_crypto.dart';
import 'package:umrerehberim/features/arkadas_takibi/data/friend_vault.dart';
import 'package:umrerehberim/features/arkadas_takibi/engine/friend_engine.dart';
import 'package:umrerehberim/features/arkadas_takibi/mesh/relay_store.dart';
import 'package:umrerehberim/features/arkadas_takibi/models/arkadas_models.dart';
import 'package:umrerehberim/features/arkadas_takibi/protocol/friend_packet.dart';

/// Ayarlanabilir saat.
class Clock {
  DateTime t = DateTime.utc(2026, 12, 20, 10);
  DateTime call() => t;
  void add(Duration d) => t = t.add(d);
}

Future<FriendEngine> engine(String uid, String name, Clock c, [MemoryFriendVaultStorage? s]) async {
  final e = FriendEngine(storage: s ?? MemoryFriendVaultStorage(), clock: c.call);
  await e.load();
  e.setIdentityInfo(uid: uid, name: name);
  return e;
}

/// [from] deposundaki tüm paketleri [to]'ya (Bluetooth gibi) aktarır.
Future<void> deliver(FriendEngine from, FriendEngine to, {String peer = 'p'}) async {
  for (final p in from.relay.selectFor('${peer}_${to.myId}', maxBytes: 100000)) {
    await to.ingest(p, FixSource.bluetooth, peer: from.myId);
  }
}

/// A ile B'yi QR + karşılıklı onayla (çevrimdışı) arkadaş yapar.
Future<void> befriend(FriendEngine a, FriendEngine b) async {
  final inv = a.createInvite();
  expect(await b.startRequest(a.qrFor(inv)), isNull);
  await deliver(b, a);
  expect(a.requests.containsKey(b.myId), isTrue);
  await a.acceptRequest(b.myId);
  await deliver(a, b);
  expect(b.friends[a.myId]!.status, FriendStatus.active);
}

late SigningKeys sg;

void main() {
  setUpAll(() async => sg = await FriendCrypto.signingKeys(await FriendCrypto.newIdentity()));

  group('Paket biçimi', () {
    test('konum paketi 125 bayt (imzalı), AAD sıçrama baytını içermez', () async {
      final k = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final p = await FriendCrypto.sealFix(k, signer: sg, ts: 1000000, seq: 1, fix: const FixPlain(lat: 21.4225, lon: 39.8262, accuracy: 12));
      expect(p.length, FriendPacket.fixBytes);
      expect(FriendPacket.isWellFormed(p), isTrue);
      final hopped = FriendPacket.withHop(p, 5);
      final f = await FriendCrypto.openFix(hopped, k);
      expect(f, isNotNull);
      expect(f!.lat, closeTo(21.4225, 1e-6));
      expect(f.lon, closeTo(39.8262, 1e-6));
      expect(f.accuracy, 12);
      expect(FriendPacket.idOf(p), FriendPacket.idOf(hopped), reason: 'aynı paket farklı sıçramayla aynı kimlik');
    });

    test('şifreli kısmın veya başlığın tek biti değişirse paket reddedilir (sahte paket)', () async {
      final k = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final p = await FriendCrypto.sealFix(k, signer: sg, ts: 1000000, seq: 1, fix: const FixPlain(lat: 1, lon: 2));
      final macEnd = p.length - FriendPacket.sigBytes - 1;
      for (final i in [0 + 6, 15, 19, 25, 40, macEnd]) {
        final bad = Uint8List.fromList(p)..[i] ^= 1;
        expect(await FriendCrypto.openFix(bad, k), isNull, reason: 'bayt $i');
      }
      // İmza: doğru anahtarla geçer; tek bit değişirse ya da başka anahtar olursa geçmez.
      expect(await FriendCrypto.verifySignature(p, sg.pub), isTrue);
      final badSig = Uint8List.fromList(p)..[p.length - 1] ^= 1;
      expect(await FriendCrypto.verifySignature(badSig, sg.pub), isFalse);
      final other = await FriendCrypto.signingKeys(await FriendCrypto.newIdentity());
      expect(await FriendCrypto.verifySignature(p, other.pub), isFalse);
      // Sıçrama baytı imzaya girmez (aktarıcı artırabilir).
      expect(await FriendCrypto.verifySignature(FriendPacket.withHop(p, 3), sg.pub), isTrue);
    });

    test('yanlış anahtar paketi açamaz', () async {
      final k1 = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final k2 = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final p = await FriendCrypto.sealFix(k1, signer: sg, ts: 1000000, seq: 1, fix: const FixPlain(lat: 1, lon: 2));
      expect(await FriendCrypto.openFix(p, k2), isNull);
    });

    test('ikili anahtar iki tarafta aynı, üçüncü kişide farklı', () async {
      final a = await FriendCrypto.newIdentity();
      final b = await FriendCrypto.newIdentity();
      final c = await FriendCrypto.newIdentity();
      final ab = await FriendCrypto.pairKey(a, b.pub);
      final ba = await FriendCrypto.pairKey(b, a.pub);
      final m = await FriendCrypto.sealMsg(ab, b.pub, ts: 1000, plain: Uint8List.fromList([7, 7]));
      expect(await FriendCrypto.openMsg(m, ba), [7, 7]);
      final cb = await FriendCrypto.pairKey(c, b.pub);
      expect(await FriendCrypto.openMsg(m, cb), isNull);
    });

    test('etiket saatlik döner', () async {
      final k = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final t1 = await FriendCrypto.fixTag(k, 10);
      final t2 = await FriendCrypto.fixTag(k, 11);
      expect(t1, isNot(equals(t2)));
    });

    test('demet kodlama: sınır aşılınca paket kırpılır, bozuk demet reddedilir', () {
      final node = Uint8List.fromList([1, 2, 3]);
      final pk = List.generate(20, (i) => Uint8List(61)..[0] = i);
      final b = FriendBundle.encode(node, pk, maxBytes: FriendBundle.bleMaxBytes);
      expect(b.length, lessThanOrEqualTo(512));
      final d = FriendBundle.decode(b)!;
      expect(d.packets.length, (512 - 7) ~/ 62);
      expect(d.nodeId, node);
      expect(FriendBundle.decode(Uint8List.fromList(b.sublist(0, b.length - 3))), isNull);
    });

    test('QR biçimi gidiş-dönüş', () async {
      final id = await FriendCrypto.newIdentity();
      final qr = FriendQr(
          uid: 'u1', name: 'Ahmet Yılmaz', pub: id.pub, inviteId: 'abcdefgh1234', secret: 'S' * 24,
          expiresAt: DateTime.fromMillisecondsSinceEpoch(1800000000 * 1000));
      final back = FriendQr.tryParse(qr.encode())!;
      expect(back.name, 'Ahmet Yılmaz');
      expect(back.pub, id.pub);
      expect(FriendQr.tryParse('WIFI:T:WPA;S:x;P:y;;'), isNull);
      expect(FriendQr.tryParse('rihven://arkadas?v=1&k=kisa'), isNull);
    });
  });

  group('Aktarma deposu', () {
    test('tekrar eden paket bir kez saklanır, sıçrama sınırı uygulanır', () async {
      final c = Clock();
      final s = RelayStore(clock: c.call);
      final k = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final ts = c.t.millisecondsSinceEpoch ~/ 1000;
      final p = await FriendCrypto.sealFix(k, signer: sg, ts: ts, seq: 0, fix: const FixPlain(lat: 1, lon: 1));
      expect(s.add(p), isNotNull);
      expect(s.add(FriendPacket.withHop(p, 2)), isNull);
      expect(s.length, 1);
      final far = await FriendCrypto.sealFix(k, signer: sg, ts: ts + 1, seq: 0, fix: const FixPlain(lat: 1, lon: 1));
      expect(s.add(FriendPacket.withHop(far, 6)), isNull, reason: '6. sıçrama aktarılmaz');
    });

    test('aynı etiketten en çok 3 konum kalır (sahte "daha yeni" paket gerçeği silemesin)', () async {
      final c = Clock();
      final s = RelayStore(clock: c.call);
      final k = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final ts = c.t.millisecondsSinceEpoch ~/ 1000;
      final real = await FriendCrypto.sealFix(k, signer: sg, ts: ts, seq: 0, fix: const FixPlain(lat: 1, lon: 1));
      s.add(real);
      // Aynı etiketli, geleceğe tarihli iki sahte paket: gerçek paket yine aktarılır.
      final fake1 = Uint8List.fromList(real)..[60] ^= 1;
      final fake2 = Uint8List.fromList(real)..[61] ^= 1;
      final d = ByteData.sublistView(fake1);
      d.setUint32(FriendPacket.commonHeader + FriendPacket.tagBytes + 2, ts + 100);
      ByteData.sublistView(fake2).setUint32(FriendPacket.commonHeader + FriendPacket.tagBytes + 2, ts + 110);
      s.add(fake1);
      s.add(fake2);
      expect(s.length, 3);
      expect(s.contains(FriendPacket.idOf(real)), isTrue);
      // Dördüncü ve daha yeni: en eski (gerçek) düşer; sınır korunur.
      s.add(await FriendCrypto.sealFix(k, signer: sg, ts: ts + 10, seq: 0, fix: const FixPlain(lat: 1, lon: 2)));
      expect(s.length, 3);
    });

    test('süresi dolan ve gelecekten gelen paket alınmaz; aynı eşe iki kez gönderilmez', () async {
      final c = Clock();
      final s = RelayStore(clock: c.call);
      final k = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final ts = c.t.millisecondsSinceEpoch ~/ 1000;
      expect(s.add(await FriendCrypto.sealFix(k, signer: sg, ts: ts - 3600, seq: 0, fix: const FixPlain(lat: 1, lon: 1))), isNull);
      expect(s.add(await FriendCrypto.sealFix(k, signer: sg, ts: ts + 700, seq: 0, fix: const FixPlain(lat: 1, lon: 1))), isNull);
      s.add(await FriendCrypto.sealFix(k, signer: sg, ts: ts, seq: 0, fix: const FixPlain(lat: 1, lon: 1)));
      expect(s.selectFor('x', maxBytes: 512).length, 1);
      expect(s.selectFor('x', maxBytes: 512), isEmpty);
      expect(s.hasNewFor('x'), isFalse);
      expect(s.selectFor('y', maxBytes: 512).length, 1);
      c.add(const Duration(minutes: 31));
      expect(s.selectFor('z', maxBytes: 512), isEmpty);
    });

    test('kapasite dolunca kendi paketimiz korunur', () async {
      final c = Clock();
      final s = RelayStore(capacity: 3, clock: c.call);
      final ts = c.t.millisecondsSinceEpoch ~/ 1000;
      final mine = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      s.add(await FriendCrypto.sealFix(mine, signer: sg, ts: ts - 100, seq: 0, fix: const FixPlain(lat: 1, lon: 1)), own: true);
      for (var i = 0; i < 5; i++) {
        final k = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
        s.add(await FriendCrypto.sealFix(k, signer: sg, ts: ts - i, seq: 0, fix: const FixPlain(lat: 1, lon: 1)));
      }
      expect(s.length, 3);
      final first = s.selectFor('x', maxBytes: 512).first;
      expect(await FriendCrypto.openFix(first, mine), isNotNull);
    });
  });

  group('Tekrar koruması', () {
    test('aynı ya da eski (zaman, sıra) reddedilir', () {
      final c = Clock();
      final g = ReplayGuard(clock: c.call);
      final ts = c.t.millisecondsSinceEpoch ~/ 1000;
      expect(g.acceptFix('a', 1, ts, 0), isTrue);
      expect(g.acceptFix('a', 1, ts, 0), isFalse);
      expect(g.acceptFix('a', 1, ts, 1), isTrue);
      expect(g.acceptFix('a', 1, ts - 5, 9), isFalse);
      expect(g.acceptFix('a', 1, ts + 3600, 0), isFalse, reason: 'gelecekten');
      expect(g.acceptOnce('m1', ts), isTrue);
      expect(g.acceptOnce('m1', ts), isFalse);
    });
  });

  group('Motor (çevrimdışı uçtan uca)', () {
    test('QR + karşılıklı onay, konum paylaşımı, tekrar ve sahte paket reddi', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      await befriend(a, b);
      expect(a.friends[b.myId]!.name, 'Banu');
      expect(b.friends[a.myId]!.name, 'Ali');

      final p = await a.makeOwnFix(const FixPlain(lat: 21.42, lon: 39.82, accuracy: 8));
      await b.ingest(p, FixSource.bluetooth);
      final fix = b.friends[a.myId]!.lastFix!;
      expect(fix.lat, closeTo(21.42, 1e-6));
      expect(fix.source, FixSource.bluetooth);
      expect(fix.freshness(c.t), Freshness.live);

      // B'den A'ya da gider (karşılıklı).
      await a.ingest(await b.makeOwnFix(const FixPlain(lat: 21.43, lon: 39.83)), FixSource.yerelAg);
      expect(a.friends[b.myId]!.lastFix!.source, FixSource.yerelAg);

      // Eski paket tekrar gönderilirse yeni konumun yerine geçemez.
      c.add(const Duration(seconds: 30));
      await b.ingest(await a.makeOwnFix(const FixPlain(lat: 21.50, lon: 39.90)), FixSource.internet);
      await b.ingest(p, FixSource.bluetooth);
      expect(b.friends[a.myId]!.lastFix!.lat, closeTo(21.50, 1e-6));

      // Tazelik: 3 dk sonra canlı değil, 20 dk sonra eski.
      c.add(const Duration(minutes: 3));
      expect(b.friends[a.myId]!.lastFix!.freshness(c.t), Freshness.recent);
      c.add(const Duration(minutes: 20));
      expect(b.friends[a.myId]!.lastFix!.freshness(c.t), Freshness.stale);

      // Sahte: başkasının anahtarıyla aynı kişiymiş gibi üretilen paket.
      final mallory = await engine('um', 'M', c);
      await b.ingest(await mallory.makeOwnFix(const FixPlain(lat: 0, lon: 0)), FixSource.bluetooth);
      expect(b.friends[a.myId]!.lastFix!.lat, closeTo(21.50, 1e-6));
    });

    test('kafile aktarma: A → C → B (C arkadaş değil, okuyamaz ama iletir)', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      final relayer = await engine('uc', 'Cem', c);
      await befriend(a, b);
      await a.makeOwnFix(const FixPlain(lat: 21.1, lon: 39.1));
      await deliver(a, relayer);
      expect(relayer.friends, isEmpty);
      await deliver(relayer, b, peer: 'r');
      final fix = b.friends[a.myId]!.lastFix!;
      expect(fix.lat, closeTo(21.1, 1e-6));
      expect(fix.hops, 1);
    });

    test('davet tek kullanımlık ve süreli', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      final d = await engine('ud', 'Deniz', c);
      final inv = a.createInvite();
      final qr = a.qrFor(inv);
      await b.startRequest(qr);
      await deliver(b, a);
      await d.startRequest(qr); // aynı QR ikinci kez
      await deliver(d, a);
      expect(a.requests.keys, [b.myId]);

      final inv2 = a.createInvite();
      c.add(const Duration(minutes: 11));
      final e = await engine('ue', 'Ece', c);
      expect(await e.startRequest(a.qrFor(inv2)), 'expired');
    });

    test('süresi geçmiş davetle üretilmiş istek de reddedilir', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      final qr = a.qrFor(a.createInvite());
      c.add(const Duration(minutes: 26)); // 10 dk geçerlilik + 15 dk aktarma toleransı aşıldı
      // B'nin saati geride (QR'ı geçerli sanıyor) olsa bile A paketi reddeder.
      final bLate = FriendQr(uid: qr.uid, name: qr.name, pub: qr.pub, inviteId: qr.inviteId, secret: qr.secret,
          expiresAt: c.t.add(const Duration(minutes: 5)));
      await b.startRequest(bLate);
      await deliver(b, a);
      expect(a.requests, isEmpty);
    });

    test('yanlış sırla istek reddedilir', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      final qr = a.qrFor(a.createInvite());
      final forged = FriendQr(uid: qr.uid, name: qr.name, pub: qr.pub, inviteId: qr.inviteId, secret: 'X' * 24, expiresAt: qr.expiresAt);
      await b.startRequest(forged);
      await deliver(b, a);
      expect(a.requests, isEmpty);
    });

    test('onaysız paylaşım yok: istek bekleyen kişinin konumu görünmez', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      await b.startRequest(a.qrFor(a.createInvite()));
      await deliver(b, a);
      // A onaylamadan B'nin konumu A'da görünmez; A'nın konumu B'de görünmez.
      await a.ingest(await b.makeOwnFix(const FixPlain(lat: 1, lon: 1)), FixSource.bluetooth);
      expect(a.friends[b.myId], isNull);
      await b.ingest(await a.makeOwnFix(const FixPlain(lat: 2, lon: 2)), FixSource.bluetooth);
      expect(b.friends[a.myId]!.lastFix, isNull);
      await a.rejectRequest(b.myId);
      expect(a.requests, isEmpty);
    });

    test('arkadaş çıkarılınca anahtar yenilenir: çıkarılan yeni konumu çözemez, kalan çözer', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      final x = await engine('ux', 'Eski', c);
      await befriend(a, b);
      await befriend(a, x);
      final oldEpoch = a.myEpoch;
      await a.removeFriend(x.myId);
      expect(a.myEpoch, oldEpoch + 1);
      expect(a.friends.containsKey(x.myId), isFalse);
      await deliver(a, b); // yeni anahtar zarfı
      await deliver(a, x); // çıkarılma bildirimi
      expect(x.friends.containsKey(a.myId), isFalse);

      c.add(const Duration(seconds: 5));
      final p = await a.makeOwnFix(const FixPlain(lat: 21.7, lon: 39.7));
      await b.ingest(p, FixSource.bluetooth);
      expect(b.friends[a.myId]!.lastFix!.lat, closeTo(21.7, 1e-6));
      // x arkadaşlığı geri kurmaya çalışsa bile eski anahtar yeni dönemi açamaz.
      final xa = await FriendCrypto.senderKey(oldEpoch, Uint8List(32));
      expect(await FriendCrypto.openFix(p, xa), isNull);
    });

    test('buluşma noktası arkadaşa ulaşır ve kaldırılabilir', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      await befriend(a, b);
      await a.setMeeting(
          MeetingPoint(lat: 21.4225, lon: 39.8262, label: 'Kral Fahd kapısı', until: c.t.add(const Duration(hours: 2))),
          [b.myId]);
      await deliver(a, b, peer: 'm1');
      expect(b.meetings[a.myId]!.label, 'Kral Fahd kapısı');
      await a.setMeeting(null, [b.myId]);
      await deliver(a, b, peer: 'm2');
      expect(b.meetings.containsKey(a.myId), isFalse);
    });

    test('kasa kalıcılığı: yeniden açılınca kimlik ve arkadaşlar korunur', () async {
      final c = Clock();
      final sa = MemoryFriendVaultStorage();
      final a = await engine('ua', 'Ali', c, sa);
      final b = await engine('ub', 'Banu', c);
      await befriend(a, b);
      await a.flush();
      final a2 = await engine('ua', 'Ali', c, sa);
      expect(a2.myId, a.myId);
      expect(a2.friends[b.myId]!.status, FriendStatus.active);
      c.add(const Duration(seconds: 2));
      await a2.ingest(await b.makeOwnFix(const FixPlain(lat: 3, lon: 4)), FixSource.bluetooth);
      expect(a2.friends[b.myId]!.lastFix!.lat, closeTo(3, 1e-6));
    });

    test('çok uzun ad ve uid ile istek paketi yine demete sığar (≤255 bayt) ve açılır', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('x' * 80, 'Ş' * 100, c);
      await b.startRequest(a.qrFor(a.createInvite()));
      final req = b.relay.selectFor('z', maxBytes: 100000).single;
      expect(req.length, lessThanOrEqualTo(FriendPacket.maxPacketBytes));
      await a.ingest(req, FixSource.bluetooth);
      expect(a.requests.values.single.name.length, 24, reason: '48 bayt = 24 adet "Ş"');
    });

    test('duraklatma işareti konum taşımaz; son konum "durdurdu" olur, devam edince canlı', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      await befriend(a, b);
      await b.ingest(await a.makeOwnFix(const FixPlain(lat: 21.4, lon: 39.8)), FixSource.bluetooth);
      c.add(const Duration(seconds: 5));
      await b.ingest(await a.makeOwnFix(const FixPlain(lat: 0, lon: 0, paused: true)), FixSource.bluetooth);
      final f = b.friends[a.myId]!.lastFix!;
      expect(f.paused, isTrue);
      expect(f.lat, closeTo(21.4, 1e-6), reason: '0,0 gösterilmez');
      expect(f.freshness(c.t), isNot(Freshness.live));
      c.add(const Duration(seconds: 5));
      await b.ingest(await a.makeOwnFix(const FixPlain(lat: 21.41, lon: 39.81)), FixSource.bluetooth);
      expect(b.friends[a.myId]!.lastFix!.paused, isFalse);
      expect(b.friends[a.myId]!.lastFix!.freshness(c.t), Freshness.live);
    });

    test('çevrimiçi istek de davet tek kullanımını ve sırrını denetler', () async {
      final c = Clock();
      final a = await engine('ua', 'Ali', c);
      final b = await engine('ub', 'Banu', c);
      final inv = a.createInvite(withCode: true);
      expect(inv.code, hasLength(8));
      expect(inv.secret, isNot(inv.code), reason: 'kod yalnız arama anahtarı; sır uzun ve rastgele');
      expect(inv.secret.length, greaterThanOrEqualTo(16));
      expect(a.ingestOnlineRequest(requesterUid: 'ub', name: 'Banu', pubB64: b.myId, inviteId: inv.id, secret: inv.code!), isFalse);
      expect(a.ingestOnlineRequest(requesterUid: 'ub', name: 'Banu', pubB64: b.myId, inviteId: inv.id, secret: inv.secret), isTrue);
      final d = await engine('ud', 'D', c);
      expect(a.ingestOnlineRequest(requesterUid: 'ud', name: 'D', pubB64: d.myId, inviteId: inv.id, secret: inv.secret), isFalse);
    });
  });
}
