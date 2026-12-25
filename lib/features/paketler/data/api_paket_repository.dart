import 'dart:convert';

import '../../../core/backend/api_client.dart';
import '../../../core/backend/realtime_hub.dart';
import 'paket_repository.dart';

/// `GET /v1/public/paketler` (girişsiz); değişiklikler `content:paketler` kanalından.
class ApiPaketRepository implements PaketRepository {
  ApiPaketRepository({ApiClient? client, RealtimeHub? hub}) : _client = client, _hub = hub;

  final ApiClient? _client;
  final RealtimeHub? _hub;
  ApiClient get _api => _client ?? ApiClient.instance;
  RealtimeHub get _rt => _hub ?? RealtimeHub.instance;

  Future<List<Map<String, dynamic>>> getir() async =>
      ApiClient.asList(await _api.getCached('/public/paketler', auth: false));

  @override
  Stream<List<Map<String, dynamic>>> izle() =>
      _rt.refreshing(['content:paketler'], getir, equals: (a, b) => jsonEncode(a) == jsonEncode(b));
}
