import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/config/group_mode_config.dart';
import '../../core/services/ble_service.dart';
import '../../data/models/safety_models.dart';
import '../gps/gps_service.dart';
import '../notification/notification_service.dart';
import 'ble_message_codec.dart';
import 'group_member_mapper.dart';

typedef GroupMembersChanged = void Function(List<GroupMemberSafety> members);
typedef GroupDisconnectAlert = void Function(GroupMemberSafety member);
typedef GroupSessionFinished = void Function();
typedef GroupSosReceived = void Function(String memberName);

/// Orchestrates BLE advertise + scan, proximity, location exchange, and disconnect propagation.
// ignore_for_file: prefer_initializing_formals
class GroupBleCoordinator {
  GroupBleCoordinator({
    required BleService ble,
    required GpsService gps,
    required NotificationService notifications,
    required this.onMembersChanged,
    this.onDisconnectAlert,
    this.onSessionFinishedByHost,
    this.onSosReceived,
    this.reportLocation,
  }) : _ble = ble,
       _gps = gps,
       _notifications = notifications;

  final BleService _ble;
  final GpsService _gps;
  final NotificationService _notifications;
  final GroupMembersChanged onMembersChanged;
  final GroupDisconnectAlert? onDisconnectAlert;
  final GroupSessionFinished? onSessionFinishedByHost;
  final GroupSosReceived? onSosReceived;
  final Future<void> Function(GpsPoint)? reportLocation;

  List<GroupMemberSafety> _members = const [];
  final Map<String, DateTime> _lastSeenByDeviceId = {};
  final Set<String> _alertedDisconnectIds = {};
  final Map<String, double> _smoothedRssi = {};
  final Map<String, DateTime> _lastConnectAttemptByDeviceId = {};

  /// Recent BLE sightings kept so observations are re-applied once a peer's
  /// `device_id` arrives from the API (registration is best-effort and late).
  final Map<String, BleDeviceObservation> _recentObservations = {};

  DateTime? _lastLocationSharedAt;

  /// GATT connect attempts are throttled: connecting to every advertisement of
  /// the same peer floods the BLE stack (and starves scanning on low-end
  /// devices), which in turn caused false CRITICAL after a few minutes.
  static const Duration gattConnectCooldown = Duration(seconds: 20);

  StreamSubscription<BleDeviceObservation>? _observationSub;
  StreamSubscription<String>? _messageSub;
  Timer? _proximityTimer;
  Timer? _locationTimer;
  String? _localDeviceId;
  String? _sessionId;
  int? _localUserId;
  bool _active = false;

  List<GroupMemberSafety> get members => List.unmodifiable(_members);

  Future<void> start({
    required List<GroupMemberSafety> members,
    required String sessionId,
    required int localUserId,
  }) async {
    if (_active) return;
    _active = true;
    _sessionId = sessionId;
    _localUserId = localUserId;
    _members = List.of(members);
    _localDeviceId = await _ble.localDeviceId;

    await _ble.startGroupMonitoring();
    _observationSub ??= _ble.observationsStream.listen(_onObservation);
    _messageSub ??= _ble.messagesStream.listen(_onMessage);

    _proximityTimer?.cancel();
    _proximityTimer = Timer.periodic(
      GroupModeConfig.proximityCheckInterval,
      (_) => _evaluateProximity(),
    );

    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(
      GroupModeConfig.locationSharingInterval,
      (_) => unawaited(maybeShareLocation()),
    );

    // Share immediately on session start when GPS is ready.
    unawaited(maybeShareLocation());
    notifyMembers();
  }

  void updateMembers(List<GroupMemberSafety> members) {
    _members = List.of(members);
    _reapplyObservations();
    notifyMembers();
    // GPS fix may have arrived since the last share — send it if due.
    unawaited(maybeShareLocation());
  }

  void notifyMembers() => onMembersChanged(List.unmodifiable(_members));

  Future<void> stop() async {
    if (!_active) return;
    _active = false;
    _proximityTimer?.cancel();
    _proximityTimer = null;
    _locationTimer?.cancel();
    _locationTimer = null;
    await _ble.stopGroupMonitoring();
    _lastSeenByDeviceId.clear();
    _alertedDisconnectIds.clear();
    _smoothedRssi.clear();
    _lastConnectAttemptByDeviceId.clear();
    _recentObservations.clear();
    _lastLocationSharedAt = null;
  }

