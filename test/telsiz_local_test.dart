import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/telsiz/local/hotspot_service.dart';
import 'package:umrerehberim/features/telsiz/local/local_client.dart';
import 'package:umrerehberim/features/telsiz/local/local_hub.dart';
import 'package:umrerehberim/features/telsiz/local/local_protocol.dart';

Uint8List frame(int v) {
  final b = Uint8List(LocalProtocol.frameBytes);
  final d = ByteData.sublistView(b);
  for (var i = 0; i < LocalProtocol.samplesPerFrame; i++) {
    d.setInt16(i * 2, v, Endian.little);
  }
  return b;
}

Future<void> until(bool Function() cond, {Duration timeout = const Duration(seconds: 3)}) async {
  final end = DateTime.now().add(timeout);
  while (!cond()) {
    if (DateTime.now().isAfter(end)) throw TimeoutException('koşul sağlanmadı');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  group('Wi-Fi QR', () {
    test('üret → çöz aynı bilgiyi verir (özel karakterler dahil)', () {
      const info = HotspotInfo('Umre;Grup:1', r'şi\fre,"x"');
      final back = HotspotInfo.tryParse(info.qrData)!;
      expect(back.ssid, info.ssid);
      expect(back.password, info.password);
    });
    test('Android hotspot biçimi', () {
      final i = HotspotInfo.tryParse('WIFI:T:WPA;S:AndroidShare_1234;P:abcd1234;;')!;
      expect(i.ssid, 'AndroidShare_1234');
      expect(i.password, 'abcd1234');
    });
    test('Wi-Fi kodu olmayan metin null', () {
      expect(HotspotInfo.tryParse('https://umrerehberim.app'), isNull);
      expect(HotspotInfo.tryParse('WIFI:T:WPA;P:x;;'), isNull);
    });
  });

  group('PcmFramer', () {
    test('düzensiz parçaları 640 baytlık çerçevelere böler', () {
      final f = PcmFramer();
      expect(f.add(Uint8List(500)), isEmpty);
      final a = f.add(Uint8List(1000)); // 1500 → 2 çerçeve, 220 kalır
      expect(a.length, 2);
      expect(a.every((x) => x.length == LocalProtocol.frameBytes), isTrue);
      expect(f.add(Uint8List(420)).length, 1);
    });
  });

  group('Paket', () {
    test('başlık okunur, yuva değiştirilir', () {
      final p = LocalProtocol.packet(kind: LocalProtocol.kindGuest, slot: 7, seq: 65537, pcm: frame(5));
      expect(LocalProtocol.isPacket(p), isTrue);
      expect(LocalProtocol.slotOf(p), 7);
      expect(LocalProtocol.seqOf(p), 1);
      final q = LocalProtocol.withSlot(p, LocalProtocol.kindGuest, 9);
      expect(LocalProtocol.slotOf(q), 9);
      expect(LocalProtocol.slotOf(p), 7, reason: 'asıl paket değişmemeli');
      expect(LocalProtocol.isPacket(Uint8List.fromList([1, 2, 3])), isFalse);
    });
  });

  group('Merkez + istemci (yerel döngü)', () {
    late LocalHub hub;
    final guestAudioAtGuide = <Uint8List>[];
    late LocalClient a, b;
    final aAudio = <Uint8List>[], bAudio = <Uint8List>[];
    final aStates = <Map<String, dynamic>>[], bStates = <Map<String, dynamic>>[];
    String? bClosed;

    setUp(() async {
      guestAudioAtGuide.clear();
      aAudio.clear();
      bAudio.clear();
      aStates.clear();
      bStates.clear();
      bClosed = null;
      hub = LocalHub(guideName: 'Rehber', onChanged: () {}, onGuestAudio: guestAudioAtGuide.add);
      await hub.start();
      a = LocalClient(uid: 'g1', name: 'Ayşe', onState: aStates.add, onAudio: aAudio.add, onClosed: (_) {});
      b = LocalClient(uid: 'g2', name: 'Mehmet', onState: bStates.add, onAudio: bAudio.add, onClosed: (r) => bClosed = r);
      await a.connect('127.0.0.1');
      await b.connect('127.0.0.1');
      await until(() => hub.peers.length == 2);
    });

    tearDown(() async {
      await a.close();
      await b.close();
      await hub.stop();
    });

    test('karşılama: rehber adı gelir', () {
      expect(a.guideName, 'Rehber');
      expect(b.guideName, 'Rehber');
    });

    test('rehberin sesi herkese gider', () async {
      hub.sendGuideFrame(frame(100));
      await until(() => aAudio.isNotEmpty && bAudio.isNotEmpty);
      expect(aAudio.first.length, LocalProtocol.frameBytes);
    });

    test('söz verilmeyen misafirin sesi dağıtılmaz', () async {
      a.sendFrame(frame(200));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(bAudio, isEmpty);
      expect(guestAudioAtGuide, isEmpty);
    });

    test('söz iste → izin ver → ses rehbere ve diğer misafire gider, konuşana geri gelmez', () async {
      a.requestTalk();
      await until(() => hub.requests.any((r) => r.uid == 'g1'));
      expect(aStates.last['requested'], isTrue);

      hub.grant('g1');
      await until(() => aStates.isNotEmpty && aStates.last['speaker_uid'] == 'g1');
      expect(hub.requests, isEmpty);

      for (var i = 0; i < 5; i++) {
        a.sendFrame(frame(300));
      }
      await until(() => bAudio.isNotEmpty && guestAudioAtGuide.isNotEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(aAudio, isEmpty, reason: 'konuşan kendi sesini duymamalı');
      expect(hub.guestTalking, isTrue);

      // Misafir konuşurken rehber mikrofonu dağıtılmaz.
      final before = bAudio.length;
      hub.sendGuideFrame(frame(1));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(bAudio.length, before);

      // Misafir susunca konuşuyor durumu düşer.
      await until(() => !hub.guestTalking, timeout: const Duration(seconds: 2));
    });

    test('başka misafir sözü bırakamaz; söz verilen bırakır', () async {
      hub.grant('g1');
      await until(() => hub.speakerUid == 'g1');
      b.releaseTalk();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(hub.speakerUid, 'g1');
      a.releaseTalk();
      await until(() => hub.speakerUid.isEmpty);
    });

    test('söz geri alınınca ses yine dağıtılmaz', () async {
      hub.grant('g1');
      await until(() => hub.speakerUid == 'g1');
      hub.revoke();
      await until(() => aStates.last['speaker_uid'] == '');
      a.sendFrame(frame(400));
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(bAudio, isEmpty);
    });

    test('rehber çıkarırsa misafire kick gelir', () async {
      hub.kick('g2');
      await until(() => bClosed != null);
      expect(bClosed, 'kick');
      await until(() => hub.peers.length == 1);
    });

    test('aynı hesap yeniden bağlanınca eskisi düşer', () async {
      final a2 = LocalClient(uid: 'g1', name: 'Ayşe', onState: (_) {}, onAudio: (_) {}, onClosed: (_) {});
      await a2.connect('127.0.0.1');
      await until(() => hub.peers.where((p) => p.uid == 'g1').length == 1 && hub.peers.length == 2);
      await a2.close();
    });
  });
}
