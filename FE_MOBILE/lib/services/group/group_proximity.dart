import '../../data/models/safety_models.dart';

/// Pure BLE presence + proximity rules for Group Mode.
///
/// Kept free of any platform/BLE dependency so the "missing sighting" logic
/// can be unit tested directly. The coordinator supplies thresholds/timings
/// from [GroupModeConfig].

/// Apakah member dianggap "lost" karena tidak pernah terlihat selama
/// >= [timeout]? Di bawah ambang, BLE packet loss / scan gap dianggap normal
/// dan status TIDAK boleh berubah.
bool isLostPastTimeout({
  required DateTime lastSeen,
  required DateTime now,
  required Duration timeout,
}) {
  final elapsed = now.difference(lastSeen);
  if (elapsed.isNegative) return false; // clock skew → treat as fresh
  return elapsed >= timeout;
}

/// Status proximity dari RSSI EMA + status saat ini.
///
/// Rules:
/// - `unknown` (WAITING_CONNECTION) → SAFE pada sighting valid pertama.
/// - `unsafe` (recovery) → RSSI kuat => SAFE, RSSI lemah => WARNING
///   (tidak langsung melompat ke SAFE pada satu advertisement lemah).
/// - `safe` / `warning` → hysteresis:
///   SAFE→WARNING hanya jika rssi < safeThreshold - hysteresis;
///   WARNING→SAFE hanya jika rssi > safeThreshold + hysteresis.
SafetyStatus resolveProximityStatus(
  double smoothedRssi,
  SafetyStatus current, {
  required int rssiSafeThreshold,
  required int rssiHysteresis,
}) {
  if (current == SafetyStatus.unknown) {
    return SafetyStatus.safe;
  }

  if (current.isUnsafe) {
    return smoothedRssi < (rssiSafeThreshold - rssiHysteresis)
        ? SafetyStatus.warning
        : SafetyStatus.safe;
  }

  if (current == SafetyStatus.safe) {
    return smoothedRssi < (rssiSafeThreshold - rssiHysteresis)
        ? SafetyStatus.warning
        : SafetyStatus.safe;
  }

  // current == warning
  return smoothedRssi > (rssiSafeThreshold + rssiHysteresis)
      ? SafetyStatus.safe
      : SafetyStatus.warning;
}

/// Apakah seorang member (remote) layak di-probe untuk deteksi hilang.
/// Jangan probe: member lokal (`isLocal`), member tanpa deviceId, atau
/// member yang deviceId-nya == deviceId perangkat sendiri (self-mapping saat
/// localUserId sempat null → mencegah false "tidak terdeteksi").
bool shouldProbeMember({
  required bool isLocal,
  required String? deviceId,
  required String? localDeviceId,
}) {
  if (isLocal) return false;
  if (deviceId == null || deviceId.isEmpty) return false;
  if (localDeviceId != null &&
      localDeviceId.isNotEmpty &&
      deviceId == localDeviceId) {
    return false;
  }
  return true;
}
