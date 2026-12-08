-- Habits synced from the app. Ids are generated on the device (uuid v4),
-- so a habit can be created offline and uploaded later.
create table public.habits (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  updated_at timestamptz not null
);

-- The app ships only the publishable key, so the database enforces access:
-- every query behaves as the signed-in user.
alter table public.habits enable row level security;

create policy "Users manage their own habits"
  on public.habits
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
