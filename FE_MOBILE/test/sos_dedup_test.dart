import 'package:flutter_test/flutter_test.dart';

import 'package:jejakaman/data/models/safety_models.dart';
import 'package:jejakaman/services/group/ble_message_codec.dart';

void main() {
  group('IncomingSosAlert', () {
    test('carries sender identity and role', () {
      final alert = IncomingSosAlert(
        memberId: '42',
        memberName: 'Budi',
        userId: '7',
        isLeader: false,
        receivedAt: DateTime.utc(2026, 8, 16, 10),
      );
      expect(alert.memberId, '42');
      expect(alert.memberName, 'Budi');
      expect(alert.userId, '7');
      expect(alert.isLeader, isFalse);
      expect(alert.roleLabel, 'MEMBER');
      expect(alert.hasLocation, isFalse);
    });

    test('role label reflects leader', () {
      final leader = IncomingSosAlert(
        memberId: '1',
        memberName: 'Andi',
        isLeader: true,
        receivedAt: DateTime.utc(2026, 8, 16, 10),
      );
      expect(leader.roleLabel, 'HOST');
    });

    test('hasLocation only when both coordinates present', () {
      final withLoc = IncomingSosAlert(
        memberId: '2',
        memberName: 'Budi',
        receivedAt: DateTime.utc(2026, 8, 16, 10),
        latitude: -6.123,
        longitude: 106.456,
      );
      expect(withLoc.hasLocation, isTrue);

      final missingLng = IncomingSosAlert(
        memberId: '3',
        memberName: 'Citra',
        receivedAt: DateTime.utc(2026, 8, 16, 10),
        latitude: -6.123,
      );
      expect(missingLng.hasLocation, isFalse);
    });
  });

  group('SOS deduplication key', () {
    const deviceId = 'DEVICE_B';
    final ts = DateTime.utc(2026, 8, 16, 11, 30, 25);

    test('identical sos payload produces identical dedup key', () {
      final rawA = BleMessageCodec.sos(
        deviceId: deviceId,
        userId: 7,
        timestamp: ts,
      ).trim();
      final rawB = BleMessageCodec.sos(
        deviceId: deviceId,
        userId: 7,
        timestamp: ts,
      ).trim();

      // Kedua pengiriman (native notify vs GATT write) memakai payload yang
      // sama => key deviceId|timestamp identik => hanya diproses sekali.
      final keyA =
          '$deviceId|${BleMessageCodec.parse(rawA)!.timestamp.toUtc().toIso8601String()}';
      final keyB =
          '$deviceId|${BleMessageCodec.parse(rawB)!.timestamp.toUtc().toIso8601String()}';
      expect(keyA, keyB);
      expect(keyA, '$deviceId|2026-08-16T11:30:25.000Z');
    });

    test('new sos at different time has different key', () {
      final t1 = DateTime.utc(2026, 8, 16, 11, 30, 25);
      final t2 = DateTime.utc(2026, 8, 16, 11, 35, 25);
      final key1 =
          '$deviceId|${BleMessageCodec.parse(BleMessageCodec.sos(deviceId: deviceId, userId: 7, timestamp: t1))!.timestamp.toUtc().toIso8601String()}';
      final key2 =
          '$deviceId|${BleMessageCodec.parse(BleMessageCodec.sos(deviceId: deviceId, userId: 7, timestamp: t2))!.timestamp.toUtc().toIso8601String()}';
      expect(key1, isNot(key2));
    });
  });
}
