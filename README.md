# Offline-first Flutter with Hive and Supabase

A small, runnable habit list that works the moment it's installed: no sign-up screen, and no spinner waiting for a server. Every change is saved on the device first. A sync queue uploads it to Supabase when you're signed in and online.

This is the companion code for the article **[Building an offline-first Flutter app with Hive and Supabase](https://talhatanveer.com/blog/offline-first-flutter-hive-supabase)**.

## What it shows

- **Local first.** Saving writes to [Hive](https://pub.dev/packages/hive) straight away. Screens never wait for the network.
- **A sync queue.** A second Hive box holds the ids waiting to be uploaded. Failed uploads stay queued and are retried on the next flush: app start, sign-in, or return to the foreground.
- **Guest to account.** You can use the app as a guest. When you sign in, your guest habits move to your account and are uploaded.
- **One box per owner.** Two people sharing a phone never see each other's habits.
- **Row Level Security.** The app ships only the publishable key. The database decides who can read what.

## How it fits together

1. **Screens:** Riverpod state (`lib/features/habits/habits_page.dart`, `habits_controller.dart`)
2. **Repository:** one API for data (`lib/features/habits/habit_repository.dart`)
3. **Hive:** on the device (`lib/core/local/hive_setup.dart`)
4. **Sync queue:** pending changes (`lib/core/sync/sync_queue.dart`)
5. **Supabase:** Postgres and auth (`lib/core/remote/habit_remote.dart`, `supabase/migrations/`)

Guest data is adopted on sign-in in `lib/core/session/adopt_guest_data.dart`.

## Run it

### Offline demo, with no setup

```bash
flutter pub get
flutter run
```

With no Supabase settings, the app runs in **offline demo mode**: you're a guest, and everything stays on the device.

### With sync

1. Create a project at [supabase.com](https://supabase.com).
2. Run [`supabase/migrations/0001_habits.sql`](supabase/migrations/0001_habits.sql) in the SQL editor, or with `supabase db push`.
3. Copy the project URL and the **publishable** key from *Project Settings → API Keys*.
4. Run:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Add a few habits as a guest, then sign in or create an account. The habits move to your account and upload. Turn off the network, add or rename a habit, and the status bar shows it waiting. Reconnect and bring the app back to the foreground, and it uploads.

If email confirmation is on in Supabase Auth, confirm the address before signing in.

### Tests

```bash
flutter test
```

The tests run against a temporary Hive directory and a fake remote, so they don't need a Supabase project.

## Sync and conflicts

- Ids are UUIDs generated on the device, so a habit can be created offline and uploaded later without asking the server for an id.
- Uploads are `upsert`s on `id`, so retrying is always safe.
- **The newest `updatedAt` wins.** On sign-in the app pulls your rows and keeps whichever copy was changed last. A local change that is still queued is never overwritten by an older copy from the server.
- This sample doesn't sync deletes. Syncing them needs tombstones (a `deleted_at` column) so other devices learn about the delete; that is left out to keep the code small.

## Security

- The app only contains the **publishable** key. Anything in an app bundle can be extracted, so treat it as public.
- [Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security) makes every query run as the signed-in user, so one user can never read or change another user's rows.
- **Never** put a service-role key, or any AI or payment provider key, in a mobile app. Keep those in [Edge Functions](https://supabase.com/docs/guides/functions) and call those from the app.

## Stack

Flutter · Dart · [hive](https://pub.dev/packages/hive) / [hive_flutter](https://pub.dev/packages/hive_flutter) (with a hand-written `TypeAdapter`, so no code generation) · [supabase_flutter](https://pub.dev/packages/supabase_flutter) · [flutter_riverpod](https://pub.dev/packages/flutter_riverpod) · [uuid](https://pub.dev/packages/uuid)

## Author

Talha Tanveer, https://talhatanveer.com

Full-stack software engineer building web and mobile apps with Laravel, React and Flutter. More write-ups are on the [blog](https://talhatanveer.com/blog).

## License

[MIT](LICENSE)
