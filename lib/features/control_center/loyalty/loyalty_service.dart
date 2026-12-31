import 'package:cloud_firestore/cloud_firestore.dart';

import '../../admin/models/trip_model.dart';
import '../../auth/models/user_model.dart';
import '../../esnaf/esnaf_config.dart';
import '../../esnaf/models/point_adjustment.dart';
import '../../esnaf/models/shop_transaction.dart';
import '../../../core/backend/api_client.dart';
import '../../admin/data/agency_repository.dart';
import '../../admin/data/trip_repository.dart';
import '../../auth/data/user_repository.dart';
import '../shared/audit_log.dart';
import '../shared/cc_api.dart';

/// Bir misafirin puan özeti (Kontrol Merkezi listesi için).
class GuestPoints {
  final UserModel user;
  final String agencyName;
  final int earned;
  final int spent;
  final int adjusted;
  final int txCount;

  const GuestPoints({
    required this.user,
    required this.agencyName,
    required this.earned,
    required this.spent,
    required this.adjusted,
    required this.txCount,
  });

  int get balance => earned - spent + adjusted;
}

/// Sadakat ekranının verisi. Bakiye formülü `EsnafService.balanceOf` ile aynıdır
/// (işlem puanları + elle hareketler). Kota: misafirler sayfa sayfa gelir; işlem ve
/// hareketler yalnız yüklenen misafirler için okunur, genel sayılar sunucuda toplanır.
class LoyaltyData {
  final List<UserModel> guests; // yüklenen sayfalar
  final Map<String, String> agencies; // id → ad
  final List<ShopTransaction> transactions; // yüklenen misafirlerin
  final List<PointAdjustment> adjustments; // yüklenen misafirlerin
  final List<PointAdjustment> recent; // son hareketler, yeniden eskiye
  final LoyaltyTotals totals;

  /// Sonraki sayfa imleci (null = hepsi yüklendi).
  final DocumentSnapshot<Map<String, dynamic>>? cursor;

  LoyaltyData({
    required this.guests,
    required this.agencies,
    required this.transactions,
    required this.adjustments,
    required this.recent,
    required this.totals,
    this.cursor,
  });

  bool get hasMore => cursor != null;

  late final Map<String, List<ShopTransaction>> txByGuest = _group(transactions, (t) => t.guestUid);
  late final Map<String, List<PointAdjustment>> adjByGuest = _group(adjustments, (a) => a.guestUid);

  static Map<String, List<T>> _group<T>(List<T> list, String Function(T) key) {
    final m = <String, List<T>>{};
    for (final x in list) {
      (m[key(x)] ??= []).add(x);
    }
    return m;
  }

  late final List<GuestPoints> guestPoints = [
    for (final g in guests) pointsOf(g),
  ]..sort((a, b) => b.balance.compareTo(a.balance));

  GuestPoints pointsOf(UserModel g) {
    final s = TransactionSummary.of(txByGuest[g.id] ?? const []);
    final adj = (adjByGuest[g.id] ?? const <PointAdjustment>[]).fold<int>(0, (a, x) => a + x.points);
    return GuestPoints(
      user: g,
      agencyName: agencies[g.agencyId ?? ''] ?? '',
      earned: s.pointsEarned,
      spent: s.pointsSpent,
      adjusted: adj,
      txCount: s.count,
    );
  }

  int get circulation => totals.earned - totals.spent + totals.adjusted;
  int get totalEarned => totals.earned;
  int get totalSpent => totals.spent;
  double get redeemedSar => EsnafConfig.pointsToSar(totalSpent);
  int get grantedThisMonth => totals.grantedThisMonth;
}

/// Tüm platformun puan toplamları.
class LoyaltyTotals {
  final int earned, spent, adjusted, grantedThisMonth;
  const LoyaltyTotals({this.earned = 0, this.spent = 0, this.adjusted = 0, this.grantedThisMonth = 0});

  /// Bu takvim ayında elle verilen (geri alınmamış, geri alma olmayan) artı puan.
  static int grantedSince(Iterable<PointAdjustment> list, DateTime start) => list
      .where((a) => a.points > 0 && !a.isRevert && !a.reverted && (a.createdAt == null || !a.createdAt!.isBefore(start)))
      .fold<int>(0, (s, a) => s + a.points);
}

/// Kontrol Merkezi › Sadakat: puan verme/düşme, geri alma, toplu yükleme.
/// Her işlem denetim kaydıyla AYNI batch'te yazılır.
class LoyaltyService {
  LoyaltyService._();
  static final instance = LoyaltyService._();

