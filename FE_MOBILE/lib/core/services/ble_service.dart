import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../services/group/ble_message_codec.dart';

/// BLE connection status for UI consumption.
enum BleConnectionStatus {
  idle,
  searching,
  connected,
  disconnected,
  hostActive,
  error,
}

class BleDeviceObservation {
  const BleDeviceObservation({
    required this.deviceId,
    required this.rssi,
    required this.detectedAt,
    this.device,
  });

  final String deviceId;
  final int rssi;
  final DateTime detectedAt;
  final BluetoothDevice? device;
}

class BlePeerConnection {
  BlePeerConnection({
    required this.device,
    required this.remoteDeviceId,
    this.writeCharacteristic,
    this.notifyCharacteristic,
    this.notifySub,
    this.stateSub,
  });

  final BluetoothDevice device;
  final String remoteDeviceId;
  BluetoothCharacteristic? writeCharacteristic;
  BluetoothCharacteristic? notifyCharacteristic;
  StreamSubscription? notifySub;
  StreamSubscription? stateSub;

  void dispose() {
    notifySub?.cancel();
    stateSub?.cancel();
  }
}

/// Stream-based BLE service wrapping the existing PoC logic.
class BleService {
  BleService();

  static const MethodChannel _native = MethodChannel('ble_poc/native');
  static const EventChannel _events = EventChannel('ble_poc/events');

  final Guid serviceUuid = Guid('0000A001-0000-1000-8000-00805F9B34FB');
  final Guid rxUuid = Guid('0000A002-0000-1000-8000-00805F9B34FB');
  final Guid txUuid = Guid('0000A003-0000-1000-8000-00805F9B34FB');

  StreamSubscription? _eventSubscription;
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  String? _localDeviceId;
  bool _hostActive = false;
  bool _continuousScan = false;
  bool _permissionsGranted = false;
  bool _bluetoothReady = false;
  Timer? _scanRestartTimer;

  BluetoothDevice? connectedDevice;
  BluetoothCharacteristic? writeCharacteristic;
  BluetoothCharacteristic? notifyCharacteristic;

  final Map<String, BlePeerConnection> _peerConnections = {};
  final Set<String> _connectingDeviceIds = {};

  final _statusController = StreamController<BleConnectionStatus>.broadcast();
  final _devicesController = StreamController<List<ScanResult>>.broadcast();
  final _logsController = StreamController<String>.broadcast();
  final _messagesController = StreamController<String>.broadcast();
  final _sosController = StreamController<String>.broadcast();
  final _observationsController =
      StreamController<BleDeviceObservation>.broadcast();

  final List<ScanResult> _devices = [];
  BleConnectionStatus _status = BleConnectionStatus.idle;

  Stream<BleConnectionStatus> get statusStream => _statusController.stream;
  Stream<List<ScanResult>> get devicesStream => _devicesController.stream;
  Stream<String> get logsStream => _logsController.stream;
  Stream<String> get messagesStream => _messagesController.stream;
  Stream<String> get sosStream => _sosController.stream;
  Stream<BleDeviceObservation> get observationsStream =>
      _observationsController.stream;

  BleConnectionStatus get status => _status;
  List<ScanResult> get devices => List.unmodifiable(_devices);

  /// Whether the platform BLE scanner is currently running.
  bool get isScanningNow => FlutterBluePlus.isScanningNow;

  bool? _multipleAdvertisementSupported;

  bool get isMultipleAdvertisementSupported =>
      _multipleAdvertisementSupported ?? false;

  Future<bool> checkMultipleAdvertisementSupport() async {
    try {
      final res = await _native.invokeMethod<bool>(
        'checkMultipleAdvertisement',
      );
      _multipleAdvertisementSupported = res ?? false;
      _addLog(
        'Multiple advertisement support: $_multipleAdvertisementSupported',
      );
      return _multipleAdvertisementSupported!;
    } catch (e) {
      _addLog('Check multiple advertisement error: $e');
      _multipleAdvertisementSupported = false;
      return false;
    }
  }

  Future<void> startForegroundService() async {
    try {
      await _native.invokeMethod('startForegroundService');
      _addLog('BLE Foreground Service started');
    } catch (e) {
      _addLog('Start Foreground Service error: $e');
    }
  }

  Future<void> stopForegroundService() async {
    try {
      await _native.invokeMethod('stopForegroundService');
      _addLog('BLE Foreground Service stopped');
    } catch (e) {
      _addLog('Stop Foreground Service error: $e');
    }
  }

  /// Max payload length that fits the 31-byte legacy BLE advertisement packet:
  /// service UUID (16-bit, 4 bytes) + service data (2 + 2 + N) must stay <= 31.
  static const int _advertisedIdMaxLength = 23;

