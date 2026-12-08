import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config.dart';
import '../auth/sign_in_page.dart';
import 'habit.dart';
import 'habits_controller.dart';

class HabitsPage extends ConsumerStatefulWidget {
  const HabitsPage({super.key});

  @override
  ConsumerState<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends ConsumerState<HabitsPage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Coming back to the foreground is a good moment to retry uploads.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(habitsProvider.notifier).flush(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<String?> _askName(BuildContext context, {String initial = ''}) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(initial.isEmpty ? 'New habit' : 'Rename habit'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Read 10 pages'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  Future<void> _add() async {
    final name = (await _askName(context))?.trim();
    if (name != null && name.isNotEmpty) {
      await ref.read(habitsProvider.notifier).add(name);
    }
  }

  Future<void> _rename(Habit habit) async {
    final name = (await _askName(context, initial: habit.name))?.trim();
    if (name != null && name.isNotEmpty && name != habit.name) {
      await ref.read(habitsProvider.notifier).rename(habit, name);
    }
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    await ref.read(habitsProvider.notifier).signedOut();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(habitsProvider);
    final signedIn = state.value != null && !state.value!.isGuest;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Habits'),
        actions: [
          if (supabaseConfigured)
            signedIn
                ? IconButton(
                    tooltip: 'Sign out',
                    icon: const Icon(Icons.logout),
                    onPressed: _signOut,
                  )
                : TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SignInPage()),
                    ),
                    child: const Text('Sign in'),
                  ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        tooltip: 'Add habit',
        child: const Icon(Icons.add),
      ),
      body: switch (state) {
        AsyncData(:final value) => Column(
          children: [
            _StatusBanner(state: value),
            Expanded(
              child: value.habits.isEmpty
                  ? const Center(
                      child: Text('No habits yet. Tap + to add one.'),
                    )
                  : ListView(
                      children: [
                        for (final habit in value.habits)
                          ListTile(
                            title: Text(habit.name),
                            trailing: Icon(
                              value.pendingIds.contains(habit.id)
                                  ? Icons.cloud_upload_outlined
                                  : value.isGuest
                                  ? Icons.phone_android
                                  : Icons.cloud_done_outlined,
                              semanticLabel: value.pendingIds.contains(habit.id)
                                  ? 'Waiting to upload'
                                  : value.isGuest
                                  ? 'Saved on this device'
                                  : 'Synced',
                            ),
                            onTap: () => _rename(habit),
                          ),
                      ],
                    ),
            ),
          ],
        ),
        AsyncError(:final error) => Center(
          child: Text('Something went wrong: $error'),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.state});

  final HabitsState state;

  @override
  Widget build(BuildContext context) {
    final text = !supabaseConfigured
        ? 'Offline demo mode: no Supabase settings, so habits stay on this device.'
        : state.isGuest
        ? 'Guest mode: habits are saved on this device. Sign in to back them up.'
        : state.pendingIds.isEmpty
        ? 'All changes synced.'
        : '${state.pendingIds.length} change(s) waiting to upload.';
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}
