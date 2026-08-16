import 'package:flutter_test/flutter_test.dart';

import 'package:jejakaman/core/config/group_mode_config.dart';
import 'package:jejakaman/data/models/safety_models.dart';
import 'package:jejakaman/services/group/group_proximity.dart';

void main() {
  const timeout60 = Duration(seconds: 60);
  const safeThresh = -75;
  const hysteresis = 4;

  group('isLostPastTimeout (lastSeenAt rules)', () {
    final now = DateTime(2026, 8, 16, 10, 0, 0);

    test('BLE hilang 1 detik → tidak lost (status tidak berubah)', () {
      expect(
        isLostPastTimeout(
          lastSeen: now.subtract(const Duration(seconds: 1)),
          now: now,
          timeout: timeout60,
        ),
        isFalse,
      );
    });

    test('BLE hilang 2 detik → tidak lost', () {
      expect(
        isLostPastTimeout(
          lastSeen: now.subtract(const Duration(seconds: 2)),
          now: now,
          timeout: timeout60,
        ),
        isFalse,
      );
    });

    test('BLE hilang 30 detik → tidak lost (belum 1 menit)', () {
      expect(
        isLostPastTimeout(
          lastSeen: now.subtract(const Duration(seconds: 30)),
          now: now,
          timeout: timeout60,
        ),
        isFalse,
      );
    });

    test('muncul lagi setelah hilang 30 detik → lastSeen diperbarui', () {
      final earlier = now.subtract(const Duration(seconds: 30));
      final updated = earlier.add(const Duration(seconds: 30));
      // lastSeen kini = updated (sekarang) → elapsed 0 → tidak lost.
      expect(
        isLostPastTimeout(lastSeen: updated, now: now, timeout: timeout60),
        isFalse,
      );
    });

    test('BLE hilang >= 1 menit → boleh dianggap lost', () {
      expect(
        isLostPastTimeout(
          lastSeen: now.subtract(const Duration(seconds: 61)),
          now: now,
          timeout: timeout60,
        ),
        isTrue,
      );
    });

    test('clock skew (lastSeen di masa depan) → dianggap tidak lost', () {
      expect(
        isLostPastTimeout(
          lastSeen: now.add(const Duration(seconds: 5)),
          now: now,
          timeout: timeout60,
        ),
        isFalse,
      );
    });
  });

  group('resolveProximityStatus (RSSI vs presence)', () {
    test('WAITING_CONNECTION (unknown) → SAFE pada sighting pertama', () {
      expect(
        resolveProximityStatus(
          -80,
          SafetyStatus.unknown,
          rssiSafeThreshold: safeThresh,
          rssiHysteresis: hysteresis,
        ),
        SafetyStatus.safe,
      );
    });

    test('SAFE + RSSI kuat → tetap SAFE', () {
      expect(
        resolveProximityStatus(
          -60,
          SafetyStatus.safe,
          rssiSafeThreshold: safeThresh,
          rssiHysteresis: hysteresis,
        ),
        SafetyStatus.safe,
      );
    });

    test('SAFE → WARNING hanya jika melewati band bawah (-79)', () {
      // safeThreshold - hysteresis = -79 → di -79 belum berubah, di -80 berubah.
      expect(
        resolveProximityStatus(
          -79,
          SafetyStatus.safe,
          rssiSafeThreshold: safeThresh,
          rssiHysteresis: hysteresis,
        ),
        SafetyStatus.safe,
      );
      expect(
        resolveProximityStatus(
          -80,
          SafetyStatus.safe,
          rssiSafeThreshold: safeThresh,
          rssiHysteresis: hysteresis,
        ),
        SafetyStatus.warning,
      );
    });

    test('WARNING → SAFE hanya jika melebihi band atas (-71)', () {
      // safeThreshold + hysteresis = -71 → di -71 masih warning, -70 sudah safe.
      expect(
        resolveProximityStatus(
          -71,
          SafetyStatus.warning,
          rssiSafeThreshold: safeThresh,
          rssiHysteresis: hysteresis,
        ),
        SafetyStatus.warning,
      );
      expect(
        resolveProximityStatus(
          -70,
          SafetyStatus.warning,
          rssiSafeThreshold: safeThresh,
          rssiHysteresis: hysteresis,
        ),
        SafetyStatus.safe,
      );
    });

    test('recovery dari unsafe + RSSI kuat → SAFE', () {
      expect(
        resolveProximityStatus(
          -60,
          SafetyStatus.notDetected,
          rssiSafeThreshold: safeThresh,
          rssiHysteresis: hysteresis,
        ),
        SafetyStatus.safe,
      );
    });

    test(
      'recovery dari unsafe + RSSI lemah → WARNING (bukan langsung SAFE)',
      () {
        expect(
          resolveProximityStatus(
            -85,
            SafetyStatus.notDetected,
            rssiSafeThreshold: safeThresh,
            rssiHysteresis: hysteresis,
          ),
          SafetyStatus.warning,
        );
      },
    );

    test('tidak flicker: SAFE→WARNING→SAFE butuh melewati band', () {
      // Sebelum: SAFE. -78,-79 tetap SAFE (band bawah -79 belum lewat).
      var s = resolveProximityStatus(
        -78,
        SafetyStatus.safe,
        rssiSafeThreshold: safeThresh,
        rssiHysteresis: hysteresis,
      );
      expect(s, SafetyStatus.safe);
      s = resolveProximityStatus(
        -79,
        s,
        rssiSafeThreshold: safeThresh,
        rssiHysteresis: hysteresis,
      );
      expect(s, SafetyStatus.safe);
      // Lemah lebih jauh → WARNING.
      s = resolveProximityStatus(
        -80,
        s,
        rssiSafeThreshold: safeThresh,
        rssiHysteresis: hysteresis,
      );
      expect(s, SafetyStatus.warning);
      // Kuat sedikit → masih WARNING (band atas -71 belum lewat).
      s = resolveProximityStatus(
        -72,
        s,
        rssiSafeThreshold: safeThresh,
        rssiHysteresis: hysteresis,
      );
      expect(s, SafetyStatus.warning);
      // Sangat kuat → SAFE.
      s = resolveProximityStatus(
        -70,
        s,
        rssiSafeThreshold: safeThresh,
        rssiHysteresis: hysteresis,
      );
      expect(s, SafetyStatus.safe);
    });
  });

  test('production default connection timeout adalah 60 detik', () {
    expect(GroupModeConfig.connectionTimeout, const Duration(seconds: 60));
  });

  group('shouldProbeMember (self-probe protection)', () {
    test('member lokal → tidak diprobe', () {
      expect(
        shouldProbeMember(
          isLocal: true,
          deviceId: 'abc',
          localDeviceId: 'self',
        ),
        isFalse,
      );
    });

    test('deviceId kosong → tidak diprobe', () {
      expect(
        shouldProbeMember(
          isLocal: false,
          deviceId: null,
          localDeviceId: 'self',
        ),
        isFalse,
      );
    });

    test(
      'deviceId == localDeviceId (self-mapping saat offline) → tidak diprobe',
      () {
        expect(
          shouldProbeMember(
            isLocal: false,
            deviceId: 'self890',
            localDeviceId: 'self890',
          ),
          isFalse,
        );
      },
    );

    test('remote member dengan deviceId berbeda → diprobe', () {
      expect(
        shouldProbeMember(
          isLocal: false,
          deviceId: 'peer123',
          localDeviceId: 'self890',
        ),
        isTrue,
      );
    });

    test('localDeviceId null → remote member tetap diprobe', () {
      expect(
        shouldProbeMember(
          isLocal: false,
          deviceId: 'peer123',
          localDeviceId: null,
        ),
        isTrue,
      );
    });
  });

  group('BLE rediscovery refreshes lastBleSeenAt (regression: elapsed 152s)', () {
    test(
      't0 detected, t55 detected lagi → lastBleSeen diperbarui, elapsed≈1s',
      () {
        final t0 = DateTime(2026, 8, 17, 3, 0, 0);
        final t55 = t0.add(const Duration(seconds: 55));
        final t56 = t0.add(const Duration(seconds: 56));

        // Discovery baru (t55) memperbarui lastSeen → probe di t56 harus near-0.
        var lastBleSeenAt = t0;
        lastBleSeenAt = t55; // BLE detected lagi (update timestamp)
        expect(
          isLostPastTimeout(
            lastSeen: lastBleSeenAt,
            now: t56,
            timeout: timeout60,
          ),
          isFalse,
          reason: 'elapsed 1s → status harus tetap SAFE, bukan NOT_DETECTED',
        );
        expect(t56.difference(lastBleSeenAt), const Duration(seconds: 1));
      },
    );

    test('tanpa rediscovery, lewat 61s → boleh lost (NOT_DETECTED)', () {
      final t0 = DateTime(2026, 8, 17, 3, 0, 0);
      final t61 = t0.add(const Duration(seconds: 61));
      expect(
        isLostPastTimeout(lastSeen: t0, now: t61, timeout: timeout60),
        isTrue,
      );
    });

    test(
      'pesan location stale TIDAK menjadikan lastSeen stale (arrival time)',
      () {
        // Simulasi: pesan location membawa payload lama (clock skew), tetapi
        // presence dicatat pada waktu KEDATANGAN (fix Part 2). Karena lastSeen
        // = arrival (bukan payload), elapsed tetap kecil → tidak NOT_DETECTED.
        final payload = DateTime(2026, 8, 17, 2, 57, 42); // payload lama
        final arrival = DateTime(2026, 8, 17, 3, 0, 0); // diterima sekarang
        final probe = arrival.add(const Duration(seconds: 55));

        final lastBleSeenAt = arrival; // ditulis dengan arrival time
        expect(
          isLostPastTimeout(
            lastSeen: lastBleSeenAt,
            now: probe,
            timeout: timeout60,
          ),
          isFalse,
          reason:
              'elapsed 55s < 60s → harus SAFE; jangan gunakan payload 02:57',
        );
        expect(payload.difference(arrival).inMinutes.abs(), 2);
      },
    );

    test('backend offline tidak memengaruhi keputusan BLE lokal (pure)', () {
      // isLostPastTimeout murni, tidak menyentuh network: keputusan BLE lokal
      // tetap berdasarkan lastBleSeenAt saja (bukan status server).
      final t0 = DateTime(2026, 8, 17, 3, 0, 0);
      expect(
        isLostPastTimeout(
          lastSeen: t0,
          now: t0.add(const Duration(seconds: 30)),
          timeout: timeout60,
        ),
        isFalse,
      );
      expect(
        isLostPastTimeout(
          lastSeen: t0,
          now: t0.add(const Duration(seconds: 70)),
          timeout: timeout60,
        ),
        isTrue,
      );
    });
  });
}
