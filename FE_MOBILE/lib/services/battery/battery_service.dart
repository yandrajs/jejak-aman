import 'package:flutter/services.dart';

class BatteryService {
  static const _channel = MethodChannel('ble_poc/native');

  Future<int?> readLevel() async {
    try {
      final value = await _channel.invokeMethod<int>('getBatteryLevel');
      return value;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
