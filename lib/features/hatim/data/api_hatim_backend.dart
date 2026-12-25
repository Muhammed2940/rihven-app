import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import '../../../core/providers/locale_provider.dart';
import '../../auth/models/user_model.dart';
import '../models/hatim_group.dart';
import '../models/hatim_part.dart';
import 'hatim_backend.dart';

/// [HatimBackend]'in PHP API uygulaması (`/v1/hatim`, API_SOZLESME §P4.1).
///
/// Parça alma/bitirme sunucuda tek işlemde ve satır kilidiyle yapılır: aynı parça iki kişiye
/// verilmez (`part_taken`), bitmiş parça iki kez sayılmaz (`already_done`). Süreler (60 sn okuma,
/// 30 sn yeniden katılma, 60 sn'de bir grup) sunucu saatiyle denetlenir.
///
/// Canlılık: grup ve parçalar `hatim:<gid>` kanalıyla, gruplarım listesi `user:<ben>` ve her grubun
/// kanalıyla yenilenir. Keşfet listesinde (başkalarının yeni grupları için kanal yok) ayrıca
/// [discoverEvery] aralıkla yeniden çekilir.
class ApiHatimBackend implements HatimBackend {
  ApiHatimBackend({ApiClient? client, RealtimeHub? hub, this.discoverEvery = const Duration(seconds: 60)})
    : _client = client,
      _hub = hub;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  final Duration discoverEvery;

  ApiClient get _c => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  /// Görülen grupların birimi (hata mesajında cüz/sayfa ayrımı için).
  final _units = <String, String>{};

  static String _e(String s) => Uri.encodeComponent(s);

  HatimGroup _group(Object? j) {
    final m = ApiClient.asMap(j);
    final g = HatimGroup.fromMap('${m['id'] ?? ''}', m);
    _units[g.id] = g.unit;
    return g;
  }

  static HatimPart partFromApi(Map<String, dynamic> j) {
    DateTime? t(Object? v) => v is String ? DateTime.tryParse(v) : null;
    return HatimPart(
      id: '${j['id'] ?? ''}',
      n: (j['n'] as num?)?.toInt() ?? 0,
      round: (j['round'] as num?)?.toInt() ?? 1,
      uid: '${j['uid'] ?? ''}',
      name: '${j['name'] ?? ''}',
      status: '${j['status'] ?? HatimPart.statusTaken}',
      takenAt: t(j['taken_at']),
      doneAt: t(j['done_at']),
    );
  }

  static int _byUpdatedDesc(HatimGroup a, HatimGroup b) {
    final x = a.updatedAt ?? a.createdAt, y = b.updatedAt ?? b.createdAt;
    if (x == null || y == null) return x == null ? (y == null ? 0 : -1) : 1;
    return y.compareTo(x);
  }

  /// Liste eşitliği (aynı içerik yeniden yayılmasın): kimlik + son güncelleme + ilerleme.
  static bool _sameGroups(List<HatimGroup> a, List<HatimGroup> b) => listEquals(
    [for (final g in a) '${g.id}|${g.updatedAt}|${g.doneCount}|${g.memberCount}|${g.round}'],
    [for (final g in b) '${g.id}|${g.updatedAt}|${g.doneCount}|${g.memberCount}|${g.round}'],
  );

  // ---------------------------------------------------------------- hata çevirisi

  String _unitOf(String gid) => _units[gid] ?? HatimGroup.unitCuz;

  static String _quotaMsg(String unit) =>
      unit == HatimGroup.unitSayfa ? l10n.hatimErrQuotaSayfa : l10n.hatimErrQuotaCuz;

  static String _takenMsg(String unit) =>
      unit == HatimGroup.unitSayfa ? l10n.hatimErrTakenSayfa : l10n.hatimErrTakenCuz;

  /// API hata kodunu kullanıcı mesajına çevirir (sunucu kodları: HatimService.php).
  @visibleForTesting
  String messageFor(ApiException e, {String gid = '', bool creating = false}) => switch (e.code) {
    'part_taken' => _takenMsg(_unitOf(gid)),
    'quota_exceeded' => _quotaMsg(_unitOf(gid)),
    'too_soon' => l10n.hatimErrTooSoon,
    'rejoin_too_soon' => l10n.hatimErrRejoinTooSoon,
    'group_full' => l10n.hatimErrFull,
    'not_member' => l10n.hatimNotMember,
    'not_active' => l10n.hatimErrNotActive,
    'already_done' => l10n.hatimErrAlreadyDone,
    'not_yours' => l10n.hatimErrNotYours,
    'rate_limited' => creating ? l10n.hatimErrCreateTooSoon : l10n.hatimErrGeneric,
    'network' => l10n.hatimErrNetwork,
    _ when e.isUnauthenticated => l10n.hatimErrNotSignedIn,
    _ when e.isNotFound => l10n.hatimGroupNotFound,
    _ when e.isForbidden || e.code == 'owner_cannot_leave' => l10n.hatimErrPermission,
    _ => l10n.hatimErrGeneric,
  };

