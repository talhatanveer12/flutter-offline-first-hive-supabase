import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../core/local/hive_setup.dart';
import '../../core/remote/habit_remote.dart';
import '../../core/session/adopt_guest_data.dart';
import '../../core/sync/sync_queue.dart';
import 'habit.dart';
import 'habit_repository.dart';

/// Overridden in main() with the Supabase remote when it is configured.
final habitRemoteProvider = Provider<HabitRemote>(
  (ref) => const LocalOnlyRemote(),
);

class HabitsState {
  const HabitsState({
    required this.ownerKey,
    required this.habits,
    required this.pendingIds,
  });

  final String ownerKey;
  final List<Habit> habits;
  final Set<String> pendingIds;

  bool get isGuest => ownerKey == guestKey;
}

final habitsProvider = AsyncNotifierProvider<HabitsController, HabitsState>(
  HabitsController.new,
);

/// Opens the right boxes for whoever is signed in and keeps the screen in
/// step with Hive. All writes go through [HabitRepository].
class HabitsController extends AsyncNotifier<HabitsState> {
  late HabitRemote _remote;
  late String _ownerKey;
  late HabitRepository _repo;
  late SyncQueue _queue;
  final _subs = <StreamSubscription<BoxEvent>>[];

  @override
  Future<HabitsState> build() async {
    _remote = ref.watch(habitRemoteProvider);
    ref.onDispose(_cancelSubs);
    return _open(_remote.currentUserId);
  }

  Future<HabitsState> _open(String? userId) async {
    _cancelSubs();
    _ownerKey = userId ?? guestKey;
    final habits = await openHabits(_ownerKey);
    final pending = await openPending(_ownerKey);
    _queue = SyncQueue(pending, habits, _remote);
    _repo = HabitRepository(habits, _queue, ownerId: userId);

    void refresh(BoxEvent _) => state = AsyncData(_snapshot());
    _subs
      ..add(habits.watch().listen(refresh))
      ..add(pending.watch().listen(refresh));

    if (userId != null) {
      await _queue.pull();
      unawaited(_queue.flush());
    }
    return _snapshot();
  }

  HabitsState _snapshot() => HabitsState(
    ownerKey: _ownerKey,
    habits: _repo.all()..sort((a, b) => a.name.compareTo(b.name)),
    pendingIds: _queue.pendingIds.toSet(),
  );

  void _cancelSubs() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
  }

  Future<void> add(String name) => _repo.add(name);

  Future<void> rename(Habit habit, String name) =>
      _repo.save(habit.copyWith(name: name));

  /// Retry uploads, e.g. when the app returns to the foreground.
  Future<void> flush() => _queue.flush();

  /// Call after a successful sign-in: the guest's habits move to the user.
  Future<void> signedIn(String userId) async {
    state = const AsyncLoading();
    await adoptGuestData(userId, _remote);
    state = AsyncData(await _open(userId));
  }

  Future<void> signedOut() async {
    state = AsyncData(await _open(null));
  }
}
