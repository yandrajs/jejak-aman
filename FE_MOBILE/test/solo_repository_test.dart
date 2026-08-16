import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:jejakaman/data/local/jejak_aman_database.dart';
import 'package:jejakaman/data/local/local_safety_repository.dart';
import 'package:jejakaman/data/models/solo_checkpoint.dart';

void main() {
  late JejakAmanDatabase db;
  late LocalSafetyRepository repo;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    final testDb = await databaseFactory.openDatabase(inMemoryDatabasePath);
    await JejakAmanDatabase.applySchema(testDb);
    db = JejakAmanDatabase.wrap(testDb);
    repo = LocalSafetyRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  SoloCheckpointInput input(String name, DateTime t) =>
      SoloCheckpointInput(name: name, targetTime: t);

  test(
    'create solo session persists active session + dynamic checkpoints',
    () async {
      final sessionId = await repo.createSoloSession(
        mountainName: 'Gunung Semeru',
        checkpoints: [
          input('Pos 1', DateTime(2026, 3, 12, 10, 45)),
          input('Pos 2', DateTime(2026, 3, 12, 12, 45)),
          input('Pos 3', DateTime(2026, 3, 13, 14, 45)),
          input('Puncak', DateTime(2026, 3, 14, 8, 0)),
        ],
        userId: 'user-1',
      );

      expect(sessionId, isNotEmpty);
      final session = await repo.activeSoloSession();
      expect(session, isNotNull);
      expect(session!['mode'], 'solo');
      expect(session['status'], 'active');

      final checkpoints = await repo.getCheckpoints(sessionId);
      expect(checkpoints.length, 4);
      expect(checkpoints.map((c) => c.name), [
        'Pos 1',
        'Pos 2',
        'Pos 3',
        'Puncak',
      ]);
      expect(checkpoints.map((c) => c.order), [0, 1, 2, 3]);
      expect(checkpoints.first.status, SoloCheckpointStatus.current);
      expect(checkpoints.last.targetTime, DateTime(2026, 3, 14, 8, 0));
    },
  );

  test('checkpoint target time round-trips in original timezone', () async {
    final local = DateTime(2026, 5, 1, 6, 30);
    final sessionId = await repo.createSoloSession(
      mountainName: 'Gunung Rinjani',
      checkpoints: [input('Pos 1', local)],
      userId: 'user-2',
    );
    final checkpoints = await repo.getCheckpoints(sessionId);
    expect(checkpoints.single.targetTime.isAtSameMomentAs(local), isTrue);
    // Komponen lokal tidak berubah (samakan jam/menit & tanggal).
    expect(checkpoints.single.targetTime.hour, 6);
    expect(checkpoints.single.targetTime.minute, 30);
    expect(checkpoints.single.targetTime.day, 1);
  });

  test('next checkpoint moves after completeCheckpoint', () async {
    final sessionId = await repo.createSoloSession(
      mountainName: 'Gunung Gede',
      checkpoints: [
        input('Pos 1', DateTime(2026, 3, 12, 10, 45)),
        input('Pos 2', DateTime(2026, 3, 12, 12, 45)),
        input('Puncak', DateTime(2026, 3, 13, 8, 0)),
      ],
      userId: 'user-3',
    );

    var progress = await repo.getSoloProgress(sessionId);
    expect(progress.next?.name, 'Pos 1');

    await repo.completeCheckpoint(progress.next!.id);

    progress = await repo.getSoloProgress(sessionId);
    expect(progress.next?.name, 'Pos 2');
    expect(progress.checkpoints[0].status, SoloCheckpointStatus.completed);
    expect(progress.checkpoints[0].completedAt, isNotNull);
    expect(progress.checkpoints[1].status, SoloCheckpointStatus.current);
  });

  test('completing all checkpoints yields allCompleted', () async {
    final sessionId = await repo.createSoloSession(
      mountainName: 'Gunung Papandayan',
      checkpoints: [
        input('Pos 1', DateTime(2026, 3, 12, 10, 45)),
        input('Puncak', DateTime(2026, 3, 12, 14, 0)),
      ],
      userId: 'user-4',
    );

    for (var i = 0; i < 2; i++) {
      final p = await repo.getSoloProgress(sessionId);
      await repo.completeCheckpoint(p.next!.id);
    }

    final progress = await repo.getSoloProgress(sessionId);
    expect(progress.allCompleted, isTrue);
    expect(progress.next, isNull);
  });

  test('updateCheckpointTarget changes time without new session', () async {
    final sessionId = await repo.createSoloSession(
      mountainName: 'Gunung Lawu',
      checkpoints: [input('Pos 1', DateTime(2026, 3, 12, 10, 45))],
      userId: 'user-5',
    );

    final checkpoints = await repo.getCheckpoints(sessionId);
    final id = checkpoints.first.id;

    await repo.updateCheckpointTarget(id, DateTime(2026, 3, 12, 14, 30));

    final updated = await repo.getCheckpoints(sessionId);
    expect(updated.first.targetTime, DateTime(2026, 3, 12, 14, 30));
    expect(updated.first.id, id, reason: 'session & checkpoint ID tetap sama');
  });

  test('updateCheckpointTarget logs history entries (append-only)', () async {
    final sessionId = await repo.createSoloSession(
      mountainName: 'Gunung Lawu',
      checkpoints: [input('Pos 1', DateTime(2026, 3, 12, 10, 45))],
      userId: 'user-7',
    );

    final checkpoints = await repo.getCheckpoints(sessionId);
    final id = checkpoints.first.id;
    final changedAt = DateTime(2026, 3, 12, 12, 0);

    await repo.updateCheckpointTarget(
      id,
      DateTime(2026, 3, 12, 14, 30),
      changedAt: changedAt,
    );
    await repo.updateCheckpointTarget(
      id,
      DateTime(2026, 3, 12, 16, 0),
      changedAt: changedAt.add(const Duration(hours: 1)),
    );

    final history = await repo.getCheckpointHistory(sessionId);
    expect(history.length, 2);
    // Terbaru dulu.
    expect(history.first.newTargetTime, DateTime(2026, 3, 12, 16, 0));
    expect(history.first.previousTargetTime, DateTime(2026, 3, 12, 14, 30));
    expect(history.last.previousTargetTime, DateTime(2026, 3, 12, 10, 45));
    expect(history.every((e) => e.checkpointId == id), isTrue);
    expect(history.every((e) => e.sessionId == sessionId), isTrue);
  });

  test('session survives database reopen (restart simulation)', () async {
    // DB file nyata di folder temp.
    final dir = await Directory.systemTemp.createTemp('jekaja_test');
    final path = '${dir.path}/jejakaman_restart.db';
    final dbA = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(version: 4),
    );
    await JejakAmanDatabase.applySchema(dbA);
    final repoA = LocalSafetyRepository(JejakAmanDatabase.wrap(dbA));

    final sessionId = await repoA.createSoloSession(
      mountainName: 'Gunung Tidar',
      checkpoints: [
        input('Pos 1', DateTime(2026, 3, 12, 10, 45)),
        input('Puncak', DateTime(2026, 3, 13, 8, 0)),
      ],
      userId: 'user-6',
    );
    await dbA.close();

    // "Restart": buka file yang sama lagi. Skema sudah ada di disk (tidak
    // perlu applySchema ulang).
    final dbB = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(version: 4),
    );
    final repoB = LocalSafetyRepository(JejakAmanDatabase.wrap(dbB));

    final progress = await repoB.getSoloProgress(sessionId);
    expect(progress.checkpoints.length, 2);
    expect(
      progress.checkpoints.map((c) => c.id).toSet().length,
      2,
      reason: 'checkpoint ID stabil, bukan index',
    );
    await dbB.close();
    await dir.delete(recursive: true);
  });
}
