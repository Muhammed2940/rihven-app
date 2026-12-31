import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../crypto/friend_crypto.dart';
import '../models/arkadas_models.dart';
import 'friend_backend.dart';

/// [FriendBackend]'in Firebase Realtime Database uygulaması.
/// Kurallar: `database.rules.json` (friend_*), testler: `tool/rules-test/arkadas_rules.test.mjs`.
class FirebaseFriendBackend implements FriendBackend {
  FirebaseFriendBackend({FirebaseDatabase? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseDatabase.instanceFor(app: Firebase.app()),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseDatabase _db;
  final FirebaseAuth _auth;

  DatabaseReference get _root => _db.ref();

  @override
  bool get available => _auth.currentUser != null;

  @override
  String get uid => _auth.currentUser?.uid ?? '';

  @override
  Stream<bool> get connected =>
      _db.ref('.info/connected').onValue.map((e) => e.snapshot.value == true).handleError((_) => false);

  @override
  Future<void> publishFix(String packetB64) =>
      _root.child('friend_fixes/$uid').set({'p': packetB64, 't': ServerValue.timestamp});

  @override
  Future<void> clearFix() => _root.child('friend_fixes/$uid').remove();

  @override
  Stream<String> watchFix(String friendUid) => _root.child('friend_fixes/$friendUid/p').onValue.map((e) {
        final v = e.snapshot.value;
        return v is String ? v : '';
      }).where((s) => s.isNotEmpty);

  @override
  Future<void> publishInvite(FriendInvite invite, {required String name, required String pubB64}) async {
    final me = uid;
    final updates = <String, Object?>{
      'friend_invites/$me/${invite.id}': {
        'secret': invite.secret,
        'expires_at': invite.expiresAt.millisecondsSinceEpoch,
        'created_at': ServerValue.timestamp,
      },
    };
    if (invite.code != null) {
      updates['friend_codes/${invite.code}'] = {
        'owner': me,
        'invite': invite.id,
        'expires_at': invite.expiresAt.millisecondsSinceEpoch,
        'name': name.isEmpty ? '-' : (name.length > 60 ? name.substring(0, 60) : name),
        'pub': pubB64,
        // Kod yalnız arama anahtarı; davetin sırrı uzun ve rastgele (kurallar 16..64 ister).
        'secret': invite.secret,
      };
    }
    await _root.update(updates);
  }

  @override
  Future<void> deleteInvite(FriendInvite invite) async {
    await _root.child('friend_invites/$uid/${invite.id}').remove();
    if (invite.code != null) {
      try {
        await _root.child('friend_codes/${invite.code}').remove();
      } catch (_) {}
    }
  }

  @override
  Future<FriendQr?> lookupCode(String code) async {
    final c = code.trim().toUpperCase();
    if (!RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(c)) return null;
    final snap = await _root.child('friend_codes/$c').get();
    final v = snap.value;
    if (v is! Map) return null;
    try {
      final exp = DateTime.fromMillisecondsSinceEpoch((v['expires_at'] as num).toInt());
      if (DateTime.now().isAfter(exp)) return null;
      return FriendQr(
        uid: '${v['owner']}',
        name: '${v['name'] ?? ''}',
        pub: unb64u('${v['pub']}'),
        inviteId: '${v['invite']}',
        secret: '${v['secret'] ?? ''}',
        expiresAt: exp,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> sendRequest({
    required String ownerUid,
    required String inviteId,
    required String secret,
    required String name,
    required String pubB64,
    required String keyPacketB64,
  }) {
    final me = uid;
    return _root.update({
      'friend_invites/$ownerUid/$inviteId/used_by': me,
      'friend_requests/$ownerUid/$me': {
        'invite': inviteId,
        'secret': secret,
        'name': name.length > 60 ? name.substring(0, 60) : name,
        'pub': pubB64,
        'created_at': ServerValue.timestamp,
      },
      'friend_links/$me/$ownerUid': true,
      'friend_keys/$ownerUid/$me': {'p': keyPacketB64, 'updated_at': ServerValue.timestamp},
    });
  }

  @override
  Future<void> acceptRequest({required String requesterUid, required String keyPacketB64}) {
    final me = uid;
    return _root.update({
      'friend_links/$me/$requesterUid': true,
      'friend_keys/$requesterUid/$me': {'p': keyPacketB64, 'updated_at': ServerValue.timestamp},
      'friend_requests/$me/$requesterUid': null,
    });
  }

  @override
  Future<void> rejectRequest(String requesterUid) => _root.child('friend_requests/$uid/$requesterUid').remove();

  @override
  Future<void> putKey(String toUid, String keyPacketB64) async {
    // Bağlantı ayrı ve önce yazılır (çevrimdışı kurulan arkadaşlıkta sunucuda henüz yoktur;
    // idempotent). Anahtarı kural ancak karşı tarafın da bağlantı/istek kaydı varken kabul eder:
    // o zamana kadar yazım reddedilir ve kuyrukta bekler (FriendSync._permanent).
    await _root.child('friend_links/$uid/$toUid').set(true);
    await _root.child('friend_keys/$toUid/$uid').set({'p': keyPacketB64, 'updated_at': ServerValue.timestamp});
  }

  @override
  Future<void> sendMessage(String toUid, String packetB64, {bool unfriend = false}) {
    final id = b64u(FriendCrypto.randomBytes(15));
    // 'u': ayrılma bildirimi işareti (kural diğer mesajlarla aynı şartı ister).
    return _root
        .child('friend_msgs/$toUid/$id')
        .set({'from': uid, 'p': packetB64, 't': ServerValue.timestamp, if (unfriend) 'u': true});
  }

  @override
  Future<void> removeFriend(String friendUid, {String? packetB64}) async {
    final me = uid;
    if (packetB64 != null) {
      try {
        await sendMessage(friendUid, packetB64, unfriend: true);
      } catch (e) {
        debugPrint('ARKADAS ayrılma bildirimi: $e');
      }
    }
    // Her yol ayrı: karşı taraf zaten silmişse diğerleri yine silinsin.
    for (final p in [
      'friend_links/$me/$friendUid',
      'friend_links/$friendUid/$me',
      'friend_keys/$friendUid/$me',
      'friend_keys/$me/$friendUid',
    ]) {
      try {
        await _root.child(p).remove();
      } catch (_) {}
    }
  }

  @override
  Stream<BackendRequest> watchRequests() => _root.child('friend_requests/$uid').onChildAdded.map((e) {
        final v = e.snapshot.value;
        if (v is! Map) return null;
        return BackendRequest(
          requesterUid: e.snapshot.key ?? '',
          name: '${v['name'] ?? ''}',
          pub: '${v['pub'] ?? ''}',
          inviteId: '${v['invite'] ?? ''}',
          secret: '${v['secret'] ?? ''}',
        );
      }).where((r) => r != null).cast<BackendRequest>().handleError((Object e) => debugPrint('ARKADAS istekler: $e'));

  @override
  Stream<({String fromUid, String packet})> watchKeys() {
    final ref = _root.child('friend_keys/$uid');
    ({String fromUid, String packet})? map(DatabaseEvent e) {
      final v = e.snapshot.value;
      if (v is! Map || v['p'] is! String) return null;
      return (fromUid: e.snapshot.key ?? '', packet: v['p'] as String);
    }

    return StreamGroupLite.merge([ref.onChildAdded.map(map), ref.onChildChanged.map(map)])
        .where((v) => v != null)
        .cast<({String fromUid, String packet})>()
        .handleError((Object e) => debugPrint('ARKADAS anahtarlar: $e'));
  }

  @override
  Stream<BackendMessage> watchMessages() => _root.child('friend_msgs/$uid').onChildAdded.map((e) {
        final v = e.snapshot.value;
        if (v is! Map || v['p'] is! String) return null;
        return BackendMessage(e.snapshot.key ?? '', '${v['from'] ?? ''}', v['p'] as String);
      }).where((m) => m != null).cast<BackendMessage>().handleError((Object e) => debugPrint('ARKADAS mesajlar: $e'));

  @override
  Future<void> deleteMessage(String id) => _root.child('friend_msgs/$uid/$id').remove();
}

/// İki akışı birleştirir (async paketine bağımlılık eklememek için).
class StreamGroupLite {
  static Stream<T> merge<T>(List<Stream<T>> streams) {
    late StreamController<T> c;
    final subs = <StreamSubscription<T>>[];
    c = StreamController<T>(
      onListen: () {
        for (final s in streams) {
          subs.add(s.listen(c.add, onError: c.addError));
        }
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return c.stream;
  }
}
