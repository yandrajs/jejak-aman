import '../../data/models/safety_models.dart';

/// Maps Laravel group membership payloads to local safety member state.
abstract final class GroupMemberMapper {
  static GroupMemberSafety fromApiMember(
    Map<String, dynamic> raw, {
    required String? localUserId,
    GroupMemberSafety? previous,
  }) {
    final user = raw['user'] is Map
        ? Map<String, dynamic>.from(raw['user'] as Map)
        : raw;
    final userId = '${user['id'] ?? raw['user_id'] ?? ''}';
    final memberId = '${raw['id'] ?? userId}';
    final isLocal = userId == localUserId;
    final deviceId = user['device_id']?.toString() ?? previous?.deviceId;
    final role = '${raw['role'] ?? 'member'}';

    // Remote location from backend group state (source of truth for group view).
    final remote = _remoteLocation(raw);

    return GroupMemberSafety(
      id: memberId,
      userId: userId,
      name: '${user['name'] ?? 'Anggota'}',
      battery: previous?.battery ?? (raw['battery'] as num?)?.toInt() ?? 0,
      distanceMeters: previous?.distanceMeters ?? 0,
      status: isLocal
          ? SafetyStatus.safe
          : previous?.status ?? SafetyStatus.unknown,
      lastDetected:
          previous?.lastDetected ?? DateTime.fromMillisecondsSinceEpoch(0),
      lastLocation: remote?.location ?? previous?.lastLocation,
      lastLocationAt: remote?.at ?? previous?.lastLocationAt,
      isLocal: isLocal,
      isLeader: role == 'leader',
      deviceId: deviceId,
    );
  }

  /// Parses backend location fields (when present) from a group_member payload.
  /// Laravel serializes `decimal:7` casts as STRINGS (e.g. "-6.1234567"), so
  /// both `num` and `String` inputs are accepted. Returns null when the member
  /// has no reported location yet, so callers can distinguish "never located"
  /// from "location expired".
  static ({GpsPoint location, DateTime at})? _remoteLocation(
    Map<String, dynamic> raw,
  ) {
    final latitude = _toDouble(raw['last_latitude']);
    final longitude = _toDouble(raw['last_longitude']);
    if (latitude == null || longitude == null) return null;
    final atRaw = raw['last_location_at']?.toString();
    final at = atRaw == null || atRaw.isEmpty
        ? DateTime.now()
        : DateTime.tryParse(atRaw);
    if (at == null) return null;
    return (
      location: GpsPoint(
        latitude: latitude,
        longitude: longitude,
        timestamp: at,
      ),
      at: at,
    );
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String && value.trim().isNotEmpty) {
      return double.tryParse(value.trim());
    }
    return null;
  }

  static List<GroupMemberSafety> fromApiMembers(
    List<dynamic> rawMembers, {
    required String? localUserId,
    Map<String, GroupMemberSafety>? previousById,
  }) {
    return rawMembers.map((raw) {
      final member = Map<String, dynamic>.from(raw as Map);
      final user = member['user'] is Map
          ? Map<String, dynamic>.from(member['user'] as Map)
          : member;
      final memberId = '${member['id'] ?? user['id']}';
      final userId = '${user['id'] ?? member['user_id'] ?? ''}';
      final prev = previousById?[memberId] ?? previousById?[userId];
      return fromApiMember(member, localUserId: localUserId, previous: prev);
    }).toList();
  }

  static String? memberIdForDeviceId(
    List<GroupMemberSafety> members,
    String deviceId, {
    int? userId,
  }) {
    if (deviceId.isEmpty && (userId == null || userId <= 0)) return null;
    for (final member in members) {
      if (member.isLocal) continue;
      if (deviceId.isNotEmpty && member.deviceId == deviceId) return member.id;
      if (userId != null && userId > 0 && member.userId == userId.toString()) {
        return member.id;
      }
    }
    return null;
  }
}