  /// Firestore batch sınırı 500; denetim kaydına yer kalsın diye 400.
  static const chunkSize = 400;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _adj => _db.collection('point_adjustments');

  static const pageSize = 50;
  static const _recentLimit = 100;

  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _tx => _db.collection('shop_transactions');

  static int _byName(UserModel a, UserModel b) => a.userName.toLowerCase().compareTo(b.userName.toLowerCase());

  /// API kipi: misafirler, acenteler, işlemler ve puan hareketleri sunucudan; bakiye yine istemcide
  /// özetlenir (ekran aynı kalır). Yazmalar `/v1/point-adjustments*`, denetim kaydı sunucuda.
  Future<LoyaltyData> _apiLoad() async {
    final r = await Future.wait<Object>([
      UserRepository.instance.getAllUsers(),
      AgencyRepository.instance.getAgencies(),
      CcApi.items('/shop-transactions', query: {'limit': '5000'}),
      CcApi.items('/point-adjustments', query: {'limit': '2000'}),
    ]);
    final users = r[0] as List<UserModel>;
    final txs = [for (final m in r[2] as List<Map<String, dynamic>>) ShopTransaction.fromMap('${m['id']}', m)];
    final adj = [for (final m in r[3] as List<Map<String, dynamic>>) PointAdjustment.fromMap('${m['id']}', m)];
    final sum = TransactionSummary.of(txs);
    final now = DateTime.now();
    return LoyaltyData(
      guests: users.where((u) => u.userType == UserType.misafir).toList()..sort(_byName),
      agencies: {for (final a in r[1] as List) a.id as String: a.name as String},
      transactions: txs,
      adjustments: adj,
      recent: adj,
      totals: LoyaltyTotals(
        earned: sum.pointsEarned,
        spent: sum.pointsSpent,
        adjusted: adj.fold<int>(0, (a, x) => a + x.points),
        grantedThisMonth: LoyaltyTotals.grantedSince(adj, DateTime(now.year, now.month)),
      ),
    );
  }

  /// Genel veriler + ilk misafir sayfası.
  Future<LoyaltyData> load({String agencyId = '', String query = ''}) async {
    if (CcApi.on) return _apiLoad();
    final results = await Future.wait<Object>([
      _db.collection('agencies').get(),
      _adj.orderBy('created_at', descending: true).limit(_recentLimit).get(),
      // İndeks: shop_transactions (status, points_earned, points_spent).
      _tx.where('status', isEqualTo: 'ok').aggregate(sum('points_earned'), sum('points_spent')).get(),
      _adj.aggregate(sum('points')).get(),
    ]);
    final recent = (results[1] as QuerySnapshot<Map<String, dynamic>>).docs.map(PointAdjustment.fromFirestore).toList();
    final txAgg = results[2] as AggregateQuerySnapshot;
    final adjAgg = results[3] as AggregateQuerySnapshot;

    // Bu ayın hareketleri "son hareketler"e sığmıyorsa ayrıca okunur.
    final now = DateTime.now();
    final month = DateTime(now.year, now.month);
    var thisMonth = recent;
    if (recent.length == _recentLimit && !(recent.last.createdAt?.isBefore(month) ?? false)) {
      final s = await _adj.where('created_at', isGreaterThanOrEqualTo: Timestamp.fromDate(month)).limit(2000).get();
      thisMonth = s.docs.map(PointAdjustment.fromFirestore).toList();
    }

    final meta = LoyaltyData(
      guests: const [],
      agencies: {
        for (final d in (results[0] as QuerySnapshot<Map<String, dynamic>>).docs)
          d.id: (d.data()['name'] as String?) ?? d.id,
      },
      transactions: const [],
      adjustments: const [],
      recent: recent,
      totals: LoyaltyTotals(
        earned: (txAgg.getSum('points_earned') ?? 0).round(),
        spent: (txAgg.getSum('points_spent') ?? 0).round(),
        adjusted: (adjAgg.getSum('points') ?? 0).round(),
        grantedThisMonth: LoyaltyTotals.grantedSince(thisMonth, month),
      ),
    );
    return guests(meta, agencyId: agencyId, query: query);
  }

