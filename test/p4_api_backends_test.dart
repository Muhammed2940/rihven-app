import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:umrerehberim/core/backend/api_client.dart';
import 'package:umrerehberim/core/backend/backend_config.dart';
import 'package:umrerehberim/core/backend/realtime_hub.dart';
import 'package:umrerehberim/core/backend/session_store.dart';
import 'package:umrerehberim/core/providers/locale_provider.dart';
import 'package:umrerehberim/features/arkadas_takibi/data/api_friend_backend.dart';
import 'package:umrerehberim/features/arkadas_takibi/models/arkadas_models.dart';
import 'package:umrerehberim/features/auth/models/user_model.dart';
import 'package:umrerehberim/features/hatim/data/api_hatim_backend.dart';
import 'package:umrerehberim/features/hatim/data/hatim_backend.dart';
import 'package:umrerehberim/features/hatim/models/hatim_group.dart';
import 'package:umrerehberim/features/mesajlar/data/api_arkadas_backend.dart';
import 'package:umrerehberim/features/mesajlar/data/api_mesaj_backend.dart';
import 'package:umrerehberim/features/mesajlar/data/arkadas_backend.dart';
import 'package:umrerehberim/features/mesajlar/data/mesaj_models.dart';

class _Req {
  _Req(this.method, this.url, this.body);
  final String method;
  final Uri url;
  final Object? body;
  String get path => url.path.replaceFirst('/v1', '');
  Map<String, String> get q => url.queryParameters;
  Map<String, dynamic> get json => Map<String, dynamic>.from(body as Map);
}

/// Sahte sunucu: `"METHOD /yol"` → (durum, gövde). Tanımsız istek 404.
class _Fake {
  final reqs = <_Req>[];
  final routes = <String, (int, Object?) Function(_Req r)>{};

  void on(String key, Object? Function(_Req r) f, {int code = 200}) => routes[key] = (r) => (code, f(r));
  void onErr(String key, int code, String err) => routes[key] = (_) => (code, {'error': err, 'message': err});

  late final client = MockClient((r) async {
    final req = _Req(r.method, r.url, r.body.isEmpty ? null : jsonDecode(r.body));
    reqs.add(req);
    final f = routes['${r.method} ${req.path}'];
    if (f == null) return http.Response(jsonEncode({'error': 'not_found'}), 404, headers: {'content-type': 'application/json'});
    final (code, out) = f(req);
    return http.Response(jsonEncode(out), code, headers: {'content-type': 'application/json'});
  });

  List<_Req> all(String method, String path) => [
    for (final r in reqs)
      if (r.method == method && r.path == path) r,
  ];
}

class _FakeHub extends RealtimeHub {
  final _c = <String, StreamController<RtEvent>>{};
  final watched = <String>[];
  final intervals = <String, Duration>{};

  @override
  Stream<RtEvent> watch(String channel) {
    watched.add(channel);
    return (_c[channel] ??= StreamController<RtEvent>.broadcast()).stream;
  }

  void fire(String channel, String kind, [String ref = '']) =>
      _c[channel]?.add(RtEvent.fromJson({'seq': 1, 'k': channel, 'tur': kind, 'ref_id': ref}));

  @override
  void setForeground(bool foreground) {}

  @override
  Future<void> dispose() async {}
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 20));

Map<String, Object?> _msg(int seq, String metin, {String from = 'u2'}) => {
  'id': 'm$seq',
  'seq': seq,
  'gonderen': from,
  'gonderen_ad': 'Ad $from',
  'tur': 'yazi',
  'metin': metin,
  'zaman': '2026-12-25T10:00:0$seq.123Z',
};

Map<String, Object?> _groupJson({String id = 'g1', String unit = 'cuz', int done = 0, String updated = '2026-12-25T10:00:00Z'}) => {
  'id': id,
  'name': 'Grup',
  'niyet': '',
  'unit': unit,
  'total': unit == 'cuz' ? 30 : 604,
  'is_public': true,
  'agency_id': '',
  'owner_uid': 'u1',
  'owner_name': 'Ali',
  'members': ['u1'],
  'member_count': 1,
  'round': 1,
  'done_count': done,
  'status': 'active',
  'holds': {'u1': 1},
  'deadline': null,
  'last_event': {'type': 'take', 'uid': 'u1', 'name': 'Ali', 'unit': 3, 'round': 1, 'at': '2026-12-25T10:00:00Z'},
  'created_at': '2026-12-25T09:00:00Z',
  'updated_at': updated,
  'completed_at': null,
};

