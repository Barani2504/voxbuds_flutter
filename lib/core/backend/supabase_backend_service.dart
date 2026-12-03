import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/config/vox_env.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';
import 'package:voxbuds/features/sessions/domain/session_models.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';

/// Shared [SupabaseBackendService] provider injected into controllers.
final supabaseBackendProvider = Provider<SupabaseBackendService>(
  (ref) => SupabaseBackendService.instance,
);

/// Supabase client wrapper reading `SUPABASE_URL` & `SUPABASE_ANON_KEY` from
/// `.env` / `--dart-define` and syncing profiles, playlists, chats, live
/// sessions, Daily Drops, and Echo markers cleanly.
class SupabaseBackendService {
  new _();

  /// Application singleton initialized at startup in `main.dart`.
  static final SupabaseBackendService instance = SupabaseBackendService._();

  bool _initialized = false;

  /// Active project URL resolved from `.env` or `--dart-define`.
  String get projectUrl => VoxEnv.supabaseUrl;

  /// `true` once [Supabase.initialize] succeeded with a non-empty anon key.
  bool get isReady => _initialized && VoxEnv.isSupabaseConfigured;

  /// Active [SupabaseClient] when [isReady] is `true`, otherwise `null`.
  SupabaseClient? get client {
    if (!isReady) return null;
    try {
      return Supabase.instance.client;
    } on Object {
      return null;
    }
  }

  /// Initializes Supabase if `SUPABASE_URL` and `SUPABASE_ANON_KEY` are set.
  ///
  /// Safe no-op in headless widget tests or when `.env` has no key yet.
  Future<void> initializeIfConfigured() async {
    if (_initialized || isFlutterTestEnv || !VoxEnv.isSupabaseConfigured) {
      return;
    }
    try {
      await Supabase.initialize(
        url: VoxEnv.supabaseUrl,
        publishableKey: VoxEnv.supabaseAnonKey,
      );
      _initialized = true;
      await _ensureAnonymousSession();
    } on Object catch (error) {
      debugPrint('VoxBuds Supabase init skipped: $error');
    }
  }

  Future<void> _ensureAnonymousSession() async {
    final sb = client;
    if (sb == null) return;
    if (sb.auth.currentSession != null) return;
    try {
      await sb.auth.signInAnonymously();
    } on Object {
      // Anonymous sign-in may be disabled on the project; table RLS may still allow anon key.
    }
  }

  /// Upserts the signed-in user profile into `vox_profiles`.
  Future<void> syncProfile({
    required String id,
    required String displayName,
    required String username,
    required String bio,
    required String crewId,
    required String inviteCode,
  }) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_profiles').upsert({
        'id': id,
        'auth_uid': sb.auth.currentUser?.id,
        'display_name': displayName,
        'username': username,
        'bio': bio,
        'crew_id': crewId,
        'invite_code': inviteCode,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on Object catch (error) {
      debugPrint('Supabase syncProfile ignored: $error');
    }
  }

  /// Upserts a playlist into `vox_playlists`.
  Future<void> syncPlaylist(Playlist playlist) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_playlists').upsert({
        'id': playlist.id,
        'owner_id': playlist.ownerId,
        'title': playlist.title,
        'description': playlist.description,
        'privacy': playlist.privacy.label,
        'song_ids': playlist.songIds,
        'shape_index': playlist.shapeIndex,
        'crew_colors': playlist.crewColors.map((c) => c.name).toList(),
        'downloaded': playlist.downloaded,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on Object catch (error) {
      debugPrint('Supabase syncPlaylist ignored: $error');
    }
  }

  /// Inserts or updates a chat message inside `vox_chat_messages`.
  Future<void> syncChatMessage({
    required String threadId,
    required ChatMessage message,
  }) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_chat_messages').upsert({
        'id': message.id,
        'thread_id': threadId,
        'sender_id': message.senderId,
        'message_type': message.type.name,
        'body': message.text,
        'song_id': message.songId,
        'reply_to_id': message.replyToId,
        'echo_at_seconds': message.echoAtSeconds,
        'echo_emoji': message.echoEmoji,
        'voice_duration_seconds': message.voiceDurationSeconds,
        'transcript': message.transcript,
        'reactions': message.reactions,
      });
    } on Object catch (error) {
      debugPrint('Supabase syncChatMessage ignored: $error');
    }
  }

  /// Upserts a live listening room snapshot into `vox_live_sessions`.
  Future<void> syncLiveSession(LiveSessionSnapshot session) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_live_sessions').upsert({
        'id': session.id,
        'title': session.title,
        'mode': session.mode.name,
        'host_uid': session.hostUid,
        'current_song_id': session.state.trackId,
        'playing': session.state.playing,
        'position_ms': session.state.positionMs,
        'host_timestamp_ms': session.state.updatedAtServer,
        'active_dj_uid': session.state.djUid,
        'queue_ids': session.state.queue,
        'votes': session.votes.map((k, v) => MapEntry(k, v.toList())),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on Object catch (error) {
      debugPrint('Supabase syncLiveSession ignored: $error');
    }
  }

  /// Persists today's Daily Drop pick in `vox_daily_drops`.
  Future<void> syncDailyDrop({
    required Song song,
    required String artistName,
    String? note,
  }) async {
    final sb = client;
    if (sb == null) return;
    final today = DateTime.now().toUtc().toIso8601String().split('T').first;
    try {
      await sb.from('vox_daily_drops').upsert({
        'id': 'me_$today',
        'user_id': sb.auth.currentUser?.id ?? 'me',
        'song_id': song.id,
        'song_title': song.title,
        'artist_name': artistName,
        'note': note,
        'drop_date': today,
      });
    } on Object catch (error) {
      debugPrint('Supabase syncDailyDrop ignored: $error');
    }
  }

  /// Persists a pinned [EchoMarker] in `vox_track_echoes`.
  Future<void> syncEcho(EchoMarker marker) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_track_echoes').upsert({
        'id': marker.id,
        'song_id': marker.songId,
        'author_id': marker.authorId,
        'author_name': marker.authorName,
        'circle_id': marker.circleId,
        'kind': marker.kind.name,
        'body': marker.text,
        'emoji': marker.emoji,
        'voice_duration_seconds': marker.voiceDurationSeconds,
        'at_seconds': marker.atSeconds,
      });
    } on Object catch (error) {
      debugPrint('Supabase syncEcho ignored: $error');
    }
  }
}