  /// Süzgece göre misafir listesi; genel veriler [base]'den korunur. [append] sonraki sayfayı
  /// ekler. API kipinde liste zaten tamdır (süzme ekranda).
  /// İndeks: users (user_type, user_name) ve (agency_id, user_name).
  Future<LoyaltyData> guests(LoyaltyData base, {String agencyId = '', String query = '', bool append = false}) async {
    if (CcApi.on) return base;
    List<UserModel> page;
    DocumentSnapshot<Map<String, dynamic>>? cursor;
    if (query.isNotEmpty) {
      page = await _search(query, agencyId);
    } else {
      Query<Map<String, dynamic>> q = _users.where('user_type', isEqualTo: UserType.misafir);
      if (agencyId.isNotEmpty) q = q.where('agency_id', isEqualTo: agencyId);
      q = q.orderBy('user_name');
      if (append && base.cursor != null) q = q.startAfterDocument(base.cursor!);
      final s = await q.limit(pageSize).get();
      page = s.docs.map(UserModel.fromFirestore).toList();
      if (s.docs.length == pageSize) cursor = s.docs.last;
    }

    // Yalnız bu sayfadaki misafirlerin işlem ve hareketleri (whereIn en çok 30 değer).
    final txs = <ShopTransaction>[];
    final adj = <PointAdjustment>[];
    final ids = [for (final g in page) g.id];
    await Future.wait([
      for (var i = 0; i < ids.length; i += 30)
        () async {
          final part = ids.sublist(i, (i + 30).clamp(0, ids.length));
          final r = await Future.wait([
            _tx.where('guest_uid', whereIn: part).get(),
            _adj.where('guest_uid', whereIn: part).get(),
          ]);
          txs.addAll(r[0].docs.map(ShopTransaction.fromFirestore));
          adj.addAll(r[1].docs.map(PointAdjustment.fromFirestore));
        }(),
    ]);
    adj.sort((a, b) => (b.createdAt ?? DateTime(2100)).compareTo(a.createdAt ?? DateTime(2100)));

    return LoyaltyData(
      guests: [if (append) ...base.guests, ...page],
      agencies: base.agencies,
      transactions: [if (append) ...base.transactions, ...txs],
      adjustments: [if (append) ...base.adjustments, ...adj],
      recent: base.recent,
      totals: base.totals,
      cursor: cursor,
    );
  }

