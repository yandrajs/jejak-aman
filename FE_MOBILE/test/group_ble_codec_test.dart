import 'package:flutter_test/flutter_test.dart';

import 'package:jejakaman/core/config/group_mode_config.dart';
import 'package:jejakaman/services/group/ble_message_codec.dart';

void main() {
  test('production location sharing defaults to 30 seconds', () {
    expect(
      GroupModeConfig.locationSharingInterval,
      const Duration(seconds: 30),
    );
  });

  test('location message roundtrip', () {
    final ts = DateTime.utc(2026, 8, 13, 10, 0);
    final raw = BleMessageCodec.location(
      deviceId: 'DEVICE_B',
      latitude: -6.12345,
      longitude: 106.12345,
      timestamp: ts,
      userId: 2,
      sessionId: 'session-20',
    );

    final parsed = BleMessageCodec.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.type.name, 'location');
    expect(parsed.deviceId, 'DEVICE_B');
    expect(parsed.latitude, -6.12345);
    expect(parsed.longitude, 106.12345);
    expect(parsed.userId, 2);
    expect(parsed.sessionId, 'session-20');
  });

  test('disconnect message roundtrip', () {
    final ts = DateTime.utc(2026, 8, 13, 10, 15);
    final raw = BleMessageCodec.disconnect(deviceId: 'DEVICE_B', timestamp: ts);
    final parsed = BleMessageCodec.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.type.name, 'disconnect');
    expect(parsed.deviceId, 'DEVICE_B');
  });

  test('sessionEnd message roundtrip', () {
    final ts = DateTime.utc(2026, 8, 13, 10, 30);
    final raw = BleMessageCodec.sessionEnd(groupId: 'GROUP_1', timestamp: ts);
    final parsed = BleMessageCodec.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.type, BlePeerMessageType.sessionEnd);
    expect(parsed.sessionId, 'GROUP_1');
  });

  test('safeCheck message roundtrip', () {
    final ts = DateTime.utc(2026, 8, 13, 10, 45);
    final raw = BleMessageCodec.safeCheck(deviceId: 'DEVICE_B', timestamp: ts);
    final parsed = BleMessageCodec.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.type, BlePeerMessageType.safeCheck);
    expect(parsed.deviceId, 'DEVICE_B');
    expect(parsed.timestamp, ts.toLocal());
  });

  test('sos message roundtrip', () {
    final ts = DateTime.utc(2026, 8, 13, 11, 0);
    final raw = BleMessageCodec.sos(
      deviceId: 'DEVICE_B',
      userId: 7,
      timestamp: ts,
    );
    final parsed = BleMessageCodec.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.type, BlePeerMessageType.sos);
    expect(parsed.deviceId, 'DEVICE_B');
    expect(parsed.userId, 7);
    expect(parsed.timestamp, ts.toLocal());
  });
}
