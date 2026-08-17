import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/config/group_mode_config.dart';
import '../../core/services/ble_service.dart';
import '../../data/models/safety_models.dart';
import '../gps/gps_service.dart';
import '../notification/notification_service.dart';
import 'ble_message_codec.dart';
import 'group_member_mapper.dart';
import 'group_proximity.dart';

typedef GroupMembersChanged = void Function(List<GroupMemberSafety> members);
typedef GroupDisconnectAlert = void Function(GroupMemberSafety member);
typedef GroupSessionFinished = void Function();
typedef GroupSosReceived = void Function(IncomingSosAlert alert);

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

  /// [DIAG] Waktu observation BLE valid terakhir diterima (untuk log saja,
  /// tidak memengaruhi keputusan status). Dipakai membuktikan apakah scanner
  /// macet diam-diam (isScanningNow true tapi tanpa hasil).
  DateTime? _lastScanResultAt;

  /// Recent BLE sightings kept so observations are re-applied once a peer's
  /// `device_id` arrives from the API (registration is best-effort and late).
  final Map<String, BleDeviceObservation> _recentObservations = {};

  /// SOS deduplication: keys (deviceId|timestamp) that were already surfaced.
  /// Prevents the same incoming SOS from being shown multiple times when the
  /// mesh delivers the identical message through more than one BLE path.
  final Set<String> _seenSosKeys = {};
  final Map<String, DateTime> _sosKeyTime = {};

  static const Duration sosDedupWindow = Duration(minutes: 3);

  /// Batas toleransi umur pesan SOS dari peer. Pesan yang lebih tua dianggap
  /// sisa broadcast sesi/percakapan lama dan diabaikan agar tidak memicu alarm
  /// palsu ketika dua HP berdekatan.
  static const Duration sosMaxAge = Duration(minutes: 2);

  /// Interval re-broadcast SOS pending ke mesh.
  static const Duration sosRelayInterval = Duration(seconds: 5);

  /// Window dedup SESSION_END (mencegah relay loop).
  static const Duration sessionEndDedupWindow = Duration(minutes: 3);

  /// SESSION_END deduplication: satu SESSION_END hanya diproses sekali per
  /// identitas (groupId + timestamp) agar relay mesh tidak mengulang teardown.
  final Set<String> _seenSessionEndKeys = {};
  final Map<String, DateTime> _sessionEndKeyTime = {};

  /// SOS yang masih fresh dan sedang di-relay berulang ke seluruh mesh. Pesan
  /// BLE hanya sampai ke device dengan koneksi GATT langsung; re-broadcast
  /// periodik memastikan device yang baru terhubung ikut menerima.
  String? _pendingSosRelayPayload;
  DateTime? _pendingSosRelayTimestamp;
  DateTime? _pendingSosRelayLastSentAt;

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
  String? _groupId;
  int? _localUserId;
  bool _active = false;

  List<GroupMemberSafety> get members => List.unmodifiable(_members);

  Future<void> start({
    required List<GroupMemberSafety> members,
    required String sessionId,
    required int localUserId,
    String? groupId,
  }) async {
    if (_active) return;
    _active = true;
    _sessionId = sessionId;
    _groupId = groupId;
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
    _seenSosKeys.clear();
    _sosKeyTime.clear();
    _seenSessionEndKeys.clear();
    _sessionEndKeyTime.clear();
    _pendingSosRelayPayload = null;
    _pendingSosRelayTimestamp = null;
    _pendingSosRelayLastSentAt = null;
    _lastLocationSharedAt = null;
    _members = const [];
    _sessionId = null;
    _groupId = null;
    _localUserId = null;
    _localDeviceId = null;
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
  /// only the proximity timeout marks a peer TIDAK AMAN. Delegates to the
  /// pure [resolveProximityStatus] so the RSSI/presence rules are unit-testable.
  SafetyStatus _rssiToStatus(double smoothedRssi, SafetyStatus currentStatus) {
    return resolveProximityStatus(
      smoothedRssi,
      currentStatus,
      rssiSafeThreshold: GroupModeConfig.rssiSafeThreshold,
      rssiHysteresis: GroupModeConfig.rssiHysteresis,
    );
  }

  void _onObservation(BleDeviceObservation observation) {
    if (!_active) return;
    final deviceId = observation.deviceId;
    if (deviceId.isEmpty || deviceId == _localDeviceId) return;
    _recentObservations[deviceId] = observation;

    // Resolve member identity FIRST. GATT connects are throttled per peer and
    // ONLY for known ACTIVE members — connecting to foreign devices in range
    // (other groups / leftover sessions) causes connect/disconnect churn that
    // starves the scanner and triggers false "tidak terdeteksi" for members
    // who are actually right next to each other.
    final memberId = GroupMemberMapper.memberIdForDeviceId(_members, deviceId);
    final knownMember = memberId != null;
    if (knownMember &&
        observation.device != null &&
        _shouldAttemptGattConnect(deviceId)) {
      unawaited(_ble.connectToPeerDevice(deviceId, observation.device!));
    }

    // Update last-BLE-seen SEBELUM pengecekan identity: setiap successful
    // discovery peer yang valid WAJIB memperbarui timestamp yang dipakai
    // timeout proximity, meski `member.deviceId` belum sinkron (backend
    // offline / registerDevice gagal). Tanpa ini, satu-satunya penulis
    // timestamp adalah pesan location dengan clock-skew payload → false
    // "elapsed besar, padahal scanner aktif" (bukti: lastResultAge kecil
    // tapi elapsed 152s).
    _lastSeenByDeviceId[deviceId] = observation.detectedAt;
    _lastScanResultAt = observation.detectedAt;

    if (!knownMember) return;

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

    if (kDebugMode && message.type == BlePeerMessageType.sos) {
      debugPrint(
        '[SOS DEBUG] onMessage device=${message.deviceId} userId=${message.userId}',
      );
    }

    switch (message.type) {
      case BlePeerMessageType.location:
        _applyPeerLocation(message);
      case BlePeerMessageType.disconnect:
        _applyPeerDisconnect(message.deviceId);
      case BlePeerMessageType.sessionEnd:
        _applyPeerSessionEnd(message);
      case BlePeerMessageType.safeCheck:
        _applyPeerSafe(message);
      case BlePeerMessageType.sos:
        _applyPeerSos(message);
    }
  }

  /// SESSION_END dari HOST. Prefix membawa groupId pengirim di field deviceId.
  /// Hanya proses jika groupId cocok dengan group aktif (isolasi antar-group),
  /// dengan dedup + relay mesh agar SEMUA member (termasuk yang belum
  /// terhubung GATT langsung ke host) langsung keluar dari dashboard.
  void _applyPeerSessionEnd(BlePeerMessage message) {
    if (message.deviceId != _groupId) return;

    final key =
        '${message.deviceId}|${message.timestamp.toUtc().toIso8601String()}';
    final now = DateTime.now();
    _sessionEndKeyTime.removeWhere((_, time) {
      return now.difference(time) > sessionEndDedupWindow;
    });
    // Sudah pernah diproses (baik dari host langsung maupun relay peers).
    if (!_seenSessionEndKeys.add(key)) return;
    _sessionEndKeyTime[key] = now;

    // Relai ke peer lain agar member yang tidak terhubung langsung ke host
    // tetap mengetahui session berakhir. Dedup key mencegah infinite loop.
    if (_active) {
      final relayPayload = BleMessageCodec.sessionEnd(
        groupId: _groupId!,
        timestamp: message.timestamp,
      );
      unawaited(_ble.broadcastMessage(relayPayload));
    }

    onSessionFinishedByHost?.call();
  }

  /// Peer confirmed "Saya Aman" (manual override): BLE connection is alive, so
  /// restore SAFE and refresh last-seen. This does NOT disable BLE monitoring —
  /// if the member then stays undetected past the timeout, ProximityEngine still
  /// transitions to CRITICAL (avoids false CRITICAL on temporary signal gaps).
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
    _lastSeenByDeviceId[message.deviceId] = DateTime.now();
    _alertedDisconnectIds.remove(memberId);
    if (kDebugMode) {
      // [DIAG] Presence via "Saya Aman" — waktu kedatangan, bukan payload.
      debugPrint(
        '[BLE][diag] lastSeen updated ${message.deviceId} via safe at ${DateTime.now()}',
      );
    }
    notifyMembers();
  }

  /// Peer activated SOS. Surface a local alarm (notification + optional UI
  /// callback) and record last-seen so the peer is not flagged as "lost" at
  /// the same time. This is a remote signal — we never auto-reflect it as an
  /// outgoing SOS broadcast to avoid alarm loops.
  void _applyPeerSos(BlePeerMessage message) {
    // DEDUPLICATION: satu SOS peer hanya diproses sekali per identitas
    // (deviceId + timestamp). BLE mesh mengirim via 2 jalur (native notify +
    // GATT write) sehingga pesan yang sama bisa tiba dua kali; tanpa dedup ini
    // user akan melihat SOS berulang. Key kadaluarsa setelah beberapa menit
    // agar SOS baru yang sah tetap lolos.
    final key =
        '${message.deviceId}|${message.timestamp.toUtc().toIso8601String()}';
    final now = DateTime.now();
    _seenSosKeys.removeWhere(
      (k) => now.difference(_sosKeyTime[k] ?? now) > sosDedupWindow,
    );
    if (!_seenSosKeys.add(key)) return;
    _sosKeyTime[key] = now;

    // STALE-SOS GUARD: SOP pesan SOS yang timestamp-nya sudah terlalu lama
    // (biasanya sisa broadcast sesi sebelumnya / buffered) diabaikan. Hanya
    // SOS segar (< sosMaxAge) yang boleh memicu alarm.
    final age = now.difference(message.timestamp);
    if (age.isNegative || age > sosMaxAge) {
      if (kDebugMode) {
        debugPrint(
          '[BLE] SOS ignored from ${message.deviceId} (stale '
          'age=${age.inSeconds}s).',
        );
      }
      return;
    }

    // FALSE-ALARM GUARD: pesan SOS BLE tidak membawa groupId/sessionId.
    // Hanya tayangkan jika pengirim adalah member AKTIF session ini. Identitas
    // di-resolve dari deviceId ATAU userId (payload SOS kini membawa userId),
    // sehingga SOS tetap diterima walau deviceId belum sinkron (backend offline).
    if (message.deviceId.isEmpty || message.deviceId == _localDeviceId) {
      if (kDebugMode) {
        debugPrint(
          '[SOS DEBUG] ignore self device=${message.deviceId} local=$_localDeviceId',
        );
      }
      return;
    }
    var memberId = GroupMemberMapper.memberIdForDeviceId(
      _members,
      message.deviceId,
    );
    if (memberId == null && (message.userId == null || message.userId! <= 0)) {
      if (kDebugMode) {
        debugPrint(
          '[SOS DEBUG] ignore no-identity device=${message.deviceId}'
          ' userId=${message.userId} members=${_members.length}',
        );
      }
      return;
    }
    // Fallback via userId: tetap valid saat deviceId belum dikenal.
    if (memberId == null) {
      memberId = GroupMemberMapper.memberIdForDeviceId(
        _members,
        '',
        userId: message.userId,
      );
    }
    if (memberId == null) {
      if (kDebugMode) {
        debugPrint(
          '[SOS DEBUG] ignore no-member-match device=${message.deviceId}'
          ' userId=${message.userId} memberUserIds='
          '${_members.map((m) => '${m.name}:${m.userId}:${m.isLocal}').join(',')}',
        );
      }
      return;
    }

    final member = indexOf(memberId);
    final name = member?.name ?? 'Anggota';
    if (kDebugMode) {
      debugPrint(
        '[SOS DEBUG] recv device=${message.deviceId} userId=${message.userId}'
        ' memberId=$memberId name=$name',
      );
    }
    _lastSeenByDeviceId[message.deviceId] = DateTime.now();
    _alertedDisconnectIds.remove(memberId);
    if (kDebugMode) {
      // [DIAG] Presence via incoming SOS — waktu kedatangan, bukan payload.
      debugPrint(
        '[BLE][diag] lastSeen updated ${message.deviceId} via sos at ${DateTime.now()}',
      );
    }
    unawaited(
      _notifications.showLocal(
        title: 'SOS DITERIMA',
        body: '$name mengirim sinyal SOS. Periksa kondisi kelompok.',
      ),
    );
    final point = member?.lastLocation;
    onSosReceived?.call(
      IncomingSosAlert(
        memberId: memberId,
        memberName: name,
        userId: member?.userId ?? message.userId?.toString(),
        isLeader: member?.isLeader ?? false,
        receivedAt: message.timestamp,
        latitude: point?.latitude,
        longitude: point?.longitude,
        lastLocationAt: member?.lastLocationAt,
      ),
    );

    // MESH RELAY: pesan SOS hanya sampai ke device dengan koneksi GATT
    // LANGSUNG ke pengirim. Simpan SOS segar dan broadcast berulang (dipicu
    // periodic di _evaluateProximity) agar device yang baru terhubung ikut
    // menerima. Dedup key deviceId|timestamp mencegah alarm ganda di penerima.
    if (_active) {
      _pendingSosRelayPayload = BleMessageCodec.sos(
        deviceId: message.deviceId,
        userId: message.userId ?? 0,
        timestamp: message.timestamp,
      );
      _pendingSosRelayTimestamp = message.timestamp;
      _pendingSosRelayLastSentAt = null;
      unawaited(_ble.broadcastMessage(_pendingSosRelayPayload!));
    }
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

    // Presence update: lastSeen & lokasi selalu dicatat, disconnect alert
    // dibersihkan. Status HANYA di-recovery dari unsafe (notDetected) —
    // member yang sedang WARNING karena RSSI lemah TIDAK dipaksa SAFE oleh
    // pesan lokasi, sehingga status tidak berkedip.
    final current = _members[index];
    final recovered = current.status.isUnsafe
        ? SafetyStatus.safe
        : current.status;
    _members[index] = current.copyWith(
      lastLocation: point,
      lastLocationAt: message.timestamp,
      lastDetected: message.timestamp,
      status: recovered,
      deviceId: _members[index].deviceId ?? message.deviceId,
    );
    _lastSeenByDeviceId[message.deviceId] = DateTime.now();
    _alertedDisconnectIds.remove(memberId);
    if (kDebugMode) {
      // [DIAG] Presence via location — waktu KEDATANGAN (bukan payload stale).
      debugPrint(
        '[BLE][diag] lastSeen updated ${message.deviceId} via location at ${DateTime.now()} status=${recovered.name}',
      );
    }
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

    // Re-broadcast SOS yang masih fresh agar device yang baru terhubung ikut
    // menerima. Ini bukan deteksi proximity, jadi TIDAK ter-blok oleh guard
    // scanner di bawah (relay hanya broadcast, tidak butuh scan aktif).
    _relayPendingSos(now);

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
      // Jangan pernah mem-probe/menandai DIRI SENDIRI sebagai hilang. Saat
      // localUserId sempat null (offline), member sendiri bisa dianggap remote
      // oleh dirinya sendiri → false "tidak terdeteksi" berulang tiap 60 detik.
      if (!shouldProbeMember(
        isLocal: member.isLocal,
        deviceId: member.deviceId,
        localDeviceId: _localDeviceId,
      )) {
        continue;
      }

      final deviceId = member.deviceId;
      final lastSeen = _lastSeenByDeviceId[deviceId!];
      if (lastSeen == null) continue;

      final elapsed = now.difference(lastSeen);
      if (kDebugMode) {
        debugPrint(
          '[BLE] probe ${member.name} elapsed=${elapsed.inSeconds}s'
          ' timeout=${GroupModeConfig.connectionTimeout.inSeconds}s'
          ' scannerActive=${_ble.isScanningNow}'
          ' status=${member.status.name}',
        );
        // [DIAG] Status scanner ("aktif" tapi tanpa hasil?) — untuk log saja.
        final lastResult = _lastScanResultAt;
        final smoothed = _smoothedRssi[deviceId];
        debugPrint(
          '[BLE][diag] peer=${member.name}'
          ' lastBleSeenAt=${lastSeen.toIso8601String()}'
          ' elapsed=${elapsed.inSeconds}s'
          ' lastResultAge=${lastResult == null ? -1 : now.difference(lastResult).inSeconds}s'
          ' rssi=${smoothed == null ? '?' : smoothed.toStringAsFixed(1)}'
          ' scannerActive=${_ble.isScanningNow}'
          ' status=${member.status.name}',
        );
      }
      // Jangan ubah status karena missing packet singkat: hanya ketika
      // lastSeenAt sudah melewati timeout barulah member boleh dianggap lost.
      if (!isLostPastTimeout(
        lastSeen: lastSeen,
        now: now,
        timeout: GroupModeConfig.connectionTimeout,
      )) {
        continue;
      }
      if (member.status.isUnsafe) continue;

      // IMPORTANT: do NOT propagate a DISCONNECT for a proximity timeout.
      // Each device independently times out its peers; broadcasting a DISC
      // here makes one scanner gap (or one device's stale lastSeen) spread
      // the false "tidak terdeteksi" to every other phone nearby. DISCONNECT
      // is only broadcast when a member explicitly leaves the group.
      _markMemberUnsafe(member.id, propagate: false);
      changed = true;
    }

    if (changed) notifyMembers();
  }

  /// Relai ulang SOS segar yang sedang pending ke seluruh mesh. Dipanggil
  /// periodik (dari timer proximity) sehingga device yang baru connect ikut
  /// menerima. Identity asli (deviceId|timestamp) dipertahankan → penerima
  /// tetap dedup (tidak alarm ganda).
  void _relayPendingSos(DateTime now) {
    final payload = _pendingSosRelayPayload;
    final ts = _pendingSosRelayTimestamp;
    if (payload == null || ts == null || !_active) return;

    final age = now.difference(ts);
    if (age.isNegative || age > sosMaxAge) {
      _pendingSosRelayPayload = null;
      _pendingSosRelayTimestamp = null;
      _pendingSosRelayLastSentAt = null;
      return;
    }

    final last = _pendingSosRelayLastSentAt;
    if (last != null && now.difference(last) < sosRelayInterval) return;
    _pendingSosRelayLastSentAt = now;
    unawaited(_ble.broadcastMessage(payload));
  }

  void _markMemberUnsafe(String memberId, {required bool propagate}) {
    final index = _members.indexWhere((m) => m.id == memberId);
    if (index < 0) return;

    final member = _members[index];
    // Proteksi ganda: jangan pernah menandai DIRI SENDIRI atau member tak layak
    // probe sebagai tidak aman.
    if (!shouldProbeMember(
      isLocal: member.isLocal,
      deviceId: member.deviceId,
      localDeviceId: _localDeviceId,
    )) {
      return;
    }
    if (member.status.isUnsafe) return;

    if (kDebugMode) {
      // [DIAG] Alasan member ditandai tidak aman (timeout vs DISC eksplisit).
      final deviceId = member.deviceId;
      final lastSeen = deviceId == null ? null : _lastSeenByDeviceId[deviceId];
      final age = lastSeen == null
          ? -1
          : DateTime.now().difference(lastSeen).inSeconds;
      debugPrint(
        '[BLE][diag] MARK UNSAFE ${member.name}'
        ' reason=${propagate ? 'disconnect-broadcast' : 'proximity-or-disc'}'
        ' age=${age}s status=${member.status.name}',
      );
    }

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
