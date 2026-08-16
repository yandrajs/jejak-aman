/// Group Mode timing and BLE configuration.
abstract final class GroupModeConfig {
  /// Grace period before a member is marked TIDAK AMAN after last BLE sighting.
  /// BLE packet loss / scan gaps under this duration are considered normal;
  /// only when `currentTime - lastSeenAt >= connectionTimeout` is a member
  /// treated as lost. Default 60s; overridable at build time for testing.
  static Duration get connectionTimeout {
    const seconds = int.fromEnvironment(
      'GROUP_CONNECTION_TIMEOUT_SECONDS',
      defaultValue: 60,
    );
    return Duration(seconds: seconds);
  }

  /// How often GPS location is shared with peers (BLE broadcast + backend
  /// location report). Default 30s so a session's map and member detail update
  /// promptly; the default can be overridden at build time via
  /// `--dart-define=GROUP_LOCATION_SHARE_SECONDS=NN`.
  static Duration get locationSharingInterval {
    const seconds = int.fromEnvironment(
      'GROUP_LOCATION_SHARE_SECONDS',
      defaultValue: 30,
    );
    return Duration(seconds: seconds);
  }

  /// How often proximity state is re-evaluated while a session is active.
  static const Duration proximityCheckInterval = Duration(seconds: 5);

  /// BLE scan cycle length before restart (continuous mode).
  static const Duration scanCycleDuration = Duration(seconds: 30);

  /// RSSI Thresholds (dBm) for proximity state calculation.
  static const int rssiSafeThreshold = -75; // above = SAFE
  static const int rssiWarnThreshold = -88; // between warn and safe = WARNING
  static const double rssiEmaAlpha = 0.3; // EMA smoothing factor
  static const int rssiHysteresis = 4; // Hysteresis guard band (dBm)
}
