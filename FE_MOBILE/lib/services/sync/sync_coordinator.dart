import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'sync_queue_service.dart';

/// Triggers best-effort sync on startup and when a network becomes available.
class SyncCoordinator {
  SyncCoordinator(this._queue);
  final SyncQueueService _queue;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  Future<void> start() async {
    await _trySync();
    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((value) => value != ConnectivityResult.none)) _trySync();
    });
  }

  Future<void> _trySync() async {
    try {
      await _queue.sync();
    } catch (_) {
      /* Outbox remains for retry. */
    }
  }

  Future<void> dispose() async => _subscription?.cancel();
}
