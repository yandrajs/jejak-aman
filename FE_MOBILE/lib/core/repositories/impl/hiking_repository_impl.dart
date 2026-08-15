import '../../models/hiking_history_model.dart';
import '../../models/mountain_model.dart';
import '../../network/api_client.dart';
import '../../network/api_endpoints.dart';
import '../hiking_repository.dart';

class HikingRepositoryImpl implements HikingRepository {
  HikingRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<List<MountainModel>> getMountains() async {
    final response = await _api.get(ApiEndpoints.mountains);
    final list = response.data as List<dynamic>;
    return list
        .map((e) => MountainModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<MountainModel> getMountainDetail(String id) async {
    final response = await _api.get(ApiEndpoints.mountainDetail(id));
    return MountainModel.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<List<TrailModel>> getTrails(String mountainId) async {
    final response = await _api.get(ApiEndpoints.mountainTrails(mountainId));
    final list = response.data as List<dynamic>;
    return list
        .map((e) => TrailModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<int?> firstActiveRouteId() async {
    final response = await _api.get(ApiEndpoints.mountains);
    final raw = response.data;
    final list = raw is Map
        ? (raw['data'] is List ? raw['data'] as List<dynamic> : const [])
        : (raw is List ? raw : const []);
    for (final mountain in list) {
      final m = mountain is Map
          ? Map<String, dynamic>.from(mountain)
          : <String, dynamic>{};
      final routes = m['routes'];
      if (routes is List && routes.isNotEmpty) {
        final first = Map<String, dynamic>.from(routes.first as Map);
        final id = first['id'];
        if (id is int) return id;
        if (id is num) return id.toInt();
        if (id is String) {
          final parsed = int.tryParse(id);
          if (parsed != null) return parsed;
        }
      }
    }
    return null;
  }

  @override
  Future<TripModel> startSoloTrip(Map<String, dynamic> data) async {
    final response = await _api.post(ApiEndpoints.trips, data: data);
    return TripModel.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<TripModel?> getActiveTrip() async {
    final response = await _api.get(ApiEndpoints.activeTrip);
    if (response.data == null) return null;
    return TripModel.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<void> submitSafetyCheck(String tripId, {required bool isSafe}) async {
    await _api.post(
      ApiEndpoints.safetyCheck(tripId),
      data: {'is_safe': isSafe},
    );
  }

  @override
  Future<List<HikingHistoryModel>> getHistory() async {
    final response = await _api.get(ApiEndpoints.history);
    final list = response.data as List<dynamic>;
    return list
        .map((e) => HikingHistoryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<HikingHistoryModel> getHistoryDetail(String id) async {
    final response = await _api.get(ApiEndpoints.historyDetail(id));
    return HikingHistoryModel.fromJson(response.data as Map<String, dynamic>);
  }
}
