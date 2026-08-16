import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../app/app_environment.dart';
import '../../data/dummy/jejakaman_dummy_data.dart';
import '../../data/models/safety_models.dart';

abstract class GpsService extends ChangeNotifier {
  GpsPoint? get current;
  List<GpsPoint> get track;
  bool get isActive;
  double get distanceKm;
  double get speedKmh;
  double get altitudeM;
  Duration get duration;

  Future<void> start();
  Future<void> stop();
  void setActive(bool value);
  Future<GpsPoint?> fetchCurrentPoint();

  static GpsService create() =>
      AppEnvironment.mockMode ? MockGpsService() : RealGpsService();
}

class RealGpsService extends GpsService {
  StreamSubscription<Position>? _subscription;
  final List<GpsPoint> _track = [];
  GpsPoint? _current;
  DateTime? _startedAt;
  double _distanceMeters = 0;
  bool _active = false;

  @override
  GpsPoint? get current => _current;
  @override
  List<GpsPoint> get track => List.unmodifiable(_track);
  @override
  bool get isActive => _active;
  @override
  double get distanceKm => _distanceMeters / 1000;
  @override
  double get speedKmh => (_current?.speedKmh ?? 0).clamp(0, 200);
  @override
  double get altitudeM => _current?.altitude ?? 0;
  @override
  Duration get duration => _startedAt == null
      ? Duration.zero
      : DateTime.now().difference(_startedAt!);

  @override
  Future<void> start() async {
    if (!await Geolocator.isLocationServiceEnabled())
      throw StateError('Layanan lokasi tidak aktif.');
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied)
      permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever)
      throw StateError('Izin lokasi diperlukan untuk merekam pendakian.');
    _startedAt ??= DateTime.now();
    _active = true;
    await _subscription?.cancel();
    final initial = await _readCurrentPosition();
    if (initial != null) _applyPosition(initial, recordDistance: false);
    _subscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen(
          _onPosition,
          onError: (_) {
            _active = false;
            notifyListeners();
          },
        );
    notifyListeners();
  }

  @override
  Future<GpsPoint?> fetchCurrentPoint() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied)
      permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever)
      return null;
    final position = await _readCurrentPosition();
    if (position == null) return null;
    final point = _pointFromPosition(position);
    if (_active) _applyPosition(position, recordDistance: _current != null);
    return point;
  }

  Future<Position?> _readCurrentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 15));
    } catch (_) {
      return null;
    }
  }

  GpsPoint _pointFromPosition(Position position) => GpsPoint(
    latitude: position.latitude,
    longitude: position.longitude,
    altitude: position.altitude,
    accuracy: position.accuracy,
    speedKmh: position.speed < 0 ? 0 : position.speed * 3.6,
    timestamp: position.timestamp,
  );

  void _applyPosition(Position position, {required bool recordDistance}) {
    if (!_active && _current == null) {
      _active = true;
    }
    if (position.accuracy > 60) return;
    final next = _pointFromPosition(position);
    if (recordDistance && _current != null) {
      final metres = Geolocator.distanceBetween(
        _current!.latitude,
        _current!.longitude,
        next.latitude,
        next.longitude,
      );
      if (metres < 3 || metres > 500) return;
      _distanceMeters += metres;
    }
    _current = next;
    if (_track.isEmpty || _track.last.timestamp != next.timestamp) {
      _track.add(next);
    }
    notifyListeners();
  }

  void _onPosition(Position position) {
    if (!_active || position.accuracy > 60) return;
    _applyPosition(position, recordDistance: _current != null);
  }

  @override
  Future<void> stop() async {
    _active = false;
    await _subscription?.cancel();
    _subscription = null;
    _track.clear();
    _current = null;
    _startedAt = null;
    _distanceMeters = 0;
    notifyListeners();
  }

  @override
  void setActive(bool value) {
    _active = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class MockGpsService extends GpsService {
  MockGpsService() {
    _track = List.of(JejakAmanDummyData.trackPoints());
    _current = _track.isNotEmpty ? _track.last : null;
  }

  Timer? _timer;
  late List<GpsPoint> _track;
  GpsPoint? _current;
  bool _active = true;
  DateTime? _startedAt;
  int _tick = 0;

  @override
  GpsPoint? get current => _current;

  @override
  List<GpsPoint> get track => List.unmodifiable(_track);

  @override
  bool get isActive => _active;

  @override
  double get distanceKm => 6.82 + (_tick * 0.01);

  @override
  double get speedKmh => _current?.speedKmh ?? 2.4;

  @override
  double get altitudeM => _current?.altitude ?? 2180;

  @override
  Duration get duration {
    if (_startedAt == null) {
      return const Duration(hours: 3, minutes: 24, seconds: 18);
    }
    return DateTime.now().difference(_startedAt!);
  }

  @override
  Future<GpsPoint?> fetchCurrentPoint() async {
    final last = _current ?? (_track.isNotEmpty ? _track.last : null);
    return last;
  }

  @override
  Future<void> start() async {
    _startedAt ??= DateTime.now().subtract(
      const Duration(hours: 3, minutes: 24, seconds: 18),
    );
    _active = true;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_active) return;
      _tick++;
      final last = _current ?? JejakAmanDummyData.trackPoints().last;
      _current = GpsPoint(
        latitude: last.latitude + 0.00012,
        longitude: last.longitude + 0.0001,
        altitude: last.altitude + 2,
        speedKmh: 2.2 + (_tick % 5) * 0.1,
        accuracy: 5,
        timestamp: DateTime.now(),
      );
      _track = [..._track, _current!];
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    notifyListeners();
  }

  @override
  void setActive(bool value) {
    _active = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
