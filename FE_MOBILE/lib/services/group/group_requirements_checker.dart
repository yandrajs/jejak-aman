import 'package:geolocator/geolocator.dart';

import '../../core/services/ble_service.dart';

class GroupRequirementsResult {
  const GroupRequirementsResult({required this.ready, this.blockingReason});

  final bool ready;
  final String? blockingReason;
}

/// Validates GPS + Bluetooth before Group Mode actions.
class GroupRequirementsChecker {
  GroupRequirementsChecker(this._ble);

  final BleService _ble;

  Future<GroupRequirementsResult> check() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const GroupRequirementsResult(
        ready: false,
        blockingReason: 'GPS harus diaktifkan untuk menggunakan Group Mode.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return const GroupRequirementsResult(
        ready: false,
        blockingReason: 'Izin lokasi diperlukan untuk Group Mode.',
      );
    }

    if (!await _ble.requestPermissions()) {
      return const GroupRequirementsResult(
        ready: false,
        blockingReason: 'Izin Bluetooth diperlukan untuk Group Mode.',
      );
    }

    if (!await _ble.checkBluetooth()) {
      return const GroupRequirementsResult(
        ready: false,
        blockingReason:
            'Bluetooth harus diaktifkan untuk menggunakan Group Mode.',
      );
    }

    return const GroupRequirementsResult(ready: true);
  }
}
