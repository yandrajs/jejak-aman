/// Compact BLE payloads for group peer communication.
abstract final class BleMessageCodec {
  static const locationPrefix = 'LOC|';
  static const disconnectPrefix = 'DISC|';
  static const sessionEndPrefix = 'SESSION_END|';
  static const safeCheckPrefix = 'OK|';
  static const sosPrefix = 'SOS|';

  static String location({
    required String deviceId,
    required double latitude,
    required double longitude,
    required DateTime timestamp,
    required int userId,
    required String sessionId,
  }) {
    return '$locationPrefix$deviceId|$userId|$sessionId|$latitude|$longitude|${timestamp.toUtc().toIso8601String()}';
  }

  static String disconnect({
    required String deviceId,
    required DateTime timestamp,
  }) {
    return '$disconnectPrefix$deviceId|${timestamp.toUtc().toIso8601String()}';
  }

  static String sessionEnd({
    required String groupId,
    required DateTime timestamp,
  }) {
    return '$sessionEndPrefix$groupId|${timestamp.toUtc().toIso8601String()}';
  }

  /// "Saya Aman" check-in broadcast from [deviceId] at [timestamp].
  static String safeCheck({
    required String deviceId,
    required DateTime timestamp,
  }) {
    return '$safeCheckPrefix$deviceId|${timestamp.toUtc().toIso8601String()}';
  }

  /// SOS signal broadcast from [deviceId] for [userId] at [timestamp].
  /// userId dimuat agar penerima dapat mengidentifikasi pengirim via userId
  /// (bukan hanya deviceId) — mencegah SOS ditolak saat deviceId belum sinkron.
  static String sos({
    required String deviceId,
    required int userId,
    required DateTime timestamp,
  }) {
    return '$sosPrefix$deviceId|$userId|${timestamp.toUtc().toIso8601String()}';
  }

  static BlePeerMessage? parse(String raw) {
    final text = raw.trim();
    if (text.startsWith(locationPrefix)) {
      final parts = text.substring(locationPrefix.length).split('|');
      if (parts.length < 6) return null;
      final ts = DateTime.tryParse(parts[5]);
      if (ts == null) return null;
      final lat = double.tryParse(parts[3]);
      final lng = double.tryParse(parts[4]);
      if (lat == null || lng == null) return null;
      return BlePeerMessage.location(
        deviceId: parts[0],
        userId: int.tryParse(parts[1]) ?? 0,
        sessionId: parts[2],
        latitude: lat,
        longitude: lng,
        timestamp: ts.toLocal(),
      );
    }
    if (text.startsWith(disconnectPrefix)) {
      final parts = text.substring(disconnectPrefix.length).split('|');
      if (parts.length < 2) return null;
      final ts = DateTime.tryParse(parts[1]);
      if (ts == null) return null;
      return BlePeerMessage.disconnect(
        deviceId: parts[0],
        timestamp: ts.toLocal(),
      );
    }
    if (text.startsWith(sessionEndPrefix)) {
      final parts = text.substring(sessionEndPrefix.length).split('|');
      if (parts.length < 2) return null;
      final ts = DateTime.tryParse(parts[1]);
      if (ts == null) return null;
      return BlePeerMessage.sessionEnd(
        groupId: parts[0],
        timestamp: ts.toLocal(),
      );
    }
    if (text.startsWith(safeCheckPrefix)) {
      final parts = text.substring(safeCheckPrefix.length).split('|');
      if (parts.length < 2) return null;
      final ts = DateTime.tryParse(parts[1]);
      if (ts == null) return null;
      return BlePeerMessage.safeCheck(
        deviceId: parts[0],
        timestamp: ts.toLocal(),
      );
    }
    if (text.startsWith(sosPrefix)) {
      final parts = text.substring(sosPrefix.length).split('|');
      if (parts.length < 3) return null;
      final ts = DateTime.tryParse(parts[2]);
      if (ts == null) return null;
      return BlePeerMessage.sos(
        deviceId: parts[0],
        userId: int.tryParse(parts[1]) ?? 0,
        timestamp: ts.toLocal(),
      );
    }
    return null;
  }
}

enum BlePeerMessageType { location, disconnect, sessionEnd, safeCheck, sos }

class BlePeerMessage {
  const BlePeerMessage._({
    required this.type,
    required this.deviceId,
    this.userId,
    this.sessionId,
    this.latitude,
    this.longitude,
    required this.timestamp,
  });

  factory BlePeerMessage.location({
    required String deviceId,
    required int userId,
    required String sessionId,
    required double latitude,
    required double longitude,
    required DateTime timestamp,
  }) => BlePeerMessage._(
    type: BlePeerMessageType.location,
    deviceId: deviceId,
    userId: userId,
    sessionId: sessionId,
    latitude: latitude,
    longitude: longitude,
    timestamp: timestamp,
  );

  factory BlePeerMessage.disconnect({
    required String deviceId,
    required DateTime timestamp,
  }) => BlePeerMessage._(
    type: BlePeerMessageType.disconnect,
    deviceId: deviceId,
    timestamp: timestamp,
  );

  factory BlePeerMessage.sessionEnd({
    required String groupId,
    required DateTime timestamp,
  }) => BlePeerMessage._(
    type: BlePeerMessageType.sessionEnd,
    deviceId: groupId,
    sessionId: groupId,
    timestamp: timestamp,
  );

  factory BlePeerMessage.safeCheck({
    required String deviceId,
    required DateTime timestamp,
  }) => BlePeerMessage._(
    type: BlePeerMessageType.safeCheck,
    deviceId: deviceId,
    timestamp: timestamp,
  );

  factory BlePeerMessage.sos({
    required String deviceId,
    required int userId,
    required DateTime timestamp,
  }) => BlePeerMessage._(
    type: BlePeerMessageType.sos,
    deviceId: deviceId,
    userId: userId,
    timestamp: timestamp,
  );

  final BlePeerMessageType type;
  final String deviceId;
  final int? userId;
  final String? sessionId;
  final double? latitude;
  final double? longitude;
  final DateTime timestamp;
}
