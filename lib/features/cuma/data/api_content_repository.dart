import 'dart:convert';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import 'content_repository.dart';

/// `GET/PUT /v1/content/{path}`; canlı izleme `content:<path>` kanalıyla ([RealtimeHub.refreshing]).
class ApiContentRepository implements ContentRepository {
  ApiContentRepository({ApiClient? client, RealtimeHub? hub}) : _client = client, _hub = hub;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  ApiClient get _api => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  static String _p(String path) => '/content/${Uri.encodeComponent(path)}';

  @override
  Future<Map<String, dynamic>?> get(String path) async {
    final j = ApiClient.asMap(await _api.getCached(_p(path)));
    final d = j['data'];
    return d is Map ? Map<String, dynamic>.from(d) : null;
  }

  @override
  Stream<Map<String, dynamic>?> watch(String path) =>
      _rt.refreshing(['content:$path'], () => get(path), equals: (a, b) => jsonEncode(a) == jsonEncode(b));

  @override
  Future<void> merge(String path, Map<String, dynamic> data) async {
    await _api.put(_p(path), body: {'data': data, 'merge': true});
  }
}
