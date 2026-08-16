import 'dart:convert';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// SQLite source of truth for all safety records created on the device.
class JejakAmanDatabase {
  JejakAmanDatabase._(this.db);
  final Database db;

  /// Membungkus [db] yang sudah dibuka (misal dari test in-memory) dengan
  /// seluruh skema terpasang.
  factory JejakAmanDatabase.wrap(Database db) => JejakAmanDatabase._(db);

  /// Terapkan skema lengkap (V1..V4) pada [db] untuk testing.
  static Future<void> applySchema(Database db) async {
    await _createTablesV1(db);
    await _migrateV2(db);
    await _migrateV3(db);
    await _migrateV4(db);
  }

  static Future<JejakAmanDatabase> open() async {
    final path = join(await getDatabasesPath(), 'jejakaman.db');
    final db = await openDatabase(
      path,
      version: 4,
      onCreate: (database, _) async {
        await _createTablesV1(database);
        await _migrateV2(database);
        await _migrateV3(database);
        await _migrateV4(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _migrateV2(database);
        }
        if (oldVersion < 3) {
          await _migrateV3(database);
        }
        if (oldVersion < 4) {
          await _migrateV4(database);
        }
      },
    );
    return JejakAmanDatabase._(db);
  }

  static Future<void> _createTablesV1(Database database) async {
    await database.execute(
      'CREATE TABLE users (id TEXT PRIMARY KEY, name TEXT, email TEXT, payload TEXT NOT NULL)',
    );
    await database.execute(
      'CREATE TABLE hiking_sessions (client_uuid TEXT PRIMARY KEY, server_id INTEGER, user_id TEXT, group_id TEXT, mode TEXT NOT NULL, name TEXT, started_at TEXT NOT NULL, ended_at TEXT, duration INTEGER NOT NULL DEFAULT 0, distance REAL NOT NULL DEFAULT 0, status TEXT NOT NULL, safety_status TEXT, last_latitude REAL, last_longitude REAL, battery INTEGER, gps_status TEXT, sync_status TEXT NOT NULL DEFAULT \'pending\')',
    );
    await database.execute(
      'CREATE TABLE gps_points (client_uuid TEXT PRIMARY KEY, session_client_uuid TEXT NOT NULL, latitude REAL NOT NULL, longitude REAL NOT NULL, accuracy REAL, speed REAL, altitude REAL, recorded_at TEXT NOT NULL, sync_status TEXT NOT NULL DEFAULT \'pending\')',
    );
    await database.execute(
      'CREATE INDEX gps_points_session_recorded_at ON gps_points(session_client_uuid, recorded_at)',
    );
    await database.execute(
      'CREATE TABLE safety_events (client_uuid TEXT PRIMARY KEY, session_client_uuid TEXT, type TEXT NOT NULL, status TEXT NOT NULL, latitude REAL, longitude REAL, metadata TEXT, occurred_at TEXT NOT NULL, sync_status TEXT NOT NULL DEFAULT \'pending\')',
    );
    await database.execute(
      'CREATE TABLE groups_cache (id TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at TEXT NOT NULL)',
    );
    await database.execute(
      'CREATE TABLE group_members_cache (id TEXT PRIMARY KEY, group_id TEXT NOT NULL, payload TEXT NOT NULL, updated_at TEXT NOT NULL)',
    );
    await database.execute(
      'CREATE TABLE emergency_contacts (client_uuid TEXT PRIMARY KEY, server_id INTEGER, name TEXT NOT NULL, phone TEXT NOT NULL, relationship TEXT, is_primary INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT \'pending\')',
    );
    await database.execute(
      'CREATE TABLE sync_queue (id TEXT PRIMARY KEY, client_uuid TEXT NOT NULL, type TEXT NOT NULL, payload TEXT NOT NULL, retry_count INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT \'pending\', created_at TEXT NOT NULL, last_attempt_at TEXT, error_message TEXT)',
    );
    await database.execute(
      'CREATE INDEX sync_queue_status_created_at ON sync_queue(status, created_at)',
    );
  }

  static Future<void> _migrateV2(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS hiking_groups (
        local_id TEXT PRIMARY KEY,
        group_code TEXT NOT NULL UNIQUE,
        name TEXT,
        destination TEXT,
        created_at_local TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS local_group_members (
        local_id TEXT PRIMARY KEY,
        group_code TEXT NOT NULL,
        ble_temp_id TEXT,
        display_name TEXT NOT NULL,
        last_rssi INTEGER,
        smoothed_rssi REAL,
        proximity_status TEXT NOT NULL DEFAULT 'unknown',
        last_latitude REAL,
        last_longitude REAL,
        last_seen_at TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS group_safety_events (
        id TEXT PRIMARY KEY,
        group_code TEXT NOT NULL,
        member_id TEXT NOT NULL,
        member_name TEXT NOT NULL,
        event_type TEXT NOT NULL,
        previous_status TEXT,
        new_status TEXT NOT NULL,
        rssi INTEGER,
        occurred_at TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _migrateV3(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS solo_checkpoints (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        checkpoint_order INTEGER NOT NULL,
        name TEXT NOT NULL,
        target_time TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        completed_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await database.execute('''
      CREATE INDEX IF NOT EXISTS idx_solo_checkpoints_session
      ON solo_checkpoints(session_id, checkpoint_order)
    ''');
  }

  static Future<void> _migrateV4(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS solo_checkpoint_history (
        id TEXT PRIMARY KEY,
        checkpoint_id TEXT NOT NULL,
        session_id TEXT NOT NULL,
        name TEXT NOT NULL,
        previous_target_time TEXT,
        new_target_time TEXT NOT NULL,
        changed_at TEXT NOT NULL
      )
    ''');
    await database.execute('''
      CREATE INDEX IF NOT EXISTS idx_solo_checkpoint_history
      ON solo_checkpoint_history(checkpoint_id, changed_at)
    ''');
  }

  Future<void> upsertGroupMember({
    required String localId,
    required String groupCode,
    required String displayName,
    String? bleTempId,
    int? lastRssi,
    double? smoothedRssi,
    required String proximityStatus,
    double? lastLatitude,
    double? lastLongitude,
  }) async {
    final now = DateTime.now().toIso8601String();
    await db.insert('local_group_members', {
      'local_id': localId,
      'group_code': groupCode,
      'ble_temp_id': bleTempId,
      'display_name': displayName,
      'last_rssi': lastRssi,
      'smoothed_rssi': smoothedRssi,
      'proximity_status': proximityStatus,
      'last_latitude': lastLatitude,
      'last_longitude': lastLongitude,
      'last_seen_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> insertGroupSafetyEvent({
    required String groupCode,
    required String memberId,
    required String memberName,
    required String eventType,
    String? previousStatus,
    required String newStatus,
    int? rssi,
  }) async {
    await db.insert('group_safety_events', {
      'id': const Uuid().v4(),
      'group_code': groupCode,
      'member_id': memberId,
      'member_name': memberName,
      'event_type': eventType,
      'previous_status': previousStatus,
      'new_status': newStatus,
      'rssi': rssi,
      'occurred_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> transaction(Future<void> Function(Transaction tx) action) =>
      db.transaction(action);
  Future<void> close() => db.close();

  Future<Map<String, Object?>?> activeSession() async {
    final rows = await db.query(
      'hiking_sessions',
      where: "status = 'active'",
      orderBy: 'started_at DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  static String json(Map<String, dynamic> value) => jsonEncode(value);
  static Map<String, dynamic> jsonMap(String value) =>
      Map<String, dynamic>.from(jsonDecode(value) as Map);
}