  Future<T> _guard<T>(Future<T> Function() run, {String gid = '', bool creating = false}) async {
    try {
      return await run();
    } on HatimException {
      rethrow;
    } on ApiException catch (e) {
      debugPrint('ApiHatimBackend: ${e.statusCode} ${e.code}');
      throw HatimException(messageFor(e, gid: gid, creating: creating));
    } catch (e) {
      debugPrint('ApiHatimBackend: $e');
      throw HatimException(l10n.hatimErrGeneric);
    }
  }

  // ---------------------------------------------------------------- okuma

  Future<List<HatimGroup>> _list(String scope) async => [
    for (final j in await _c.getList('/hatim', query: {'scope': scope})) _group(j),
  ];

  /// Grup listesi akışı: [base] kanallarında ya da listedeki herhangi bir grubun kanalında olay
  /// gelince (ve [every] doluysa o aralıkla) yeniden çekilir.
  Stream<List<HatimGroup>> _liveList(List<String> base, Future<List<HatimGroup>> Function() fetch, {Duration? every}) {
    late StreamController<List<HatimGroup>> c;
    final baseSubs = <StreamSubscription<RtEvent>>[];
    final groupSubs = <String, StreamSubscription<RtEvent>>{};
    Timer? timer;
    List<HatimGroup>? last;
    var busy = false, again = false;

    Future<void> run() async {
      if (busy) {
        again = true;
        return;
      }
      busy = true;
      try {
        do {
          again = false;
          final l = await fetch();
          if (c.isClosed) return;
          final ids = {for (final g in l) g.id};
          for (final id in groupSubs.keys.where((k) => !ids.contains(k)).toList()) {
            unawaited(groupSubs.remove(id)!.cancel());
          }
          for (final id in ids) {
            groupSubs.putIfAbsent(id, () => _rt.watch('hatim:$id').listen((_) => run()));
          }
          final prev = last;
          if (prev == null || !_sameGroups(prev, l)) {
            last = l;
            c.add(l);
          }
        } while (again && !c.isClosed);
      } catch (e, st) {
        if (!c.isClosed) c.addError(e, st);
      } finally {
        busy = false;
      }
    }

    c = StreamController<List<HatimGroup>>(
      onListen: () {
        for (final k in base) {
          baseSubs.add(_rt.watch(k).listen((_) => run()));
        }
        if (every != null) timer = Timer.periodic(every, (_) => run());
        run();
      },
      onCancel: () async {
        timer?.cancel();
        for (final s in [...baseSubs, ...groupSubs.values]) {
          await s.cancel();
        }
        baseSubs.clear();
        groupSubs.clear();
      },
    );
    return c.stream;
  }

  @override
  Stream<List<HatimGroup>> myGroups(String uid) =>
      _liveList(['user:$uid'], () async => (await _list('mine'))..sort(_byUpdatedDesc));

  @override
  Stream<List<HatimGroup>> discover(String uid, String? agencyId) => _liveList(
    ['user:$uid'],
    () async {
      final lists = await Future.wait([
        _list('public').catchError((Object e) {
          debugPrint('ApiHatimBackend.discover public: $e');
          return <HatimGroup>[];
        }),
        if ((agencyId ?? '').isNotEmpty)
          _list('agency').catchError((Object e) {
            debugPrint('ApiHatimBackend.discover agency: $e');
            return <HatimGroup>[];
          }),
      ]);
      final byId = <String, HatimGroup>{
        for (final l in lists)
          for (final g in l)
            if (!g.isMember(uid)) g.id: g,
      };
      return byId.values.toList()..sort(_byUpdatedDesc);
    },
    every: discoverEvery,
  );

