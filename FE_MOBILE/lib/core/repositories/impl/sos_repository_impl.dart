import '../../models/sos_alert_model.dart';
import '../../network/api_client.dart';
import '../../network/api_endpoints.dart';
import '../sos_repository.dart';

class SosRepositoryImpl implements SosRepository {
  SosRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<SosAlertModel> triggerSos(Map<String, dynamic> data) async {
    final response = await _api.post(ApiEndpoints.sos, data: data);
    return SosAlertModel.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<void> cancelSos(String id) async {
    await _api.patch(ApiEndpoints.sosDetail(id), data: {'status': 'cancelled'});
  }

  @override
  Future<List<SosAlertModel>> getActiveAlerts() async {
    final response = await _api.get(
      ApiEndpoints.sos,
      queryParameters: {'status': 'active'},
    );
    final list = response.data as List<dynamic>;
    return list
        .map((e) => SosAlertModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
