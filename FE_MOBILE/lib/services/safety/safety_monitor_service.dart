import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/constants/storage_keys.dart';
import '../../core/repositories/member_repository.dart';
import '../../core/services/ble_service.dart';
import '../../core/services/storage_service.dart';
import '../../data/models/safety_models.dart';
import '../../data/models/solo_checkpoint.dart';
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
  IncomingSosAlert? _remoteSos;

  /// Dedup SOS grup dari backend: id event yang sudah ditampilkan. Satu SOS
  /// hanya diproses sekali walau polling mengembalikan event yang sama.
  final Set<String> _seenGroupSosIds = {};

  /// Daftar SOS ACTIVE grup (dari backend) untuk dashboard SOS.
  List<GroupSosEntry> _groupSos = const [];

  List<GroupSosEntry> get groupSos => List.unmodifiable(_groupSos);

  /// Progress checkpoint solo session (diisi saat restore / mulai sesi solo).
  SoloProgress? _soloProgress;

  bool get isSessionActive => _localSessionId != null;

  /// Progress rencana checkpoint sesi solo (null saat tidak ada sesi/group).
  SoloProgress? get soloProgress => _soloProgress;
  bool get consumePendingDisconnectAlert {
    final value = _pendingDisconnectAlert;
    _pendingDisconnectAlert = false;
    return value;
  }

  /// Incoming SOS from a peer consumed once by the dashboard to surface the
  /// alarm UI with the SENDER's identity. Accepting an SOS never re-triggers
  /// our own outgoing SOS: it only carries the remote member's information.
  IncomingSosAlert? consumeRemoteSos() {
    final value = _remoteSos;
    _remoteSos = null;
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
  String get offlineStatus => 'OFFLINE Safety system active';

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
    List<SoloCheckpointInput>? soloCheckpoints,
  }) async {
    if (_localSessionId != null) return;

    // Cegah membuat sesi solo KEDUA ketika satu masih ACTIVE (hanya cabang
    // solo — Group Mode tidak disentuh).
    if (hikingMode == HikingMode.solo) {
      final active = await localSafety?.activeSoloSession();
      if (active != null) {
        throw StateError(
          'Masih ada pendakian solo aktif. Selesaikan dulu sebelum memulai yang baru.',
        );
      }
    }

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
    // Solo dengan rencana checkpoint: buat sesi + checkpoint dalam satu
    // transaksi (createSoloSession). Tanpa rencana, gunakan createSession
    // biasa (sama seperti sebelumnya).
    _localSessionId = soloCheckpoints != null
        ? await localSafety?.createSoloSession(
            mountainName: sessionName,
            checkpoints: soloCheckpoints,
            userId: localUserId,
          )
        : await localSafety?.createSession(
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

    if (hikingMode == HikingMode.solo) {
      await refreshSoloProgress();
    }
    if (hikingMode == HikingMode.group) {
      await _startGroupBle();
    }
    notifyListeners();
  }

  /// Muat ulang progress checkpoint dari DB (untuk sesi solo aktif).
  Future<void> refreshSoloProgress() async {
    final id = _localSessionId;
    final repo = localSafety;
    if (mode != HikingMode.solo || id == null || repo == null) return;
    _soloProgress = await repo.getSoloProgress(id);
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
      onSessionFinishedByHost: () async {
        _sessionEndedByHost = true;
        await finishSession();
        notifyListeners();
      },
      onSosReceived: (alert) {
        _remoteSos = alert;
        notifyListeners();
      },
    );

    final userId = int.tryParse(localUserId ?? '') ?? 0;
    await _groupBle!.start(
      members: _members,
      sessionId: _localSessionId!,
      localUserId: userId,
      groupId: groupId,
    );
  }

  /// Reports the local GPS point to the backend so remote members can fetch it.
  /// Best-effort: failures (offline) are swallowed; the sync outbox remains the
  /// durable fallback.
  Future<void> _reportRemoteLocation(GpsPoint point) async {
    final repo = memberRepository;
    final id = groupId;
    if (repo == null || id == null || id.isEmpty) return;
    try {
      await repo
          .updateLocation(
            id,
            latitude: point.latitude,
            longitude: point.longitude,
            recordedAt: point.timestamp,
          )
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      // Best-effort: offline → take short path; sync outbox tetap fallback.
      debugPrint('[group] remote location report failed: $e');
    }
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
    } else {
      await refreshSoloProgress();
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

    final repo = memberRepository;
    if (repo != null) {
      try {
        final group = await repo.getGroup(id);
        if (group['session_status'] == 'completed') {
          await s.remove(StorageKeys.activeGroup);
          return;
        }
      } catch (error) {
        // 403/404 = membership sudah berakhir (leave/group dihapus/host
        // menandai session selesai). Jangan restore grup ini sebagai ACTIVE.
        final text = error.toString();
        if (text.contains('403') ||
            text.contains('404') ||
            text.contains('statusCode: 403') ||
            text.contains('statusCode: 404')) {
          await s.remove(StorageKeys.activeGroup);
          return;
        }
        // Offline/network error: pertahankan restore dari cache (best-effort).
      }
    }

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

  /// userId pengirim SOS yang ANDAL: pakai `localUserId`; bila kosong,
  /// ambil dari member LOKAL di `_members` (identity self dari API). Ini
  /// mencegah payload SOS berisi `userId=0` (yang membuat host/member lain
  /// tidak bisa mengenali pengirim → SOS satu arah).
  int _senderUserId() {
    final parsed = int.tryParse(localUserId ?? '');
    if (parsed != null && parsed > 0) return parsed;
    for (final m in _members) {
      if (m.isLocal) {
        final id = int.tryParse(m.userId ?? '');
        if (id != null && id > 0) return id;
      }
    }
    return 0;
  }

  Future<void> triggerSos() async {
    // Guard: sekali tombol ditekan => SATU event SOS aktif. Pengulangan tanpa
    // reset (misal dari BLE echo / double-tap) tidak membuat event baru.
    if (sosActive) return;
    sosActive = true;
    final point = gps.current;
    if (point == null) {
      notifications.showLocal(
        title: 'GPS belum tersedia',
        body: 'SOS aktif lokal tanpa koordinat.',
      );
    }
    // Broadcast SOS TANPA syarat GPS fix. Koordinat hanya untuk persist lokal;
    // payload BLE SOS tidak membawa lat/lng, jadi GPS yang belum fix TIDAK
    // boleh menghentikan pengiriman sinyal darurat (bug SOS satu arah).
    final userId = _senderUserId();
    if (kDebugMode) {
      debugPrint(
        '[SOS DEBUG] send userId=$userId gps=${point == null ? 'null' : '${point.latitude},${point.longitude}'}',
      );
    }
    await ble.broadcastSos(
      lat: point?.latitude,
      lng: point?.longitude,
      userId: userId,
    );

    // BACKEND-AS-HUB: SOS juga dikirim ke GRUP (bukan hanya BLE per-device).
    // Semua member polling grup mengambil event yang sama → tidak ada lagi
    // komunikasi SOS yang bergantung pada koneksi BLE satu arah.
    final repo = memberRepository;
    final gid = groupId;
    if (repo != null && gid != null && gid.isNotEmpty) {
      try {
        await repo
            .reportGroupSos(
              gid,
              latitude: point?.latitude,
              longitude: point?.longitude,
              recordedAt: DateTime.now(),
            )
            .timeout(const Duration(seconds: 8));
      } catch (e) {
        // Offline → SOS lokal tetap aktif & sync outbox fallback.
        debugPrint('[group] report group SOS failed: $e');
      }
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
    _startedAt = null;
    _members = const [];
    _soloProgress = null;
    sosActive = false;
    _pendingDisconnectAlert = false;
    _alertShownForOutOfRange = false;
    _remoteSos = null;
    _seenGroupSosIds.clear();
    _groupSos = const [];
    if (mode == HikingMode.group) {
      await clearActiveGroup();
      _groupBle?.dispose();
      _groupBle = null;
    }
    mode = HikingMode.solo;
    notifyListeners();
  }

  /// Member memilih "Keluar dari Grup" secara sukarela. Berbeda dengan
  /// finishSession (host menyelesaikan pendakian): user berhenti menjadi
  /// active member, BLE/GPS session dihentikan, dan status lokal dibersihkan
  /// sehingga tidak direstore sebagai ACTIVE pada restart, namun riwayat
  /// sesi dipertahankan.
  Future<void> leaveGroup() async {
    if (mode != HikingMode.group) return;
    final id = _localSessionId;
    final groupIdBefore = groupId;
    final status = overallStatus;

    // Broadcast "disconnect" agar peer lain segera menandai device ini
    // sebagai tidak lagi terdeteksi (best-effort, tidak memblokir leave).
    try {
      final deviceId = await _bleService?.localDeviceId ?? '';
      if (deviceId.isNotEmpty) {
        final payload = BleMessageCodec.disconnect(
          deviceId: deviceId,
          timestamp: DateTime.now(),
        );
        await _bleService?.broadcastMessage(payload);
      }
    } catch (_) {}

    await gps.stop();
    await _groupBle?.stop();
    await ble.stopHost();
    if (id != null) {
      await localSafety?.finishSession(
        id,
        endedAt: DateTime.now(),
        safetyStatus: status,
        sosActive: sosActive,
      );
    }
    _localSessionId = null;
    _startedAt = null;
    _members = const [];
    _soloProgress = null;
    sosActive = false;
    _pendingDisconnectAlert = false;
    _alertShownForOutOfRange = false;
    _sessionEndedByHost = false;
    _remoteSos = null;
    _seenGroupSosIds.clear();
    _groupSos = const [];

    if (groupIdBefore != null) {
      await clearActiveGroup();
    }
    _groupBle?.dispose();
    _groupBle = null;
    mode = HikingMode.solo;
    notifyListeners();
  }

  /// Proses daftar SOS ACTIVE grup dari backend. Satu event hanya diproses
  /// sekali (dedup by event id). Daftar lengkap disimpan untuk dashboard SOS;
  /// SOS dari member lain juga di-queue sebagai incoming (sheet).
  void ingestGroupSos(List<Map<String, dynamic>> events) {
    final rebuilt = <GroupSosEntry>[];
    for (final e in events) {
      final id = '${e['id'] ?? e['client_uuid'] ?? ''}';
      final user = e['user'] is Map
          ? Map<String, dynamic>.from(e['user'] as Map)
          : <String, dynamic>{};
      final senderId = '${e['user_id'] ?? ''}';
      final atRaw = '${e['occurred_at'] ?? ''}';
      final at = atRaw.isEmpty ? DateTime.now() : DateTime.tryParse(atRaw);

      rebuilt.add(
        GroupSosEntry(
          id: id,
          memberName: '${user['name'] ?? 'Anggota'}',
          userId: senderId.isEmpty ? null : senderId,
          occurredAt: at ?? DateTime.now(),
          latitude: (e['latitude'] as num?)?.toDouble(),
          longitude: (e['longitude'] as num?)?.toDouble(),
        ),
      );

      if (id.isEmpty || _seenGroupSosIds.contains(id)) continue;
      _seenGroupSosIds.add(id);

      // Jangan tampilkan event milik sendiri sebagai incoming.
      if (senderId.isNotEmpty && senderId == localUserId) continue;

      final name = '${user['name'] ?? 'Anggota'}';
      final lat = (e['latitude'] as num?)?.toDouble();
      final lng = (e['longitude'] as num?)?.toDouble();

      _remoteSos = IncomingSosAlert(
        memberId: '${e['group_member_id'] ?? senderId}',
        memberName: name,
        userId: senderId,
        receivedAt: at ?? DateTime.now(),
        latitude: lat,
        longitude: lng,
        lastLocationAt: at,
      );
      if (kDebugMode) {
        debugPrint('[SOS DEBUG] ingest group id=$id from=$senderId name=$name');
      }
    }
    _groupSos = List.unmodifiable(rebuilt);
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
    if (sosActive) {
      _recordSafetyEvent('sos_resolved', 'resolved');
    }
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
