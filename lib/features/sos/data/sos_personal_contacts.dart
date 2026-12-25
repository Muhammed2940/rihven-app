import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Kullanıcının kendi belirlediği acil durum kişileri (aile vb.). Yalnız telefonda tutulur;
/// sunucuya gönderilmez. SOS ekranında kullanıcı onayıyla SMS gönderilir.
class SosPersonalContact {
  final String name;
  final String phone;
  const SosPersonalContact(this.name, this.phone);

  Map<String, String> toJson() => {'n': name, 'p': phone};
}

class SosPersonalContacts {
  SosPersonalContacts._();

  static const maxContacts = 5;
  static String _key(String uid) => 'sos_personal_$uid';

  static Future<List<SosPersonalContact>> load(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = prefs.getString(_key(uid));
      if (s == null) return const [];
      return [
        for (final e in jsonDecode(s) as List)
          if (e is Map && e['p'] is String) SosPersonalContact('${e['n'] ?? ''}', e['p'] as String),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> save(String uid, List<SosPersonalContact> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(uid), jsonEncode(list.take(maxContacts).map((c) => c.toJson()).toList()));
  }
}
