enum HikingMode { solo, group }

enum SafetyStatus {
  unknown,
  safe,
  approaching,
  outOfRange,
  notDetected,
  warning,
}

enum GpsMode { real, mock }

enum HikingSafetyOutcome { safe, warning, critical }

extension SafetyStatusText on SafetyStatus {
  String get label => switch (this) {
    SafetyStatus.unknown => 'MENUNGGU KONEKSI',
    SafetyStatus.safe => 'AMAN',
    SafetyStatus.approaching => 'AMAN',
    SafetyStatus.outOfRange => 'TIDAK AMAN',
    SafetyStatus.notDetected => 'TIDAK AMAN',
    SafetyStatus.warning => 'PERLU PERHATIAN',
  };

  String get shortLabel => switch (this) {
    SafetyStatus.unknown => 'Menunggu koneksi',
    SafetyStatus.safe => 'Aman',
    SafetyStatus.approaching => 'Aman',
    SafetyStatus.outOfRange => 'Tidak aman',
    SafetyStatus.notDetected => 'Tidak aman',
    SafetyStatus.warning => 'Waspada',
  };

  String get connectionLabel => switch (this) {
    SafetyStatus.unknown => 'Menunggu koneksi',
    SafetyStatus.safe => 'Terhubung',
    SafetyStatus.approaching => 'Terhubung',
    SafetyStatus.outOfRange => 'Tidak aman',
    SafetyStatus.notDetected => 'Tidak aman',
    SafetyStatus.warning => 'Perlu perhatian',
  };

  bool get isUnsafe =>
      this == SafetyStatus.notDetected || this == SafetyStatus.outOfRange;

  bool get isWarning => this == SafetyStatus.warning;
}

extension HikingModeText on HikingMode {
  String get label => this == HikingMode.solo ? 'Solo' : 'Group';
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.username,
    required this.battery,
    required this.gpsActive,
    required this.safetyActive,
    required this.mode,
    required this.emergencyContact,
  });

  final String id;
  final String name;
  final String username;
  final int battery;
  final bool gpsActive;
  final bool safetyActive;
  final HikingMode mode;
  final EmergencyContact emergencyContact;
}

class EmergencyContact {
  const EmergencyContact({required this.name, required this.phone});
  final String name;
  final String phone;

  String get display => '$name · $phone';
}

class GpsPoint {
  const GpsPoint({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.altitude = 0,
    this.accuracy = 5,
    this.speedKmh = 0,
  });

  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final double altitude;
  final double accuracy;
  final double speedKmh;
}

class HikingSession {
  const HikingSession({
    required this.id,
    required this.mountainName,
    required this.mode,
    required this.startedAt,
    required this.duration,
    required this.distanceKm,
    required this.speedKmh,
    required this.altitudeM,
    required this.gpsActive,
    required this.battery,
    required this.safetyStatus,
    required this.track,
  });

  final String id;
  final String mountainName;
  final HikingMode mode;
  final DateTime startedAt;
  final Duration duration;
  final double distanceKm;
  final double speedKmh;
  final double altitudeM;
  final bool gpsActive;
  final int battery;
  final SafetyStatus safetyStatus;
  final List<GpsPoint> track;
}

class HikingGroup {
  const HikingGroup({
    required this.id,
    required this.name,
    required this.code,
    required this.members,
  });

  final String id;
  final String name;
  final String code;
  final List<GroupMemberSafety> members;

  int get memberCount => members.length;
  int get connectedCount =>
      members.where((m) => m.status != SafetyStatus.notDetected).length;
}

class GroupMemberSafety {
  const GroupMemberSafety({
    required this.id,
    required this.name,
    required this.battery,
    required this.distanceMeters,
    required this.status,
    required this.lastDetected,
    this.userId,
    this.gpsActive = true,
    this.isLocal = false,
    this.isLeader = false,
    this.deviceId,
    this.lastLocation,
    this.lastLocationAt,
  });

  final String id;
  final String? userId;
  final String name;
  final int battery;
  final double distanceMeters;
  final SafetyStatus status;
  final DateTime lastDetected;
  final bool gpsActive;
  final bool isLocal;
  final bool isLeader;
  final String? deviceId;
  final GpsPoint? lastLocation;
  final DateTime? lastLocationAt;

