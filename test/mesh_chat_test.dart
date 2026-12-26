import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:umrerehberim/features/arkadas_takibi/crypto/friend_crypto.dart';
import 'package:umrerehberim/features/arkadas_takibi/data/friend_vault.dart';
import 'package:umrerehberim/features/arkadas_takibi/engine/friend_engine.dart';
import 'package:umrerehberim/features/arkadas_takibi/models/arkadas_models.dart';
import 'package:umrerehberim/features/arkadas_takibi/protocol/friend_packet.dart';
import 'package:umrerehberim/features/mesajlar/data/mesaj_models.dart';
import 'package:umrerehberim/features/mesajlar/mesh/mesh_chat.dart';
import 'package:umrerehberim/features/mesajlar/mesh/mesh_chat_keys.dart';
import 'package:umrerehberim/features/mesajlar/mesh/mesh_chat_protocol.dart';

class Clock {
  DateTime t = DateTime.utc(2026, 12, 26, 10);
  DateTime call() => t;
}

/// Sunucu yerine paylaşılan açık anahtar kayıtları.
final pubs = <String, String>{};
final signPubs = <String, String>{};
final agencyRaw = FriendCrypto.randomBytes(32);

class Yuklenen {
  Yuklenen(this.sohbetId, this.id, this.metin, this.yazildi);
  final String sohbetId;
  final String? id;
  final String metin;
  final DateTime? yazildi;
}

class Node {
  Node(this.uid, this.engine, this.chat, this.net);
  final String uid;
  final FriendEngine engine;
  final MeshChat chat;
  final StreamController<bool> net;
  final yuklenen = <Yuklenen>[];
  int holds = 0;
}

Future<Node> node(String uid, String ad, Clock c, {String agency = 'ag1', Uint8List? raw, bool sunucu = true}) async {
  final e = FriendEngine(storage: MemoryFriendVaultStorage(), clock: c.call);
  await e.load();
  e.setIdentityInfo(uid: uid, name: ad);
  final keys = MemoryMeshChatKeys(
    uid: uid,
    agencyRaw: raw ?? agencyRaw,
    pubs: sunucu ? pubs : {},
    signPubs: sunucu ? signPubs : {},
  );
  late final Node n;
  final chat = MeshChat(
    storage: MemoryFriendVaultStorage(),
    clock: c.call,
    keys: keys,
    yukleyici: ({
      required sohbetId,
      required ben,
      required benAd,
      required metin,
      lat,
      lng,
      required onizleme,
      id,
      yazildi,
    }) async => n.yuklenen.add(Yuklenen(sohbetId, id, metin, yazildi)),
  );
  final net = StreamController<bool>();
  n = Node(uid, e, chat, net);
  chat.attach(engine: e, nudge: () {}, hold: () async => n.holds++, release: () async => n.holds--);
  chat.baglanti(net.stream);
  await chat.kullanici(uid: uid, ad: ad, agencyId: agency);
  return n;
}

Future<void> deliver(Node from, Node to) async {
  for (final p in from.engine.relay.selectFor('p_${to.engine.myId}', maxBytes: FriendBundle.bleMaxBytes)) {
    await to.engine.ingest(p, FixSource.bluetooth, peer: from.engine.myId);
  }
  await Future<void>.delayed(Duration.zero);
}

Future<void> offline(Node n) async {
  n.net.add(false);
  await Future<void>.delayed(Duration.zero);
}

Future<void> online(Node n) async {
  n.net.add(true);
  await Future<void>.delayed(Duration.zero);
  await n.chat.cevrimici();
}

String dm(String a, String b) {
  final l = [a, b]..sort();
  return 'dm_${l[0]}_${l[1]}';
}

