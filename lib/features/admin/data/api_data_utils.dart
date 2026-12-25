import '../../../core/backend/api_client.dart';

/// P1 API repository'lerinin ortak yardımcıları (API_SOZLESME §7).
class ApiData {
  ApiData._();

  /// Sunucunun ISO-8601 (UTC) zamanlarını yerel [DateTime]'a çevirir; modeller Firestore'daki gibi
  /// yerel saat görür (`Timestamp.toDate()` ile aynı).
  static Map<String, dynamic> localDates(Map<String, dynamic> m, [List<String> keys = const ['created_at', 'updated_at']]) {
    final out = Map<String, dynamic>.from(m);
    for (final k in keys) {
      final v = out[k];
      if (v is String && v.isNotEmpty) out[k] = DateTime.tryParse(v)?.toLocal();
    }
    return out;
  }

  /// Gövde için: [DateTime] → UTC ISO-8601 (sonu `Z`), boş metin korunur.
  static Object? jsonValue(Object? v) => v is DateTime ? v.toUtc().toIso8601String() : v;

  static Map<String, dynamic> body(Map<String, Object?> m) => {for (final e in m.entries) e.key: jsonValue(e.value)};

  /// Kimliği yol parçası olarak güvenli kodlar.
  static String seg(String id) => Uri.encodeComponent(id);

  /// `{key: {...}}` yanıtından nesneyi alır.
  static Map<String, dynamic> obj(Object? res, String key) {
    final m = ApiClient.asMap(res);
    return ApiClient.asMap(m[key]);
  }

  /// 404'ü null'a çevirir.
  static Future<T?> orNull<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }
}
