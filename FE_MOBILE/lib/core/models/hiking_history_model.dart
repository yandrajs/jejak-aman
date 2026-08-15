class HikingHistoryModel {
  const HikingHistoryModel({
    required this.id,
    required this.mountainName,
    required this.startedAt,
    this.endedAt,
    this.distanceKm = 0,
    this.elevationGain = 0,
    this.durationHours = 0,
    this.mode = 'solo',
    this.status = 'completed',
  });

  final String id;
  final String mountainName;
  final DateTime startedAt;
  final DateTime? endedAt;
  final double distanceKm;
  final double elevationGain;
  final double durationHours;
  final String mode;
  final String status;

  factory HikingHistoryModel.fromJson(Map<String, dynamic> json) =>
      HikingHistoryModel(
        id: json['id'] as String,
        mountainName: json['mountain_name'] as String,
        startedAt: DateTime.parse(json['started_at'] as String),
        endedAt: json['ended_at'] != null
            ? DateTime.parse(json['ended_at'] as String)
            : null,
        distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0,
        elevationGain: (json['elevation_gain'] as num?)?.toDouble() ?? 0,
        durationHours: (json['duration_hours'] as num?)?.toDouble() ?? 0,
        mode: json['mode'] as String? ?? 'solo',
        status: json['status'] as String? ?? 'completed',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'mountain_name': mountainName,
        'started_at': startedAt.toIso8601String(),
        'ended_at': endedAt?.toIso8601String(),
        'distance_km': distanceKm,
        'elevation_gain': elevationGain,
        'duration_hours': durationHours,
        'mode': mode,
        'status': status,
      };
}

class TripModel {
  const TripModel({
    required this.id,
    required this.mountainId,
    required this.mountainName,
    required this.mode,
    this.estimatedDurationHours = 0,
    this.emergencyContacts = const [],
    this.status = 'active',
    this.startedAt,
  });

  final String id;
  final String mountainId;
  final String mountainName;
  final String mode;
  final double estimatedDurationHours;
  final List<String> emergencyContacts;
  final String status;
  final DateTime? startedAt;

  factory TripModel.fromJson(Map<String, dynamic> json) => TripModel(
        id: json['id'] as String,
        mountainId: json['mountain_id'] as String,
        mountainName: json['mountain_name'] as String,
        mode: json['mode'] as String,
        estimatedDurationHours:
            (json['estimated_duration_hours'] as num?)?.toDouble() ?? 0,
        emergencyContacts: (json['emergency_contacts'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        status: json['status'] as String? ?? 'active',
        startedAt: json['started_at'] != null
            ? DateTime.parse(json['started_at'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'mountain_id': mountainId,
        'mountain_name': mountainName,
        'mode': mode,
        'estimated_duration_hours': estimatedDurationHours,
        'emergency_contacts': emergencyContacts,
        'status': status,
        'started_at': startedAt?.toIso8601String(),
      };
}