  /// Ad ya da TC ön eki (Firestore'da "içinde geçen" araması yok).
  Future<List<UserModel>> _search(String query, String agencyId) async {
    Future<QuerySnapshot<Map<String, dynamic>>> prefix(String field, String v) =>
        _users.orderBy(field).startAt([v]).endAt(['$v\uf8ff']).limit(pageSize).get();
    String upper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
    String lower(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
    final title = query.split(' ').map((w) => w.isEmpty ? w : upper(w[0]) + lower(w.substring(1))).join(' ');
    final results = await Future.wait([
      if (RegExp(r'^\d+$').hasMatch(query))
        prefix('user_tc', query)
      else
        for (final v in {query, title, upper(query)}) prefix('user_name', v),
    ]);
    final byId = <String, UserModel>{};
    for (final s in results) {
      for (final d in s.docs) {
        byId[d.id] = UserModel.fromFirestore(d);
      }
    }
    return byId.values
        .where((u) => u.userType == UserType.misafir && (agencyId.isEmpty || u.agencyId == agencyId))
        .toList()
      ..sort(_byName);
  }

  /// Bir acentenin tüm misafirleri (toplu puan; yalnız acente seçilince okunur).
  Future<List<UserModel>> guestsOfAgency(LoyaltyData data, String agencyId) async {
    if (CcApi.on) return data.guests.where((g) => g.agencyId == agencyId).toList();
    final s = await _users
        .where('user_type', isEqualTo: UserType.misafir)
        .where('agency_id', isEqualTo: agencyId)
        .get();
    return s.docs.map(UserModel.fromFirestore).toList()..sort(_byName);
  }

  /// Acentenin seferleri (toplu yüklemede isteğe bağlı filtre).
  Future<List<TripModel>> trips(String agencyId) async {
    if (CcApi.on) {
      return (await TripRepository.instance.getTripsByAgency(agencyId))..sort((a, b) => a.name.compareTo(b.name));
    }
    final s = await _db.collection('trips').where('agency_id', isEqualTo: agencyId).get();
    return s.docs.map(TripModel.fromFirestore).toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Tek misafire +/− puan.
  Future<void> adjust({
    required UserModel actor,
    required UserModel guest,
    required int points,
    required String reason,
  }) async {
    if (CcApi.on) {
      await CcApi.c.post('/point-adjustments', body: {'guest_uid': guest.id, 'points': points, 'reason': reason});
      return;
    }
    final batch = _db.batch();
    final ref = _adj.doc();
    batch.set(
      ref,
      PointAdjustment.createMap(
        guestUid: guest.id,
        guestName: guest.userName,
        guestAgencyId: guest.agencyId ?? '',
        points: points,
        reason: reason,
        createdBy: actor.id,
      ),
    );
    AuditLog.addToBatch(
      batch,
      action: AuditAction.pointsGrant,
      actor: actor,
      targetType: 'guest',
      targetId: guest.id,
      targetName: guest.userName,
      details: {'points': points, 'reason': reason, 'adjustment_id': ref.id},
    );
    await batch.commit();
  }

  /// Geri alma: ters işaretli yeni kayıt + asıl kayıtta reverted/reverted_by_id/reverted_at
  /// + denetim kaydı, tek batch.
  Future<void> revert({required UserModel actor, required PointAdjustment original, required String reason}) async {
    if (!original.canRevert) throw StateError('Bu kayıt geri alınamaz');
    if (CcApi.on) {
      await CcApi.c.post('/point-adjustments/${Uri.encodeComponent(original.id)}/revert', body: {'reason': reason});
      return;
    }
    final batch = _db.batch();
    final ref = _adj.doc();
    batch.set(
      ref,
      PointAdjustment.createMap(
        guestUid: original.guestUid,
        guestName: original.guestName,
        guestAgencyId: original.guestAgencyId,
        points: -original.points,
        reason: reason,
        createdBy: actor.id,
        revertsId: original.id,
      ),
    );
    batch.update(_adj.doc(original.id), {
      'reverted': true,
      'reverted_by_id': ref.id,
      'reverted_at': FieldValue.serverTimestamp(),
    });
    AuditLog.addToBatch(
      batch,
      action: AuditAction.pointsRevert,
      actor: actor,
      targetType: 'guest',
      targetId: original.guestUid,
      targetName: original.guestName,
      details: {
        'points': -original.points,
        'reason': reason,
        'reverts_id': original.id,
        'adjustment_id': ref.id,
      },
    );
    await batch.commit();
  }

  /// Toplu puan: her misafire bir kayıt (ortak batch_id). ≤[chunkSize] yazımlık
  /// batch'ler; denetim kaydı ilk batch'te. [onProgress] yazılan misafir sayısını bildirir.
  /// Dönüş: batch_id.
  Future<String> bulkGrant({
    required UserModel actor,
    required List<UserModel> guests,
    required int points,
    required String reason,
    required String agencyId,
    required String agencyName,
    String tripId = '',
    String tripName = '',
    void Function(int done)? onProgress,
  }) async {
    if (CcApi.on) {
      // Sunucu tek işlemde en çok 1000 misafir alır; parça parça gönderilir.
      String batchId = '';
      var sent = 0;
      for (var i = 0; i < guests.length; i += 1000) {
        final part = guests.sublist(i, (i + 1000).clamp(0, guests.length));
        final j = ApiClient.asMap(await CcApi.c.post('/point-adjustments/bulk', body: {
          'guest_uids': [for (final g in part) g.id],
          'points': points,
          'reason': reason,
        }));
        if (batchId.isEmpty) batchId = '${j['batch_id'] ?? ''}';
        sent += part.length;
        onProgress?.call(sent);
      }
      return batchId;
    }
    final batchId = _adj.doc().id;
    var done = 0;
    for (var i = 0; i < guests.length; i += chunkSize - 1) {
      final part = guests.sublist(i, (i + chunkSize - 1).clamp(0, guests.length));
      final batch = _db.batch();
      for (final g in part) {
        batch.set(
          _adj.doc(),
          PointAdjustment.createMap(
            guestUid: g.id,
            guestName: g.userName,
            guestAgencyId: g.agencyId ?? '',
            points: points,
            reason: reason,
            createdBy: actor.id,
            batchId: batchId,
          ),
        );
      }
      if (i == 0) {
        AuditLog.addToBatch(
          batch,
          action: AuditAction.pointsBulk,
          actor: actor,
          targetType: 'agency',
          targetId: agencyId,
          targetName: agencyName,
          details: {
            'batch_id': batchId,
            'count': guests.length,
            'points': points,
            'total_points': points * guests.length,
            'reason': reason,
            'trip_id': tripId,
            'trip_name': tripName,
          },
        );
      }
      await batch.commit();
      done += part.length;
      onProgress?.call(done);
    }
    return batchId;
  }

  /// Misafir seçimi: acentenin misafirleri, [tripId] verilirse o sefere kayıtlılar.
  static List<UserModel> bulkTargets(List<UserModel> guests, String agencyId, {String tripId = ''}) => guests
      .where((g) =>
          g.agencyId == agencyId && (tripId.isEmpty || g.mekkeSeferiId == tripId || g.medineSeferiId == tripId))
      .toList();
}
