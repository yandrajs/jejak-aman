enum SosAlertType { manual, outOfRange, lowBattery, noCheckIn, fallDetected }

enum SosAlertStatus { active, resolved, cancelled }

class SosAlertModel {
  const SosAlertModel({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.type,
    this.status = SosAlertStatus.active,
    this.latitude,
    this.longitude,
    this.message,
    this.createdAt,
  });

  final String id;
  final String memberId;
  final String memberName;
  final SosAlertType type;
  final SosAlertStatus status;
  final double? latitude;
  final double? longitude;
  final String? message;
  final DateTime? createdAt;

  factory SosAlertModel.fromJson(Map<String, dynamic> json) => SosAlertModel(
        id: json['id'] as String,
        memberId: json['member_id'] as String,
        memberName: json['member_name'] as String,
        type: _typeFromString(json['type'] as String? ?? 'manual'),
        status: _statusFromString(json['status'] as String? ?? 'active'),
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        message: json['message'] as String?,
        createdAt: json['created_at'] != null
            ? DateTime.parse(json['created_at'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'member_id': memberId,
        'member_name': memberName,
        'type': type.name,
        'status': status.name,
        'latitude': latitude,
        'longitude': longitude,
        'message': message,
        'created_at': createdAt?.toIso8601String(),
      };

  static SosAlertType _typeFromString(String value) {
    switch (value) {
      case 'out_of_range':
        return SosAlertType.outOfRange;
      case 'low_battery':
        return SosAlertType.lowBattery;
      case 'no_check_in':
        return SosAlertType.noCheckIn;
      case 'fall_detected':
        return SosAlertType.fallDetected;
      default:
        return SosAlertType.manual;
    }
  }

  static SosAlertStatus _statusFromString(String value) {
    switch (value) {
      case 'resolved':
        return SosAlertStatus.resolved;
      case 'cancelled':
        return SosAlertStatus.cancelled;
      default:
        return SosAlertStatus.active;
    }
  }

  String get typeLabel {
    switch (type) {
      case SosAlertType.manual:
        return 'SOS Manual';
      case SosAlertType.outOfRange:
        return 'Di Luar Jangkauan';
      case SosAlertType.lowBattery:
        return 'Baterai Rendah';
      case SosAlertType.noCheckIn:
        return 'Tidak Check-in';
      case SosAlertType.fallDetected:
        return 'Deteksi Jatuh';
    }
  }
}
