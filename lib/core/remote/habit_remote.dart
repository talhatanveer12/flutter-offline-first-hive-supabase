import 'package:supabase_flutter/supabase_flutter.dart';

/// The small slice of the backend the sync queue needs.
///
/// The app uses [SupabaseHabitRemote]; tests use a fake, and the app falls
/// back to [LocalOnlyRemote] when no Supabase project is configured.
abstract interface class HabitRemote {
  /// The signed-in user's id, or null for a guest.
  String? get currentUserId;

  Future<void> upsert(Map<String, dynamic> row);

  /// All rows the current user may read (Row Level Security filters them).
  Future<List<Map<String, dynamic>>> fetchAll();
}

class SupabaseHabitRemote implements HabitRemote {
  SupabaseHabitRemote(this._client);

  final SupabaseClient _client;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Future<void> upsert(Map<String, dynamic> row) =>
      _client.from('habits').upsert(row, onConflict: 'id');

  @override
  Future<List<Map<String, dynamic>>> fetchAll() =>
      _client.from('habits').select();
}

/// Used when the app runs without Supabase settings: everyone is a guest
/// and nothing leaves the device.
class LocalOnlyRemote implements HabitRemote {
  const LocalOnlyRemote();

  @override
  String? get currentUserId => null;

  @override
  Future<void> upsert(Map<String, dynamic> row) async {}

  @override
  Future<List<Map<String, dynamic>>> fetchAll() async => const [];
}
