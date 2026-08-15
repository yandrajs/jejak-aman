import '../models/hiking_history_model.dart';
import '../models/mountain_model.dart';

abstract class HikingRepository {
  Future<List<MountainModel>> getMountains();
  Future<MountainModel> getMountainDetail(String id);
  Future<List<TrailModel>> getTrails(String mountainId);
  Future<int?> firstActiveRouteId();
  Future<TripModel> startSoloTrip(Map<String, dynamic> data);
  Future<TripModel?> getActiveTrip();
  Future<void> submitSafetyCheck(String tripId, {required bool isSafe});
  Future<List<HikingHistoryModel>> getHistory();
  Future<HikingHistoryModel> getHistoryDetail(String id);
}
