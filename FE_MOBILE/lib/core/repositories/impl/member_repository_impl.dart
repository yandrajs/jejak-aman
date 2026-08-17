import '../../models/member_model.dart';
import '../../models/sos_alert_model.dart';
import '../../network/api_client.dart';
import '../../network/api_endpoints.dart';
import '../member_repository.dart';

class MemberRepositoryImpl implements MemberRepository {
  MemberRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<List<MemberModel>> getGroupMembers(String groupId) async {
    final response = await _api.get(ApiEndpoints.groupMembers(groupId));
    final raw = response.data;
    final list = raw is Map
        ? (raw['data'] as List<dynamic>? ?? const [])
        : (raw as List<dynamic>);
    return list
        .map((e) => MemberModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<MemberModel> getMemberDetail(String groupId, String memberId) async {
    final response = await _api.get(
      '${ApiEndpoints.groupMembers(groupId)}/$memberId',
    );
    final raw = response.data;
    return MemberModel.fromJson(
      Map<String, dynamic>.from(
        raw is Map && raw['data'] is Map ? raw['data'] as Map : raw as Map,
      ),
    );
  }

  @override
  Future<Map<String, dynamic>> createGroup(Map<String, dynamic> data) async {
    final response = await _api.post(ApiEndpoints.groups, data: data);
    final raw = response.data;
    return Map<String, dynamic>.from(
      raw is Map && raw['data'] is Map ? raw['data'] as Map : raw as Map,
    );
  }

  @override
  Future<Map<String, dynamic>> createExpedition({
    required int routeId,
    required String mode,
  }) async {
    final response = await _api.post(
      'expeditions',
      data: {'route_id': routeId, 'mode': mode},
    );
    final raw = response.data;
    return Map<String, dynamic>.from(
      raw is Map && raw['data'] is Map ? raw['data'] as Map : raw as Map,
    );
  }

  @override
  Future<Map<String, dynamic>> joinGroup(String code) async {
    final response = await _api.post(
      ApiEndpoints.joinGroup,
      data: {'code': code},
    );
    final raw = response.data;
    return Map<String, dynamic>.from(
      raw is Map && raw['data'] is Map ? raw['data'] as Map : raw as Map,
    );
  }

  @override
  Future<Map<String, dynamic>> getGroup(String id) async {
    final response = await _api.get(ApiEndpoints.groupDetail(id));
    final raw = response.data;
    return Map<String, dynamic>.from(
      raw is Map && raw['data'] is Map ? raw['data'] as Map : raw as Map,
    );
  }

  @override
  Future<Map<String, dynamic>> startGroupSession(String id) async {
    final response = await _api.post(ApiEndpoints.startGroupSession(id));
    final raw = response.data;
    return Map<String, dynamic>.from(
      raw is Map && raw['data'] is Map ? raw['data'] as Map : raw as Map,
    );
  }

  @override
  Future<Map<String, dynamic>> finishGroupSession(String id) async {
    final response = await _api.post(ApiEndpoints.finishGroupSession(id));
    final raw = response.data;
    return Map<String, dynamic>.from(
      raw is Map && raw['data'] is Map ? raw['data'] as Map : raw as Map,
    );
  }

  @override
  Future<void> leaveGroup(String id) async {
    await _api.delete(ApiEndpoints.leaveGroup(id));
  }

  @override
  Future<void> updateLocation(
    String groupId, {
    required double latitude,
    required double longitude,
    required DateTime recordedAt,
  }) async {
    await _api.post(
      ApiEndpoints.groupLocation(groupId),
      data: {
        'latitude': latitude,
        'longitude': longitude,
        'recorded_at': recordedAt.toIso8601String(),
      },
    );
  }

  @override
  Future<void> registerDevice(String deviceId) =>
      _api.put(ApiEndpoints.profile, data: {'device_id': deviceId});

  @override
  Future<void> reportGroupSos(
    String groupId, {
    double? latitude,
    double? longitude,
    DateTime? recordedAt,
  }) async {
    await _api.post(
      ApiEndpoints.groupSos(groupId),
      data: {
        'latitude': latitude,
        'longitude': longitude,
        'recorded_at': recordedAt?.toIso8601String(),
      },
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getGroupSos(String groupId) async {
    final response = await _api.get(ApiEndpoints.groupSos(groupId));
    final raw = response.data;
    final list = raw is Map
        ? (raw['data'] as List<dynamic>? ?? const [])
        : (raw as List<dynamic>);
    return list
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  @override
  Future<List<SosAlertModel>> getGroupAlerts(String groupId) async {
    final response = await _api.get(ApiEndpoints.groupAlerts(groupId));
    final list = response.data as List<dynamic>;
    return list
        .map((e) => SosAlertModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