  @override
  Stream<HatimGroup?> group(String gid) => _rt.refreshing<HatimGroup?>(['hatim:$gid'], () async {
    try {
      return _group((await _c.getMap('/hatim/${_e(gid)}'))['group']);
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  });

  @override
  Stream<Map<int, HatimPart>> parts(String gid, int round) => _rt.refreshing<Map<int, HatimPart>>(
    ['hatim:$gid'],
    () async {
      final l = await _c.getList('/hatim/${_e(gid)}/parts', query: {'round': round});
      return {
        for (final j in l)
          if ((j['round'] as num?)?.toInt() == round) (j['n'] as num).toInt(): partFromApi(j),
      };
    },
    equals: (a, b) =>
        a.length == b.length &&
        a.entries.every((e) {
          final o = b[e.key];
          return o != null && o.uid == e.value.uid && o.status == e.value.status;
        }),
  );

  // ---------------------------------------------------------------- yazma

  @override
  Future<String> create({
    required UserModel me,
    required String name,
    required String niyet,
    required String unit,
    required bool isPublic,
    DateTime? deadline,
  }) => _guard(() async {
    final j = ApiClient.asMap(
      await _c.post(
        '/hatim',
        body: {
          'name': name.trim(),
          'niyet': niyet.trim(),
          'unit': unit,
          'is_public': isPublic,
          if (deadline != null) 'deadline': deadline.toUtc().toIso8601String(),
        },
      ),
    );
    return _group(j['group']).id;
  }, creating: true);

  @override
  Future<void> join(HatimGroup g, UserModel me) => _guard(() async {
    _units[g.id] = g.unit;
    await _c.post('/hatim/${_e(g.id)}/join');
  }, gid: g.id);

  @override
  Future<void> leave(HatimGroup g, UserModel me) => _guard(() async {
    await _c.post('/hatim/${_e(g.id)}/leave');
  }, gid: g.id);

  @override
  Future<void> edit(HatimGroup g, {required String name, required String niyet, required bool isPublic, DateTime? deadline}) =>
      _guard(() async {
        await _c.patch(
          '/hatim/${_e(g.id)}',
          body: {
            'name': name.trim(),
            'niyet': niyet.trim(),
            'is_public': isPublic,
            // null: tarih kaldırılır.
            'deadline': deadline?.toUtc().toIso8601String(),
          },
        );
      }, gid: g.id);

  @override
  Future<void> delete(HatimGroup g) => _guard(() async {
    try {
      await _c.delete('/hatim/${_e(g.id)}');
    } on ApiException catch (e) {
      if (!e.isNotFound) rethrow; // zaten silinmiş
    }
  }, gid: g.id);

  @override
  Future<void> startNewRound(HatimGroup g, UserModel me) => _guard(() async {
    await _c.post('/hatim/${_e(g.id)}/new-round');
  }, gid: g.id);

  @override
  Future<void> takePart(String gid, int n, UserModel me) => _guard(() async {
    await _c.post('/hatim/${_e(gid)}/parts/$n/take');
  }, gid: gid);

  @override
  Future<void> releasePart(HatimGroup g, HatimPart p, UserModel me) async {
    if (p.isDone) throw HatimException(l10n.hatimErrAlreadyDone);
    _units[g.id] = g.unit;
    await _guard(() async {
      await _c.post('/hatim/${_e(g.id)}/parts/${p.n}/release');
    }, gid: g.id);
  }

  @override
  Future<void> markDone(String gid, int n, UserModel me) => _guard(() async {
    await _c.post('/hatim/${_e(gid)}/parts/$n/done');
  }, gid: gid);

  @override
  Future<void> kick(HatimGroup g, String uid, UserModel me) async {
    if (uid == g.ownerUid) throw HatimException(l10n.hatimErrPermission);
    await _guard(() async {
      await _c.post('/hatim/${_e(g.id)}/kick/${_e(uid)}');
    }, gid: g.id);
  }

  /// Sunucu ayrılırken alınmış parçalarımı bırakmaz (sahibi değilsem bitmemiş parçalar başkasına
  /// açılsın diye önce bırakırım); sahibi olduğum gruplar silinir.
  @override
  Future<void> cleanupForAccountDeletion(UserModel me) => _guard(() async {
    for (final g in await _list('mine')) {
      if (!g.isCompleted) {
        final l = await _c.getList('/hatim/${_e(g.id)}/parts', query: {'round': g.round});
        for (final p in l.map(partFromApi)) {
          if (p.uid == me.id && p.isTaken) await _c.post('/hatim/${_e(g.id)}/parts/${p.n}/release');
        }
      }
      if (g.isOwner(me.id)) {
        await delete(g);
      } else {
        try {
          await _c.post('/hatim/${_e(g.id)}/leave');
        } on ApiException catch (e) {
          if (!e.isNotFound) rethrow;
        }
      }
    }
  });

  @override
  Future<void> report({
    required String reporterUid,
    required String groupId,
    required String groupName,
    required String ownerUid,
    required String sebep,
    String not = '',
  }) async {
    final n = not.trim();
    await _c.post(
      '/reports',
      body: {
        'type': 'hatim_group',
        'target_id': groupId,
        'target_name': groupName.length > 120 ? groupName.substring(0, 120) : groupName,
        'target_owner_uid': ownerUid,
        'reason': sebep,
        if (n.isNotEmpty) 'note': n.length > 300 ? n.substring(0, 300) : n,
      },
    );
  }
}