  Future<String> get localDeviceId async {
    if (_localDeviceId != null) return _localDeviceId!;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString('ble_device_id');

    // A UUID v4 (36 chars) cannot be advertised: Android strips an oversized
    // advertisement down to the device name, so peers scanning for our service
    // UUID never find us. Migrate long legacy IDs to a short hex ID.
    if (stored != null && stored.length <= _advertisedIdMaxLength) {
      _localDeviceId = stored;
    } else {
      _localDeviceId = const Uuid().v4().replaceAll('-', '').substring(0, 16);
      await prefs.setString('ble_device_id', _localDeviceId!);
    }
    return _localDeviceId!;
  }

  void init() {
    _listenNativeEvents();
  }

  void _listenNativeEvents() {
    _eventSubscription = _events.receiveBroadcastStream().listen((event) {
      if (event is! Map) return;
      final type = event['type'];
      final value = event['value'];

      if (type == 'status') {
        _updateStatus(_mapNativeStatus(value.toString()));
        _addLog('[NATIVE] $value');
      } else if (type == 'received') {
        final text = value.toString();
        _addLog('RX: $text');
        _messagesController.add(text);
        if (text.startsWith('SOS:') || text.startsWith('SOS|')) {
          _sosController.add(text);
        }
      } else if (type == 'log') {
        _addLog('[NATIVE] $value');
      } else if (type == 'error') {
        _addLog('[ERROR] $value');
      }
    }, onError: (error) => _addLog('[EVENT ERROR] $error'));
  }

  BleConnectionStatus _mapNativeStatus(String value) {
    final upper = value.toUpperCase();
    if (upper.contains('HOST')) return BleConnectionStatus.hostActive;
    if (upper.contains('CONNECT')) return BleConnectionStatus.connected;
    if (upper.contains('SCAN')) return BleConnectionStatus.searching;
    if (upper.contains('DISCONNECT')) return BleConnectionStatus.disconnected;
    if (upper.contains('ERROR')) return BleConnectionStatus.error;
    return BleConnectionStatus.idle;
  }

  void _updateStatus(BleConnectionStatus newStatus) {
    _status = newStatus;
    _statusController.add(newStatus);
  }

  Future<bool> requestPermissions() async {
    if (_permissionsGranted) return true;

    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
    ].request();

    final granted =
        (statuses[Permission.bluetoothScan]?.isGranted ?? false) &&
        (statuses[Permission.bluetoothConnect]?.isGranted ?? false) &&
        (statuses[Permission.bluetoothAdvertise]?.isGranted ?? false);

