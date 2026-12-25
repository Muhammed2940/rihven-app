import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/arkadas_takibi/crypto/friend_crypto.dart';
import 'package:umrerehberim/features/arkadas_takibi/data/friend_vault.dart';
import 'package:umrerehberim/features/arkadas_takibi/engine/friend_engine.dart';
import 'package:umrerehberim/features/arkadas_takibi/models/arkadas_models.dart';
import 'package:umrerehberim/features/arkadas_takibi/protocol/friend_packet.dart';
import 'package:umrerehberim/features/sos/mesh/sos_mesh.dart';
import 'package:umrerehberim/features/sos/mesh/sos_protocol.dart';
import 'package:umrerehberim/features/sos/mesh/sos_relay_backend.dart';

class Clock {
  DateTime t = DateTime.utc(2026, 12, 20, 10);
  DateTime call() => t;
  void add(Duration d) => t = t.add(d);
}

class Node {
  Node(this.engine, this.sos);
  final FriendEngine engine;
  final SosMesh sos;
  final events = <SosMeshEvent>[];
}

Future<Node> node(String uid, String name, Clock c, {bool staff = false, Uint8List? agencyKey}) async {
  final e = FriendEngine(storage: MemoryFriendVaultStorage(), clock: c.call);
  await e.load();
  e.setIdentityInfo(uid: uid, name: name);
  final s = SosMesh(engine: e, storage: MemoryFriendVaultStorage(), clock: c.call);
  await s.load();
  await s.configure(uid: uid, name: name, agencyId: agencyKey == null ? '' : 'ag1', isStaff: staff);
  if (agencyKey != null) await s.setAgencyKeyRaw(agencyKey);
  final n = Node(e, s);
  s.events.listen(n.events.add);
  return n;
}

/// [from] deposundaki paketleri [to]'ya Bluetooth gibi aktarır.
Future<void> deliver(Node from, Node to, {int maxBytes = 100000}) async {
  for (final p in from.engine.relay.selectFor('p_${to.engine.myId}', maxBytes: maxBytes)) {
    await to.engine.ingest(p, FixSource.bluetooth, peer: from.engine.myId);
  }
  await Future<void>.delayed(Duration.zero);
}

Future<void> befriend(Node a, Node b) async {
  await b.engine.startRequest(a.engine.qrFor(a.engine.createInvite()));
  await deliver(b, a);
  expect(await a.engine.acceptRequest(b.engine.myId), isTrue);
  await deliver(a, b);
  await deliver(b, a); // imza anahtarlı zarf karşıya
  expect(b.engine.friends[a.engine.myId]!.signPub, isNotNull);
  expect(a.engine.friends[b.engine.myId]!.signPub, isNotNull);
}

final fix = SosFix(lat: 21.4225, lon: 39.8262, accuracy: 9, at: DateTime.utc(2026, 12, 20, 9, 59));

/// Paylaşılan sahte sunucu kutusu (RTDB sos_relay gibi: yalnız oluşturma, etikete göre dinleme).
class FakeBox {
  final box = <String, Map<String, SosRelayEntry>>{};
  final _ctl = <String, StreamController<List<SosRelayEntry>>>{};
  void put(String tag, SosRelayEntry e) {
    final m = box[tag] ??= {};
    if (m.containsKey(e.pid)) return;
    m[e.pid] = e;
    _ctl[tag]?.add(m.values.toList());
  }

  Stream<List<SosRelayEntry>> watch(String tag) async* {
    final c = _ctl[tag] ??= StreamController<List<SosRelayEntry>>.broadcast();
    yield (box[tag] ?? {}).values.toList(); // RTDB onValue gibi: önce mevcut durum
    yield* c.stream;
  }
}

