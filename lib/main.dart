import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config.dart';
import 'core/local/hive_setup.dart';
import 'core/remote/habit_remote.dart';
import 'features/habits/habits_controller.dart';
import 'features/habits/habits_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initHive();

  // Only the publishable key ships in the app; Row Level Security protects
  // the data. Never put a service-role key in a mobile app.
  HabitRemote remote = const LocalOnlyRemote();
  if (supabaseConfigured) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
    remote = SupabaseHabitRemote(Supabase.instance.client);
  }

  runApp(
    ProviderScope(
      overrides: [habitRemoteProvider.overrideWithValue(remote)],
      child: const HabitsApp(),
    ),
  );
}

class HabitsApp extends StatelessWidget {
  const HabitsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Offline-first habits',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const HabitsPage(),
    );
  }
}
