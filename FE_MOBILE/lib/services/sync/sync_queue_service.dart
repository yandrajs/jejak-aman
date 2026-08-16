import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/services/secure_token_service.dart';
import '../../data/local/jejak_aman_database.dart';

/// Sends the SQLite outbox in batches. A failed row stays local for retry.
class SyncQueueService {
  SyncQueueService(this._database, this._api);
  final JejakAmanDatabase _database;
  final ApiClient _api;
  final SecureTokenService _tokens = SecureTokenService();
  static const maxRetries = 5;

  Future<int> get pendingCount async =>
      Sqflite.firstIntValue(
        await _database.db.rawQuery(
          "SELECT COUNT(*) FROM sync_queue WHERE status IN ('pending', 'failed')",
        ),
      ) ??
      0;

  Future<int> sync() async {
    // An unauthenticated launch must not consume retry attempts for offline data.
    final token = await _tokens.read();
    if (token == null || token.isEmpty) return 0;
    final rows = await _database.db.query(
      'sync_queue',
      where: "status IN ('pending', 'failed') AND retry_count < ?",
      whereArgs: [maxRetries],
      orderBy: 'created_at ASC',
      limit: 100,
    );
    if (rows.isEmpty) return 0;
    final payload = <String, List<Map<String, dynamic>>>{
      'sessions': [],
      'gps_points': [],
      'safety_events': [],
    };
    final ids = <String>[];
    for (final row in rows) {
      final type = row['type'] as String;
      if (!payload.containsKey(type)) continue;
      payload[type]!.add(
        Map<String, dynamic>.from(jsonDecode(row['payload'] as String) as Map),
      );
      ids.add(row['id'] as String);
    }
    if (ids.isEmpty) return 0;
    await _database.db.update(
      'sync_queue',
      {
        'status': 'syncing',
        'last_attempt_at': DateTime.now().toIso8601String(),
      },
      where: 'id IN (${List.filled(ids.length, '?').join(',')})',
      whereArgs: ids,
    );
    try {
      await _api.post(ApiEndpoints.sync, data: payload);
      await _database.transaction((tx) async {
        await tx.delete(
          'sync_queue',
          where: 'id IN (${List.filled(ids.length, '?').join(',')})',
          whereArgs: ids,
        );
        for (final row in rows) {
          final clientUuid = row['client_uuid'] as String;
          switch (row['type']) {
            case 'sessions':
              await tx.update(
                'hiking_sessions',
                {'sync_status': 'synced'},
                where: 'client_uuid = ?',
                whereArgs: [clientUuid],
              );
            case 'gps_points':
              await tx.update(
                'gps_points',
                {'sync_status': 'synced'},
                where: 'client_uuid = ?',
                whereArgs: [clientUuid],
              );
            case 'safety_events':
              await tx.update(
                'safety_events',
                {'sync_status': 'synced'},
                where: 'client_uuid = ?',
                whereArgs: [clientUuid],
              );
          }
        }
      });
      return ids.length;
    } catch (error) {
      await _database.db.rawUpdate(
        "UPDATE sync_queue SET status = 'failed', retry_count = retry_count + 1, error_message = ? WHERE id IN (${List.filled(ids.length, '?').join(',')})",
        [error.toString(), ...ids],
      );
      rethrow;
    }
  }
}
