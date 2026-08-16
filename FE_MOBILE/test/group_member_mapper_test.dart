import 'package:flutter_test/flutter_test.dart';

import 'package:jejakaman/data/models/safety_models.dart';
import 'package:jejakaman/services/group/group_member_mapper.dart';

void main() {
  test('maps api member and preserves previous ble state', () {
    final previous = GroupMemberSafety(
      id: '10',
      userId: '2',
      name: 'Budi',
      battery: 80,
      distanceMeters: 4.2,
      status: SafetyStatus.safe,
      lastDetected: DateTime(2026, 8, 13, 10),
      deviceId: 'DEVICE_B',
      lastLocation: GpsPoint(
        latitude: -6.1,
        longitude: 106.1,
        timestamp: DateTime(2026, 8, 13, 10),
      ),
      lastLocationAt: DateTime(2026, 8, 13, 10),
    );

    final mapped = GroupMemberMapper.fromApiMember(
      {
        'id': 10,
        'role': 'member',
        'user': {'id': 2, 'name': 'Budi', 'device_id': 'DEVICE_B'},
      },
      localUserId: '1',
      previous: previous,
    );

    expect(mapped.status, SafetyStatus.safe);
    expect(mapped.lastLocation?.latitude, -6.1);
    expect(mapped.deviceId, 'DEVICE_B');
    expect(mapped.isLocal, isFalse);
  });

  test('local member is always safe', () {
    final mapped = GroupMemberMapper.fromApiMember({
      'id': 1,
      'role': 'leader',
      'user': {'id': 1, 'name': 'Yandra', 'device_id': 'DEVICE_A'},
    }, localUserId: '1');

    expect(mapped.isLocal, isTrue);
    expect(mapped.isLeader, isTrue);
    expect(mapped.status, SafetyStatus.safe);
  });

  test('member is NOT local when localUserId is null (self-probe guard)', () {
    // Saat jaringan mati, localUserId bisa null → member dianggap bukan local.
    // Ini regresi-guard: coordinator kini memakai shouldProbeMember sehingga
    // member yang deviceId == localDeviceId tetap aman dari self-probe.
    final mapped = GroupMemberMapper.fromApiMember({
      'id': 1,
      'role': 'leader',
      'user': {'id': 1, 'name': 'Yandra', 'device_id': 'DEVICE_A'},
    }, localUserId: null);

    expect(mapped.isLocal, isFalse);
  });

  test('memberIdForDeviceId ignores unknown devices', () {
    final members = [
      GroupMemberSafety(
        id: '1',
        userId: '2',
        name: 'Budi',
        battery: 0,
        distanceMeters: 0,
        status: SafetyStatus.unknown,
        lastDetected: DateTime.fromMillisecondsSinceEpoch(0),
        deviceId: 'DEVICE_B',
      ),
    ];

    expect(GroupMemberMapper.memberIdForDeviceId(members, 'DEVICE_B'), '1');
    expect(
      GroupMemberMapper.memberIdForDeviceId(members, 'RANDOM', userId: 2),
      '1',
    );
    expect(GroupMemberMapper.memberIdForDeviceId(members, 'RANDOM'), isNull);
  });

  test('parses remote location sent as strings (Laravel decimal cast)', () {
    // Laravel `decimal:7` casts serialize as STRINGS ("-6.1234567"). This was
    // the root cause of "Lokasi belum tersedia": the previous `as num?` cast
    // threw a TypeError and aborted the whole member merge.
    final mapped = GroupMemberMapper.fromApiMember({
      'id': 20,
      'role': 'member',
      'last_latitude': '-6.1234567',
      'last_longitude': '106.7654321',
      'last_location_at': '2026-08-15T10:42:00.000000Z',
      'user': {'id': 2, 'name': 'Budi', 'device_id': 'DEVICE_B'},
    }, localUserId: '1');

    expect(mapped.lastLocation, isNotNull);
    expect(mapped.lastLocation!.latitude, closeTo(-6.1234567, 1e-6));
    expect(mapped.lastLocation!.longitude, closeTo(106.7654321, 1e-6));
    expect(mapped.lastLocationAt, isNotNull);
  });

  test('remote location stays null when backend has no location yet', () {
    final mapped = GroupMemberMapper.fromApiMember({
      'id': 21,
      'role': 'member',
      'user': {'id': 3, 'name': 'Citra', 'device_id': 'DEVICE_C'},
    }, localUserId: '1');

    expect(mapped.lastLocation, isNull);
    expect(mapped.lastLocationAt, isNull);
  });

  test('parses remote location sent as numbers', () {
    final mapped = GroupMemberMapper.fromApiMember({
      'id': 22,
      'role': 'member',
      'last_latitude': -7.25,
      'last_longitude': 110.5,
      'last_location_at': '2026-08-15T10:42:00.000000Z',
      'user': {'id': 4, 'name': 'Doni', 'device_id': 'DEVICE_D'},
    }, localUserId: '1');

    expect(mapped.lastLocation, isNotNull);
    expect(mapped.lastLocation!.latitude, closeTo(-7.25, 1e-6));
    expect(mapped.lastLocation!.longitude, closeTo(110.5, 1e-6));
  });

  test('fromApiMembers maps distinct members each with their own location', () {
    final members = GroupMemberMapper.fromApiMembers([
      {
        'id': 1,
        'role': 'leader',
        'last_latitude': '-6.1000000',
        'last_longitude': '106.1000000',
        'last_location_at': '2026-08-15T10:41:00.000000Z',
        'user': {'id': 1, 'name': 'Andi', 'device_id': 'DEVICE_A'},
      },
      {
        'id': 2,
        'role': 'member',
        'last_latitude': '-6.2000000',
        'last_longitude': '106.2000000',
        'last_location_at': '2026-08-15T10:42:00.000000Z',
        'user': {'id': 2, 'name': 'Budi', 'device_id': 'DEVICE_B'},
      },
    ], localUserId: '1');

    expect(members, hasLength(2));
    expect(members.first.lastLocation!.latitude, closeTo(-6.1, 1e-6));
    expect(members.last.lastLocation!.latitude, closeTo(-6.2, 1e-6));
    // Identity must be per member, not index/current-user.
    expect(members.first.userId, '1');
    expect(members.last.userId, '2');
  });
}
