import '../../features/telsiz/telsiz_config.dart';

/// Uygulamanın Cloudflare Worker sunucusu (server/telsiz-token-worker): telsiz token'ı
/// (`/token`) ve mağaza satın alma doğrulaması (`/purchase`).
///
/// Adres derlemede verilir (magaza.env.json): `UMRE_WORKER_URL` (ör.
/// `https://umre-telsiz-token.<hesap>.workers.dev`). Verilmezse `TELSIZ_TOKEN_ENDPOINT`'in
/// kökü kullanılır (ikisi aynı sunucudur).
class WorkerConfig {
  WorkerConfig._();

  static const String _base = String.fromEnvironment('UMRE_WORKER_URL');

  static String get baseUrl {
    final b = _base.trim();
    if (b.isNotEmpty) return b.endsWith('/') ? b.substring(0, b.length - 1) : b;
    final t = TelsizConfig.tokenEndpoint.trim();
    if (t.endsWith('/token')) return t.substring(0, t.length - '/token'.length);
    return t;
  }

  static bool get isConfigured => baseUrl.isNotEmpty;
  static String get purchaseEndpoint => '$baseUrl/purchase';
}
