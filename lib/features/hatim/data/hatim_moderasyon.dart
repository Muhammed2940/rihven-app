import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kullanıcı içeriği güvenliği (App Store 1.2): herkese açık Toplu Hatim gruplarında
/// "Şikayet et" ve "Engelle".
///
/// - Şikayet: `reports/{otomatik}` belgesi; yalnız süper admin okur (Kontrol Merkezi ›
///   Toplu Hatim Moderasyonu şikayet sayısını gösterir, grubu siler ya da şikayeti kapatır).
/// - Engelle: grup sahibinin uid'si bu cihazda, oturumdaki kullanıcıya özel saklanır;
///   engellenen kişinin grupları Keşfet listesinde ve grup ekranında görünmez.
class HatimModerasyon extends ChangeNotifier {
  HatimModerasyon._();
  static final HatimModerasyon instance = HatimModerasyon._();

  /// Şikayet sebepleri (kural da yalnız bunları kabul eder).
  static const sebepler = ['uygunsuz', 'taciz', 'yaniltici', 'diger'];

  String? _uid;
  Set<String> _engelli = {};

  static String _key(String uid) => 'hatim_engelli_$uid';

  bool engelliMi(String ownerUid) => _engelli.contains(ownerUid);

  Future<void> yukle(String uid) async {
    if (_uid == uid) return;
    _uid = uid;
    try {
      _engelli = ((await SharedPreferences.getInstance()).getStringList(_key(uid)) ?? const []).toSet();
    } catch (_) {
      _engelli = {};
    }
    notifyListeners();
  }

  Future<void> engelle(String ownerUid) async {
    final uid = _uid;
    if (uid == null || ownerUid.isEmpty || ownerUid == uid) return;
    _engelli = {..._engelli, ownerUid};
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setStringList(_key(uid), _engelli.toList());
    } catch (e) {
      debugPrint('Engelleme kaydedilemedi: $e');
    }
  }

  Future<void> engeliKaldir(String ownerUid) async {
    final uid = _uid;
    if (uid == null) return;
    _engelli = {..._engelli}..remove(ownerUid);
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setStringList(_key(uid), _engelli.toList());
    } catch (_) {}
  }

  /// Grubu şikayet eder. Kural: kendi adına, bilinen sebep, not en çok 300 karakter.
  Future<void> sikayetEt({
    required String reporterUid,
    required String groupId,
    required String groupName,
    required String ownerUid,
    required String sebep,
    String not = '',
  }) {
    return FirebaseFirestore.instance.collection('reports').add({
      'type': 'hatim_group',
      'target_id': groupId,
      'target_name': groupName.length > 120 ? groupName.substring(0, 120) : groupName,
      'target_owner_uid': ownerUid,
      'reason': sebep,
      'note': not.trim().length > 300 ? not.trim().substring(0, 300) : not.trim(),
      'reporter_uid': reporterUid,
      'created_at': FieldValue.serverTimestamp(),
    });
  }
}

final hatimModerasyon = HatimModerasyon.instance;