    _permissionsGranted = granted;
    if (!granted) _addLog('Bluetooth permission denied');
    return granted;
  }

  Future<bool> checkBluetooth() async {
    if (_bluetoothReady) return true;

    if (!await FlutterBluePlus.isSupported) {
      _addLog('BLE tidak didukung HP ini');
      return false;
    }

    final state = await FlutterBluePlus.adapterState.first;
    if (state != BluetoothAdapterState.on) {
      try {
        await FlutterBluePlus.turnOn();
      } catch (_) {
        _addLog('Silakan aktifkan Bluetooth secara manual');
        return false;
      }
    }

    await FlutterBluePlus.adapterState
        .where((s) => s == BluetoothAdapterState.on)
        .first;
    _bluetoothReady = true;
    return true;
  }

  Future<bool> _ensureBleReady() async {
    if (_permissionsGranted && _bluetoothReady) return true;
    return await requestPermissions() && await checkBluetooth();
  }

  void _resetBleReadiness() {
    _permissionsGranted = false;
    _bluetoothReady = false;
  }

  Future<void> startHost({bool skipSetup = false}) async {
    if (_hostActive) return;
    if (!skipSetup && !await _ensureBleReady()) return;

    try {
      await _native.invokeMethod('startHost', {
        'serviceUuid': serviceUuid.toString(),
        'rxUuid': rxUuid.toString(),
        'txUuid': txUuid.toString(),
        'deviceId': await localDeviceId,
      });
      _updateStatus(BleConnectionStatus.hostActive);
      _hostActive = true;
      _addLog('BLE Host started');
    } catch (e) {
      _addLog('Start Host error: $e');
    }
  }

  /// Advertise + continuous scan for active group sessions.
  Future<void> startGroupMonitoring() async {
    if (!await _ensureBleReady()) return;
    final canAdvertise = await checkMultipleAdvertisementSupport();
    await startForegroundService();
    if (canAdvertise) {
      await startHost(skipSetup: true);
    } else {
      _addLog(
        'Advertising is not supported on this device. Fallback to scanning only.',
      );
    }
    await startContinuousScan(skipSetup: true);
  }

  Future<void> stopGroupMonitoring() async {
    await stopContinuousScan();
    await stopHost();
    await disconnectAllPeers();
    await stopForegroundService();
  }

  Future<void> disconnectAllPeers() async {
    for (final peer in _peerConnections.values) {
      peer.dispose();
      try {
        await peer.device.disconnect();
      } catch (_) {}
    }
    _peerConnections.clear();
    _connectingDeviceIds.clear();
  }

  Future<void> startContinuousScan({bool skipSetup = false}) async {
    _continuousScan = true;
    await _runScanCycle(skipSetup: skipSetup);
  }

  Future<void> stopContinuousScan() async {
    _continuousScan = false;
    _scanRestartTimer?.cancel();
    _scanRestartTimer = null;
    await FlutterBluePlus.stopScan();
    _scanSubscription?.cancel();
    _scanSubscription = null;
  }

  Future<void> _runScanCycle({bool skipSetup = false}) async {
    if (!_continuousScan) return;
    await scanDevices(continuous: true, skipSetup: skipSetup);
    _scanRestartTimer?.cancel();
    _scanRestartTimer = Timer(const Duration(seconds: 30), () {
      if (_continuousScan) unawaited(_runScanCycle(skipSetup: true));
    });
  }

  Future<void> connectToPeerDevice(
    String remoteDeviceId,
    BluetoothDevice device,
  ) async {
    final selfId = await localDeviceId;
    if (remoteDeviceId == selfId ||
        _peerConnections.containsKey(remoteDeviceId) ||
        _connectingDeviceIds.contains(remoteDeviceId)) {
      return;
    }

    _connectingDeviceIds.add(remoteDeviceId);
    try {
      _addLog('Connecting GATT peer $remoteDeviceId...');
      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 10),
        autoConnect: false,
      );

      BluetoothCharacteristic? peerRx;
      BluetoothCharacteristic? peerTx;

      final services = await device.discoverServices();
      for (final s in services) {
        if (s.uuid != serviceUuid) continue;
        for (final c in s.characteristics) {
          if (c.uuid == rxUuid) peerRx = c;
          if (c.uuid == txUuid) peerTx = c;
        }
      }

      StreamSubscription? notifySub;
      if (peerTx != null) {
        try {
          await peerTx.setNotifyValue(true);
          notifySub = peerTx.onValueReceived.listen((value) {
            if (value.isEmpty) return;
            final text = utf8.decode(value, allowMalformed: true);
            _addLog('RX (notify): $text');
            _messagesController.add(text);
          });
        } catch (e) {
          _addLog('Notify error on peer $remoteDeviceId: $e');
        }
      }

      final peerConn = BlePeerConnection(
        device: device,
        remoteDeviceId: remoteDeviceId,
        writeCharacteristic: peerRx,
        notifyCharacteristic: peerTx,
        notifySub: notifySub,
      );

      peerConn.stateSub = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _addLog('Peer $remoteDeviceId disconnected');
          peerConn.dispose();
          _peerConnections.remove(remoteDeviceId);
        }
      });

      _peerConnections[remoteDeviceId] = peerConn;
      _addLog('GATT peer $remoteDeviceId connected successfully');
    } catch (e) {
      _addLog('Connect peer $remoteDeviceId error: $e');
    } finally {
      _connectingDeviceIds.remove(remoteDeviceId);
    }
  }

  Future<void> broadcastMessage(String text) async {
    if (text.isEmpty) return;
    _addLog('BROADCAST: $text');

    try {
      await _native.invokeMethod('broadcastMessage', {'message': text});
    } catch (e) {
      _addLog('Native broadcast error: $e');
    }

    final data = utf8.encode(text);
    for (final peer in List.of(_peerConnections.values)) {
      if (peer.writeCharacteristic != null) {
        try {
          await peer.writeCharacteristic!.write(data, withoutResponse: false);
          _addLog('TX to peer ${peer.remoteDeviceId}: $text');
        } catch (e) {
          _addLog('TX error to ${peer.remoteDeviceId}: $e');
        }
      }
    }
  }

  Future<void> stopHost() async {
    if (!_hostActive) return;
    try {
      await _native.invokeMethod('stopHost');
      _updateStatus(BleConnectionStatus.idle);
      _hostActive = false;
      _resetBleReadiness();
      _addLog('Host stopped');
    } catch (e) {
      _addLog('Stop host error: $e');
    }
  }

  Future<void> scanDevices({
    bool continuous = false,
    bool skipSetup = false,
  }) async {
    if (!skipSetup && !await _ensureBleReady()) return;

    final selfId = await localDeviceId;
    _devices.clear();
    _devicesController.add([]);
    _updateStatus(BleConnectionStatus.searching);
    _addLog('Starting BLE scan...');

    await FlutterBluePlus.stopScan();
    _scanSubscription?.cancel();

    _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
      for (final result in results) {
        final advertisedId = result.advertisementData.serviceData[serviceUuid]
            ?.map((value) => String.fromCharCode(value))
            .join();
        if (advertisedId != null && advertisedId == selfId) continue;
        if (advertisedId != null && advertisedId.isNotEmpty) {
          _observationsController.add(
            BleDeviceObservation(
              deviceId: advertisedId,
              rssi: result.rssi,
              detectedAt: DateTime.now(),
              device: result.device,
            ),
          );
        }
        final exists = _devices.any(
          (d) => d.device.remoteId == result.device.remoteId,
        );
        if (!exists) {
          _devices.add(result);
          _devicesController.add(List.from(_devices));
          final name = result.device.platformName.isNotEmpty
              ? result.device.platformName
              : result.advertisementData.advName;
          _addLog('Found: $name RSSI=${result.rssi}');
        }
      }
    }, onError: (error) => _addLog('Scan error: $error'));

    try {
      await FlutterBluePlus.startScan(
        withServices: [serviceUuid],
        timeout: continuous
            ? const Duration(seconds: 30)
            : const Duration(seconds: 10),
      );
    } catch (e) {
      _addLog('Start scan error: $e');
    }

    _updateStatus(
      _hostActive ? BleConnectionStatus.hostActive : BleConnectionStatus.idle,
    );
  }

  Future<void> connectToDevice(BluetoothDevice device) async {
    try {
      await FlutterBluePlus.stopScan();
      _updateStatus(BleConnectionStatus.searching);
      _addLog('Connecting ${device.remoteId}');

      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 15),
        autoConnect: false,
      );

      connectedDevice = device;
      _updateStatus(BleConnectionStatus.connected);
      _addLog('Connected');
      await _discoverServices();
    } catch (e) {
      _addLog('Connection error: $e');
      _updateStatus(BleConnectionStatus.error);
    }
  }

  Future<void> _discoverServices() async {
    if (connectedDevice == null) return;

    final services = await connectedDevice!.discoverServices();
    for (final service in services) {
      if (service.uuid != serviceUuid) continue;
      for (final characteristic in service.characteristics) {
        if (characteristic.uuid == rxUuid) writeCharacteristic = characteristic;
        if (characteristic.uuid == txUuid) {
          notifyCharacteristic = characteristic;
          await _enableNotifications();
        }
      }
    }
  }

  Future<void> _enableNotifications() async {
    if (notifyCharacteristic == null) return;
    try {
      await notifyCharacteristic!.setNotifyValue(true);
      notifyCharacteristic!.onValueReceived.listen((value) {
        if (value.isEmpty) return;
        final text = utf8.decode(value, allowMalformed: true);
        _addLog('RX: $text');
        _messagesController.add(text);
      });
    } catch (e) {
      _addLog('Notification error: $e');
    }
  }

  Future<void> sendMessage(String text) async {
    if (text.isEmpty || writeCharacteristic == null) {
      _addLog('Belum terhubung ke BLE Host');
      return;
    }

    try {
      final data = utf8.encode(text);
      if (data.length > 180) {
        _addLog('Message terlalu panjang untuk Safety Connection');
        return;
      }
      await writeCharacteristic!.write(data, withoutResponse: false);
      _addLog('TX: $text');
    } catch (e) {
      _addLog('Send error: $e');
    }
  }

  /// Broadcast SOS signal via BLE mesh. Uses the shared codec so peers can
  /// attribute the alert to this device. Coordinates are optional and never
  /// leave the device over BLE; SOS location is persisted locally.
  Future<void> broadcastSos({
    double? lat,
    double? lng,
    required int userId,
  }) async {
    final deviceId = await localDeviceId;
    final payload = BleMessageCodec.sos(
      deviceId: deviceId,
      userId: userId,
      timestamp: DateTime.now(),
    );
    await broadcastMessage(payload);
    _sosController.add(payload);
  }

  Future<void> disconnect() async {
    if (connectedDevice == null) return;
    try {
      await connectedDevice!.disconnect();
      connectedDevice = null;
      writeCharacteristic = null;
      notifyCharacteristic = null;
      _updateStatus(BleConnectionStatus.disconnected);
      _addLog('Disconnected');
    } catch (e) {
      _addLog('Disconnect error: $e');
    }
  }

  void _addLog(String text) {
    final time = DateTime.now().toLocal().toString().substring(11, 19);
    _logsController.add('[$time] $text');
  }

  void dispose() {
    disconnectAllPeers();
    _scanRestartTimer?.cancel();
    _scanSubscription?.cancel();
    _eventSubscription?.cancel();
    _statusController.close();
    _devicesController.close();
    _logsController.close();
    _messagesController.close();
    _sosController.close();
    _observationsController.close();
  }
}