  void dispose() {
    unawaited(stop());
    _observationSub?.cancel();
    _observationSub = null;
    _messageSub?.cancel();
    _messageSub = null;
  }

  double _applyEma(String deviceId, int rawRssi) {
    final prev = _smoothedRssi[deviceId];
    if (prev == null) {
      final initial = rawRssi.toDouble();
      _smoothedRssi[deviceId] = initial;
      return initial;
    }
    final smoothed =
        GroupModeConfig.rssiEmaAlpha * rawRssi +
        (1 - GroupModeConfig.rssiEmaAlpha) * prev;
    _smoothedRssi[deviceId] = smoothed;
    return smoothed;
  }

  /// Peer state machine: never-detected = unknown, detected = AMAN,
  /// only the proximity timeout marks a peer TIDAK AMAN.
  SafetyStatus _rssiToStatus(double smoothedRssi, SafetyStatus currentStatus) {
    final hysteresis = GroupModeConfig.rssiHysteresis;
    final safeThresh = GroupModeConfig.rssiSafeThreshold;

    if (currentStatus == SafetyStatus.unknown || currentStatus.isUnsafe) {
      return SafetyStatus.safe;
    }

    if (currentStatus == SafetyStatus.safe) {
      return smoothedRssi < (safeThresh - hysteresis)
          ? SafetyStatus.warning
          : SafetyStatus.safe;
    }

    return smoothedRssi > (safeThresh + hysteresis)
        ? SafetyStatus.safe
        : SafetyStatus.warning;
  }

  void _onObservation(BleDeviceObservation observation) {
    if (!_active) return;
    final deviceId = observation.deviceId;
    if (deviceId.isEmpty || deviceId == _localDeviceId) return;
    _recentObservations[deviceId] = observation;

    // Throttle GATT connects per peer so connect/disconnect churn does not
    // starve scanning and trigger false CRITICAL. Proximity relies on
    // advertisement RSSI only; GATT is used for message exchange.
    if (observation.device != null && _shouldAttemptGattConnect(deviceId)) {
      unawaited(_ble.connectToPeerDevice(deviceId, observation.device!));
    }

    final memberId = GroupMemberMapper.memberIdForDeviceId(_members, deviceId);
    if (memberId == null) return;

    _lastSeenByDeviceId[deviceId] = observation.detectedAt;
    _alertedDisconnectIds.remove(memberId);

    final index = _members.indexWhere((m) => m.id == memberId);
    if (index < 0) return;

    final member = _members[index];
    final smoothed = _applyEma(deviceId, observation.rssi);
    final newStatus = _rssiToStatus(smoothed, member.status);

    if (kDebugMode) {
      debugPrint(
        '[BLE] ${member.name} RSSI=$smoothed'
        ' lastSeen=${_lastSeenByDeviceId[deviceId]}'
        ' status=${member.status.name}->${newStatus.name}',
      );
    }

    if (newStatus == SafetyStatus.warning &&
        member.status != SafetyStatus.warning) {
      unawaited(
        _notifications.showLocal(
          title: 'Anggota perlu perhatian',
          body: '${member.name} sinyal BLE melemah. Cek posisi kelompok.',
        ),
      );
    }

    _members[index] = member.copyWith(
      status: newStatus,
      lastDetected: observation.detectedAt,
      distanceMeters: _rssiToMeters(smoothed.round()),
      deviceId: member.deviceId ?? deviceId,
    );
    notifyMembers();
  }

  /// Whether a GATT connect to [deviceId] should be attempted now. A peer is
  /// only (re)connected once per cooldown window; a live connection is reused.
  bool _shouldAttemptGattConnect(String deviceId) {
    final last = _lastConnectAttemptByDeviceId[deviceId];
    final now = DateTime.now();
    if (last != null && now.difference(last) < gattConnectCooldown) {
      return false;
    }
    _lastConnectAttemptByDeviceId[deviceId] = now;
    return true;
  }

