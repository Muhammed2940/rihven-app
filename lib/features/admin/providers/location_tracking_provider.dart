import 'dart:async';

import '../../auth/data/user_repository.dart';
import 'package:flutter/foundation.dart';

import '../../../common/services/location_backend.dart';
import '../../../core/providers/locale_provider.dart';
import '../models/user_location_model.dart';

/// Canlı konum verisi (Realtime DB `locations/{agencyId}`).
///
/// [listenAll] true: yönetici/süper admin, acentedeki herkesi dinler.
/// false: yalnızca [startListeningSingleUser] ile tek kişi dinlenir (misafir → rehber).
/// [userIds] verilirse (rehber) acente düğümü okunmaz; her kişi `locations/{agencyId}/{uid}`
/// üzerinden TEK TEK dinlenir (RTDB kuralı: `guide_assignments/{rehberUid}/{uid}`).
class LocationTrackingProvider extends ChangeNotifier {
  LocationTrackingProvider({
    required this.agencyId,
    bool listenAll = true,
    Iterable<String>? userIds,
    Map<String, String> userNames = const {},
  }) {
    _nameCache.addAll(userNames);
    if (userIds != null) {
      startListeningUsers(userIds);
    } else if (listenAll && agencyId != null) {
      startListeningAllLocations();
    }
  }

  final String? agencyId;

  Map<String, UserLocationModel> locations = {};
  bool isLoading = false;
  String? error;
  String searchQuery = '';
  String? selectedUserId;

  StreamSubscription<Map<String, Map<String, dynamic>>>? _allSub;
  StreamSubscription<Map<String, dynamic>?>? _singleSub;
  final Map<String, StreamSubscription<Map<String, dynamic>?>> _userSubs = {};
  final Map<String, String> _nameCache = {};
  bool _disposed = false;

  /// Anahtar başına son snapshot sıra numarası: ad sorgusu bekleyen eski snapshot yeniyi ezmesin.
  final Map<String, int> _seq = {};
  int _next(String key) => _seq[key] = (_seq[key] ?? 0) + 1;

  UserLocationModel? get selectedLocation => selectedUserId == null ? null : locations[selectedUserId];

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void startListeningAllLocations() {
    final id = agencyId;
    if (id == null) return;
    isLoading = true;
    error = null;
    _notify();
    _allSub?.cancel();
    _allSub = LocationBackend.instance.watchAgency(id).listen((v) async {
      final seq = _next('*');
      final next = <String, UserLocationModel>{};
      for (final e in v.entries) {
        final entry = await _createLocationEntry(e.key, e.value);
        if (entry != null) next[entry.key] = entry.value;
      }
      if (seq != _seq['*']) return;
      locations = next;
      isLoading = false;
      error = null;
      _notify();
    }, onError: (Object e) {
      debugPrint('LocationTrackingProvider: Konum dinleme hatası: $e');
      error = l10n.adminMapLoadFailed;
      isLoading = false;
      _notify();
    });
  }

  /// Verilen kişileri tek tek dinler (rehber). Konum paylaşmayan/okunamayan kişi listede görünmez.
  void startListeningUsers(Iterable<String> uids) {
    final id = agencyId;
    if (id == null) return;
    final ids = uids.where((u) => u.isNotEmpty).toSet();
    isLoading = ids.isNotEmpty;
    error = null;
    _notify();
    var pending = ids.length;
    void done() {
      if (pending > 0) pending--;
      if (pending == 0 && isLoading) {
        isLoading = false;
        _notify();
      }
    }

    for (final uid in ids) {
      if (_userSubs.containsKey(uid)) {
        done();
        continue;
      }
      var first = true;
      _userSubs[uid] = LocationBackend.instance.watchUser(id, uid).listen((v) async {
        final seq = _next(uid);
        final entry = await _createLocationEntry(uid, v);
        if (seq != _seq[uid]) return;
        if (entry == null) {
          locations.remove(uid);
        } else {
          locations[uid] = entry.value;
        }
        if (first) {
          first = false;
          done();
        }
        _notify();
      }, onError: (Object e) {
        debugPrint('LocationTrackingProvider ($uid): $e');
        if (first) {
          first = false;
          done();
        }
      });
    }
  }

  /// Tek kişiyi seçer. Hepsi zaten dinleniyorsa sadece seçimi değiştirir.
  void startListeningSingleUser(String uid, {String? userName}) {
    selectedUserId = uid;
    if (userName != null && userName.isNotEmpty) _nameCache[uid] = userName;
    if (_allSub != null || _userSubs.containsKey(uid) || agencyId == null) {
      _notify();
      return;
    }
    isLoading = !locations.containsKey(uid);
    _notify();
    _singleSub?.cancel();
    _singleSub = LocationBackend.instance.watchUser(agencyId!, uid).listen((v) async {
      final seq = _next(uid);
      final entry = await _createLocationEntry(uid, v);
      if (seq != _seq[uid]) return;
      if (entry == null) {
        locations.remove(uid);
      } else {
        locations[uid] = entry.value;
      }
      isLoading = false;
      error = null;
      _notify();
    }, onError: (Object e) {
      debugPrint('LocationTrackingProvider single: $e');
      error = l10n.adminMapReadFailed;
      isLoading = false;
      _notify();
    });
  }

  Future<MapEntry<String, UserLocationModel>?> _createLocationEntry(String uid, Object? raw) async {
    if (raw is! Map) return null;
    try {
      if (raw['latitude'] == null || raw['longitude'] == null) return null;
      final hasName = raw['userName'] is String && (raw['userName'] as String).trim().isNotEmpty;
      final name = hasName ? (raw['userName'] as String).trim() : await _getUserInfo(uid);
      return MapEntry(uid, UserLocationModel.fromRtdb(uid, raw, userName: name, agencyId: agencyId));
    } catch (e) {
      debugPrint('LocationTrackingProvider: _createLocationEntry hatası: $e');
      return null;
    }
  }

  Future<String> _getUserInfo(String uid) async {
    final cached = _nameCache[uid];
    if (cached != null) return cached;
    try {
      final n = (await UserRepository.instance.getUserById(uid))?.userName.trim();
      final name = (n == null || n.isEmpty) ? l10n.adminUnknown : n;
      _nameCache[uid] = name;
      return name;
    } catch (_) {
      return l10n.adminUnknown;
    }
  }

  /// Son güncellemeye göre sıralı, aramaya göre süzülmüş liste.
  List<MapEntry<String, UserLocationModel>> get filteredLocations {
    final q = searchQuery.trim().toLowerCase();
    final list = locations.entries
        .where((e) => q.isEmpty || e.value.userName.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => b.value.timestamp.compareTo(a.value.timestamp));
    return list;
  }

  void setSearchQuery(String q) {
    searchQuery = q;
    _notify();
  }

  void clearSelectedUser() {
    selectedUserId = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _allSub?.cancel();
    _singleSub?.cancel();
    for (final s in _userSubs.values) {
      s.cancel();
    }
    _userSubs.clear();
    super.dispose();
  }
}
