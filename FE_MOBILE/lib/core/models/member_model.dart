import 'ble_status.dart';

class MemberModel {
  const MemberModel({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.distanceMeters = 0,
    this.batteryLevel = 100,
    this.bleStatus = BleStatus.connected,
    this.lastPing,
    this.latitude,
    this.longitude,
    this.role = 'member',
  });

  final String id;
  final String name;
  final String? avatarUrl;
  final double distanceMeters;
  final int batteryLevel;
  final BleStatus bleStatus;
  final DateTime? lastPing;
  final double? latitude;
  final double? longitude;
  final String role;

  factory MemberModel.fromJson(Map<String, dynamic> json) => MemberModel(
        id: json['id'] as String,
        name: json['name'] as String,
        avatarUrl: json['avatar_url'] as String?,
        distanceMeters: (json['distance_meters'] as num?)?.toDouble() ?? 0,
        batteryLevel: json['battery_level'] as int? ?? 100,
        bleStatus: BleStatus.fromString(json['ble_status'] as String? ?? 'connected'),
        lastPing: json['last_ping'] != null
            ? DateTime.parse(json['last_ping'] as String)
            : null,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        role: json['role'] as String? ?? 'member',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'avatar_url': avatarUrl,
        'distance_meters': distanceMeters,
        'battery_level': batteryLevel,
        'ble_status': bleStatus.name,
        'last_ping': lastPing?.toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'role': role,
      };
}

class HikerModel {
  const HikerModel({
    required this.id,
    required this.userId,
    required this.tripId,
    this.elevation = 0,
    this.latitude,
    this.longitude,
    this.speed = 0,
    this.isSafe = true,
    this.lastSafetyCheck,
  });

  final String id;
  final String userId;
  final String tripId;
  final double elevation;
  final double? latitude;
  final double? longitude;
  final double speed;
  final bool isSafe;
  final DateTime? lastSafetyCheck;

  factory HikerModel.fromJson(Map<String, dynamic> json) => HikerModel(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        tripId: json['trip_id'] as String,
        elevation: (json['elevation'] as num?)?.toDouble() ?? 0,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        speed: (json['speed'] as num?)?.toDouble() ?? 0,
        isSafe: json['is_safe'] as bool? ?? true,
        lastSafetyCheck: json['last_safety_check'] != null
            ? DateTime.parse(json['last_safety_check'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'trip_id': tripId,
        'elevation': elevation,
        'latitude': latitude,
        'longitude': longitude,
        'speed': speed,
        'is_safe': isSafe,
        'last_safety_check': lastSafetyCheck?.toIso8601String(),
      };
}
