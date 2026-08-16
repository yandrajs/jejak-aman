import 'package:flutter_test/flutter_test.dart';

import 'package:jejakaman/data/models/solo_checkpoint.dart';

void main() {
  group('SoloCheckpoint model', () {
    test('round-trip toRow/fromRow preserves all fields & timezone', () {
      final utc = DateTime(2026, 3, 12, 10, 45);
      final cp = SoloCheckpoint(
        id: 'cp-1',
        sessionId: 'session-1',
        order: 0,
        name: 'Pos 1',
        targetTime: utc,
        status: SoloCheckpointStatus.current,
        completedAt: null,
        createdAt: DateTime(2026, 3, 10),
        updatedAt: DateTime(2026, 3, 10),
      );

      final restored = SoloCheckpoint.fromRow(cp.toRow());

      expect(restored.id, 'cp-1');
      expect(restored.sessionId, 'session-1');
      expect(restored.order, 0);
      expect(restored.name, 'Pos 1');
      expect(restored.targetTime, utc);
      expect(restored.status, SoloCheckpointStatus.current);
      expect(restored.completedAt, isNull);
    });

    test('checkpoint ID is stable, not derived from index', () {
      final a = SoloCheckpoint(
        id: 'uuid-a',
        sessionId: 's',
        order: 0,
        name: 'Pos 1',
        targetTime: DateTime(2026),
        status: SoloCheckpointStatus.pending,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(a.id, isNot(a.order.toString()));
    });

    test('completedAt round-trips when present', () {
      final done = DateTime(2026, 3, 12, 11, 0);
      final cp = SoloCheckpoint(
        id: 'cp-x',
        sessionId: 's',
        order: 2,
        name: 'Puncak',
        targetTime: DateTime(2026),
        status: SoloCheckpointStatus.completed,
        completedAt: done,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect(SoloCheckpoint.fromRow(cp.toRow()).completedAt, done);
    });
  });

  group('SoloProgress', () {
    SoloCheckpoint cp(int order, {required SoloCheckpointStatus status}) =>
        SoloCheckpoint(
          id: 'cp-$order',
          sessionId: 's',
          order: order,
          name: 'Pos $order',
          targetTime: DateTime(2026),
          status: status,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        );

    test('compute picks first non-completed as next', () {
      final progress = SoloProgress.compute([
        cp(0, status: SoloCheckpointStatus.completed),
        cp(1, status: SoloCheckpointStatus.current),
        cp(2, status: SoloCheckpointStatus.pending),
      ]);
      expect(progress.nextIndex, 1);
      expect(progress.next?.name, 'Pos 1');
      expect(progress.allCompleted, isFalse);
    });

    test('allCompleted true when every checkpoint completed', () {
      final progress = SoloProgress.compute([
        cp(0, status: SoloCheckpointStatus.completed),
        cp(1, status: SoloCheckpointStatus.completed),
      ]);
      expect(progress.nextIndex, isNull);
      expect(progress.allCompleted, isTrue);
    });

    test('empty list counts as all completed (no current)', () {
      final progress = SoloProgress.compute(const []);
      expect(progress.allCompleted, isTrue);
      expect(progress.next, isNull);
    });
  });

  group('soloCountdownLabel', () {
    test('positive remaining', () {
      expect(
        soloCountdownLabel(const Duration(hours: 1, minutes: 32)),
        '01 jam 32 menit lagi',
      );
    });

    test('late (negative)', () {
      expect(
        soloCountdownLabel(const Duration(minutes: -5)),
        'Terlambat 00 jam 05 menit',
      );
    });

    test('zero pad single digit', () {
      expect(
        soloCountdownLabel(const Duration(hours: 2, minutes: 3)),
        '02 jam 03 menit lagi',
      );
    });
  });
}