const _me = UserModel(id: 'u1', userName: 'Ali', userType: UserType.misafir, userTel: '', userTc: '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Fake f;
  late ApiClient api;
  late SessionStore store;
  late _FakeHub hub;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    BackendConfig.debugApiBaseOverride = 'https://api.test';
    f = _Fake();
    store = SessionStore();
    await store.save(accessToken: 'A1', refreshToken: 'R1', expiresInSeconds: 900, uid: 'u1');
    api = ApiClient(httpClient: f.client, store: store);
    hub = _FakeHub();
  });

  tearDown(() => BackendConfig.debugApiBaseOverride = null);

  group('BackendConfig P4', () {
    tearDown(() => BackendConfig.debugFeaturesOverride = null);
    test('özellik bayrağı api seçer', () {
      BackendConfig.debugFeaturesOverride = {BackendFeature.mesajlar, BackendFeature.hatim};
      expect(BackendConfig.usesApi(BackendFeature.mesajlar), isTrue);
      expect(BackendConfig.usesApi(BackendFeature.friendE2e), isFalse);
    });
  });

  group('ApiMesajBackend', () {
    test('mesajlar: ilk liste, mesaj_yeni olayında yalnız after_seq ile yeniler; silinen düşer', () async {
      var call = 0;
      f.on('GET /sohbetler/dm_u1_u2/mesajlar', (r) {
        call++;
        if (call == 1) {
          expect(r.q['after_seq'], isNull);
          return {
            'items': [_msg(2, 'iki'), _msg(1, 'bir')],
          };
        }
        expect(r.q['after_seq'], '2');
        return {
          'items': [_msg(3, 'üç')],
        };
      });
      final b = ApiMesajBackend(client: api, hub: hub, store: store);
      final got = <List<String>>[];
      final sub = b.mesajlar('dm_u1_u2').listen((l) => got.add([for (final m in l) m.metin]));
      await _tick();
      expect(got.last, ['iki', 'bir']);
      expect(hub.watched, contains('sohbet:dm_u1_u2'));
      hub.fire('sohbet:dm_u1_u2', 'mesaj_yeni', 'm3');
      await _tick();
      expect(got.last, ['üç', 'iki', 'bir']);
      hub.fire('sohbet:dm_u1_u2', 'mesaj_silindi', 'm2');
      await _tick();
      expect(got.last, ['üç', 'bir']);
      await sub.cancel();
    });

    test('gönder: istemci_id taşır, ağ hatasında aynı kimlikle yeniden dener; gönderilen hemen akışa düşer', () async {
      var posts = 0;
      f.on('GET /sohbetler/ag_A/mesajlar', (_) => {'items': <Object>[]});
      f.routes['POST /sohbetler/ag_A/mesajlar'] = (r) {
        posts++;
        if (posts == 1) throw http.ClientException('bağlantı koptu');
        return (201, {'mesaj': _msg(1, 'Selam', from: 'u1')});
      };
      final b = ApiMesajBackend(client: api, hub: hub, store: store);
      final got = <List<String>>[];
      final sub = b.mesajlar('ag_A').listen((l) => got.add([for (final m in l) m.metin]));
      await _tick();
      await b.gonder(sohbetId: 'ag_A', ben: 'u1', benAd: 'Ali', metin: 'Selam', onizleme: 'Ali: Selam');
      final ps = f.all('POST', '/sohbetler/ag_A/mesajlar');
      expect(ps.length, 2);
      expect(ps[0].json['istemci_id'], ps[1].json['istemci_id']);
      expect(ps[0].json['istemci_id'], matches(RegExp(r'^[A-Za-z0-9_-]{20}$')));
      expect(ps[0].json['tur'], 'yazi');
      expect(ps[0].json.containsKey('lat'), isFalse);
      await _tick();
      expect(got.last, ['Selam']);
      await sub.cancel();
    });

    test('sohbet listesi ve tek sohbet: okunmamış sayısı, yazılabilir; 404 → null', () async {
      f.on('GET /sohbetler', (r) => {
        'items': [
          {'id': 'ag_A', 'tur': 'grup', 'agency_id': 'A', 'uyeler': [], 'adlar': {}, 'son_mesaj': {'metin': 'x', 'gonderen': 'u2', 'seq': 4}, 'guncellendi': '2026-12-25T10:00:00.000Z', 'okundu': {}, 'okunmamis': 2, 'yazilabilir': true},
          {'id': 'ar_u1_u3', 'tur': 'arkadas', 'agency_id': '', 'uyeler': ['u1', 'u3'], 'adlar': {'u3': 'Veli'}, 'son_mesaj': {'metin': 'y', 'gonderen': 'u1', 'seq': 1}, 'guncellendi': null, 'okundu': {'u3': '2026-12-25T10:00:00.000Z'}, 'okunmamis': 0, 'yazilabilir': false},
        ],
      });
      final b = ApiMesajBackend(client: api, hub: hub, store: store);
      final l = await b.uyesiOldugum('u1').first;
      expect([for (final s in l) s.id], ['ar_u1_u3'], reason: 'grup hariç');
      expect(l.first.yazilabilir, isFalse);
      expect(l.first.baslik('u1', 'G'), 'Veli');
      expect(l.first.okundu['u3'], isNotNull);
      expect(hub.watched, contains('user:u1'));
      final all = await ApiMesajBackend(client: api, hub: hub, store: store).arkadasSohbetleri('u1').first;
      expect(f.all('GET', '/sohbetler').last.q['tur'], 'arkadas');
      expect(all.first.okunmadi('u1'), isTrue, reason: 'ilk öğe grupta 2 okunmamış (sahte yanıt)');
      expect(await b.sohbet('yok').first, isNull);
    });

    test('dm aç, okundu, sil', () async {
      f.on('POST /sohbetler', (r) {
        expect(r.json, {'tur': 'dm', 'karsi_uid': 'u2'});
        return {
          'sohbet': {'id': 'dm_u1_u2', 'tur': 'dm'},
        };
      });
      f.on('POST /sohbetler/dm_u1_u2/okundu', (_) => {'sohbet': {}});
      f.on('DELETE /sohbetler/dm_u1_u2/mesajlar/m1', (_) => {'ok': true});
      final b = ApiMesajBackend(client: api, hub: hub, store: store);
      expect(await b.dmAc(ben: 'u1', benAd: 'Ali', diger: 'u2', digerAd: 'Veli', agencyId: 'A'), 'dm_u1_u2');
      await Future.wait([b.okundu('dm_u1_u2', 'u1'), b.okundu('dm_u1_u2', 'u1')]);
      expect(f.all('POST', '/sohbetler/dm_u1_u2/okundu').length, 1, reason: 'aynı anda tek okundu isteği');
      await b.sil('dm_u1_u2', 'm1');
      expect(f.all('DELETE', '/sohbetler/dm_u1_u2/mesajlar/m1').length, 1);
    });

    test('Sohbet.fromApi / Mesaj.fromApi', () {
      final m = Mesaj.fromApi({'id': 'x', 'gonderen': 'u', 'tur': 'konum', 'metin': 'K', 'lat': 21.4, 'lng': 39, 'seq': 7, 'zaman': '2026-12-25T10:00:00.123Z'});
      expect(m.konum, isTrue);
      expect(m.seq, 7);
      expect(m.zaman, DateTime.utc(2026, 12, 25, 10, 0, 0, 123));
      final s = Sohbet.fromApi({'id': 'dm_a_b', 'tur': 'dm', 'uyeler': ['a', 'b'], 'son_mesaj': {'metin': '', 'gonderen': ''}, 'okunmamis': 0});
      expect(s.tur, SohbetTuru.dm);
      expect(s.digeri('a'), 'b');
      expect(s.okunmadi('a'), isFalse);
    });
  });

  group('ApiArkadasBackend', () {
    test('kod, arama, istek sonucu, ad eksik, kabul, sil', () async {
      f.on('POST /arkadas-kodlari', (r) => {'kod': (r.json['yenile'] == true) ? 'BBBB2222' : 'AAAA2222', 'ad': 'Ali'});
      f.on('GET /arkadas-kodlari/CCCC3333', (_) => {'kod': 'CCCC3333', 'uid': 'u3', 'ad': 'Veli'});
      f.on('POST /arkadasliklar', (_) => {'sonuc': 'kabul_edildi', 'arkadaslik': {}});
      f.on('POST /arkadasliklar/fr_u1_u3/kabul', (_) => {'arkadaslik': {}});
      f.onErr('DELETE /arkadasliklar/fr_u1_u9', 404, 'not_found');
      final b = ApiArkadasBackend(client: api, hub: hub, store: store);
      expect(await b.kodum('u1'), 'AAAA2222');
      expect(await b.yeniKod('u1'), 'BBBB2222');
      final k = await b.ara('cccc-3333');
      expect(k, (uid: 'u3', ad: 'Veli', kod: 'CCCC3333'));
      expect(await b.ara('ZZZZ9999'), isNull);
      expect(await b.ara('kısa'), isNull);
      expect(await b.istekGonder('u1', k!), IstekSonucu.kabulEdildi);
      await b.kabulEt('fr_u1_u3');
      await b.sil('fr_u1_u9'); // zaten yok: hata değil
      f.onErr('POST /arkadas-kodlari', 400, 'name_required');
      await expectLater(b.kodum('u1'), throwsA(isA<AdEksik>()));
    });

    test('liste canlı; arkadasMi kabul durumunu izler', () async {
      var durum = 'bekliyor';
      f.on('GET /arkadasliklar', (_) => {
        'items': [
          {'id': 'fr_u1_u3', 'a': 'u1', 'b': 'u3', 'adlar': {'u1': 'Ali', 'u3': 'Veli'}, 'isteyen': 'u3', 'durum': durum},
        ],
      });
      final b = ApiArkadasBackend(client: api, hub: hub, store: store);
      final got = <bool>[];
      final sub = b.arkadasMi('ar_u1_u3').listen(got.add);
      await _tick();
      expect(got, [false]);
      final l = await b.arkadasliklar('u1').first;
      expect(l.single.gelenIstek('u1'), isTrue);
      durum = 'kabul';
      hub.fire('user:u1', 'arkadaslik');
      await _tick();
      expect(got, [false, true]);
      await sub.cancel();
    });
  });

  group('ApiHatimBackend', () {
    test('hata kodları çevrilmiş mesaja döner (birim grubun biriminden)', () async {
      f.on('GET /hatim/g1', (_) => {'group': _groupJson(unit: 'sayfa')});
      f.onErr('POST /hatim/g1/parts/5/take', 409, 'part_taken');
      f.onErr('POST /hatim/g1/parts/6/take', 409, 'quota_exceeded');
      f.onErr('POST /hatim/g1/parts/5/done', 409, 'too_soon');
      f.onErr('POST /hatim', 429, 'rate_limited');
      f.onErr('POST /hatim/g1/join', 409, 'rejoin_too_soon');
      final b = ApiHatimBackend(client: api, hub: hub);
      await b.group('g1').first;
      Future<String> msg(Future<void> Function() run) async {
        try {
          await run();
        } on HatimException catch (e) {
          return e.message;
        }
        return '';
      }

      expect(await msg(() => b.takePart('g1', 5, _me)), l10n.hatimErrTakenSayfa);
      expect(await msg(() => b.takePart('g1', 6, _me)), l10n.hatimErrQuotaSayfa);
      expect(await msg(() => b.markDone('g1', 5, _me)), l10n.hatimErrTooSoon);
      expect(
        await msg(() => b.create(me: _me, name: 'x', niyet: '', unit: 'cuz', isPublic: true)),
        l10n.hatimErrCreateTooSoon,
      );
      final g = HatimGroup.fromMap('g1', _groupJson());
      expect(await msg(() => b.join(g, _me)), l10n.hatimErrRejoinTooSoon);
      expect(b.messageFor(const ApiException('network')), l10n.hatimErrNetwork);
      expect(b.messageFor(const ApiException('x', statusCode: 404)), l10n.hatimGroupNotFound);
      expect(b.messageFor(const ApiException('owner_cannot_leave', statusCode: 403)), l10n.hatimErrPermission);
    });

    test('gruplarım: user kanalı ve her grubun kanalı listeyi yeniler; parçalar turla çekilir', () async {
      var done = 0;
      f.on('GET /hatim', (r) {
        expect(r.q['scope'], 'mine');
        return {
          'items': [_groupJson(done: done, updated: '2026-12-25T10:00:0${done}Z')],
        };
      });
      f.on('GET /hatim/g1/parts', (r) {
        expect(r.q['round'], '1');
        return {
          'items': [
            {'id': '1_3', 'n': 3, 'round': 1, 'uid': 'u1', 'name': 'Ali', 'status': 'taken', 'taken_at': '2026-12-25T10:00:00Z', 'done_at': null},
          ],
        };
      });
      final b = ApiHatimBackend(client: api, hub: hub);
      final got = <int>[];
      final sub = b.myGroups('u1').listen((l) => got.add(l.single.doneCount));
      await _tick();
      expect(got, [0]);
      expect(hub.watched, containsAll(['user:u1', 'hatim:g1']));
      done = 1;
      hub.fire('hatim:g1', 'hatim_updated');
      await _tick();
      expect(got, [0, 1]);
      hub.fire('user:u1', 'hatim_list'); // aynı içerik yeniden yayılmaz
      await _tick();
      expect(got, [0, 1]);
      await sub.cancel();
      final parts = await b.parts('g1', 1).first;
      expect(parts[3]!.uid, 'u1');
      expect(parts[3]!.takenAt, DateTime.utc(2026, 12, 25, 10));
    });

    test('keşfet: açık + acente birleşik, üyesi olduklarım hariç; biri hata verse de diğeri gelir', () async {
      f.on('GET /hatim', (r) {
        if (r.q['scope'] == 'agency') throw StateError('x');
        return {
          'items': [
            _groupJson(id: 'g1'),
            {..._groupJson(id: 'g2'), 'members': ['u9'], 'owner_uid': 'u9'},
          ],
        };
      });
      final b = ApiHatimBackend(client: api, hub: hub);
      final l = await b.discover('u1', 'A').first;
      expect([for (final g in l) g.id], ['g2']);
    });

    test('oluştur, düzenle (tarih kaldırma), şikayet', () async {
      f.on('POST /hatim', (r) {
        expect(r.json['deadline'], '2027-01-01T00:00:00.000Z');
        expect(r.json['name'], 'Ad');
        return {'group': _groupJson(id: 'gx')};
      }, code: 201);
      f.on('PATCH /hatim/g1', (r) {
        expect(r.json.containsKey('deadline'), isTrue);
        expect(r.json['deadline'], isNull);
        return {'group': _groupJson()};
      });
      f.on('POST /reports', (r) {
        expect(r.json, {
          'type': 'hatim_group',
          'target_id': 'g1',
          'target_name': 'Grup',
          'target_owner_uid': 'u9',
          'reason': 'taciz',
        });
        expect(r.json.containsKey('reporter_uid'), isFalse);
        return {'id': 'r1'};
      }, code: 201);
      final b = ApiHatimBackend(client: api, hub: hub);
      expect(
        await b.create(me: _me, name: ' Ad ', niyet: '', unit: 'cuz', isPublic: true, deadline: DateTime.utc(2027)),
        'gx',
      );
      await b.edit(HatimGroup.fromMap('g1', _groupJson()), name: 'Ad', niyet: '', isPublic: false);
      await b.report(reporterUid: 'u1', groupId: 'g1', groupName: 'Grup', ownerUid: 'u9', sebep: 'taciz');
    });
  });

  group('ApiFriendBackend', () {
    test('gelen kutusu: olayda ve ilk dinlemede mevcut kayıtlar; tekrarlar elenir; bağlantı durumu', () async {
      var msgs = <Object>[
        {'id': 'mmmmmmmm1', 'from_uid': 'u2', 'p': 'paket1', 'u': false, 't': null},
      ];
      var keys = <Object>[
        {'from_uid': 'u2', 'p': 'k1', 'updated_at': null},
      ];
      f.on('GET /friend/inbox', (_) => {
        'requests': [
          {'requester_uid': 'u3', 'name': 'Veli', 'pub': 'P', 'invite_id': 'inv1', 'secret': 'sss'},
        ],
        'keys': keys,
        'msgs': msgs,
      });
      final b = ApiFriendBackend(client: api, hub: hub, store: store);
      expect(b.available, isTrue);
      expect(b.uid, 'u1');
      final conn = <bool>[];
      final m = <String>[], k = <String>[], rq = <String>[];
      final s1 = b.connected.listen(conn.add);
      final s2 = b.watchMessages().listen((x) => m.add(x.packet));
      final s3 = b.watchKeys().listen((x) => k.add('${x.fromUid}:${x.packet}'));
      await _tick();
      expect(conn, [true]);
      expect(m, ['paket1']);
      expect(k, ['u2:k1']);
      expect(hub.watched, contains('friend:u1'));
      msgs = [
        ...msgs,
        {'id': 'mmmmmmmm2', 'from_uid': 'u2', 'p': 'paket2', 'u': false, 't': null},
      ];
      keys = [
        {'from_uid': 'u2', 'p': 'k2', 'updated_at': null},
      ];
      hub.fire('friend:u1', 'friend_msg');
      await _tick();
      expect(m, ['paket1', 'paket2']);
      expect(k, ['u2:k1', 'u2:k2'], reason: 'değişen anahtar yeniden gelir');
      // Sonradan dinleyen mevcut isteği de alır.
      final s4 = b.watchRequests().listen((r) => rq.add('${r.requesterUid}/${r.secret}'));
      await _tick();
      expect(rq, ['u3/sss']);
      for (final s in [s1, s2, s3, s4]) {
        await s.cancel();
      }
    });

    test('davet, kod arama, istek, onay, anahtar, mesaj, ayrılma', () async {
      final exp = DateTime.now().add(const Duration(minutes: 10));
      f.on('POST /friend/invites', (r) {
        expect(r.json['invite_id'], 'davet0001');
        expect(r.json['expires_at'], exp.millisecondsSinceEpoch);
        expect(r.json['code'], 'ABCD2345');
        expect(r.json['pub'], 'PUB');
        return {'ok': true};
      }, code: 201);
      f.on('GET /friend/codes/ABCD2345', (_) => {
        'code': 'ABCD2345',
        'owner': 'u2',
        'invite': 'davet0001',
        'name': 'Ayşe',
        'pub': b64u([1, 2, 3]),
        'secret': 's' * 24,
        'expires_at': exp.millisecondsSinceEpoch,
      });
      f.on('POST /friend/requests', (r) {
        expect(r.json.keys.toSet(), {'owner_uid', 'invite_id', 'secret', 'name', 'pub', 'key_packet'});
        return {'ok': true};
      }, code: 201);
      f.on('POST /friend/requests/u3/accept', (r) => {'ok': true});
      f.on('PUT /friend/keys/u2', (r) => {'ok': true});
      f.on('POST /friend/msgs', (r) => {'id': 'x'}, code: 201);
      f.on('DELETE /friend/links/u2', (_) => {'ok': true});
      f.on('PUT /friend/fixes/u1', (r) => {'ok': true});
      final b = ApiFriendBackend(client: api, hub: hub, store: store);
      await b.publishInvite(
        FriendInvite(id: 'davet0001', secret: 's' * 24, expiresAt: exp, code: 'ABCD2345'),
        name: 'Ali',
        pubB64: 'PUB',
      );
      final qr = await b.lookupCode('abcd2345');
      expect(qr!.uid, 'u2');
      expect(qr.pub, [1, 2, 3]);
      expect(await b.lookupCode('ZZZZ9999'), isNull, reason: '404 → null');
      await b.sendRequest(ownerUid: 'u2', inviteId: 'davet0001', secret: 's' * 24, name: 'Ali', pubB64: 'PUB', keyPacketB64: 'K');
      await b.acceptRequest(requesterUid: 'u3', keyPacketB64: 'K');
      expect(f.all('POST', '/friend/requests/u3/accept').single.json, {'key_packet': 'K'});
      await b.putKey('u2', 'K2');
      await b.sendMessage('u2', 'P1');
      await b.removeFriend('u2', packetB64: 'BYE');
      final ms = f.all('POST', '/friend/msgs');
      expect(ms[0].json, {'to': 'u2', 'p': 'P1'});
      expect(ms[1].json, {'to': 'u2', 'p': 'BYE', 'u': true});
      expect(f.all('DELETE', '/friend/links/u2').length, 1);
      await b.publishFix('FIX');
      expect(f.all('PUT', '/friend/fixes/u1').single.json, {'p': 'FIX'});
    });

    test('konum izleme: friend_fix kanalı; 404 boş, 403 akışta hata', () async {
      var p = 'F1';
      f.on('GET /friend/fixes/u2', (_) => {'p': p, 't': null});
      f.onErr('GET /friend/fixes/u9', 403, 'forbidden');
      final b = ApiFriendBackend(client: api, hub: hub, store: store);
      final got = <String>[];
      final sub = b.watchFix('u2').listen(got.add);
      await _tick();
      p = 'F2';
      hub.fire('friend_fix:u2', 'friend_fix');
      await _tick();
      expect(got, ['F1', 'F2']);
      expect(hub.watched, contains('friend_fix:u2'));
      await sub.cancel();
      await expectLater(b.watchFix('u9').first, throwsA(isA<ApiException>()));
    });
  });

  test('ArkadasBackend.sohbetId ve sadeleştirme değişmedi', () {
    expect(ArkadasBackend.sohbetId('b', 'a'), 'ar_a_b');
    expect(ArkadasBackend.sadelestir('ab-cd 23'), 'ABCD23');
  });
}
