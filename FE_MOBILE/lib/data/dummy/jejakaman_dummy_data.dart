import '../models/safety_models.dart';

/// Central dummy data layer — replace later with local DB / BLE / GPS.
abstract final class JejakAmanDummyData {
  static const userName = 'Raka Pratama';
  static const username = 'raka.pratama';
  static const groupName = 'Pendakian Papandayan';
  static const groupCode = 'JAK-4821';

  static const EmergencyContact emergencyContact = EmergencyContact(
    name: 'Sinta Pratama',
    phone: '081234567890',
  );

  /// UI-facing string for emergency contact.
  static String get emergencyContactLabel =>
      '${emergencyContact.name} · ${emergencyContact.phone}';

  static AppUser user() => AppUser(
        id: 'user-raka',
        name: userName,
        username: username,
        battery: 82,
        gpsActive: true,
        safetyActive: true,
        mode: HikingMode.group,
        emergencyContact: emergencyContact,
      );

  static List<GroupMemberSafety> members() {
    final now = DateTime.now();
    return [
      GroupMemberSafety(
        id: 'raka',
        name: 'Raka Pratama',
        battery: 82,
        distanceMeters: 0,
        status: SafetyStatus.safe,
        lastDetected: now,
      ),
      GroupMemberSafety(
        id: 'andi',
        name: 'Andi Saputra',
        battery: 74,
        distanceMeters: 3.2,
        status: SafetyStatus.safe,
        lastDetected: now,
      ),
      GroupMemberSafety(
        id: 'budi',
        name: 'Budi Ramadhan',
        battery: 56,
        distanceMeters: 18.4,
        status: SafetyStatus.outOfRange,
        lastDetected: now.subtract(const Duration(minutes: 2)),
      ),
      GroupMemberSafety(
        id: 'citra',
        name: 'Citra Lestari',
        battery: 31,
        distanceMeters: 31,
        status: SafetyStatus.notDetected,
        lastDetected: now.subtract(const Duration(minutes: 12)),
      ),
    ];
  }

  static HikingGroup group() => HikingGroup(
        id: 'group-papandayan',
        name: groupName,
        code: groupCode,
        members: members(),
      );

  /// Public hiking area around Gunung Papandayan (not personal locations).
  static List<GpsPoint> trackPoints() {
    final base = DateTime.now().subtract(const Duration(hours: 3, minutes: 24));
    const coords = [
      (-7.3191, 107.7314, 1800.0, 2.1),
      (-7.3202, 107.7328, 1850.0, 2.3),
      (-7.3215, 107.7341, 1920.0, 2.4),
      (-7.3228, 107.7355, 1980.0, 2.6),
      (-7.3240, 107.7368, 2050.0, 2.5),
      (-7.3255, 107.7380, 2120.0, 2.4),
      (-7.3268, 107.7392, 2180.0, 2.3),
    ];
    return [
      for (var i = 0; i < coords.length; i++)
        GpsPoint(
          latitude: coords[i].$1,
          longitude: coords[i].$2,
          altitude: coords[i].$3,
          speedKmh: coords[i].$4,
          timestamp: base.add(Duration(minutes: i * 28)),
        ),
    ];
  }

  static HikingSession currentSession({HikingMode mode = HikingMode.group}) {
    final track = trackPoints();
    final last = track.last;
    return HikingSession(
      id: 'session-current',
      mountainName: 'Gunung Papandayan',
      mode: mode,
      startedAt: DateTime.now().subtract(
        const Duration(hours: 3, minutes: 24, seconds: 18),
      ),
      duration: const Duration(hours: 3, minutes: 24, seconds: 18),
      distanceKm: 6.82,
      speedKmh: 2.4,
      altitudeM: last.altitude,
      gpsActive: true,
      battery: 82,
      safetyStatus: SafetyStatus.safe,
      track: track,
    );
  }

  static List<HikingHistoryItem> history() => [
        HikingHistoryItem(
          id: 'h1',
          mountainName: 'Gunung Papandayan',
          date: DateTime(2026, 8, 12),
          duration: const Duration(hours: 3, minutes: 24, seconds: 18),
          distanceKm: 6.82,
          mode: HikingMode.group,
          outcome: HikingSafetyOutcome.safe,
          memberCount: 4,
        ),
        HikingHistoryItem(
          id: 'h2',
          mountainName: 'Gunung Tangkuban Perahu',
          date: DateTime(2026, 8, 4),
          duration: const Duration(hours: 2, minutes: 48, seconds: 12),
          distanceKm: 5.21,
          mode: HikingMode.solo,
          outcome: HikingSafetyOutcome.safe,
        ),
        HikingHistoryItem(
          id: 'h3',
          mountainName: 'Gunung Manglayang',
          date: DateTime(2026, 7, 28),
          duration: const Duration(hours: 4, minutes: 12, seconds: 8),
          distanceKm: 7.12,
          mode: HikingMode.group,
          outcome: HikingSafetyOutcome.safe,
          memberCount: 3,
        ),
        HikingHistoryItem(
          id: 'h4',
          mountainName: 'Gunung Burangrang',
          date: DateTime(2026, 7, 20),
          duration: const Duration(hours: 5, minutes: 1, seconds: 21),
          distanceKm: 8.34,
          mode: HikingMode.solo,
          outcome: HikingSafetyOutcome.warning,
        ),
        HikingHistoryItem(
          id: 'h5',
          mountainName: 'Gunung Gede',
          date: DateTime(2026, 7, 12),
          duration: const Duration(hours: 6, minutes: 20, seconds: 14),
          distanceKm: 9.82,
          mode: HikingMode.group,
          outcome: HikingSafetyOutcome.safe,
          memberCount: 5,
        ),
      ];

  static List<MapRegion> maps() => const [
        MapRegion(
          id: 'map-papandayan',
          name: 'Gunung Papandayan',
          sizeLabel: '128 MB',
          downloaded: true,
          isDemo: true,
        ),
        MapRegion(
          id: 'map-gede',
          name: 'Gunung Gede-Pangrango',
          sizeLabel: '156 MB',
          downloaded: true,
          isDemo: true,
        ),
        MapRegion(
          id: 'map-rinjani',
          name: 'Gunung Rinjani (Demo Map)',
          sizeLabel: '210 MB',
          downloaded: false,
          isDemo: true,
          progress: 0.42,
        ),
      ];

  static List<AppNotificationItem> notifications() => [
        AppNotificationItem(
          id: 'n1',
          title: 'Anggota menjauh',
          body: 'Anggota Budi mulai menjauh',
          createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
        ),
        AppNotificationItem(
          id: 'n2',
          title: 'Safety Check',
          body: 'Safety check diperlukan',
          createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
        ),
        AppNotificationItem(
          id: 'n3',
          title: 'Anggota tidak terdeteksi',
          body: 'Anggota Citra tidak terdeteksi',
          createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
        ),
        AppNotificationItem(
          id: 'n4',
          title: 'GPS',
          body: 'GPS aktif — akurasi ±5 m',
          createdAt: DateTime.now().subtract(const Duration(minutes: 30)),
        ),
      ];

  static List<SafetyEvent> safetyEvents() => [
        SafetyEvent(
          id: 'e1',
          title: 'Budi menjauh',
          message: 'Jarak proximity > 15 m',
          createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
          status: SafetyStatus.outOfRange,
        ),
        SafetyEvent(
          id: 'e2',
          title: 'Citra tidak terdeteksi',
          message: 'Last detected 12 menit lalu',
          createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
          status: SafetyStatus.notDetected,
        ),
      ];
}
