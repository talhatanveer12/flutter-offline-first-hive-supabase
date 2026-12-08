import '../local/hive_setup.dart';
import '../remote/habit_remote.dart';
import '../sync/sync_queue.dart';

/// Moves everything a guest created into the new user's box and queues it
/// for upload, so signing up never loses history.
Future<void> adoptGuestData(String userId, HabitRemote remote) async {
  final guest = await openHabits(guestKey);
  final guestPending = await openPending(guestKey);
  final mine = await openHabits(userId);
  final queue = SyncQueue(await openPending(userId), mine, remote);

  for (final habit in guest.values) {
    await mine.put(habit.id, habit.copyWith(ownerId: userId));
    await queue.enqueue(SyncOp.upsert(habit.id));
  }
  await guest.clear();
  await guestPending.clear();
  await queue.flush();
}
