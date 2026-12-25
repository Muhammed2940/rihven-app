import '../../../core/backend/api_client.dart';
import '../models/agency_model.dart';
import 'agency_repository.dart';
import 'api_data_utils.dart';

/// [AgencyRepository]'nin PHP API uygulaması (`/v1/agencies`, API_SOZLESME §7.2).
class ApiAgencyRepository implements AgencyRepository {
  ApiAgencyRepository({ApiClient? client}) : _client = client;

  final ApiClient? _client;
  ApiClient get _api => _client ?? ApiClient.instance;

  static AgencyModel _model(Map<String, dynamic> m) => AgencyModel.fromJson(ApiData.localDates(m));

  @override
  Future<List<AgencyModel>> getAgencies() async => (await _api.getList('/agencies')).map(_model).toList();

  @override
  Future<AgencyModel?> getAgencyById(String id) =>
      ApiData.orNull(() async => _model(ApiData.obj(await _api.get('/agencies/${ApiData.seg(id)}'), 'agency')));

  @override
  Future<String> createAgency(AgencyModel agency) async {
    final res = await _api.post('/agencies', body: {
      'name': agency.name,
      'description': agency.description,
      'phone': agency.phone,
      'email': agency.email,
      'address': agency.address,
      'is_active': agency.isActive,
    });
    return ApiData.obj(res, 'agency')['id'].toString();
  }

  static const _editable = {'name', 'description', 'phone', 'email', 'address', 'is_active'};

  @override
  Future<void> updateAgency(String id, Map<String, dynamic> fields) async {
    final body = {
      for (final e in fields.entries)
        if (_editable.contains(e.key)) e.key: ApiData.jsonValue(e.value),
    };
    if (body.isEmpty) return;
    await _api.patch('/agencies/${ApiData.seg(id)}', body: body);
  }

  @override
  Future<void> deleteAgency(String id) => _api.delete('/agencies/${ApiData.seg(id)}');
}