  GroupMemberSafety copyWith({
    int? battery,
    double? distanceMeters,
    SafetyStatus? status,
    DateTime? lastDetected,
    bool? gpsActive,
    bool? isLocal,
    bool? isLeader,
    String? deviceId,
    GpsPoint? lastLocation,
    DateTime? lastLocationAt,
  }) => GroupMemberSafety(
    id: id,
    userId: userId,
    name: name,
    battery: battery ?? this.battery,
    distanceMeters: distanceMeters ?? this.distanceMeters,
    status: status ?? this.status,
    lastDetected: lastDetected ?? this.lastDetected,
    gpsActive: gpsActive ?? this.gpsActive,
    isLocal: isLocal ?? this.isLocal,
    isLeader: isLeader ?? this.isLeader,
    deviceId: deviceId ?? this.deviceId,
    lastLocation: lastLocation ?? this.lastLocation,
    lastLocationAt: lastLocationAt ?? this.lastLocationAt,
  );

  String formatLastLocationAge(DateTime now) {
    if (lastLocationAt == null) {
      return isLocal ? 'Mengambil lokasi GPS...' : 'Belum ada lokasi';
    }
    final diff = now.difference(lastLocationAt!);
    if (diff.inMinutes < 1) return 'Lokasi terakhir baru saja';
    if (diff.inMinutes < 60) {
      return 'Lokasi terakhir ${diff.inMinutes} menit lalu';
    }
    return 'Lokasi terakhir ${diff.inHours} jam lalu';
  }
}

class HikingHistoryItem {
  const HikingHistoryItem({
    required this.id,
    required this.mountainName,
    required this.date,
    required this.duration,
    required this.distanceKm,
    required this.mode,
    required this.outcome,
    this.memberCount,
  });

  final String id;
  final String mountainName;
  final DateTime date;
  final Duration duration;
  final double distanceKm;
  final HikingMode mode;
  final HikingSafetyOutcome outcome;
  final int? memberCount;

  String get outcomeLabel => switch (outcome) {
    HikingSafetyOutcome.safe => 'Safe Return',
    HikingSafetyOutcome.warning => 'Warning',
    HikingSafetyOutcome.critical => 'Signal Lost',
  };
}

class MapRegion {
  const MapRegion({
    required this.id,
    required this.name,
    required this.sizeLabel,
    required this.downloaded,
    required this.isDemo,
    this.progress,
  });

  final String id;
  final String name;
  final String sizeLabel;
  final bool downloaded;
  final bool isDemo;
  final double? progress;
}

class SafetyEvent {
  const SafetyEvent({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.status,
  });

  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final SafetyStatus status;
}

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
}

/// Informasi SOS INCOMING dari member lain (via BLE). Hanya membawa data
/// pengirim — TIDAK pernah memicu `triggerSos()` (outgoing).
class IncomingSosAlert {
  const IncomingSosAlert({
    required this.memberId,
    required this.memberName,
    required this.receivedAt,
    this.userId,
    this.isLeader = false,
    this.latitude,
    this.longitude,
    this.lastLocationAt,
  });

  final String memberId;
  final String memberName;
  final String? userId;
  final bool isLeader;
  final DateTime receivedAt;
  final double? latitude;
  final double? longitude;
  final DateTime? lastLocationAt;

  bool get hasLocation => latitude != null && longitude != null;

  String get roleLabel => isLeader ? 'HOST' : 'MEMBER';
}

/// Satu event SOS ACTIVE dalam sebuah grup (dari backend `GET /groups/{id}/sos`).
/// Dipakai dashboard SOS untuk menampilkan daftar member yang sedang SOS.
class GroupSosEntry {
  const GroupSosEntry({
    required this.id,
    required this.memberName,
    required this.occurredAt,
    this.userId,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String memberName;
  final String? userId;
  final DateTime occurredAt;
  final double? latitude;
  final double? longitude;

  bool get hasLocation => latitude != null && longitude != null;
}