  /// Re-apply still-fresh BLE sightings after an API merge, so peers whose
  /// `device_id` only just arrived get their status/location updates applied.
  void _reapplyObservations() {
    final now = DateTime.now();
    _recentObservations.removeWhere(
      (_, o) =>
          now.difference(o.detectedAt) > GroupModeConfig.connectionTimeout,
    );
    for (final observation in _recentObservations.values) {
      _onObservation(observation);
    }
  }

  void _onMessage(String raw) {
    final message = BleMessageCodec.parse(raw);
    if (message == null || !_active) return;

    switch (message.type) {
      case BlePeerMessageType.location:
        _applyPeerLocation(message);
      case BlePeerMessageType.disconnect:
        _applyPeerDisconnect(message.deviceId);
      case BlePeerMessageType.sessionEnd:
        onSessionFinishedByHost?.call();
      case BlePeerMessageType.safeCheck:
        _applyPeerSafe(message);
      case BlePeerMessageType.sos:
        _applyPeerSos(message);
    }
  }

  /// Peer confirmed "Saya Aman": their BLE connection is alive, so restore the
  /// safe status and refresh their last-seen (avoids false CRITICAL when a
  /// peer is present but its check-in broadcast is the only recent signal).
  void _applyPeerSafe(BlePeerMessage message) {
    final memberId = GroupMemberMapper.memberIdForDeviceId(
      _members,
      message.deviceId,
    );
    if (memberId == null) return;

    final index = _members.indexWhere((m) => m.id == memberId);
    if (index < 0) return;

    final now = message.timestamp;
    _members[index] = _members[index].copyWith(
      status: SafetyStatus.safe,
      lastDetected: now,
      deviceId: _members[index].deviceId ?? message.deviceId,
    );
    _lastSeenByDeviceId[message.deviceId] = now;
    _alertedDisconnectIds.remove(memberId);
    notifyMembers();
  }

  /// Peer activated SOS. Surface a local alarm (notification + optional UI
  /// callback) and record last-seen so the peer is not flagged as "lost" at
  /// the same time. This is a remote signal — we never auto-reflect it as an
  /// outgoing SOS broadcast to avoid alarm loops.
  void _applyPeerSos(BlePeerMessage message) {
    final memberId = GroupMemberMapper.memberIdForDeviceId(
      _members,
      message.deviceId,
    );
    final member = indexOf(memberId);
    final name = member?.name ?? 'Anggota';
    _lastSeenByDeviceId[message.deviceId] = message.timestamp;
    if (memberId != null) {
      _alertedDisconnectIds.remove(memberId);
    }
    unawaited(
      _notifications.showLocal(
        title: 'SOS DITERIMA',
        body: '$name mengirim sinyal SOS. Periksa kondisi kelompok.',
      ),
    );
    onSosReceived?.call(name);
  }

  GroupMemberSafety? indexOf(String? memberId) {
    if (memberId == null) return null;
    final index = _members.indexWhere((m) => m.id == memberId);
    return index < 0 ? null : _members[index];
  }

  void _applyPeerLocation(BlePeerMessage message) {
    if (message.latitude == null || message.longitude == null) return;
    final memberId = GroupMemberMapper.memberIdForDeviceId(
      _members,
      message.deviceId,
      userId: message.userId,
    );
    if (memberId == null) return;

    final index = _members.indexWhere((m) => m.id == memberId);
    if (index < 0) return;

    final point = GpsPoint(
      latitude: message.latitude!,
      longitude: message.longitude!,
      timestamp: message.timestamp,
    );
    _members[index] = _members[index].copyWith(
      lastLocation: point,
      lastLocationAt: message.timestamp,
      lastDetected: message.timestamp,
      status: SafetyStatus.safe,
      deviceId: _members[index].deviceId ?? message.deviceId,
    );
    _lastSeenByDeviceId[message.deviceId] = message.timestamp;
    notifyMembers();
  }

  void _applyPeerDisconnect(String deviceId) {
    final memberId = GroupMemberMapper.memberIdForDeviceId(_members, deviceId);
    if (memberId == null) return;
    _markMemberUnsafe(memberId, propagate: false);
  }