class FakeRelayBackend implements SosRelayBackend {
  FakeRelayBackend(this.uid, this.pubs, [FakeBox? shared]) : server = shared ?? FakeBox();
  @override
  final String uid;
  final Map<String, String> pubs;
  final FakeBox server;
  Map<String, Map<String, SosRelayEntry>> get box => server.box;
  @override
  bool get available => true;
  @override
  Future<void> upload(String tagHex, String pid, String packetB64) async =>
      server.put(tagHex, SosRelayEntry(pid, packetB64, uid));
  @override
  Stream<List<SosRelayEntry>> watch(String tagHex) => server.watch(tagHex);
  @override
  Future<void> publishSignPub(String pubB64u) async => pubs[uid] = pubB64u;
  @override
  Future<String?> signPubOf(String uid) async => pubs[uid];
  @override
  Future<Uint8List?> agencyKey(String agencyId) async => null;
}

void main() {
  group('SOS paketi', () {
    test('en uzun ad/uid ile de 255 bayta sığar; tek bit değişirse reddedilir', () async {
      final id = await FriendCrypto.newIdentity();
      final sg = await FriendCrypto.signingKeys(id);
      final k = await FriendCrypto.senderKey(1, FriendCrypto.randomBytes(32));
      final plain = SosPlain(
        kind: SosKind.health,
        battery: 14,
        lat: 21.4,
        lon: 39.8,
        accuracy: 30,
        fixAt: DateTime.utc(2026, 12, 20, 9),
        startedAt: DateTime.utc(2026, 12, 20, 9),
        uid: 'u' * 200,
        name: 'Ş' * 200,
        signPub: sg.pub,
      );
      final p = await SosCrypto.sealSos(
          key: k, agency: false, sosId: '0011223344556677', ts: 1800000000, seq: 3, cancelled: false, plain: plain, signer: sg);
      expect(p.length, lessThanOrEqualTo(FriendPacket.maxPacketBytes));
      expect(FriendPacket.isWellFormed(p), isTrue);
      final o = await SosCrypto.openSos(FriendPacket.withHop(p, 4), k);
      expect(o, isNotNull);
      expect(o!.plain.kind, SosKind.health);
      expect(o.plain.battery, 14);
      expect(o.hops, 4, reason: 'aktarma sayısı');
      expect(o.sosId, '0011223344556677');
      expect(o.seq, 3);
      for (final i in [3, 10, 20, 30, 50, p.length - 70, p.length - 1]) {
        final bad = Uint8List.fromList(p)..[i] ^= 1;
        expect(await SosCrypto.openSos(bad, k), isNull, reason: 'bayt $i');
      }
    });

    test('aktarma deposunda SOS önce gider ve konum paketleri acil kuyruğu dolduramaz', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      for (var i = 0; i < 3; i++) {
        await a.engine.makeOwnFix(FixPlain(lat: 1, lon: i.toDouble()));
      }
      final b = await node('ub', 'Banu', c);
      await befriend(a, b);
      await a.sos.start(SosKind.lost, fix: fix);
      final first = a.engine.relay.selectFor('x', maxBytes: 300);
      expect(first, hasLength(1));
      expect(FriendPacket.typeOf(first.single), FriendPacket.typeSos);
    });
  });

  group('SOS uçtan uca (internetsiz)', () {
    test('arkadaşa Bluetooth ile ulaşır; alındı ve "gördüm" aşamaları geri gelir', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      await befriend(a, b);
      await a.sos.start(SosKind.separated, fix: fix, battery: 40);
      expect(a.sos.own!.stages.keys, contains(SosStage.sent));
      await deliver(a, b);
      final al = b.sos.activeAlerts.single;
      expect(al.plain.kind, SosKind.separated);
      expect(al.plain.battery, 40);
      expect(al.plain.lat, closeTo(21.4225, 1e-6));
      expect(al.identityVerified, isTrue);
      expect(b.events.whereType<SosAlertReceived>(), hasLength(1));
      await deliver(b, a);
      expect(a.sos.own!.stages.keys, contains(SosStage.delivered));
      expect(a.sos.own!.stages.keys, isNot(contains(SosStage.seen)));
      await b.sos.acknowledge(al.id);
      await deliver(b, a);
      expect(a.sos.own!.stages.keys, contains(SosStage.seen));
      expect(a.sos.own!.helpers.values.single.$1, 'Banu');

      // İptal de yayılır.
      c.add(const Duration(seconds: 5));
      await a.sos.cancel();
      await deliver(a, b);
      expect(b.sos.activeAlerts, isEmpty);
      expect(b.events.whereType<SosAlertCancelled>(), hasLength(1));
    });

    test('arkadaş olmayan aracı okuyamaz ama iletir (kafile aktarma)', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      final d = await node('ud', 'Yabancı', c);
      await befriend(a, b);
      await a.sos.start(SosKind.lost, fix: fix);
      await deliver(a, d);
      expect(d.sos.alerts, isEmpty, reason: 'aracı içeriği göremez');
      await deliver(d, b);
      final al = b.sos.activeAlerts.single;
      expect(al.hops, 1);
      expect(al.source, FixSource.bluetooth);
      // Alındı aracı üzerinden geri döner.
      await deliver(b, d);
      await deliver(d, a);
      expect(a.sos.own!.stages.keys, contains(SosStage.delivered));
    });

    test('tekrar: iptalden sonra eski "etkin" paket çağrıyı yeniden açamaz', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      await befriend(a, b);
      await a.sos.start(SosKind.lost, fix: fix);
      final old = a.engine.relay.selectFor('kayit', maxBytes: 100000).where((p) => FriendPacket.typeOf(p) == FriendPacket.typeSos).toList();
      c.add(const Duration(seconds: 3));
      await a.sos.cancel();
      await deliver(a, b);
      expect(b.sos.activeAlerts, isEmpty);
      for (final p in old) {
        await b.engine.ingest(p, FixSource.yerelAg, force: true);
      }
      expect(b.sos.activeAlerts, isEmpty);
    });

    test('içeriden sahte SOS: anahtarı bilen başka arkadaş, bu kişi adına SOS üretemez', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      final m = await node('um', 'Kötü', c);
      await befriend(a, b);
      await befriend(a, m);
      // M, A'nın gönderen anahtarını biliyor; A adına SOS üretip kendi anahtarıyla imzalıyor.
      final aKey = await m.engine.senderOf(a.engine.myId, a.engine.myEpoch);
      final forged = await SosCrypto.sealSos(
        key: aKey,
        agency: false,
        sosId: 'aaaaaaaaaaaaaaaa',
        ts: c.t.millisecondsSinceEpoch ~/ 1000,
        seq: 1,
        cancelled: false,
        plain: SosPlain(kind: SosKind.lost, startedAt: c.t, uid: 'ua', name: 'Ali', signPub: m.engine.signing.pub),
        signer: m.engine.signing,
      );
      await b.engine.ingest(forged, FixSource.bluetooth);
      expect(b.sos.alerts, isEmpty);
    });
  });

  group('SOS acente kitlesi', () {
    test('rehber alır ve doğrulanınca sunucuya taşır; aynı kafiledeki misafir yalnız aktarır', () async {
      final c = Clock();
      final key = FriendCrypto.randomBytes(32);
      final guest = await node('ug', 'Hacı', c, agencyKey: key);
      final other = await node('uo', 'Diğer hacı', c, agencyKey: key);
      final staff = await node('us', 'Rehber', c, staff: true, agencyKey: key);
      final pubs = <String, String>{'ug': b64u(guest.engine.signing.pub)};
      staff.sos.backend = FakeRelayBackend('us', pubs);
      final relayed = <String>[];
      staff.sos.staffRelay = (a, {required cancelled}) async {
        relayed.add('${a.plain.uid}:${cancelled ? 'iptal' : 'etkin'}');
        return true;
      };
      final conn = StreamController<bool>();
      staff.sos.goOnline(conn.stream);
      conn.add(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await guest.sos.start(SosKind.health, fix: fix, battery: 8);
      await deliver(guest, other);
      expect(other.sos.alerts, isEmpty, reason: 'misafir başkasının çağrısını saklamaz, yalnız aktarır');
      expect(other.events.whereType<SosAlertReceived>(), isEmpty, reason: 'misafire gösterilmez');
      await deliver(other, staff);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final al = staff.sos.activeAlerts.single;
      expect(al.viaAgency, isTrue);
      expect(al.identityVerified, isTrue);
      expect(relayed, ['ug:etkin']);
      expect(staff.events.whereType<SosAlertReceived>(), hasLength(1));
      // Hacıya "sunucuya ulaştı" ve "alındı" döner.
      await deliver(staff, guest);
      expect(guest.sos.own!.stages.keys, contains(SosStage.delivered));
      expect(guest.sos.own!.stages.keys, isNot(contains(SosStage.server)),
          reason: 'internetsiz hacı, kafileden gelen alındıyla "sunucuya ulaştı" görmez (taklit edilebilir)');
      expect(guest.sos.own!.helpers.values.single.$1, contains('doğrulanmadı'));
      await conn.close();
    });

    test('kafileden biri başka hacı adına SOS üretirse imza anahtarı sunucudakiyle uyuşmaz, atılır', () async {
      final c = Clock();
      final key = FriendCrypto.randomBytes(32);
      final victim = await node('uv', 'Hacı', c, agencyKey: key);
      final bad = await node('ub', 'Kötü', c, agencyKey: key);
      final staff = await node('us', 'Rehber', c, staff: true, agencyKey: key);
      staff.sos.backend = FakeRelayBackend('us', {'uv': b64u(victim.engine.signing.pub)});
      var relayed = 0;
      staff.sos.staffRelay = (a, {required cancelled}) async {
        relayed++;
        return true;
      };
      final conn = StreamController<bool>();
      staff.sos.goOnline(conn.stream);
      conn.add(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // Kötü, kendi adını değil kurbanın uid'ini yazar.
      await bad.sos.configure(uid: 'uv', name: 'Hacı', agencyId: 'ag1', isStaff: false);
      await bad.sos.setAgencyKeyRaw(key);
      await bad.sos.start(SosKind.lost, fix: fix);
      await deliver(bad, staff);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(staff.sos.alerts, isEmpty);
      expect(relayed, 0);
      await conn.close();
    });
  });

  group('SOS sunucu kutusu (aracı)', () {
    Future<StreamController<bool>> online(Node n, FakeRelayBackend be) async {
      n.sos.backend = be;
      final c = StreamController<bool>();
      n.sos.goOnline(c.stream);
      c.add(true);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      return c;
    }

    test('internetsiz hacı → internetli yabancı aracı → kutu → internetli arkadaş', () async {
      final c = Clock();
      final server = FakeBox();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      final d = await node('ud', 'Aracı', c);
      await befriend(a, b);
      final cb = await online(b, FakeRelayBackend('ub', {}, server));
      final cd = await online(d, FakeRelayBackend('ud', {}, server));
      await a.sos.start(SosKind.unsafe, fix: fix);
      await deliver(a, d); // Bluetooth ile aracıya
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(d.sos.alerts, isEmpty, reason: 'aracı okuyamaz');
      expect(server.box.values.expand((m) => m.values).where((e) => e.by == 'ud'), isNotEmpty,
          reason: 'aracı kutuya bıraktı');
      await b.sos.resubscribe();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final al = b.sos.activeAlerts.single;
      expect(al.plain.kind, SosKind.unsafe);
      expect(al.source, FixSource.internet);
      // Banu'nun alındısı da kutuya gider; Ali internete çıkınca görür.
      final ca = await online(a, FakeRelayBackend('ua', {}, server));
      await a.sos.resubscribe();
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(a.sos.own!.stages.keys, containsAll([SosStage.server, SosStage.delivered]));
      for (final x in [ca, cb, cd]) {
        await x.close();
      }
    });

    test('acente kitlesinde iptal, rehberin sunucu kaydını da kapatır', () async {
      final c = Clock();
      final key = FriendCrypto.randomBytes(32);
      final guest = await node('ug', 'Hacı', c, agencyKey: key);
      final staff = await node('us', 'Rehber', c, staff: true, agencyKey: key);
      final calls = <bool>[];
      staff.sos.staffRelay = (a, {required cancelled}) async {
        calls.add(cancelled);
        return true;
      };
      final conn = await online(staff, FakeRelayBackend('us', {'ug': b64u(guest.engine.signing.pub)}));
      await guest.sos.start(SosKind.lost, fix: fix);
      await deliver(guest, staff);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      c.add(const Duration(seconds: 4));
      await guest.sos.cancel();
      await deliver(guest, staff);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(calls, [false, true]);
      expect(staff.sos.activeAlerts, isEmpty);
      await conn.close();
    });

    test('yeni SOS başlatınca önceki iptal edilmiş SOS paketleri depodan atılır', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      await befriend(a, b);
      final first = await a.sos.start(SosKind.lost, fix: fix);
      await a.sos.cancel();
      c.add(const Duration(seconds: 2));
      final second = await a.sos.start(SosKind.health, fix: fix);
      expect(second.id, isNot(first.id));
      expect(a.engine.relay.sosPackets.where((p) => FriendPacket.sosIdOf(p) == first.id), isEmpty);
      await deliver(a, b);
      expect(b.sos.activeAlerts.single.id, second.id);
    });
  });

  group('İnceleme bulguları', () {
    test('kaldırılan (iptal edilmiş) çağrı eski paketle yeniden açılmaz', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      await befriend(a, b);
      await a.sos.start(SosKind.lost, fix: fix);
      final old = a.engine.relay.sosPackets.where((p) => FriendPacket.typeOf(p) == FriendPacket.typeSos).toList();
      await deliver(a, b);
      c.add(const Duration(seconds: 5));
      await a.sos.cancel();
      await deliver(a, b);
      final id = b.sos.alerts.keys.single;
      b.sos.dismiss(id);
      await b.sos.tick();
      for (final p in old) {
        await b.engine.ingest(p, FixSource.internet, force: true);
      }
      expect(b.sos.alerts, isEmpty);
    });

    test('12 saatten eski paket çağrı açmaz', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      await befriend(a, b);
      await a.sos.start(SosKind.lost, fix: fix);
      final old = a.engine.relay.sosPackets.toList();
      c.add(const Duration(hours: 13));
      for (final p in old) {
        await b.engine.ingest(p, FixSource.internet, force: true);
      }
      expect(b.sos.alerts, isEmpty);
    });

    test('başka imzalı ileri tarihli paket gerçek sahibin iptalini bastıramaz', () async {
      final c = Clock();
      final a = await node('ua', 'Ali', c);
      final b = await node('ub', 'Banu', c);
      final m = await node('um', 'Kötü', c);
      await befriend(a, b);
      await befriend(a, m);
      final o = await a.sos.start(SosKind.lost, fix: fix);
      await deliver(a, b);
      final aKey = await m.engine.senderOf(a.engine.myId, a.engine.myEpoch);
      final forged = await SosCrypto.sealSos(
        key: aKey,
        agency: false,
        sosId: o.id,
        ts: c.t.millisecondsSinceEpoch ~/ 1000 + 540,
        seq: 9,
        cancelled: false,
        plain: SosPlain(kind: SosKind.lost, startedAt: c.t, uid: 'ua', name: 'Ali', signPub: m.engine.signing.pub),
        signer: m.engine.signing,
      );
      await b.engine.ingest(forged, FixSource.bluetooth);
      c.add(const Duration(seconds: 3));
      await a.sos.cancel();
      await deliver(a, b);
      expect(b.sos.activeAlerts, isEmpty, reason: 'iptal ulaştı');
    });
  });
}