void main() {
  setUp(() {
    pubs.clear();
    signPubs.clear();
  });

  test('düz metin 140 harfle ve 280 baytla sınırlı, konum taşınır', () {
    final uzun = 'ş' * 200;
    expect(ChatPlain.kes(uzun).runes.length, 140);
    final p = ChatPlain(
      konum: true,
      sohbetTuru: ChatPlain.turGrup,
      uid: 'u1',
      ad: 'Ayşe',
      metin: 'Konum',
      lat: 21.4225,
      lng: 39.8262,
    );
    final d = ChatPlain.decode(p.encode())!;
    expect(d.konum, isTrue);
    expect(d.lat, closeTo(21.4225, 1e-6));
    expect(d.ad, 'Ayşe');
    expect(ChatPlain.decode([9, 0]), isNull);
  });

  test('demet: kısa paketler sürüm 1, uzun sohbet paketi sürüm 2 ile gider ve geri açılır', () {
    final node = Uint8List.fromList([1, 2, 3]);
    final kisa = Uint8List.fromList([0x52, 0x46, 1, FriendPacket.typeFix, ...List.filled(121, 7)]);
    final v1 = FriendBundle.encode(node, [kisa], maxBytes: 512);
    expect(v1[2], 1);
    final uzun = Uint8List.fromList([0x52, 0x46, 1, FriendPacket.typeChatGroup, ...List.filled(400, 9)]);
    final v2 = FriendBundle.encode(node, [kisa, uzun], maxBytes: 600);
    expect(v2[2], 2);
    final d = FriendBundle.decode(v2)!;
    expect(d.packets.length, 2);
    expect(d.packets[1].length, uzun.length);
    // Sohbet dışı türde 255 sınırı sürer.
    final kotu = Uint8List.fromList([0x52, 0x46, 1, FriendPacket.typeFix, ...List.filled(300, 1)]);
    expect(FriendBundle.decode(FriendBundle.encode(node, [kotu], maxBytes: 600))!.packets, isEmpty);
  });

  test('birebir: internetsiz mesaj aracı üzerinden gider, aracı okuyamaz, sonra sunucuya aynı kimlikle çıkar',
      () async {
    final c = Clock();
    final a = await node('ua', 'Ali', c);
    final b = await node('ub', 'Bekir', c);
    final r = await node('ur', 'Aracı', c, agency: 'baska', raw: FriendCrypto.randomBytes(32));
    // İnternet varken anahtarlar yayınlanır ve karşı tarafınki alınır.
    a.chat.kisiler([(uid: 'ub', ad: 'Bekir')]);
    b.chat.kisiler([(uid: 'ua', ad: 'Ali')]);
    for (final n in [a, b, r, a, b]) {
      await online(n);
    }
    final id = dm('ua', 'ub');
    expect(a.chat.yazilabilir(id), isTrue);

    await offline(a);
    await offline(b);
    await offline(r);
    expect(a.chat.internet, isFalse);

    final m = await a.chat.gonder(sohbetId: id, metin: 'Kapı 79 önündeyiz', onizleme: 'Kapı 79 önündeyiz');
    expect(m.bekliyor, isTrue);
    expect(Mesaj.agKimligiMi(m.id), isTrue);
    expect(a.chat.birlestir(id, const []).single.id, m.id);

    await deliver(a, r);
    expect(r.chat.birlestir(id, const []), isEmpty); // aracı okuyamaz
    await deliver(r, b);
    final gelen = b.chat.birlestir(id, const []);
    expect(gelen.single.metin, 'Kapı 79 önündeyiz');
    expect(gelen.single.internetsiz, isTrue);
    expect(gelen.single.gonderenAd, 'Ali');
    expect(gelen.single.id, m.id);

    // Aynı paket tekrar gelirse iki kez eklenmez.
    await b.engine.ingest(a.engine.relay.selectFor('yeni', maxBytes: 4000).first, FixSource.yerelAg, force: true);
    expect(b.chat.birlestir(id, const []).length, 1);

    // A internete çıkınca mesaj sunucuya ağ kimliğiyle yazılır, bekleyen kalmaz.
    await online(a);
    expect(a.yuklenen.single.id, m.id);
    expect(a.yuklenen.single.yazildi, m.yazildi);
    expect(a.chat.bekleyenSayisi, 0);

    // Sunucudan gelen kopya ağdan gelenle aynı kimlik: B'de tek mesaj.
    final sunucu = [
      Mesaj(id: m.id, gonderen: 'ua', gonderenAd: 'Ali', tur: 'yazi', metin: m.metin, zaman: c.t),
    ];
    expect(b.chat.birlestir(id, sunucu).length, 1);
  });

  test('grup: acente anahtarıyla gider; imza internet gelince doğrulanır; sahte gönderen atılır', () async {
    final c = Clock();
    final a = await node('ua', 'Ali Veli', c);
    final b = await node('ub', 'Bekir', c);
    await online(a);
    await online(b);
    await offline(a);
    await offline(b);

    final m = await a.chat.gonder(sohbetId: 'ag_ag1', metin: 'Otobüs 10 dakikada kalkıyor', onizleme: 'x');
    await deliver(a, b);
    var l = b.chat.birlestir('ag_ag1', const []);
    expect(l.single.id, m.id);
    expect(l.single.dogrulanmadi, isTrue); // B, A'nın imza anahtarını henüz bilmiyor

    await online(b);
    l = b.chat.birlestir('ag_ag1', const []);
    expect(l.single.dogrulanmadi, isFalse);

    // Aynı acentede başka biri (kendi telefonu) Ali adına mesaj üretir: imza tutmaz.
    final sahte = await node('ua', 'Ali Veli', c, sunucu: false);
    await offline(sahte);
    await sahte.chat.gonder(sohbetId: 'ag_ag1', metin: 'Toplantı iptal', onizleme: 'x');
    await deliver(sahte, b);
    expect(b.chat.birlestir('ag_ag1', const []).map((m) => m.metin), ['Otobüs 10 dakikada kalkıyor']);

    // Sohbet listesinde ağdan gelen son mesaj ve okundu.
    final s = Sohbet(
      id: 'ag_ag1',
      tur: SohbetTuru.grup,
      agencyId: 'ag1',
      uyeler: const [],
      adlar: const {},
      sonMetin: 'eski',
      sonGonderen: 'uz',
      guncellendi: c.t.subtract(const Duration(hours: 1)),
      okundu: const {},
    );
    final u = b.chat.uygula(s, 'ub');
    expect(u.sonMetin, 'Ali: Otobüs 10 dakikada kalkıyor');
    expect(u.okunmadi('ub'), isTrue);
    b.chat.okunduYap('ag_ag1');
    expect(b.chat.uygula(s, 'ub').okunmadi('ub'), isFalse);
  });

  test('anahtar yoksa internetsiz gönderilemez; internet kesilince ağ açılır, gelince kapanır', () async {
    final c = Clock();
    final a = await node('ua', 'Ali', c, agency: '');
    await offline(a);
    expect(a.chat.yazilabilir('ag_ag1'), isFalse);
    expect(a.chat.yazilabilir(dm('ua', 'ub')), isFalse);
    await expectLater(
      a.chat.gonder(sohbetId: dm('ua', 'ub'), metin: 'x', onizleme: 'x'),
      throwsA(isA<MeshChatYok>()),
    );
    expect(a.holds, 0);
    await Future<void>.delayed(MeshChat.kesintiBekleme + const Duration(milliseconds: 50));
    expect(a.holds, 1);
    expect(a.chat.agAcik, isTrue);
    await online(a);
    expect(a.holds, 0);
    expect(a.chat.agAcik, isFalse);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('b64u yardımcıları açık anahtarı taşır', () {
    final p = FriendCrypto.randomBytes(32);
    expect(unb64u(b64u(p)), p);
  });
}
