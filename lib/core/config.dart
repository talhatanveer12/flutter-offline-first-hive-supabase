/// Supabase settings, passed at build time:
///
///     flutter run \
///       --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///       --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
///
/// Without them the app runs in offline demo mode (guest only).
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);

bool get supabaseConfigured =>
    supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
