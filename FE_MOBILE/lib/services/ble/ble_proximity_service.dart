import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../../app/app_environment.dart';
import '../../core/services/ble_service.dart' as real;
import '../../data/models/safety_models.dart';

/// Abstraction for Group Safety proximity — BLE is an internal technology.
abstract class BleProximityService extends ChangeNotifier {
  BleConnectionUiStatus get status;
  List<GroupMemberSafety> get members;
  Stream<String> get logsStream;
  Stream<String> get sosStream;

  Future<void> startHost();
  Future<void> stopHost();
  Future<void> scanForMembers();
  Future<void> broadcastSos({
    required double lat,
    required double lng,
    required int userId,
  });
  void simulateMemberStatus(String memberId, SafetyStatus status);

  static BleProximityService create({real.BleService? realBle}) {
    if (AppEnvironment.mockMode) {
      return MockBleService();
    }
    return RealBleService(
      realBle ?? real.BleService()
        ..init(),
    );
  }
}

enum BleConnectionUiStatus {
  idle,
  searching,
  connected,
  disconnected,
  hostActive,
  error,
}

class MockBleService extends BleProximityService {
  MockBleService() : _members = [];

  final List<GroupMemberSafety> _members;
  final _logs = StreamController<String>.broadcast();
  final _sos = StreamController<String>.broadcast();
  BleConnectionUiStatus _status = BleConnectionUiStatus.hostActive;

  @override
  BleConnectionUiStatus get status => _status;

  @override
  List<GroupMemberSafety> get members => List.unmodifiable(_members);

  @override
  Stream<String> get logsStream => _logs.stream;

  @override
  Stream<String> get sosStream => _sos.stream;

  @override
  Future<void> startHost() async {
    _status = BleConnectionUiStatus.hostActive;
    _logs.add('Safety Connection host aktif (mock)');
    notifyListeners();
  }

  @override
  Future<void> stopHost() async {
    _status = BleConnectionUiStatus.idle;
    _logs.add('Safety Connection dihentikan (mock)');
    notifyListeners();
  }

  @override
  Future<void> scanForMembers() async {
    _status = BleConnectionUiStatus.searching;
    notifyListeners();
    await Future<void>.delayed(const Duration(seconds: 1));
    _status = BleConnectionUiStatus.hostActive;
    _logs.add('Temukan Anggota: ${_members.length} perangkat (mock)');
    notifyListeners();
  }

  @override
  Future<void> broadcastSos({
    required double lat,
    required double lng,
    required int userId,
  }) async {
    final payload = 'SOS:${DateTime.now().toIso8601String()}';
    _sos.add(payload);
    _logs.add('SOS lokal disiarkan via Safety Connection (mock)');
    notifyListeners();
  }

  @override
  void simulateMemberStatus(String memberId, SafetyStatus status) {
    final index = _members.indexWhere((m) => m.id == memberId);
    if (index < 0) return;
    final distance = switch (status) {
      SafetyStatus.unknown => 0.0,
      SafetyStatus.safe => 3.2,
      SafetyStatus.approaching => 8.0,
      SafetyStatus.outOfRange => 18.4,
      SafetyStatus.notDetected => 35.0,
      SafetyStatus.warning => 15.0,
    };
    _members[index] = _members[index].copyWith(
      status: status,
      distanceMeters: distance,
      lastDetected: DateTime.now(),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _logs.close();
    _sos.close();
    super.dispose();
  }
}

/// Wraps the existing native BLE implementation without removing it.
class RealBleService extends BleProximityService {
  RealBleService(this._ble) {
    _ble.statusStream.listen((s) {
      _status = switch (s) {
        real.BleConnectionStatus.idle => BleConnectionUiStatus.idle,
        real.BleConnectionStatus.searching => BleConnectionUiStatus.searching,
        real.BleConnectionStatus.connected => BleConnectionUiStatus.connected,
        real.BleConnectionStatus.disconnected =>
          BleConnectionUiStatus.disconnected,
        real.BleConnectionStatus.hostActive => BleConnectionUiStatus.hostActive,
        real.BleConnectionStatus.error => BleConnectionUiStatus.error,
      };
      notifyListeners();
    });
  }

  final real.BleService _ble;
  final List<GroupMemberSafety> _members = [];
  BleConnectionUiStatus _status = BleConnectionUiStatus.idle;

  real.BleService get native => _ble;

  @override
  BleConnectionUiStatus get status => _status;

  @override
  List<GroupMemberSafety> get members => List.unmodifiable(_members);

  @override
  Stream<String> get logsStream => _ble.logsStream;

  @override
  Stream<String> get sosStream => _ble.sosStream;

  @override
  Future<void> startHost() => _ble.startHost();

  @override
  Future<void> stopHost() => _ble.stopHost();

  @override
  Future<void> scanForMembers() => _ble.scanDevices();

  @override
  Future<void> broadcastSos({
    required double lat,
    required double lng,
    required int userId,
  }) => _ble.broadcastSos(lat: lat, lng: lng, userId: userId);

  @override
  void simulateMemberStatus(String memberId, SafetyStatus status) {
    // Real mode still allows debug simulation for UI testing.
    final index = _members.indexWhere((m) => m.id == memberId);
    if (index < 0) return;
    _members[index] = _members[index].copyWith(
      status: status,
      lastDetected: DateTime.now(),
    );
    notifyListeners();
  }

  Future<void> connectToDevice(BluetoothDevice device) =>
      _ble.connectToDevice(device);
}
