-- VoxBuds Full Dynamic Supabase Schema & Realtime Migration
-- Project: https://mjmfgmqljfgqwcmrrfvs.supabase.co
-- Safe to run multiple times in Supabase Dashboard -> SQL Editor

create extension if not exists "pgcrypto";

create table if not exists public.vox_app_config (
  key text primary key,
  value text not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.vox_profiles (
  id text primary key,
  auth_uid uuid references auth.users (id) on delete set null,
  email text not null default '',
  display_name text not null,
  username text not null,
  bio text not null default '',
  crew_id text not null default 'violet',
  invite_code text not null,
  updated_at timestamptz not null default now()
);

alter table public.vox_profiles
  add column if not exists email text not null default '';

create table if not exists public.vox_tracks (
  id text primary key,
  title text not null,
  artist_id text not null,
  artist_name text not null,
  artist_genre text not null default 'Music',
  album_id text not null,
  album_title text not null default '',
  duration_seconds int not null default 210,
  plays bigint not null default 0,
  bpm int not null default 118,
  youtube_video_id text not null default '',
  stream_url text not null default '',
  thumbnail_url text,
  license text not null default 'VoxBuds Stream',
  updated_at timestamptz not null default now()
);

create table if not exists public.vox_user_state (
  user_id text primary key,
  liked_song_ids jsonb not null default '[]'::jsonb,
  hidden_song_ids jsonb not null default '[]'::jsonb,
  active_device text not null default 'This phone',
  settings_json jsonb not null default '{}'::jsonb,
  daily_drop_config_json jsonb not null default '{}'::jsonb,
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
  collaborator_ids jsonb not null default '[]'::jsonb,
  downloaded boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.vox_chat_threads (
  id text primary key,
  kind text not null default 'dm',
  title text not null,
  crew_id text not null default 'orchid',
  friend_id text,
  member_ids jsonb not null default '[]'::jsonb,
  preview_text text not null default '',
  time_label text not null default 'Now',
  unread_count int not null default 0,
  pinned boolean not null default false,
  muted boolean not null default false,
  archived boolean not null default false,
  favorite boolean not null default false,
  is_live boolean not null default false,
  disappearing text not null default 'Off',
  updated_at timestamptz not null default now()
);

create table if not exists public.vox_chat_messages (
  id text primary key,
  thread_id text not null,
  sender_id text not null,
  message_type text not null default 'text',
  day_label text not null default 'Today',
  time_label text not null default 'Now',
  body text,
  song_id text,
  playlist_id text,
  reply_to_id text,
  echo_at_seconds int,
  echo_emoji text,
  voice_duration_seconds int,
  transcript text,
  poll_question text,
  poll_options jsonb not null default '[]'::jsonb,
  event_title text,
  event_when text,
  event_going_ids jsonb not null default '[]'::jsonb,
  reactions jsonb not null default '[]'::jsonb,
  pinned boolean not null default false,
  starred boolean not null default false,
  edited boolean not null default false,
  view_once_opened boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_vox_chat_messages_thread
  on public.vox_chat_messages (thread_id, created_at asc);

create table if not exists public.vox_friendships (
  id text primary key,
  kind text not null default 'friend',
  name text not null,
  username text not null,
  crew_id text not null default 'sky',
  mutual_friends int not null default 1,
  match_percent int not null default 80,
  online boolean not null default true,
  listening_song_id text,
  updated_at timestamptz not null default now()
);

create table if not exists public.vox_live_sessions (
  id text primary key,
  title text not null,
  mode text not null default 'pass_the_aux',
  host_uid text not null,
  chat_id text not null default 'c2',
  current_song_id text not null,
  playing boolean not null default true,
  position_ms bigint not null default 0,
  host_timestamp_ms bigint not null default 0,
  active_dj_uid text not null default 'me',
  turn_ends_at bigint not null default 0,
  queue_ids jsonb not null default '[]'::jsonb,
  dj_picks jsonb not null default '[]'::jsonb,
  votes jsonb not null default '{}'::jsonb,
  participants jsonb not null default '{}'::jsonb,
  room_messages jsonb not null default '[]'::jsonb,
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
  dropped_at_label text not null default 'Today',
  within_window boolean not null default true,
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

create table if not exists public.vox_reports (
  id text primary key,
  target_description text not null,
  reason text not null,
  created_at timestamptz not null default now()
);

-- Enable Row-Level Security & open anon/authenticated policies cleanly
do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'vox_app_config',
    'vox_profiles',
    'vox_tracks',
    'vox_user_state',
    'vox_playlists',
    'vox_chat_threads',
    'vox_chat_messages',
    'vox_friendships',
    'vox_live_sessions',
    'vox_daily_drops',
    'vox_track_echoes',
    'vox_reports'
  ] loop
    execute format('alter table public.%I enable row level security;', tbl);
    execute format(
      'drop policy if exists "vox_auth_read_%s" on public.%I;
       create policy "vox_auth_read_%s" on public.%I for select to anon, authenticated using (true);
       drop policy if exists "vox_auth_write_%s" on public.%I;
       create policy "vox_auth_write_%s" on public.%I for all to anon, authenticated using (true) with check (true);',
      tbl, tbl, tbl, tbl, tbl, tbl, tbl, tbl
    );
  end loop;
end $$;

-- Idempotently enable Realtime publications across dynamic social/room tables
do $$
declare
  rt_tbl text;
begin
  foreach rt_tbl in array array[
    'vox_profiles',
    'vox_chat_threads',
    'vox_chat_messages',
    'vox_friendships',
    'vox_playlists',
    'vox_live_sessions',
    'vox_daily_drops',
    'vox_track_echoes'
  ] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I;', rt_tbl);
    exception
      when duplicate_object then null;
    end;
  end loop;
end $$;
