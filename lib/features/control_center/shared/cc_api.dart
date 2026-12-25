import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/backend_config.dart';

/// Kontrol Merkezi API kipi ortak yardımcıları (`BACKEND_API_FEATURES` içinde `controlCenter`).
class CcApi {
  CcApi._();

  static bool get on => BackendConfig.usesApi(BackendFeature.controlCenter);
  @visibleForTesting
  static ApiClient? debugClient;
  static ApiClient get c => debugClient ?? ApiClient.instance;

  /// `{items: [...]}` yanıtı.
  static Future<List<Map<String, dynamic>>> items(String path, {Map<String, Object?>? query}) async =>
      ApiClient.asList((await c.getMap(path, query: query))['items']);
}

/// Gerçek zamanlı kanalı olmayan liste: abone olunca yükler, [bump] çağrılınca (yazma sonrası)
/// ve [period] dolunca yeniden yükler.
class CcRefresher {
  CcRefresher({this.period = const Duration(minutes: 1)});

  final Duration period;
  final _bump = StreamController<void>.broadcast();

  void bump() => _bump.add(null);

  Stream<T> watch<T>(Future<T> Function() fetch) {
    late StreamController<T> out;
    StreamSubscription<void>? sub;
    Timer? timer;
    var busy = false;
    Future<void> load() async {
      if (busy) return;
      busy = true;
      try {
        final v = await fetch();
        if (!out.isClosed) out.add(v);
      } catch (e, st) {
        if (!out.isClosed) out.addError(e, st);
      } finally {
        busy = false;
      }
    }

    out = StreamController<T>(
      onListen: () {
        sub = _bump.stream.listen((_) => load());
        timer = Timer.periodic(period, (_) => load());
        load();
      },
      onCancel: () async {
        timer?.cancel();
        await sub?.cancel();
      },
    );
    return out.stream;
  }
}
