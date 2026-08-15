import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/constants/storage_keys.dart';
import '../../core/repositories/member_repository.dart';
import '../../core/services/ble_service.dart';
import '../../core/services/storage_service.dart';
import '../../data/models/safety_models.dart';
import '../../data/local/local_safety_repository.dart';
import '../ble/ble_proximity_service.dart';
import '../gps/gps_service.dart';
import '../group/ble_message_codec.dart';
import '../group/group_ble_coordinator.dart';
import '../group/group_member_mapper.dart';
import '../group/group_requirements_checker.dart';
import '../notification/notification_service.dart';
import '../battery/battery_service.dart';

/// Local safety monitoring. Never requires a network connection.
class SafetyMonitorService extends ChangeNotifier with WidgetsBindingObserver {
  SafetyMonitorService({
    this.simulationEnabled = false,
    GpsService? gps,
    BleProximityService? ble,
    BleService? bleService,
    NotificationService? notifications,
    this.storage,
    this.memberRepository,
    this.localSafety,
  }) : gps = gps ?? GpsService.create(),
       ble = ble ?? BleProximityService.create(realBle: bleService),
       _bleService = bleService,
       notifications = notifications ?? PlatformNotificationService(),
       _members = const [],
       _session = HikingSession(
         id: '',
         mountainName: '',
         mode: HikingMode.solo,
         startedAt: DateTime.now(),
         duration: Duration.zero,
         distanceKm: 0,
         speedKmh: 0,
         altitudeM: 0,
         gpsActive: false,
         battery: 0,
         safetyStatus: SafetyStatus.warning,
         track: const [],
       ) {
    this.gps.addListener(_onChildChanged);
    this.ble.addListener(_onChildChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  final GpsService gps;
  final BleProximityService ble;
  final BleService? _bleService;
  final NotificationService notifications;
  final LocalSafetyRepository? localSafety;
  final MemberRepository? memberRepository;
  final StorageService? storage;
  final bool simulationEnabled;
  final BatteryService batteryService = BatteryService();

  GroupBleCoordinator? _groupBle;
  GroupRequirementsChecker? _requirementsChecker;

  List<GroupMemberSafety> _members;
  HikingSession _session;
  int battery = 0;
  bool gpsActive = false;
  bool movementNormal = true;
  bool sosActive = false;
  String? groupName;
  String? groupCode;
  String? groupId;
  String? localUserId;
  HikingMode mode = HikingMode.solo;
  bool _alertShownForOutOfRange = false;
  String? _localSessionId;
  DateTime? _lastRecordedPointAt;
  DateTime? _startedAt;
  bool _pendingDisconnectAlert = false;
  bool _sessionEndedByHost = false;
  String? _remoteSosMemberName;

  bool get isSessionActive => _localSessionId != null;
  bool get consumePendingDisconnectAlert {
    final value = _pendingDisconnectAlert;
    _pendingDisconnectAlert = false;
    return value;
  }

  /// Name of the member whose SOS signal was received via BLE, if any.
  /// Consumed once by the dashboard to present the alarm UI.
  String? consumeRemoteSos() {
    final value = _remoteSosMemberName;
    _remoteSosMemberName = null;
    return value;
  }

  /// True when a SESSION_END BLE message from the host stopped this session;
  /// consumed by the group dashboard to leave the screen immediately.
  bool consumeSessionEndedByHost() {
    final value = _sessionEndedByHost;
    _sessionEndedByHost = false;
    return value;
  }

  List<GroupMemberSafety> get members => List.unmodifiable(_members);
  HikingSession get session => _session;
  String get offlineStatus => 'OFFLINE — Safety system active';

  SafetyStatus get overallStatus {
    if (_members.any((m) => !m.isLocal && m.status.isUnsafe)) {
      return SafetyStatus.notDetected;
    }
    if (_localSessionId != null && (!movementNormal || !gpsActive)) {
      return SafetyStatus.warning;
    }
    return SafetyStatus.safe;
  }

  bool get hasOutOfRangeMember =>
      _members.any((m) => !m.isLocal && m.status.isUnsafe);

  GroupMemberSafety? get alertMember {
    try {
      return _members.firstWhere((m) => !m.isLocal && m.status.isUnsafe);
    } catch (_) {
      return null;
    }
  }

  GroupRequirementsChecker get requirementsChecker =>
      _requirementsChecker ??= GroupRequirementsChecker(_requireBleService());

  BleService _requireBleService() {
    final service = _bleService;
    if (service == null) {
      throw StateError('BleService belum diinisialisasi.');
    }
    return service;
  }

  void _onChildChanged() {
    gpsActive = gps.isActive;
    final point = gps.current;
    if (_localSessionId != null &&
        point != null &&
        point.timestamp != _lastRecordedPointAt) {
      _lastRecordedPointAt = point.timestamp;
      localSafety?.recordPoint(
        _localSessionId!,
        point,
        distanceKm: gps.distanceKm,
        battery: battery,
        gpsActive: gpsActive,
      );
      _updateLocalMemberLocation(point);
    }
    notifyListeners();
  }

  void _updateLocalMemberLocation(GpsPoint point) {
    if (groupId == null) return;
    final index = _members.indexWhere((m) => m.isLocal);
    if (index < 0) return;
    _members = List.of(_members);
    _members[index] = _members[index].copyWith(
      lastLocation: point,
      lastLocationAt: point.timestamp,
    );
    _groupBle?.updateMembers(_members);
  }

  Future<GroupRequirementsChecker> ensureRequirements() async {
    return requirementsChecker;
  }

  Future<void> startSession({
    required HikingMode hikingMode,
    String? name,
    String? groupId,
  }) async {
    if (_localSessionId != null) return;

    if (hikingMode == HikingMode.group) {
      final requirements = await requirementsChecker.check();
      if (!requirements.ready) {
        throw StateError(
          requirements.blockingReason ??
              'Persyaratan Group Mode belum terpenuhi.',
        );
      }
    }

    mode = hikingMode;
    final sessionName = (name ?? '').trim().isEmpty
        ? 'Pendakian ${hikingMode.label}'
        : name!.trim();
    _localSessionId = await localSafety?.createSession(
      mode: hikingMode,
      name: sessionName,
      groupId: groupId,
    );
    _startedAt = DateTime.now();
    _session = HikingSession(
      id: _localSessionId ?? '',
      mountainName: sessionName,
      mode: hikingMode,
      startedAt: _startedAt!,
      duration: Duration.zero,
      distanceKm: 0,
      speedKmh: 0,
      altitudeM: 0,
      gpsActive: false,
      battery: battery,
      safetyStatus: SafetyStatus.warning,
      track: const [],
    );
    battery = await batteryService.readLevel() ?? battery;
    try {
      await gps.start();
      gpsActive = gps.isActive;
      final point = gps.current;
      if (point != null) {
        _updateLocalMemberLocation(point);
      } else if (hikingMode == HikingMode.group) {
        unawaited(refreshLocalLocationPreview());
      }
    } catch (_) {
      gpsActive = false;
    }

    if (hikingMode == HikingMode.group) {
      await _startGroupBle();
    }
    notifyListeners();
  }

  Future<void> _startGroupBle() async {
    final bleService = _bleService;
    if (bleService == null || _localSessionId == null) return;

    _groupBle ??= GroupBleCoordinator(
      ble: bleService,
      gps: gps,
      notifications: notifications,
      reportLocation: _reportRemoteLocation,
      onMembersChanged: (members) {
        _members = List.unmodifiable(members);
        notifyListeners();
      },
      onDisconnectAlert: (_) {
        _pendingDisconnectAlert = true;
        _alertShownForOutOfRange = false;
      },
      onSessionFinishedByHost: () {
        _sessionEndedByHost = true;
        unawaited(finishSession());
      },
      onSosReceived: (memberName) {
        _remoteSosMemberName = memberName;
        notifyListeners();
      },
    );

    final userId = int.tryParse(localUserId ?? '') ?? 0;
    await _groupBle!.start(
      members: _members,
      sessionId: _localSessionId!,
      localUserId: userId,
    );
  }

  /// Reports the local GPS point to the backend so remote members can fetch it.
  /// Best-effort: failures (offline) are swallowed; the sync outbox remains the
  /// durable fallback.
  Future<void> _reportRemoteLocation(GpsPoint point) async {
    final repo = memberRepository;
    final id = groupId;
    if (repo == null || id == null || id.isEmpty) return;
    await repo.updateLocation(
      id,
      latitude: point.latitude,
      longitude: point.longitude,
      recordedAt: point.timestamp,
    );
  }

  Future<void> restoreActiveSession() async {
    final row = await localSafety?.activeSession();
    if (row == null || _localSessionId != null) return;

    final sessionMode = row['mode'] == HikingMode.group.name
        ? HikingMode.group
        : HikingMode.solo;
    mode = sessionMode;
    _localSessionId = '${row['client_uuid']}';
    groupId = row['group_id']?.toString();
    _startedAt = DateTime.tryParse('${row['started_at']}') ?? DateTime.now();
    final name = '${row['name'] ?? 'Pendakian ${sessionMode.label}'}';
    _session = HikingSession(
      id: _localSessionId!,
      mountainName: name,
      mode: sessionMode,
      startedAt: _startedAt!,
      duration: DateTime.now().difference(_startedAt!),
      distanceKm: (row['distance'] as num?)?.toDouble() ?? 0,
      speedKmh: 0,
      altitudeM: 0,
      gpsActive: false,
      battery: (row['battery'] as num?)?.toInt() ?? 0,
      safetyStatus: SafetyStatus.warning,
      track: const [],
    );

    if (groupId != null) {
      final cached = await localSafety?.cachedGroup(groupId!);
      if (cached != null) {
        groupName = '${cached['name'] ?? name}';
        groupCode = '${cached['code'] ?? ''}';
        final rawMembers = cached['members'];
        if (rawMembers is List) {
          _members = List.unmodifiable(
            GroupMemberMapper.fromApiMembers(
              rawMembers,
              localUserId: localUserId,
            ),
          );
        }
      }
    }

    battery = await batteryService.readLevel() ?? battery;
    try {
      await gps.start();
    } catch (_) {
      gpsActive = false;
    }

    if (sessionMode == HikingMode.group) {
      await _startGroupBle();
    }
    notifyListeners();
  }

  void setMembers(List<GroupMemberSafety> members) {
    _members = List.unmodifiable(members);
    _groupBle?.updateMembers(_members);
    notifyListeners();
  }

  void mergeMembersFromApi(List<dynamic> rawMembers) {
    final previous = <String, GroupMemberSafety>{};
    for (final member in _members) {
      previous[member.id] = member;
      if (member.userId != null) {
        previous[member.userId!] = member;
      }
    }
    _members = List.unmodifiable(
      GroupMemberMapper.fromApiMembers(
        rawMembers,
        localUserId: localUserId,
        previousById: previous,
      ),
    );
    _groupBle?.updateMembers(_members);
    notifyListeners();
  }

  void setGroupInfo({
    required String name,
    required String code,
    String? id,
    String? userId,
  }) {
    groupName = name;
    groupCode = code;
    groupId = id;
    localUserId = userId ?? localUserId;
    _persistActiveGroup();
    notifyListeners();
  }

  /// Persists the current active group so its identity (id + code) survives
  /// app restarts. The stored record is the ONLY place the group code lives;
  /// it is never regenerated here, so the code is stable for the whole
  /// lifetime of the active group.
  void _persistActiveGroup() {
    final s = storage;
    final id = groupId;
    if (s == null || id == null || id.isEmpty) return;
    final code = groupCode ?? '';
    if (code.isEmpty) return;
    unawaited(
      s.setJson(StorageKeys.activeGroup, {
        'id': id,
        'code': code,
        'name': groupName ?? '',
      }),
    );
  }

  /// Restores a previously persisted active group (created/joined but not
  /// necessarily started) so the dashboard can return to the SAME group with
  /// the SAME code after an app restart. Membership is best-effort from the
  /// local cache; it will be refreshed by the dashboard poll.
  Future<void> restoreActiveGroup() async {
    if (groupId != null && groupId!.isNotEmpty) return;
    final s = storage;
    if (s == null) return;
    final saved = s.getJson(StorageKeys.activeGroup);
    if (saved == null) return;
    final id = '${saved['id'] ?? ''}';
    if (id.isEmpty) return;
    groupId = id;
    groupCode = '${saved['code'] ?? ''}';
    groupName = '${saved['name'] ?? ''}';
    if (groupCode!.isEmpty) groupCode = null;

    final cached = await localSafety?.cachedGroup(id);
    if (cached != null && (groupName == null || groupName!.isEmpty)) {
      groupName = '${cached['name'] ?? ''}';
    }

    notifyListeners();
  }

  /// Clears the persisted active group identity. Called when a group session
  /// is finished so a completed group is never restored as ACTIVE.
  Future<void> clearActiveGroup() async {
    groupId = null;
    groupCode = null;
    groupName = null;
    final s = storage;
    if (s != null) {
      await s.remove(StorageKeys.activeGroup);
    }
    notifyListeners();
  }

  /// One-shot GPS read for map/member list before or during group session.
  Future<void> refreshLocalLocationPreview() async {
    final localMember = _members.where((m) => m.isLocal).firstOrNull;
    if (localMember == null) return;
    if (localMember.lastLocation != null) return;

    try {
      final point = await gps.fetchCurrentPoint();
      if (point != null) {
        gpsActive = true;
        _updateLocalMemberLocation(point);
        notifyListeners();
      }
    } catch (_) {
      // GPS may still be acquiring fix.
    }
  }

  void setGps(bool value) {
    gpsActive = value;
    gps.setActive(value);
    if (!value) {
      _recordSafetyEvent('gps_lost', 'warning');
      notifications.showLocal(
        title: 'GPS tidak aktif',
        body: 'Aktifkan GPS untuk tracking',
      );
    }
    notifyListeners();
  }

  void setMovement(bool value) {
    movementNormal = value;
    if (!value) {
      _recordSafetyEvent('movement_stopped', 'check_required');
      notifications.showLocal(
        title: 'Safety check diperlukan',
        body: 'Tidak ada pergerakan terdeteksi',
      );
    }
    notifyListeners();
  }

  void setBattery(int value) {
    battery = value.clamp(1, 100);
    notifyListeners();
  }

  Future<void> triggerSos() async {
    sosActive = true;
    final point = gps.current;
    if (point == null) {
      notifications.showLocal(
        title: 'GPS belum tersedia',
        body: 'SOS aktif lokal tanpa koordinat.',
      );
    }
    if (point != null) {
      await ble.broadcastSos(lat: point.latitude, lng: point.longitude);
    }
    notifications.showLocal(
      title: 'SOS LOCAL ACTIVE',
      body: 'Lokasi tersimpan di perangkat',
    );
    if (_localSessionId != null) {
      await localSafety?.recordEvent(
        _localSessionId!,
        'sos_activated',
        'active',
        point: point,
        metadata: {
          'battery': battery,
          'gps_status': gpsActive ? 'active' : 'inactive',
          'mode': mode.name,
        },
      );
    }
    notifyListeners();
  }

  /// "Saya Aman" check-in: persists locally, broadcasts to peers so they can
  /// refresh this member's last-seen, and reports to the backend (best-effort).
  Future<void> checkInSafe() async {
    final deviceId = await _bleService?.localDeviceId ?? '';
    if (deviceId.isNotEmpty) {
      final payload = BleMessageCodec.safeCheck(
        deviceId: deviceId,
        timestamp: DateTime.now(),
      );
      await _bleService?.broadcastMessage(payload);
    }
    await localSafety?.recordEvent(
      _localSessionId ?? '',
      'check_in_safe',
      'safe',
      point: gps.current,
      metadata: {'battery': battery, 'mode': mode.name},
    );
    notifyListeners();
  }

  Future<void> finishSession() async {
    final id = _localSessionId;
    if (id == null) return;
    await gps.stop();
    await _groupBle?.stop();
    await ble.stopHost();
    await localSafety?.finishSession(
      id,
      endedAt: DateTime.now(),
      safetyStatus: overallStatus,
      sosActive: sosActive,
    );
    _localSessionId = null;
    if (mode == HikingMode.group) {
      // Completing the group locally must also un-pin the active group
      // identity, otherwise the same completed group would be restored as
      // ACTIVE on the next app start.
      await clearActiveGroup();
    }
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _localSessionId == null) return;
    if (!gps.isActive) unawaited(gps.start());
    if (mode == HikingMode.group && _groupBle == null) {
      unawaited(_startGroupBle());
    }
  }

  void _recordSafetyEvent(
    String type,
    String status, [
    Map<String, dynamic>? metadata,
  ]) {
    final id = _localSessionId;
    if (id == null) return;
    localSafety?.recordEvent(
      id,
      type,
      status,
      point: gps.current,
      metadata: metadata,
    );
  }

  void resetSos() {
    sosActive = false;
    notifyListeners();
  }

  void markAlertHandled() => _alertShownForOutOfRange = true;

  bool consumeOutOfRangeAlert() {
    if (hasOutOfRangeMember && !_alertShownForOutOfRange) {
      _alertShownForOutOfRange = true;
      return true;
    }
    if (!hasOutOfRangeMember) _alertShownForOutOfRange = false;
    return false;
  }

  String formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  void dispose() {
    _groupBle?.dispose();
    gps.removeListener(_onChildChanged);
    ble.removeListener(_onChildChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
