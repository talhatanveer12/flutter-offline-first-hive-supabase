import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:offline_first_habits/core/local/hive_setup.dart';
import 'package:offline_first_habits/core/remote/habit_remote.dart';
import 'package:offline_first_habits/core/session/adopt_guest_data.dart';
import 'package:offline_first_habits/core/sync/sync_queue.dart';
import 'package:offline_first_habits/features/habits/habit.dart';
import 'package:offline_first_habits/features/habits/habit_repository.dart';

class FakeRemote implements HabitRemote {
  FakeRemote({this.currentUserId, this.failing = false});

  @override
  String? currentUserId;
  bool failing;
  final uploaded = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> rows = [];

  @override
  Future<void> upsert(Map<String, dynamic> row) async {
    if (failing) throw const SocketException('offline');
    uploaded.add(row);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchAll() async => rows;
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hive_test');
    Hive.init(dir.path);
    registerAdapters();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<(HabitRepository, SyncQueue, Box<Habit>, Box<String>)> setUpOwner(
    String owner,
    HabitRemote remote,
  ) async {
    final habits = await openHabits(owner);
    final pending = await openPending(owner);
    final queue = SyncQueue(pending, habits, remote);
    final repo = HabitRepository(
      habits,
      queue,
      ownerId: owner == guestKey ? null : owner,
    );
    return (repo, queue, habits, pending);
  }

  test('saving writes to Hive first and queues the upload', () async {
    final (repo, _, habits, pending) = await setUpOwner(guestKey, FakeRemote());

    final habit = await repo.add('Read 10 pages');

    expect(habits.get(habit.id)?.name, 'Read 10 pages');
    expect(pending.containsKey(habit.id), isTrue);
  });

  test('guests stay local: flush keeps everything queued', () async {
    final remote = FakeRemote(); // nobody signed in
    final (repo, queue, _, pending) = await setUpOwner(guestKey, remote);

    final habit = await repo.add('Drink water');
    await queue.flush();

    expect(remote.uploaded, isEmpty);
    expect(pending.containsKey(habit.id), isTrue);
  });

  test('flush uploads when signed in and keeps failures queued', () async {
    final remote = FakeRemote(currentUserId: 'user-1', failing: true);
    final (repo, queue, _, pending) = await setUpOwner('user-1', remote);

    final habit = await repo.add('Walk');
    await queue.flush();
    expect(
      pending.containsKey(habit.id),
      isTrue,
      reason: 'offline: stays queued',
    );

    remote.failing = false;
    await queue.flush();
    expect(pending.isEmpty, isTrue);
    expect(remote.uploaded.single['id'], habit.id);
    expect(remote.uploaded.single['user_id'], 'user-1');
  });

  test('adoptGuestData moves guest habits to the new user', () async {
    final (guestRepo, _, guestHabits, _) = await setUpOwner(
      guestKey,
      FakeRemote(),
    );
    final habit = await guestRepo.add('Stretch');

    final remote = FakeRemote(currentUserId: 'user-2');
    await adoptGuestData('user-2', remote);

    final mine = await openHabits('user-2');
    expect(guestHabits.isEmpty, isTrue);
    expect(mine.get(habit.id)?.ownerId, 'user-2');
    expect(remote.uploaded.single['id'], habit.id);
  });

  test('pull merges remote rows: newest updatedAt wins', () async {
    final remote = FakeRemote(currentUserId: 'user-3');
    final (_, queue, habits, _) = await setUpOwner('user-3', remote);
    final old = DateTime.utc(2026, 1, 1);
    await habits.put('a', Habit(id: 'a', name: 'Old name', updatedAt: old));

    remote.rows = [
      Habit(
        id: 'a',
        ownerId: 'user-3',
        name: 'New name',
        updatedAt: old.add(const Duration(days: 1)),
      ).toRow(),
      Habit(
        id: 'b',
        ownerId: 'user-3',
        name: 'From another phone',
        updatedAt: old,
      ).toRow(),
    ];
    await queue.pull();

    expect(habits.get('a')?.name, 'New name');
    expect(habits.get('b')?.name, 'From another phone');
  });
}
