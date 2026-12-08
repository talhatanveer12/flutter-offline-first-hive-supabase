import 'dart:async';

import 'package:hive/hive.dart';

import '../../core/sync/sync_queue.dart';
import 'habit.dart';

/// The only thing the screens talk to. Saving writes to Hive straight away,
/// then records that the habit needs uploading. The UI never waits for the
/// network.
class HabitRepository {
  HabitRepository(this._box, this._queue, {this.ownerId});

  final Box<Habit> _box;
  final SyncQueue _queue;

  /// The signed-in user, or null for a guest.
  final String? ownerId;

  List<Habit> all() => _box.values.toList();

  Future<Habit> add(String name) async {
    final habit = Habit.create(name, ownerId: ownerId);
    await save(habit);
    return habit;
  }

  Future<void> save(Habit habit) async {
    final updated = habit.copyWith(updatedAt: DateTime.now().toUtc());
    await _box.put(updated.id, updated); // the UI updates immediately
    await _queue.enqueue(SyncOp.upsert(updated.id));
    unawaited(_queue.flush()); // try now; retry later if offline
  }
}
