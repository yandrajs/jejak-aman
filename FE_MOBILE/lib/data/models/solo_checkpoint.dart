/// Status lifecycle sebuah checkpoint dalam Solo Mode.
enum SoloCheckpointStatus { pending, current, completed }

/// Checkpoint (pos/puncak) dalam rencana pendakian solo.
///
/// ID bersifat stabil (UUID) — BUKAN index list — sehingga progress tidak
/// hilang/bergeser setelah restart atau perubahan urutan tampilan.
class SoloCheckpoint {
  const SoloCheckpoint({
    required this.id,
    required this.sessionId,
    required this.order,
    required this.name,
    required this.targetTime,
    required this.status,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String sessionId;
  final int order;
  final String name;
  final DateTime targetTime;
  final SoloCheckpointStatus status;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isCompleted => status == SoloCheckpointStatus.completed;

  SoloCheckpoint copyWith({
    DateTime? targetTime,
    SoloCheckpointStatus? status,
    DateTime? completedAt,
  }) => SoloCheckpoint(
    id: id,
    sessionId: sessionId,
    order: order,
    name: name,
    targetTime: targetTime ?? this.targetTime,
    status: status ?? this.status,
    completedAt: completedAt ?? this.completedAt,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
  );

  factory SoloCheckpoint.fromRow(Map<String, Object?> row) => SoloCheckpoint(
    id: row['id'] as String,
    sessionId: row['session_id'] as String,
    order: (row['checkpoint_order'] as num).toInt(),
    name: row['name'] as String,
    targetTime: DateTime.parse(row['target_time'] as String),
    status: _statusFromName(row['status'] as String?),
    completedAt: _parseNullable(row['completed_at']),
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'session_id': sessionId,
    'checkpoint_order': order,
    'name': name,
    'target_time': targetTime.toIso8601String(),
    'status': status.name,
    'completed_at': completedAt?.toIso8601String(),
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  static DateTime? _parseNullable(Object? value) {
    if (value == null) return null;
    final text = value.toString();
    return text.isEmpty ? null : DateTime.parse(text);
  }

  static SoloCheckpointStatus _statusFromName(String? name) {
    for (final value in SoloCheckpointStatus.values) {
      if (value.name == name) return value;
    }
    return SoloCheckpointStatus.pending;
  }
}

/// Input from setup screen: nama checkpoint + target waktu.
class SoloCheckpointInput {
  const SoloCheckpointInput({required this.name, required this.targetTime});

  final String name;
  final DateTime targetTime;
}

/// Posisi progress saat ini di dashboard.
class SoloProgress {
  const SoloProgress({required this.checkpoints, this.nextIndex});

  final List<SoloCheckpoint> checkpoints;

  /// Index checkpoint yang sedang CURRENT; `null` jika semua sudah selesai.
  final int? nextIndex;

  SoloCheckpoint? get next =>
      nextIndex == null ? null : checkpoints[nextIndex!];

  bool get allCompleted => nextIndex == null;

  /// Hitung progress dari daftar checkpoint (murni, tanpa DB).
  factory SoloProgress.compute(List<SoloCheckpoint> checkpoints) {
    var nextIndex = -1;
    for (var i = 0; i < checkpoints.length; i++) {
      if (!checkpoints[i].isCompleted) {
        nextIndex = i;
        break;
      }
    }
    return SoloProgress(
      checkpoints: checkpoints,
      nextIndex: nextIndex == -1 ? null : nextIndex,
    );
  }
}

/// Label countdown murni: "HH jam MM menit lagi" / "Terlambat HH jam MM menit".
String soloCountdownLabel(Duration remaining) {
  final abs = remaining.isNegative ? remaining.abs() : remaining;
  final hh = abs.inHours.toString().padLeft(2, '0');
  final mm = (abs.inMinutes % 60).toString().padLeft(2, '0');
  if (remaining.isNegative) return 'Terlambat $hh jam $mm menit';
  return '$hh jam $mm menit lagi';
}

/// Satu perubahan waktu target checkpoint (append-only history).
class CheckpointHistoryEntry {
  const CheckpointHistoryEntry({
    required this.id,
    required this.checkpointId,
    required this.sessionId,
    required this.name,
    required this.previousTargetTime,
    required this.newTargetTime,
    required this.changedAt,
  });

  final String id;
  final String checkpointId;
  final String sessionId;
  final String name;
  final DateTime? previousTargetTime;
  final DateTime newTargetTime;
  final DateTime changedAt;

  factory CheckpointHistoryEntry.fromRow(Map<String, Object?> row) =>
      CheckpointHistoryEntry(
        id: row['id'] as String,
        checkpointId: row['checkpoint_id'] as String,
        sessionId: row['session_id'] as String,
        name: row['name'] as String,
        previousTargetTime: _parseNullable(row['previous_target_time']),
        newTargetTime: DateTime.parse(row['new_target_time'] as String),
        changedAt: DateTime.parse(row['changed_at'] as String),
      );

  static DateTime? _parseNullable(Object? value) {
    if (value == null) return null;
    final text = value.toString();
    return text.isEmpty ? null : DateTime.parse(text);
  }
}
