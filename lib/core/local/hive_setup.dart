import 'package:hive_flutter/hive_flutter.dart';

import '../../features/habits/habit.dart';

/// Owner key used before anyone signs in.
const guestKey = 'guest';

/// Initialises Hive for the app. Call once, before [runApp].
Future<void> initHive() async {
  await Hive.initFlutter();
  registerAdapters();
}

/// Registers the hand-written adapters (safe to call more than once).
void registerAdapters() {
  if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(HabitAdapter());
}

/// One box per owner: a guest gets 'guest', a signed-in user gets their id,
/// so two people sharing a phone never see each other's habits.
Future<Box<Habit>> openHabits(String ownerKey) =>
    Hive.openBox<Habit>('habits_$ownerKey');

/// The sync queue for the same owner: ids of habits waiting to be uploaded.
Future<Box<String>> openPending(String ownerKey) =>
    Hive.openBox<String>('pending_$ownerKey');
