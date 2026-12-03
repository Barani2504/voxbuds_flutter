-- VoxBuds Supabase Schema & Realtime Migration
-- Project: https://mjmfgmqljfgqwcmrrfvs.supabase.co
-- Run in Supabase Dashboard -> SQL Editor

create extension if not exists "pgcrypto";

create table if not exists public.vox_profiles (
  id text primary key,
  auth_uid uuid references auth.users (id) on delete set null,
  display_name text not null,
  username text not null,
  bio text not null default '',
  crew_id text not null default 'violet',
  invite_code text not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.vox_playlists (
  id text primary key,
  owner_id text not null default 'me',
  title text not null,
  description text not null default '',
  privacy text not null default 'Private',
  song_ids jsonb not null default '[]'::jsonb,
  shape_index int not null default 0,
  crew_colors jsonb not null default '[]'::jsonb,
  downloaded boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.vox_chat_messages (
  id text primary key,
  thread_id text not null,
  sender_id text not null,
  message_type text not null default 'text',
  body text,
  song_id text,
  reply_to_id text,
  echo_at_seconds int,
  echo_emoji text,
  voice_duration_seconds int,
  transcript text,
  reactions jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_vox_chat_messages_thread
  on public.vox_chat_messages (thread_id, created_at desc);

create table if not exists public.vox_live_sessions (
  id text primary key,
  title text not null,
  mode text not null default 'passTheAux',
  host_uid text not null,
  current_song_id text not null,
  playing boolean not null default true,
  position_ms bigint not null default 0,
  host_timestamp_ms bigint not null default 0,
  active_dj_uid text not null default 'me',
  queue_ids jsonb not null default '[]'::jsonb,
  votes jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create table if not exists public.vox_daily_drops (
  id text primary key,
  user_id text not null,
  song_id text not null,
  song_title text not null,
  artist_name text not null,
  note text,
  drop_date date not null default current_date,
  created_at timestamptz not null default now()
);

create table if not exists public.vox_track_echoes (
  id text primary key,
  song_id text not null,
  author_id text not null,
  author_name text not null,
  circle_id text not null,
  kind text not null,
  body text,
  emoji text,
  voice_duration_seconds int,
  at_seconds int not null,
  created_at timestamptz not null default now()
);

-- Enable Row-Level Security across all tables
alter table public.vox_profiles enable row level security;
alter table public.vox_playlists enable row level security;
alter table public.vox_chat_messages enable row level security;
alter table public.vox_live_sessions enable row level security;
alter table public.vox_daily_drops enable row level security;
alter table public.vox_track_echoes enable row level security;

-- Authenticated (including anonymous sign-in) client policies
do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'vox_profiles',
    'vox_playlists',
    'vox_chat_messages',
    'vox_live_sessions',
    'vox_daily_drops',
    'vox_track_echoes'
  ] loop
    execute format(
      'drop policy if exists "vox_auth_read_%s" on public.%I;
       create policy "vox_auth_read_%s" on public.%I for select to anon, authenticated using (true);
       drop policy if exists "vox_auth_write_%s" on public.%I;
       create policy "vox_auth_write_%s" on public.%I for all to anon, authenticated using (true) with check (true);',
      tbl, tbl, tbl, tbl, tbl, tbl, tbl, tbl
    );
  end loop;
end $$;

-- Enable Supabase Realtime publications for live rooms, chats, and daily drops
alter publication supabase_realtime add table public.vox_chat_messages;
alter publication supabase_realtime add table public.vox_live_sessions;
alter publication supabase_realtime add table public.vox_daily_drops;
