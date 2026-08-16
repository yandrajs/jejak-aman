import 'package:uuid/uuid.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/models/safety_models.dart';
import '../../data/models/solo_checkpoint.dart';
import 'jejak_aman_database.dart';

class LocalSafetyRepository {
  LocalSafetyRepository(this._database);
  final JejakAmanDatabase _database;
  static const _uuid = Uuid();

  Future<String> createSession({
    required HikingMode mode,
    required String name,
    String? userId,
    String? groupId,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toIso8601String();
    await _database.db.insert('hiking_sessions', {
      'client_uuid': id,
      'user_id': userId,
      'group_id': groupId,
      'mode': mode.name,
      'name': name,
      'started_at': now,
      'status': 'active',
      'sync_status': 'pending',
    });
    await _queue('sessions', id, {
      'client_uuid': id,
      'user_id': userId,
      'group_id': groupId,
      'mode': mode.name,
      'name': name,
      'started_at': now,
      'status': 'active',
    });
    return id;
  }

  Future<Map<String, Object?>?> activeSession() => _database.activeSession();

  /// Solo active session terbaru (mode=solo, status=active).
  Future<Map<String, Object?>?> activeSoloSession() async {
    final rows = await _database.db.query(
      'hiking_sessions',
      where: "mode = 'solo' AND status = 'active'",
      orderBy: 'started_at DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Buat sesi solo baru (wrapper createSession) + seluruh checkpoint.
  /// Jika penyimpanan checkpoint gagal, sesi di-rollback (dihapus).
  Future<String> createSoloSession({
    required String mountainName,
    required List<SoloCheckpointInput> checkpoints,
    String? userId,
  }) async {
    final sessionId = await createSession(
      mode: HikingMode.solo,
      name: mountainName,
      userId: userId,
    );
    try {
      await insertCheckpoints(sessionId, checkpoints);
    } catch (_) {
      await deleteHistory(sessionId);
      rethrow;
    }
    return sessionId;
  }

  /// Simpan seluruh checkpoint untuk sebuah sesi solo.
  Future<void> insertCheckpoints(
    String sessionId,
    List<SoloCheckpointInput> inputs,
  ) async {
    if (inputs.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    await _database.transaction((tx) async {
      for (var i = 0; i < inputs.length; i++) {
        final input = inputs[i];
        final id = _uuid.v4();
        await tx.insert('solo_checkpoints', {
          'id': id,
          'session_id': sessionId,
          'checkpoint_order': i,
          'name': input.name,
          'target_time': input.targetTime.toIso8601String(),
          'status': i == 0
              ? SoloCheckpointStatus.current.name
              : SoloCheckpointStatus.pending.name,
          'completed_at': null,
          'created_at': now,
          'updated_at': now,
        });
      }
    });
  }

  /// Semua checkpoint sesi (urut naik).
  Future<List<SoloCheckpoint>> getCheckpoints(String sessionId) async {
    final rows = await _database.db.query(
      'solo_checkpoints',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'checkpoint_order ASC',
    );
    return rows.map(SoloCheckpoint.fromRow).toList();
  }

  /// Progress (list + index current) untuk sesi solo.
  Future<SoloProgress> getSoloProgress(String sessionId) async {
    final checkpoints = await getCheckpoints(sessionId);
    return SoloProgress.compute(checkpoints);
  }

  /// Tandai checkpoint selesai (manual) + promot checkpoint berikutnya jadi current.
  Future<void> completeCheckpoint(String checkpointId) async {
    await _database.transaction((tx) async {
      final rows = await tx.query(
        'solo_checkpoints',
        where: 'id = ?',
        whereArgs: [checkpointId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final row = rows.first;
      final sessionId = row['session_id'] as String;
      final order = (row['checkpoint_order'] as num).toInt();
      final now = DateTime.now().toIso8601String();

      await tx.update(
        'solo_checkpoints',
        {
          'status': SoloCheckpointStatus.completed.name,
          'completed_at': now,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [checkpointId],
      );

      // Promote checkpoint berikutnya (paling kecil > order, belum completed).
      final nextRows = await tx.query(
        'solo_checkpoints',
        where:
            "session_id = ? AND checkpoint_order > ? AND status != 'completed'",
        whereArgs: [sessionId, order],
        orderBy: 'checkpoint_order ASC',
        limit: 1,
      );
      if (nextRows.isNotEmpty) {
        await tx.update(
          'solo_checkpoints',
          {'status': SoloCheckpointStatus.current.name, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [nextRows.first['id']],
        );
      }
    });
  }

  /// Perbarui waktu target checkpoint (prediksi diubah kapan saja) + tulis
  /// riwayat perubahan (append-only) dalam satu transaksi.
  Future<void> updateCheckpointTarget(
    String checkpointId,
    DateTime newTarget, {
    DateTime? changedAt,
  }) async {
    final now = (changedAt ?? DateTime.now()).toIso8601String();
    await _database.transaction((tx) async {
      final rows = await tx.query(
        'solo_checkpoints',
        where: 'id = ?',
        whereArgs: [checkpointId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final row = rows.first;
      final previous = row['target_time']?.toString();

      await tx.update(
        'solo_checkpoints',
        {'target_time': newTarget.toIso8601String(), 'updated_at': now},
        where: 'id = ?',
        whereArgs: [checkpointId],
      );

      await tx.insert('solo_checkpoint_history', {
        'id': _uuid.v4(),
        'checkpoint_id': checkpointId,
        'session_id': row['session_id'],
        'name': row['name'],
        'previous_target_time': previous,
        'new_target_time': newTarget.toIso8601String(),
        'changed_at': now,
      });
    });
  }

  /// Riwayat perubahan target checkpoint sesi (kronologis terbaru dulu).
  Future<List<CheckpointHistoryEntry>> getCheckpointHistory(
    String sessionId,
  ) async {
    final rows = await _database.db.query(
      'solo_checkpoint_history',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'changed_at DESC',
    );
    return rows.map(CheckpointHistoryEntry.fromRow).toList();
  }

  Future<void> recordPoint(
    String sessionId,
    GpsPoint point, {
    required double distanceKm,
    required int battery,
    required bool gpsActive,
  }) async {
    final id = _uuid.v4();
    final payload = {
      'client_uuid': id,
      'session_client_uuid': sessionId,
      'latitude': point.latitude,
      'longitude': point.longitude,
      'accuracy': point.accuracy,
      'speed': point.speedKmh / 3.6,
      'altitude': point.altitude,
      'recorded_at': point.timestamp.toIso8601String(),
    };
    await _database.transaction((tx) async {
      await tx.insert('gps_points', {...payload, 'sync_status': 'pending'});
      await tx.update(
        'hiking_sessions',
        {
          'distance': distanceKm,
          'last_latitude': point.latitude,
          'last_longitude': point.longitude,
          'battery': battery,
          'gps_status': gpsActive ? 'active' : 'inactive',
        },
        where: 'client_uuid = ?',
        whereArgs: [sessionId],
      );
      await tx.insert('sync_queue', _outbox('gps_points', id, payload));
    });
  }

  Future<void> recordEvent(
    String sessionId,
    String type,
    String status, {
    GpsPoint? point,
    Map<String, dynamic>? metadata,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toIso8601String();
    final payload = {
      'client_uuid': id,
      'session_client_uuid': sessionId,
      'type': type,
      'status': status,
      'latitude': point?.latitude,
      'longitude': point?.longitude,
      'metadata': metadata ?? <String, dynamic>{},
      'occurred_at': now,
    };
    await _database.transaction((tx) async {
      await tx.insert('safety_events', {
        ...payload,
        'metadata': JejakAmanDatabase.json(metadata ?? {}),
        'sync_status': 'pending',
      });
      await tx.insert('sync_queue', _outbox('safety_events', id, payload));
    });
  }

  Future<void> finishSession(
    String sessionId, {
    required DateTime endedAt,
    required SafetyStatus safetyStatus,
    required bool sosActive,
  }) async {
    final row = await _database.db.query(
      'hiking_sessions',
      where: 'client_uuid = ?',
      whereArgs: [sessionId],
      limit: 1,
    );
    if (row.isEmpty) return;
    final started = DateTime.tryParse('${row.first['started_at']}') ?? endedAt;
    final duration = endedAt.difference(started).inSeconds.clamp(0, 2147483647);
    final status = <String, dynamic>{
      'ended_at': endedAt.toIso8601String(),
      'duration': duration,
      'status': 'completed',
      'safety_status': safetyStatus.name,
    };
    await _database.transaction((tx) async {
      await tx.update(
        'hiking_sessions',
        status,
        where: 'client_uuid = ?',
        whereArgs: [sessionId],
      );
      final payload = <String, dynamic>{'client_uuid': sessionId, ...status};
      await tx.insert('sync_queue', _outbox('sessions', sessionId, payload));
    });
  }

  Future<void> cacheGroup(Map<String, dynamic> group) async {
    final id = '${group['id']}';
    await _database.db.insert('groups_cache', {
      'id': id,
      'payload': JejakAmanDatabase.json(group),
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _database.db.delete(
      'group_members_cache',
      where: 'group_id = ?',
      whereArgs: [id],
    );
    final members = group['members'];
    if (members is List) {
      for (final raw in members) {
        final member = Map<String, dynamic>.from(raw as Map);
        await _database.db.insert('group_members_cache', {
          'id': '${member['id']}',
          'group_id': id,
          'payload': JejakAmanDatabase.json(member),
          'updated_at': DateTime.now().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
  }

  Future<Map<String, dynamic>?> cachedGroup(String id) async {
    final rows = await _database.db.query(
      'groups_cache',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty
        ? null
        : JejakAmanDatabase.jsonMap(rows.first['payload'] as String);
  }

  Future<List<Map<String, dynamic>>> cachedGroups() async {
    final rows = await _database.db.query(
      'groups_cache',
      orderBy: 'updated_at DESC',
    );
    return rows
        .map((row) => JejakAmanDatabase.jsonMap(row['payload'] as String))
        .toList(growable: false);
  }

  Future<List<HikingHistoryItem>> listHistory({HikingMode? mode}) async {
    final rows = await _database.db.query(
      'hiking_sessions',
      orderBy: 'started_at DESC',
    );
    return rows
        .map(_historyFromRow)
        .where((item) => mode == null || item.mode == mode)
        .toList();
  }

  Future<void> deleteHistory(String sessionId) async {
    await _database.transaction((tx) async {
      await tx.delete(
        'gps_points',
        where: 'session_client_uuid = ?',
        whereArgs: [sessionId],
      );
      await tx.delete(
        'safety_events',
        where: 'session_client_uuid = ?',
        whereArgs: [sessionId],
      );
      await tx.delete(
        'sync_queue',
        where: 'client_uuid = ?',
        whereArgs: [sessionId],
      );
      await tx.delete(
        'hiking_sessions',
        where: 'client_uuid = ?',
        whereArgs: [sessionId],
      );
    });
  }

  HikingHistoryItem _historyFromRow(Map<String, Object?> row) {
    final started = DateTime.tryParse('${row['started_at']}') ?? DateTime.now();
    final endedRaw = row['ended_at']?.toString();
    final ended = endedRaw == null || endedRaw.isEmpty
        ? null
        : DateTime.tryParse(endedRaw);
    final storedDuration = (row['duration'] as num?)?.toInt() ?? 0;
    final duration = storedDuration > 0
        ? Duration(seconds: storedDuration)
        : ended != null
        ? ended.difference(started)
        : Duration.zero;
    final safety = (row['safety_status'] as String?)?.toLowerCase() ?? '';
    final outcome = switch (safety) {
      'critical' || 'sos' || 'signal_lost' => HikingSafetyOutcome.critical,
      'warning' ||
      'approaching' ||
      'out_of_range' => HikingSafetyOutcome.warning,
      _ => HikingSafetyOutcome.safe,
    };
    final modeName = (row['mode'] as String?) ?? HikingMode.solo.name;
    return HikingHistoryItem(
      id: '${row['client_uuid']}',
      mountainName: (row['name'] as String?)?.trim().isNotEmpty == true
          ? row['name'] as String
          : 'Sesi Pendakian',
      date: started,
      duration: duration,
      distanceKm: (row['distance'] as num?)?.toDouble() ?? 0,
      mode: modeName == HikingMode.group.name
          ? HikingMode.group
          : HikingMode.solo,
      outcome: outcome,
    );
  }

  Future<List<Map<String, dynamic>>> listEmergencyContacts() async {
    final rows = await _database.db.query(
      'emergency_contacts',
      orderBy: 'is_primary DESC, name ASC',
    );
    return rows
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<String> upsertEmergencyContact({
    required String name,
    required String phone,
    String? relationship,
    bool isPrimary = false,
    String? clientUuid,
  }) async {
    final id = clientUuid ?? _uuid.v4();
    if (isPrimary) {
      await _database.db.update('emergency_contacts', {'is_primary': 0});
    }
    final existing = await _database.db.query(
      'emergency_contacts',
      where: 'client_uuid = ?',
      whereArgs: [id],
      limit: 1,
    );
    final values = {
      'client_uuid': id,
      'name': name,
      'phone': phone,
      'relationship': relationship,
      'is_primary': isPrimary ? 1 : 0,
      'sync_status': 'pending',
    };
    if (existing.isEmpty) {
      await _database.db.insert('emergency_contacts', values);
    } else {
      await _database.db.update(
        'emergency_contacts',
        values,
        where: 'client_uuid = ?',
        whereArgs: [id],
      );
    }
    return id;
  }

  Future<void> deleteEmergencyContact(String clientUuid) async {
    await _database.db.delete(
      'emergency_contacts',
      where: 'client_uuid = ?',
      whereArgs: [clientUuid],
    );
  }

  Future<void> _queue(String type, String id, Map<String, dynamic> payload) =>
      _database.db.insert('sync_queue', _outbox(type, id, payload));

  Map<String, dynamic> _outbox(
    String type,
    String id,
    Map<String, dynamic> payload,
  ) => {
    'id': _uuid.v4(),
    'client_uuid': id,
    'type': type,
    'payload': JejakAmanDatabase.json(payload),
    'created_at': DateTime.now().toIso8601String(),
  };
}
