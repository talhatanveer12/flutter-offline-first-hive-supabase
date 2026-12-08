import 'package:hive/hive.dart';

import '../../features/habits/habit.dart';
import '../remote/habit_remote.dart';

/// A change waiting to be uploaded. This sample only needs upserts.
class SyncOp {
  const SyncOp.upsert(this.id);

  final String id;
}

/// A second Hive box of ids waiting to be uploaded.
///
/// Flushing tries each one; anything that fails stays in the queue and is
/// retried on the next flush (app start, sign-in, return to foreground).
class SyncQueue {
  SyncQueue(this._pending, this._habits, this._remote);

  final Box<String> _pending; // ids waiting to be uploaded
  final Box<Habit> _habits;
  final HabitRemote _remote;

  Future<void>? _running;

  Iterable<String> get pendingIds => _pending.keys.cast<String>();

  Future<void> enqueue(SyncOp op) => _pending.put(op.id, op.id);

  /// Uploads pending changes. Concurrent calls share one run.
  Future<void> flush() =>
      _running ??= _flush().whenComplete(() => _running = null);

  Future<void> _flush() async {
    final userId = _remote.currentUserId;
    if (userId == null) return; // guests stay local

    for (final id in pendingIds.toList()) {
      final habit = _habits.get(id);
      if (habit == null) {
        await _pending.delete(id);
        continue;
      }
      try {
        await _remote.upsert(habit.copyWith(ownerId: userId).toRow());
        await _pending.delete(id);
      } catch (_) {
        return; // offline or server error — keep it queued for next time
      }
    }
  }

  /// Downloads the user's rows and merges them: the newest `updatedAt` wins.
  /// Local changes that are still queued are never overwritten.
  Future<void> pull() async {
    if (_remote.currentUserId == null) return;
    final List<Map<String, dynamic>> rows;
    try {
      rows = await _remote.fetchAll();
    } catch (_) {
      return; // offline — the local copy is still the source of truth
    }
    for (final remote in rows.map(Habit.fromRow)) {
      if (_pending.containsKey(remote.id)) continue;
      final local = _habits.get(remote.id);
      if (local == null || remote.updatedAt.isAfter(local.updatedAt)) {
        await _habits.put(remote.id, remote);
      }
    }
  }
}