  void _evaluateProximity() {
    if (!_active) return;
    final now = DateTime.now();
    var changed = false;

    // RESTART/GAP GUARD
    // If the platform scanner is momentarily not running (stop/start
    // transition, or GATT connect churn pausing the scan), do NOT conclude
    // that members are lost on this tick. A scan gap looks identical to
    // "peer gone" and produced the false CRITICAL reports. Once scanning
    // resumes, the regular timeout logic becomes authoritative again, so
    // genuine loss is still detected.
    if (!_ble.isScanningNow) {
      return;
    }

    for (var i = 0; i < _members.length; i++) {
      final member = _members[i];
      if (member.isLocal) continue;

      final deviceId = member.deviceId;
      if (deviceId == null || deviceId.isEmpty) continue;

      final lastSeen = _lastSeenByDeviceId[deviceId];
      if (lastSeen == null) continue;

      final elapsed = now.difference(lastSeen);
      if (kDebugMode) {
        debugPrint(
          '[BLE] probe ${member.name} elapsed=${elapsed.inSeconds}s'
          ' timeout=${GroupModeConfig.connectionTimeout.inSeconds}s'
          ' scannerActive=${_ble.isScanningNow}'
          ' status=${member.status.name}',
        );
      }
      if (elapsed <= GroupModeConfig.connectionTimeout) continue;
      if (member.status.isUnsafe) continue;

      _markMemberUnsafe(member.id, propagate: true);
      changed = true;
    }

    if (changed) notifyMembers();
  }

  void _markMemberUnsafe(String memberId, {required bool propagate}) {
    final index = _members.indexWhere((m) => m.id == memberId);
    if (index < 0) return;

    final member = _members[index];
    if (member.isLocal || member.status.isUnsafe) return;

    _members[index] = member.copyWith(status: SafetyStatus.notDetected);
    _alertedDisconnectIds.add(memberId);

    unawaited(
      _notifications.showLocal(
        title: 'Anggota tidak aman',
        body: '${member.name} tidak terdeteksi via Safety Connection.',
      ),
    );
    onDisconnectAlert?.call(_members[index]);

    if (propagate && member.deviceId != null) {
      final payload = BleMessageCodec.disconnect(
        deviceId: member.deviceId!,
        timestamp: DateTime.now(),
      );
      unawaited(_ble.broadcastMessage(payload));
    }
  }

  /// Shares only when the configured interval has elapsed since the last share.
  /// Both the interval timer and fresh GPS fixes go through this single path.
  Future<void> maybeShareLocation() async {
    if (!_active) return;
    final now = DateTime.now();
    final last = _lastLocationSharedAt;
    if (last != null &&
        now.difference(last) < GroupModeConfig.locationSharingInterval) {
      return;
    }
    await _shareLocation();
  }

  Future<void> _shareLocation() async {
    if (!_active || _sessionId == null || _localUserId == null) return;
    final point = _gps.current;
    if (point == null) return;

    final deviceId = _localDeviceId ?? await _ble.localDeviceId;
    _localDeviceId = deviceId;

    final payload = BleMessageCodec.location(
      deviceId: deviceId,
      latitude: point.latitude,
      longitude: point.longitude,
      timestamp: point.timestamp,
      userId: _localUserId!,
      sessionId: _sessionId!,
    );

    await _ble.broadcastMessage(payload);
    _lastLocationSharedAt = DateTime.now();

    final reporter = reportLocation;
    if (reporter != null) {
      // NOTE: `Future<void>.catchError((_) {})` throws at runtime
      // ("must return a value of the future's type"), so a type-safe
      // `.then<void>(onError:)` handler is used instead. The BLE broadcast
      // remains the real-time path; backend reporting is best-effort.
      unawaited(
        reporter(point).then<void>(
          (_) {},
          onError: (Object e, StackTrace s) {
            debugPrint('[group] remote location report failed: $e');
          },
        ),
      );
    }

    final localIndex = _members.indexWhere((m) => m.isLocal);
    if (localIndex >= 0) {
      _members[localIndex] = _members[localIndex].copyWith(
        lastLocation: point,
        lastLocationAt: point.timestamp,
      );
      notifyMembers();
    }
  }

  double _rssiToMeters(int rssi) {
    // Rough estimate for UI — not used for safety decisions.
    final meters = (10 * ((-60 - rssi) / 20)).clamp(1, 80);
    return meters.toDouble();
  }
}
