import '../models/member_model.dart';
import '../models/sos_alert_model.dart';

abstract class MemberRepository {
  Future<List<MemberModel>> getGroupMembers(String groupId);
  Future<MemberModel> getMemberDetail(String groupId, String memberId);
  Future<Map<String, dynamic>> createGroup(Map<String, dynamic> data);
  Future<Map<String, dynamic>> createExpedition({
    required int routeId,
    required String mode,
  });
  Future<Map<String, dynamic>> joinGroup(String code);
  Future<Map<String, dynamic>> getGroup(String id);
  Future<Map<String, dynamic>> startGroupSession(String id);
  Future<Map<String, dynamic>> finishGroupSession(String id);
  Future<void> leaveGroup(String id);
  Future<void> updateLocation(
    String groupId, {
    required double latitude,
    required double longitude,
    required DateTime recordedAt,
  });
  Future<void> reportGroupSos(
    String groupId, {
    double? latitude,
    double? longitude,
    DateTime? recordedAt,
  });
  Future<List<Map<String, dynamic>>> getGroupSos(String groupId);
  Future<void> registerDevice(String deviceId);
  Future<List<SosAlertModel>> getGroupAlerts(String groupId);
}
