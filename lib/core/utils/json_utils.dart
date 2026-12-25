/// API (JSON) alanlarını güvenle çevirme yardımcıları. Firestore'daki `firestore_utils.dart`
/// karşılığıdır; API yanıtında tarihler ISO-8601 metindir (`2026-12-25T10:00:00Z`).
library;

DateTime? jsonDate(Object? v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  if (v is String) return v.isEmpty ? null : DateTime.tryParse(v)?.toLocal();
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  return null;
}

String? jsonDateOut(DateTime? d) => d?.toUtc().toIso8601String();

String jsonStr(Object? v, [String fallback = '']) => v == null ? fallback : v.toString();

/// Boş metni null sayar (Firestore'daki `''` alanları ve SQL NULL eşlemesi).
String? jsonStrOrNull(Object? v) {
  final s = v?.toString();
  return (s == null || s.isEmpty) ? null : s;
}

int jsonInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

double jsonDouble(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

bool jsonBool(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return fallback;
}

Map<String, dynamic> jsonMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<String> jsonStrList(Object? v) => v is List
    ? [
        for (final e in v)
          if (e != null) e.toString(),
      ]
    : const [];
