import 'dart:math';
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
  TestWidgetsFlutterBinding.ensureInitialized();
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

  group('PcmJitterBuffer (oynatıcı tamponu)', () {
    /// [ms] süre boyunca: gönderen her 20 ms'de bir çerçeve üretir ama Wi-Fi bunları
    /// [burstMs]'lik yığınlar halinde teslim eder; ses cihazı her 20 ms'de bir çerçeve çeker.
    /// Başladıktan sonraki boşalma sayısını döner.
    int simulate(PcmJitterBuffer jb, {required int burstMs, int ms = 10000}) {
      final pending = <Uint8List>[];
      var started = false;
      var underrunsAtStart = 0;
      for (var t = 0; t < ms; t += 20) {
        pending.add(frame(1000));
        if (t % burstMs == burstMs - 20) {
          for (final f in pending) {
            jb.push(f);
          }
          pending.clear();
        }
        final out = jb.next();
        expect(out.length, LocalProtocol.frameBytes);
        if (!started && !jb.buffering) {
          started = true;
          underrunsAtStart = jb.underruns;
        }
      }
      return jb.underruns - underrunsAtStart;
    }

    test('100 ms yığınlarla gelen paketlerde kesinti yok (yeni ayar)', () {
      expect(simulate(PcmJitterBuffer(), burstMs: 100), 0);
    });

    /// Gerçekçi Wi-Fi: her paket 0..[maxDelayMs] ms arasında (tekrarlanabilir rastgele) gecikir,
    /// sıra korunur. Ses cihazı her 20 ms'de bir çerçeve çeker. Başladıktan sonraki boşalmalar.
    int jitter(PcmJitterBuffer jb, {required int maxDelayMs, int ms = 20000}) {
      final rnd = Random(42);
      final arrivals = <int>[];
      var prev = 0;
      for (var t = 0; t < ms; t += 20) {
        final a = max(prev, t + rnd.nextInt(maxDelayMs + 1));
        arrivals.add(a);
        prev = a;
      }
      var k = 0, started = false, base = 0;
      for (var t = 0; t < ms; t += 20) {
        while (k < arrivals.length && arrivals[k] <= t) {
          jb.push(frame(1000));
          k++;
        }
        jb.next();
        if (!started && !jb.buffering) {
          started = true;
          base = jb.underruns;
        }
      }
      return jb.underruns - base;
    }

    test('0-100 ve 0-150 ms rastgele gecikmede kesilmez (160 ms yastık)', () {
      expect(jitter(PcmJitterBuffer(), maxDelayMs: 100), 0);
      expect(jitter(PcmJitterBuffer(), maxDelayMs: 150), 0);
    });

    test('kesinti olursa ses cihazı durmaz: sessizlik verir ve yastık dolunca sürer', () {
      final jb = PcmJitterBuffer();
      for (var i = 0; i < jb.startFrames; i++) {
        jb.push(frame(1000));
      }
      for (var i = 0; i < jb.startFrames; i++) {
        jb.next();
      }
      // Ağ 300 ms sustu: her çekişte yine tam boy çerçeve (sessizlik) gelir.
      for (var i = 0; i < 15; i++) {
        expect(jb.next().length, LocalProtocol.frameBytes);
      }
      expect(jb.underruns, 1, reason: 'tek kesinti, her çekişte yeniden sayılmaz');
      for (var i = 0; i < jb.startFrames; i++) {
        jb.push(frame(1000));
      }
      expect(jb.buffering, isTrue);
      final back = ByteData.sublistView(jb.next());
      expect(jb.buffering, isFalse);
      expect(back.getInt16(LocalProtocol.frameBytes - 2, Endian.little), 1000);
    });

    test('düzenli akışta kesinti yok, gecikme sınırlı', () {
      final jb = PcmJitterBuffer();
      expect(simulate(jb, burstMs: 20), 0);
      expect(jb.queued, lessThanOrEqualTo(jb.maxFrames));
    });

    test('veri yokken sessizlik verir, durmaz', () {
      final jb = PcmJitterBuffer();
      for (var i = 0; i < 10; i++) {
        final out = jb.next();
        expect(out.length, LocalProtocol.frameBytes);
        expect(out.every((b) => b == 0), isTrue);
      }
    });

    test('gecikme birikince her çekişte en fazla bir çerçeve atılır (büyük parça kaybı yok)', () {
      final jb = PcmJitterBuffer();
      for (var i = 0; i < 40; i++) {
        jb.push(frame(i));
      }
      var prevDropped = jb.dropped;
      for (var i = 0; i < 60; i++) {
        jb.next();
        expect(jb.dropped - prevDropped, lessThanOrEqualTo(1));
        prevDropped = jb.dropped;
      }
      expect(jb.queued, lessThanOrEqualTo(jb.maxFrames));
      expect(jb.dropped, greaterThan(0));
    });

    test('bellek sınırı: çok uzun birikim kesilir', () {
      final jb = PcmJitterBuffer();
      for (var i = 0; i < 200; i++) {
        jb.push(frame(i));
      }
      expect(jb.queued, jb.hardCap);
    });

    test('sessizlikten sese geçiş yumuşak başlar, sesten sessizliğe yumuşak iner (tık yok)', () {
      final jb = PcmJitterBuffer();
      for (var i = 0; i < jb.startFrames; i++) {
        jb.push(frame(20000));
      }
      final first = ByteData.sublistView(jb.next());
      expect(first.getInt16(0, Endian.little).abs(), lessThan(500), reason: 'ilk örnek sıfıra yakın');
      expect(first.getInt16(LocalProtocol.frameBytes - 2, Endian.little), 20000);
      for (var i = 1; i < jb.startFrames; i++) {
        jb.next();
      }
      final sil = ByteData.sublistView(jb.next()); // tampon boşaldı → sessizlik
      final s0 = sil.getInt16(0, Endian.little);
      expect(s0, greaterThan(15000), reason: 'son örnekten aniden 0a düşmez');
      expect(sil.getInt16(PcmJitterBuffer.rampSamples * 2, Endian.little), 0);
      expect(jb.underruns, 1);
    });

    test('yanlış boyutlu çerçeve yok sayılır', () {
      final jb = PcmJitterBuffer();
      jb.push(Uint8List(10));
      expect(jb.queued, 0);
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

    test('rehber işareti duyulur ve adresi yoklanabilir (adres tahmini gerekmez)', () async {
      final ip = await LocalClient.listenBeacon(wait: const Duration(seconds: 4));
      expect(ip, isNotNull, reason: 'işaret 4 sn içinde gelmeli');
      expect(LocalProtocol.isBeacon(LocalProtocol.beacon().codeUnits), isTrue);
    });

    test('karşılama: rehber adı gelir', () {
      expect(a.guideName, 'Rehber');
      expect(b.guideName, 'Rehber');
    });

    // Karıştırıcı her 20 ms'de çerçeve gönderir (sessizlik dahil); testler içerik değerine bakar.
    // Çerçevenin son örneği (yumuşatma yalnız başta) değeri taşır.
    int last(Uint8List f) => ByteData.sublistView(f).getInt16(f.length - 2, Endian.little);
    bool has(List<Uint8List> l, int v) => l.any((f) => last(f) == v);

    /// [ms] boyunca 20 ms'de bir çerçeve: rehber [g], misafir a [s] (null ise göndermez).
    Future<void> speak({int? g, int? s, int ms = 400}) async {
      for (var t = 0; t < ms; t += 20) {
        if (g != null) hub.sendGuideFrame(frame(g));
        if (s != null) a.sendFrame(frame(s));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    test('rehberin sesi herkese gider', () async {
      await speak(g: 100);
      await until(() => has(aAudio, 100) && has(bAudio, 100));
    });

    test('söz verilmeyen misafirin sesi dağıtılmaz', () async {
      await speak(s: 200);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(has(bAudio, 200), isFalse);
      expect(guestAudioAtGuide, isEmpty);
    });

    test('söz iste → izin ver → misafirin sesi rehbere ve diğer misafire gider, konuşana geri gelmez', () async {
      a.requestTalk();
      await until(() => hub.requests.any((r) => r.uid == 'g1'));
      expect(aStates.last['requested'], isTrue);

      hub.grant('g1');
      await until(() => aStates.isNotEmpty && aStates.last['speaker_uid'] == 'g1');
      expect(hub.requests, isEmpty);

      await speak(s: 300);
      await until(() => has(bAudio, 300) && has(guestAudioAtGuide, 300));
      expect(has(aAudio, 300), isFalse, reason: 'konuşan kendi sesini duymamalı');
      expect(hub.guestTalking, isTrue);

      // Misafir susunca konuşuyor durumu düşer.
      await until(() => !hub.guestTalking, timeout: const Duration(seconds: 2));
    });

    test('rehber ve misafir AYNI ANDA konuşur: diğeri karışık sesi, konuşan yalnız rehberi duyar', () async {
      hub.grant('g1');
      await until(() => aStates.isNotEmpty && aStates.last['speaker_uid'] == 'g1');
      await speak(g: 100, s: 300, ms: 600);
      await until(() => has(bAudio, 400), timeout: const Duration(seconds: 3));
      expect(has(aAudio, 100), isTrue, reason: 'konuşan misafir rehberi duymalı');
      expect(has(aAudio, 400) || has(aAudio, 300), isFalse, reason: 'konuşana kendi sesi gitmemeli');
      expect(has(guestAudioAtGuide, 300), isTrue, reason: 'rehber misafiri duymalı');
    });

    test('karıştırma taşmayı kırpar', () {
      final m = LocalHub.mixPcm(frame(30000), frame(10000));
      expect(last(m), 32767);
      expect(last(LocalHub.mixPcm(frame(-30000), frame(-10000))), -32768);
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
      await speak(s: 450);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(has(bAudio, 450), isFalse);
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
