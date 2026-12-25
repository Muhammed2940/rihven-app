import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../admin/data/agency_repository.dart';
import '../../admin/data/trip_repository.dart';
import '../../admin/models/trip_model.dart';
import '../../auth/data/user_repository.dart';
import '../../auth/models/user_model.dart';

/// SOS yedek kanalı için arama/SMS numaraları: seferin rehber(ler)i ve tur şirketi.
/// İnternet yokken de kullanılabilsin diye son başarılı sonuç SharedPreferences'ta tutulur.
class SosContacts {
  final String guideName;
  final String guidePhone;
  final String agencyName;
  final String agencyPhone;

  const SosContacts({this.guideName = '', this.guidePhone = '', this.agencyName = '', this.agencyPhone = ''});

  static const empty = SosContacts();

  bool get hasGuide => guidePhone.trim().isNotEmpty;
  bool get hasAgency => agencyPhone.trim().isNotEmpty;

  /// SMS'in gideceği numara: önce rehber, yoksa tur şirketi.
  String? get smsPhone => hasGuide ? guidePhone : (hasAgency ? agencyPhone : null);

  Map<String, dynamic> toJson() => {
    'guide_name': guideName,
    'guide_phone': guidePhone,
    'agency_name': agencyName,
    'agency_phone': agencyPhone,
  };

  factory SosContacts.fromJson(Map<String, dynamic> j) => SosContacts(
    guideName: j['guide_name']?.toString() ?? '',
    guidePhone: j['guide_phone']?.toString() ?? '',
    agencyName: j['agency_name']?.toString() ?? '',
    agencyPhone: j['agency_phone']?.toString() ?? '',
  );

  static String _key(String uid) => 'sos_contacts_$uid';

  static Future<SosContacts> cached(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = prefs.getString(_key(uid));
      if (s == null) return empty;
      return SosContacts.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
    } catch (_) {
      return empty;
    }
  }

  /// Firestore'dan çözer ve önbelleğe yazar; hata olursa önbellekteki değer döner.
  /// [activeTrip] verilirse önce onun rehberi aranır.
  static Future<SosContacts> resolve(UserModel user, {TripModel? activeTrip}) async {
    final agencyId = user.agencyId ?? '';
    if (agencyId.isEmpty) return empty;
    var guideName = '', guidePhone = '', agencyName = '', agencyPhone = '';
    try {
      final tripIds = <String>{
        if (activeTrip != null) activeTrip.id,
        for (final t in [user.mekkeSeferiId, user.medineSeferiId])
          if ((t ?? '').isNotEmpty) t!,
      };
      outer:
      for (final tripId in tripIds) {
        for (final id in await TripRepository.instance.getTripManagerIds(tripId, agencyId: agencyId)) {
          final m = await UserRepository.instance.getUserById(id);
          if (m != null && m.userTel.trim().isNotEmpty) {
            guideName = m.userName;
            guidePhone = m.userTel.trim();
            break outer;
          }
        }
      }
    } catch (e) {
      debugPrint('SosContacts rehber: $e');
    }
    try {
      final a = await AgencyRepository.instance.getAgencyById(agencyId);
      agencyName = a?.name ?? '';
      agencyPhone = a?.phone?.trim() ?? '';
    } catch (e) {
      debugPrint('SosContacts acente: $e');
    }
    final old = await cached(user.id);
    final c = SosContacts(
      guideName: guidePhone.isEmpty ? old.guideName : guideName,
      guidePhone: guidePhone.isEmpty ? old.guidePhone : guidePhone,
      agencyName: agencyName.isEmpty ? old.agencyName : agencyName,
      agencyPhone: agencyPhone.isEmpty ? old.agencyPhone : agencyPhone,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(user.id), jsonEncode(c.toJson()));
    } catch (_) {}
    return c;
  }
}
