import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/config/vox_env.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';
import 'package:voxbuds/features/sessions/domain/session_models.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';

/// Authentication response returned by [SupabaseBackendService] sign-in/up.
@immutable
class VoxAuthResult {
  /// Creates a [VoxAuthResult].
  const new({
    required this.ok,
    this.profile,
    this.errorMessage,
  });

  final bool ok;
  final RemoteProfileRecord? profile;
  final String? errorMessage;
}

/// Shared [SupabaseBackendService] provider injected into controllers.
final supabaseBackendProvider = Provider<SupabaseBackendService>(
  (ref) => SupabaseBackendService.instance,
);

/// Hydrated profile record fetched from `vox_profiles`.
@immutable
class RemoteProfileRecord {
  /// Creates a [RemoteProfileRecord].
  const new({
    required this.id,
    required this.displayName,
    required this.username,
    required this.email,
    required this.bio,
    required this.crew,
    required this.inviteCode,
  });

  final String id;
  final String displayName;
  final String username;
  final String email;
  final String bio;
  final CrewIdentity crew;
  final String inviteCode;
}

/// Hydrated friendship / contact record fetched from `vox_friendships`.
@immutable
class RemoteFriendshipRecord {
  /// Creates a [RemoteFriendshipRecord].
  const new({
    required this.id,
    required this.kind,
    required this.item,
    this.online = true,
    this.listeningSongId,
  });

  final String id;
  final String kind; // 'friend' | 'incoming' | 'sent' | 'suggested' | 'blocked'
  final FriendRequestItem item;
  final bool online;
  final String? listeningSongId;
}

/// Hydrated per-user state fetched from `vox_user_state`.
@immutable
class RemoteUserStateRecord {
  /// Creates a [RemoteUserStateRecord].
  const new({
    required this.likedIds,
    required this.hiddenIds,
    required this.activeDevice,
    required this.settingsJson,
    required this.dailyDropConfigJson,
  });

  final Set<String> likedIds;
  final Set<String> hiddenIds;
  final String activeDevice;
  final Map<String, dynamic> settingsJson;
  final Map<String, dynamic> dailyDropConfigJson;
}

/// Hydrated dynamic catalog bundle from `vox_tracks`.
@immutable
class RemoteTracksBundle {
  /// Creates a [RemoteTracksBundle].
  const new({
    required this.songs,
    required this.artists,
    required this.albums,
  });

  final List<Song> songs;
  final List<Artist> artists;
  final List<Album> albums;
}

/// Complete Supabase backend service managing startup `.env` key import,
/// remote key hydration, real email/password auth + profile verification,
/// CRUD persistence across all features, and Supabase Realtime subscriptions.
class SupabaseBackendService {
  new _();

  /// Application singleton initialized at startup in `main.dart`.
  static final SupabaseBackendService instance = SupabaseBackendService._();

  bool _initialized = false;
  DateTime _lastSessionSyncAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Active project URL resolved from `.env` or `--dart-define`.
  String get projectUrl => VoxEnv.supabaseUrl;

  /// `true` once [Supabase.initialize] succeeded with a non-empty anon key.
  bool get isReady => _initialized && VoxEnv.isSupabaseConfigured;

  /// Currently authenticated Supabase user id, or empty when signed out.
  String get currentUserId => client?.auth.currentUser?.id ?? '';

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
  /// Imports `.env` keys to `vox_app_config` and pulls shared remote keys.
  /// Does NOT create anonymous sessions or seed static data.
  Future<void> initializeIfConfigured() async {
    if (isFlutterTestEnv || !VoxEnv.isSupabaseConfigured) {
      return;
    }
    if (!_initialized) {
      try {
        await Supabase.initialize(
          url: VoxEnv.supabaseUrl,
          publishableKey: VoxEnv.supabaseAnonKey,
        );
        _initialized = true;
      } on Object catch (error) {
        debugPrint('VoxBuds Supabase init skipped: $error');
        return;
      }
    }
    final envKeys = VoxEnv.exportKeysForBackend();
    if (envKeys.isNotEmpty) {
      await importKeysToBackend(envKeys);
    }
    await pullAppConfigKeys();
  }

  /// Re-initializes Supabase after `.env` or runtime configuration updates.
  Future<bool> reconnectWithCurrentEnv() async {
    await initializeIfConfigured();
    return isReady;
  }

  // ---------------------------------------------------------------------------
  // Authentication (`auth.users` + verified `vox_profiles`)
  // ---------------------------------------------------------------------------

  /// Restores an existing Supabase authenticated session and verifies the
  /// corresponding profile row exists in `vox_profiles`.
  Future<RemoteProfileRecord?> restoreAuthenticatedProfile() async {
    final sb = client;
    if (sb == null) return null;
    final user = sb.auth.currentUser;
    if (user == null || user.isAnonymous) return null;
    return await fetchProfileByAuthUid(user.id) ??
        await fetchProfile(id: user.id);
  }

  /// Signs in with [email] and [password], rejecting accounts that do not
  /// exist in Supabase Auth or have no matching `vox_profiles` record.
  Future<VoxAuthResult> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final sb = client;
    if (sb == null) {
      return const VoxAuthResult(
        ok: false,
        errorMessage:
            'Backend not connected. Configure SUPABASE_ANON_KEY in .env or Settings.',
      );
    }
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await sb.auth.signInWithPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = response.user;
      if (user == null) {
        return const VoxAuthResult(
          ok: false,
          errorMessage: 'Account not found in backend.',
        );
      }
      var profile =
          await fetchProfileByAuthUid(user.id) ??
          await fetchProfile(id: user.id);
      if (profile == null) {
        // Check if an account row was keyed by email before linking auth_uid.
        final byEmail = await sb
            .from('vox_profiles')
            .select()
            .eq('email', normalizedEmail)
            .maybeSingle();
        if (byEmail == null) {
          await sb.auth.signOut();
          return const VoxAuthResult(
            ok: false,
            errorMessage: 'User profile does not exist in backend.',
          );
        }
        profile = _profileFromRow(byEmail);
      }
      return VoxAuthResult(ok: true, profile: profile);
    } on AuthException catch (e) {
      return VoxAuthResult(ok: false, errorMessage: e.message);
    } on Object catch (e) {
      return VoxAuthResult(ok: false, errorMessage: 'Sign in failed: $e');
    }
  }

  /// Creates a new Supabase Auth user and persists their `vox_profiles` row.
  Future<VoxAuthResult> signUpWithEmailPassword({
    required String email,
    required String password,
    required String displayName,
    required String username,
    String bio = '',
  }) async {
    final sb = client;
    if (sb == null) {
      return const VoxAuthResult(
        ok: false,
        errorMessage:
            'Backend not connected. Configure SUPABASE_ANON_KEY in .env or Settings.',
      );
    }
    final normalizedEmail = email.trim().toLowerCase();
    final cleanUsername = username.trim().replaceAll('@', '').toLowerCase();
    try {
      final response = await sb.auth.signUp(
        email: normalizedEmail,
        password: password,
        data: {
          'display_name': displayName.trim(),
          'username': cleanUsername,
        },
      );
      final user = response.user;
      if (user == null) {
        return const VoxAuthResult(
          ok: false,
          errorMessage: 'Could not create user in backend.',
        );
      }
      final inviteCode =
          'vox-${cleanUsername.isEmpty ? user.id.substring(0, 6) : cleanUsername}-${user.id.substring(0, 4)}';
      final crew = CrewIdentity.forUserId(user.id);
      await syncProfile(
        id: user.id,
        email: normalizedEmail,
        displayName: displayName.trim(),
        username: cleanUsername,
        bio: bio.trim(),
        crewId: crew.name,
        inviteCode: inviteCode,
      );
      final profile = RemoteProfileRecord(
        id: user.id,
        displayName: displayName.trim(),
        username: cleanUsername,
        email: normalizedEmail,
        bio: bio.trim(),
        crew: crew,
        inviteCode: inviteCode,
      );
      return VoxAuthResult(ok: true, profile: profile);
    } on AuthException catch (e) {
      return VoxAuthResult(ok: false, errorMessage: e.message);
    } on Object catch (e) {
      return VoxAuthResult(ok: false, errorMessage: 'Sign up failed: $e');
    }
  }

  /// Signs out the current Supabase Auth session.
  Future<void> signOut() async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.auth.signOut();
    } on Object catch (error) {
      debugPrint('Supabase signOut ignored: $error');
    }
  }

  // ---------------------------------------------------------------------------
  // Key Import & Remote Config (`vox_app_config`)
  // ---------------------------------------------------------------------------

  /// Imports client API keys from `.env` or Settings into `vox_app_config`.
  Future<void> importKeysToBackend(Map<String, String> keys) async {
    final sb = client;
    if (sb == null || keys.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = [
      for (final entry in keys.entries)
        if (entry.value.trim().isNotEmpty)
          {
            'key': entry.key.trim(),
            'value': entry.value.trim(),
            'updated_at': now,
          },
    ];
    if (rows.isEmpty) return;
    try {
      await sb.from('vox_app_config').upsert(rows);
    } on Object catch (error) {
      debugPrint('Supabase importKeysToBackend ignored: $error');
    }
  }

  /// Fetches remote keys from `vox_app_config` and applies them to [VoxEnv].
  Future<Map<String, String>> pullAppConfigKeys() async {
    final sb = client;
    if (sb == null) return const {};
    try {
      final rows = await sb.from('vox_app_config').select('key, value');
      final mapped = <String, String>{};
      for (final row in rows) {
        final key = row['key']?.toString().trim() ?? '';
        final value = row['value']?.toString().trim() ?? '';
        if (key.isNotEmpty && value.isNotEmpty) {
          mapped[key] = value;
        }
      }
      if (mapped.isNotEmpty) {
        VoxEnv.setRemoteConfig(mapped);
      }
      return mapped;
    } on Object catch (error) {
      debugPrint('Supabase pullAppConfigKeys ignored: $error');
      return const {};
    }
  }

  // ---------------------------------------------------------------------------
  // Profiles (`vox_profiles`)
  // ---------------------------------------------------------------------------

  /// Fetches a profile matching `auth_uid` from `vox_profiles`, or `null`.
  Future<RemoteProfileRecord?> fetchProfileByAuthUid(String authUid) async {
    final sb = client;
    if (sb == null || authUid.isEmpty) return null;
    try {
      final row = await sb
          .from('vox_profiles')
          .select()
          .eq('auth_uid', authUid)
          .maybeSingle();
      if (row == null) return null;
      return _profileFromRow(row);
    } on Object {
      return null;
    }
  }

  /// Fetches a listener profile by primary [id], or `null` if absent.
  Future<RemoteProfileRecord?> fetchProfile({String id = ''}) async {
    final sb = client;
    final targetId = id.isEmpty ? currentUserId : id;
    if (sb == null || targetId.isEmpty) return null;
    try {
      final row = await sb
          .from('vox_profiles')
          .select()
          .eq('id', targetId)
          .maybeSingle();
      if (row == null) return null;
      return _profileFromRow(row);
    } on Object {
      return null;
    }
  }

  /// Searches discoverable profiles registered in Supabase `vox_profiles`.
  Future<List<FriendRequestItem>> fetchDiscoverableProfiles({
    String query = '',
    String excludeUserId = '',
  }) async {
    final sb = client;
    if (sb == null) return const [];
    try {
      final rows = await sb
          .from('vox_profiles')
          .select()
          .order('updated_at', ascending: false)
          .limit(60);
      final q = query.trim().toLowerCase();
      final out = <FriendRequestItem>[];
      for (final row in rows) {
        final pid = row['id']?.toString() ?? '';
        if (pid.isEmpty || pid == excludeUserId || pid == currentUserId) {
          continue;
        }
        final name = row['display_name']?.toString() ?? '';
        final username = row['username']?.toString() ?? '';
        if (q.isNotEmpty &&
            !name.toLowerCase().contains(q) &&
            !username.toLowerCase().contains(q)) {
          continue;
        }
        out.add(
          FriendRequestItem(
            id: pid,
            name: name.isEmpty ? username : name,
            username: username,
            crew: _crewFromName(row['crew_id']?.toString()),
            mutualFriends: 0,
            matchPercent: 0,
          ),
        );
      }
      return out;
    } on Object {
      return const [];
    }
  }

  RemoteProfileRecord _profileFromRow(Map<String, dynamic> row) {
    final id = row['id']?.toString() ?? '';
    return RemoteProfileRecord(
      id: id,
      displayName: row['display_name']?.toString() ?? '',
      username: row['username']?.toString() ?? '',
      email: row['email']?.toString() ?? '',
      bio: row['bio']?.toString() ?? '',
      crew: _crewFromName(row['crew_id']?.toString()),
      inviteCode: row['invite_code']?.toString() ?? '',
    );
  }

  /// Upserts the signed-in user profile into `vox_profiles`.
  Future<void> syncProfile({
    required String id,
    required String displayName,
    required String username,
    required String bio,
    required String crewId,
    required String inviteCode,
    String email = '',
  }) async {
    final sb = client;
    if (sb == null || id.isEmpty) return;
    try {
      await sb.from('vox_profiles').upsert({
        'id': id,
        'auth_uid': sb.auth.currentUser?.id,
        if (email.isNotEmpty) 'email': email,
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

  // ---------------------------------------------------------------------------
  // Dynamic Music Tracks (`vox_tracks`) & User State (`vox_user_state`)
  // ---------------------------------------------------------------------------

  /// Persists dynamic discovered/played tracks so chat, playlist & drop
  /// references resolve across app restarts.
  Future<void> syncDynamicTracks({
    required List<Song> songs,
    required Map<String, Artist> artistsById,
    required Map<String, Album> albumsById,
  }) async {
    final sb = client;
    if (sb == null || songs.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = [
      for (final song in songs.take(40))
        {
          'id': song.id,
          'title': song.title,
          'artist_id': song.artistId,
          'artist_name': artistsById[song.artistId]?.name ?? 'Music Artist',
          'artist_genre': artistsById[song.artistId]?.genre ?? 'Music',
          'album_id': song.albumId,
          'album_title': albumsById[song.albumId]?.title ?? '',
          'duration_seconds': song.durationSeconds,
          'plays': song.plays,
          'bpm': song.bpm,
          'youtube_video_id': song.youtubeVideoId,
          'stream_url': song.streamUrl,
          'thumbnail_url': song.thumbnailUrl,
          'license': song.license,
          'updated_at': now,
        },
    ];
    try {
      await sb.from('vox_tracks').upsert(rows);
    } on Object catch (error) {
      debugPrint('Supabase syncDynamicTracks ignored: $error');
    }
  }

  /// Hydrates previously persisted dynamic tracks from `vox_tracks`.
  Future<RemoteTracksBundle?> fetchDynamicTracks() async {
    final sb = client;
    if (sb == null) return null;
    try {
      final rows = await sb
          .from('vox_tracks')
          .select()
          .order('updated_at', ascending: false)
          .limit(120);
      final songs = <Song>[];
      final artists = <Artist>[];
      final albums = <Album>[];
      for (final row in rows) {
        final id = row['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final artistId = row['artist_id']?.toString() ?? 'a1';
        final artistName = row['artist_name']?.toString() ?? 'Artist';
        final artistGenre = row['artist_genre']?.toString() ?? 'Music';
        final albumId = row['album_id']?.toString() ?? 'al1';
        final albumTitle = row['album_title']?.toString() ?? artistName;
        final crew = CrewIdentity.forUserId(artistId);
        artists.add(
          Artist(
            id: artistId,
            name: artistName,
            genre: artistGenre,
            listeners: (row['plays'] as num?)?.toInt() ?? 500000,
            crew: crew,
            bio: 'Streaming artist · $artistName',
          ),
        );
        albums.add(
          Album(
            id: albumId,
            title: albumTitle,
            artistId: artistId,
            year: 2026,
            type: ReleaseType.single,
            crewColors: [crew, CrewIdentity.orchid, CrewIdentity.sky],
            shapeIndex: albumId.hashCode.abs() % 5,
          ),
        );
        songs.add(
          Song(
            id: id,
            title: row['title']?.toString() ?? 'Track',
            artistId: artistId,
            albumId: albumId,
            durationSeconds: (row['duration_seconds'] as num?)?.toInt() ?? 210,
            plays: (row['plays'] as num?)?.toInt() ?? 0,
            quality: AudioQualityTier.high,
            bpm: (row['bpm'] as num?)?.toInt() ?? 118,
            youtubeVideoId: row['youtube_video_id']?.toString() ?? '',
            streamUrl: row['stream_url']?.toString() ?? '',
            thumbnailUrl: row['thumbnail_url']?.toString(),
            license: row['license']?.toString() ?? 'VoxBuds Stream',
          ),
        );
      }
      return RemoteTracksBundle(songs: songs, artists: artists, albums: albums);
    } on Object {
      return null;
    }
  }

  /// Fetches `vox_user_state` for [userId].
  Future<RemoteUserStateRecord?> fetchUserState({String userId = ''}) async {
    final sb = client;
    final uid = userId.isEmpty ? currentUserId : userId;
    if (sb == null || uid.isEmpty) return null;
    try {
      final row = await sb
          .from('vox_user_state')
          .select()
          .eq('user_id', uid)
          .maybeSingle();
      if (row == null) return null;
      return RemoteUserStateRecord(
        likedIds: _stringList(row['liked_song_ids']).toSet(),
        hiddenIds: _stringList(row['hidden_song_ids']).toSet(),
        activeDevice: row['active_device']?.toString() ?? 'This device',
        settingsJson: _stringDynamicMap(row['settings_json']),
        dailyDropConfigJson: _stringDynamicMap(row['daily_drop_config_json']),
      );
    } on Object {
      return null;
    }
  }

  /// Upserts partial or full fields into `vox_user_state`.
  Future<void> syncUserState({
    String userId = '',
    Set<String>? likedIds,
    Set<String>? hiddenIds,
    String? activeDevice,
    Map<String, dynamic>? settingsJson,
    Map<String, dynamic>? dailyDropConfigJson,
  }) async {
    final sb = client;
    final uid = userId.isEmpty ? currentUserId : userId;
    if (sb == null || uid.isEmpty) return;
    try {
      final payload = <String, dynamic>{
        'user_id': uid,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        if (likedIds != null) 'liked_song_ids': likedIds.toList(),
        if (hiddenIds != null) 'hidden_song_ids': hiddenIds.toList(),
        'active_device': ?activeDevice,
        'settings_json': ?settingsJson,
        'daily_drop_config_json': ?dailyDropConfigJson,
      };
      await sb.from('vox_user_state').upsert(payload);
    } on Object catch (error) {
      debugPrint('Supabase syncUserState ignored: $error');
    }
  }

  // ---------------------------------------------------------------------------
  // Playlists (`vox_playlists`)
  // ---------------------------------------------------------------------------

  /// Fetches all persisted playlists from `vox_playlists`.
  Future<List<Playlist>?> fetchPlaylists() async {
    final sb = client;
    if (sb == null) return null;
    try {
      final rows = await sb
          .from('vox_playlists')
          .select()
          .order('updated_at', ascending: false);
      if (rows.isEmpty) return null;
      return rows.map((row) {
        final crewNames = _stringList(row['crew_colors']);
        final crewColors = crewNames.isEmpty
            ? [CrewIdentity.orchid, CrewIdentity.sky, CrewIdentity.rose]
            : crewNames.map(_crewFromName).toList();
        return Playlist(
          id: row['id']?.toString() ?? '',
          title: row['title']?.toString() ?? 'Playlist',
          description: row['description']?.toString() ?? '',
          crewColors: crewColors,
          shapeIndex: (row['shape_index'] as num?)?.toInt() ?? 0,
          songIds: _stringList(row['song_ids']),
          ownerId: row['owner_id']?.toString() ?? 'me',
          collaboratorIds: _stringList(row['collaborator_ids']),
          privacy: _privacyFromLabel(row['privacy']?.toString()),
          updatedLabel: 'synced',
          downloaded: row['downloaded'] as bool? ?? false,
        );
      }).toList();
    } on Object {
      return null;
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
        'collaborator_ids': playlist.collaboratorIds,
        'downloaded': playlist.downloaded,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on Object catch (error) {
      debugPrint('Supabase syncPlaylist ignored: $error');
    }
  }

  // ---------------------------------------------------------------------------
  // Chats & Messages (`vox_chat_threads`, `vox_chat_messages`) + Realtime
  // ---------------------------------------------------------------------------

  /// Fetches all chat threads from `vox_chat_threads`.
  Future<List<ChatThread>?> fetchChatThreads() async {
    final sb = client;
    if (sb == null) return null;
    try {
      final rows = await sb
          .from('vox_chat_threads')
          .select()
          .order('updated_at', ascending: false);
      if (rows.isEmpty) return const [];
      return rows.map(_chatThreadFromRow).toList();
    } on Object {
      return null;
    }
  }

  /// Upserts a chat thread metadata row in `vox_chat_threads`.
  Future<void> syncChatThread(ChatThread thread) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_chat_threads').upsert({
        'id': thread.id,
        'kind': thread.kind.name,
        'title': thread.title,
        'crew_id': thread.crew.name,
        'friend_id': thread.friendId,
        'member_ids': thread.memberIds,
        'preview_text': thread.previewText,
        'time_label': thread.timeLabel,
        'unread_count': thread.unreadCount,
        'pinned': thread.pinned,
        'muted': thread.muted,
        'archived': thread.archived,
        'favorite': thread.favorite,
        'is_live': thread.isLive,
        'disappearing': thread.disappearing.label,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on Object catch (error) {
      debugPrint('Supabase syncChatThread ignored: $error');
    }
  }

  /// Fetches all chat messages grouped by `thread_id`.
  Future<Map<String, List<ChatMessage>>?> fetchAllChatMessages() async {
    final sb = client;
    if (sb == null) return null;
    try {
      final rows = await sb
          .from('vox_chat_messages')
          .select()
          .order('created_at', ascending: true);
      if (rows.isEmpty) return null;
      final out = <String, List<ChatMessage>>{};
      for (final row in rows) {
        final threadId = row['thread_id']?.toString() ?? '';
        if (threadId.isEmpty) continue;
        final msg = _chatMessageFromRow(row);
        out.putIfAbsent(threadId, () => <ChatMessage>[]).add(msg);
      }
      return out;
    } on Object {
      return null;
    }
  }

  /// Upserts a chat message row in `vox_chat_messages`.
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
        'day_label': message.dayLabel,
        'time_label': message.timeLabel,
        'body': message.text,
        'song_id': message.songId,
        'playlist_id': message.playlistId,
        'reply_to_id': message.replyToId,
        'echo_at_seconds': message.echoAtSeconds,
        'echo_emoji': message.echoEmoji,
        'voice_duration_seconds': message.voiceDurationSeconds,
        'transcript': message.transcript,
        'poll_question': message.pollQuestion,
        'poll_options': [
          for (final o in message.pollOptions)
            {'label': o.label, 'voterIds': o.voterIds},
        ],
        'event_title': message.eventTitle,
        'event_when': message.eventWhen,
        'event_going_ids': message.eventGoingIds,
        'reactions': message.reactions,
        'pinned': message.pinned,
        'starred': message.starred,
        'edited': message.edited,
        'view_once_opened': message.viewOnceOpened,
      });
    } on Object catch (error) {
      debugPrint('Supabase syncChatMessage ignored: $error');
    }
  }

  /// Subscribes to live Supabase Realtime updates for `vox_chat_threads`.
  RealtimeChannel? subscribeToChatThreads(
    void Function(ChatThread thread) onThreadUpdate,
  ) {
    final sb = client;
    if (sb == null) return null;
    final channel = sb.channel('vox_chat_threads_stream')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'vox_chat_threads',
        callback: (payload) {
          final row = payload.newRecord;
          if (row.isEmpty) return;
          onThreadUpdate(_chatThreadFromRow(row));
        },
      )
      ..subscribe();
    return channel;
  }

  ChatThread _chatThreadFromRow(Map<String, dynamic> row) {
    final kindStr = row['kind']?.toString() ?? 'dm';
    return ChatThread(
      id: row['id']?.toString() ?? '',
      kind: kindStr == 'group' ? ChatKind.group : ChatKind.dm,
      title: row['title']?.toString() ?? 'Chat',
      crew: _crewFromName(row['crew_id']?.toString()),
      friendId: row['friend_id']?.toString(),
      memberIds: _stringList(row['member_ids']),
      previewText: row['preview_text']?.toString() ?? '',
      timeLabel: row['time_label']?.toString() ?? 'Now',
      unreadCount: (row['unread_count'] as num?)?.toInt() ?? 0,
      pinned: row['pinned'] as bool? ?? false,
      muted: row['muted'] as bool? ?? false,
      archived: row['archived'] as bool? ?? false,
      favorite: row['favorite'] as bool? ?? false,
      isLive: row['is_live'] as bool? ?? false,
      disappearing: _disappearingFromLabel(
        row['disappearing']?.toString(),
      ),
    );
  }

  /// Subscribes to live Supabase Realtime updates for `vox_chat_messages`.
  RealtimeChannel? subscribeToChatMessages(
    void Function(String threadId, ChatMessage message) onMessage,
  ) {
    final sb = client;
    if (sb == null) return null;
    final channel = sb.channel('vox_chat_messages_stream')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'vox_chat_messages',
        callback: (payload) {
          final row = payload.newRecord;
          if (row.isEmpty) return;
          final threadId = row['thread_id']?.toString() ?? '';
          if (threadId.isEmpty) return;
          onMessage(threadId, _chatMessageFromRow(row));
        },
      )
      ..subscribe();
    return channel;
  }

  ChatMessage _chatMessageFromRow(Map<String, dynamic> row) {
    final pollRaw = row['poll_options'] as List<dynamic>? ?? const [];
    final pollOptions = <ChatPollOption>[
      for (final p in pollRaw)
        if (p is Map)
          ChatPollOption(
            label: p['label']?.toString() ?? '',
            voterIds: _stringList(p['voterIds']),
          ),
    ];
    return ChatMessage(
      id: row['id']?.toString() ?? '',
      senderId: row['sender_id']?.toString() ?? 'f1',
      type: _msgTypeFromName(row['message_type']?.toString()),
      dayLabel: row['day_label']?.toString() ?? 'Today',
      timeLabel: row['time_label']?.toString() ?? 'Now',
      text: row['body']?.toString(),
      songId: row['song_id']?.toString(),
      playlistId: row['playlist_id']?.toString(),
      replyToId: row['reply_to_id']?.toString(),
      echoAtSeconds: (row['echo_at_seconds'] as num?)?.toInt(),
      echoEmoji: row['echo_emoji']?.toString(),
      voiceDurationSeconds: (row['voice_duration_seconds'] as num?)?.toInt(),
      transcript: row['transcript']?.toString(),
      pollQuestion: row['poll_question']?.toString(),
      pollOptions: pollOptions,
      eventTitle: row['event_title']?.toString(),
      eventWhen: row['event_when']?.toString(),
      eventGoingIds: _stringList(row['event_going_ids']),
      reactions: _stringList(row['reactions']),
      tick: EchoTickState.read,
      pinned: row['pinned'] as bool? ?? false,
      starred: row['starred'] as bool? ?? false,
      edited: row['edited'] as bool? ?? false,
      viewOnceOpened: row['view_once_opened'] as bool? ?? false,
    );
  }

  // ---------------------------------------------------------------------------
  // Friendships, Requests, Suggested & Blocks (`vox_friendships`, `vox_reports`)
  // ---------------------------------------------------------------------------

  /// Fetches all social relationship rows from `vox_friendships`.
  Future<List<RemoteFriendshipRecord>?> fetchFriendships() async {
    final sb = client;
    if (sb == null) return null;
    try {
      final rows = await sb.from('vox_friendships').select();
      if (rows.isEmpty) return null;
      return rows.map((row) {
        final id = row['id']?.toString() ?? '';
        return RemoteFriendshipRecord(
          id: id,
          kind: row['kind']?.toString() ?? 'friend',
          online: row['online'] as bool? ?? true,
          listeningSongId: row['listening_song_id']?.toString(),
          item: FriendRequestItem(
            id: id,
            name: row['name']?.toString() ?? 'Bud',
            username: row['username']?.toString() ?? 'voxbud',
            crew: _crewFromName(row['crew_id']?.toString()),
            mutualFriends: (row['mutual_friends'] as num?)?.toInt() ?? 1,
            matchPercent: (row['match_percent'] as num?)?.toInt() ?? 80,
          ),
        );
      }).toList();
    } on Object {
      return null;
    }
  }

  /// Upserts a relationship row in `vox_friendships`.
  Future<void> syncFriendship(RemoteFriendshipRecord record) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_friendships').upsert({
        'id': record.id,
        'kind': record.kind,
        'name': record.item.name,
        'username': record.item.username,
        'crew_id': record.item.crew.name,
        'mutual_friends': record.item.mutualFriends,
        'match_percent': record.item.matchPercent,
        'online': record.online,
        'listening_song_id': record.listeningSongId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } on Object catch (error) {
      debugPrint('Supabase syncFriendship ignored: $error');
    }
  }

  /// Deletes a relationship row from `vox_friendships`.
  Future<void> deleteFriendship(String id) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_friendships').delete().eq('id', id);
    } on Object catch (error) {
      debugPrint('Supabase deleteFriendship ignored: $error');
    }
  }

  /// Subscribes to live Supabase Realtime updates for `vox_friendships`.
  RealtimeChannel? subscribeToFriendships(
    void Function() onFriendshipChanged,
  ) {
    final sb = client;
    if (sb == null) return null;
    final channel = sb.channel('vox_friendships_stream')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'vox_friendships',
        callback: (_) => onFriendshipChanged(),
      )
      ..subscribe();
    return channel;
  }

  /// Records a moderation report in `vox_reports`.
  Future<void> submitReport({
    required String targetDescription,
    required String reason,
  }) async {
    final sb = client;
    if (sb == null) return;
    try {
      await sb.from('vox_reports').insert({
        'id': 'rep_${DateTime.now().microsecondsSinceEpoch}',
        'target_description': targetDescription,
        'reason': reason,
      });
    } on Object catch (error) {
      debugPrint('Supabase submitReport ignored: $error');
    }
  }

  // ---------------------------------------------------------------------------
  // Live Sessions (`vox_live_sessions`) + Realtime
  // ---------------------------------------------------------------------------

  /// Fetches live rooms from `vox_live_sessions`.
  Future<List<LiveSessionSnapshot>?> fetchLiveSessions() async {
    final sb = client;
    if (sb == null) return null;
    try {
      final rows = await sb.from('vox_live_sessions').select();
      if (rows.isEmpty) return null;
      return rows.map(_sessionFromRow).toList();
    } on Object {
      return null;
    }
  }

  /// Upserts a live listening room snapshot into `vox_live_sessions`.
  Future<void> syncLiveSession(
    LiveSessionSnapshot session, {
    bool force = false,
  }) async {
    final sb = client;
    if (sb == null) return;
    final now = DateTime.now();
    if (!force &&
        now.difference(_lastSessionSyncAt) < const Duration(seconds: 2)) {
      return;
    }
    _lastSessionSyncAt = now;
    try {
      await sb.from('vox_live_sessions').upsert({
        'id': session.id,
        'title': session.title,
        'mode': session.mode.wireValue,
        'host_uid': session.hostUid,
        'chat_id': session.chatId,
        'current_song_id': session.state.trackId,
        'playing': session.state.playing,
        'position_ms': session.state.positionMs,
        'host_timestamp_ms': session.state.updatedAtServer,
        'active_dj_uid': session.state.djUid,
        'turn_ends_at': session.state.turnEndsAt,
        'queue_ids': session.state.queue,
        'dj_picks': session.djPicks,
        'votes': session.votes.map((k, v) => MapEntry(k, v.toList())),
        'participants': {
          for (final entry in session.participants.entries)
            entry.key: {
              'uid': entry.value.uid,
              'name': entry.value.name,
              'joinedAtServer': entry.value.joinedAtServer,
              'online': entry.value.online,
              'sourceId': entry.value.sourceId,
              'driftMs': entry.value.driftMs,
            },
        },
        'room_messages': [
          for (final msg in session.messages.take(25))
            {
              'id': msg.id,
              'senderId': msg.senderId,
              'senderName': msg.senderName,
              'text': msg.text,
              'timeLabel': msg.timeLabel,
              'createdAtServer': msg.createdAtServer,
              'songId': msg.songId,
            },
        ],
        'updated_at': now.toUtc().toIso8601String(),
      });
    } on Object catch (error) {
      debugPrint('Supabase syncLiveSession ignored: $error');
    }
  }

  /// Subscribes to live Supabase Realtime updates for `vox_live_sessions`.
  RealtimeChannel? subscribeToLiveSessions(
    void Function(LiveSessionSnapshot session) onSessionUpdate,
  ) {
    final sb = client;
    if (sb == null) return null;
    final channel = sb.channel('vox_live_sessions_stream')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'vox_live_sessions',
        callback: (payload) {
          final row = payload.newRecord;
          if (row.isEmpty) return;
          onSessionUpdate(_sessionFromRow(row));
        },
      )
      ..subscribe();
    return channel;
  }

  LiveSessionSnapshot _sessionFromRow(Map<String, dynamic> row) {
    final votesRaw = _stringDynamicMap(row['votes']);
    final votes = <String, Set<String>>{
      for (final entry in votesRaw.entries)
        entry.key: _stringList(entry.value).toSet(),
    };

    final participantsRaw = _stringDynamicMap(row['participants']);
    final participants = <String, SessionParticipant>{
      for (final entry in participantsRaw.entries)
        if (entry.value is Map)
          entry.key: SessionParticipant(
            uid: (entry.value as Map)['uid']?.toString() ?? entry.key,
            name: (entry.value as Map)['name']?.toString() ?? entry.key,
            joinedAtServer:
                ((entry.value as Map)['joinedAtServer'] as num?)?.toInt() ?? 0,
            online: (entry.value as Map)['online'] as bool? ?? true,
            sourceId:
                (entry.value as Map)['sourceId']?.toString() ??
                'voxbuds_catalog_v1',
            driftMs: ((entry.value as Map)['driftMs'] as num?)?.toInt() ?? 0,
          ),
    };

    final msgsRaw = row['room_messages'] as List<dynamic>? ?? const [];
    final messages = <SessionRoomMessage>[
      for (final m in msgsRaw)
        if (m is Map)
          SessionRoomMessage(
            id: m['id']?.toString() ?? '',
            senderId: m['senderId']?.toString() ?? 'me',
            senderName: m['senderName']?.toString() ?? 'Bud',
            text: m['text']?.toString() ?? '',
            timeLabel: m['timeLabel']?.toString() ?? 'Now',
            createdAtServer: (m['createdAtServer'] as num?)?.toInt() ?? 0,
            songId: m['songId']?.toString(),
          ),
    ];

    return LiveSessionSnapshot(
      id: row['id']?.toString() ?? '',
      title: row['title']?.toString() ?? 'Listening Room',
      mode: SessionMode.fromWire(row['mode']?.toString()),
      hostUid: row['host_uid']?.toString() ?? '',
      musicSourceId: 'voxbuds_catalog_v1',
      chatId: row['chat_id']?.toString() ?? '',
      turnDurationMs: 90000,
      state: SessionPlaybackState(
        trackId: row['current_song_id']?.toString() ?? '',
        positionMs: (row['position_ms'] as num?)?.toInt() ?? 0,
        playing: row['playing'] as bool? ?? false,
        updatedAtServer: (row['host_timestamp_ms'] as num?)?.toInt() ?? 0,
        queue: _stringList(row['queue_ids']),
        djUid: row['active_dj_uid']?.toString() ?? '',
        turnEndsAt: (row['turn_ends_at'] as num?)?.toInt() ?? 0,
      ),
      participants: participants,
      votes: votes,
      djPicks: _stringList(row['dj_picks']),
      messages: messages,
    );
  }

  // ---------------------------------------------------------------------------
  // Daily Drops (`vox_daily_drops`) + Echoes (`vox_track_echoes`)
  // ---------------------------------------------------------------------------

  /// Fetches circle Daily Drops from `vox_daily_drops`.
  Future<List<DailyDropEntry>?> fetchDailyDrops() async {
    final sb = client;
    if (sb == null) return null;
    final myId = currentUserId;
    try {
      final rows = await sb
          .from('vox_daily_drops')
          .select()
          .order('created_at', ascending: false)
          .limit(30);
      if (rows.isEmpty) return const [];
      return [
        for (final row in rows)
          if ((row['user_id']?.toString() ?? '') != myId)
            DailyDropEntry(
              friendId: row['user_id']?.toString() ?? '',
              songId: row['song_id']?.toString() ?? '',
              note: row['note']?.toString() ?? '',
              droppedAtLabel: row['dropped_at_label']?.toString() ?? 'Today',
              withinWindow: row['within_window'] as bool? ?? true,
            ),
      ];
    } on Object {
      return null;
    }
  }

  /// Persists today's Daily Drop pick in `vox_daily_drops`.
  Future<void> syncDailyDrop({
    required Song song,
    required String artistName,
    String? note,
  }) async {
    final sb = client;
    final uid = currentUserId;
    if (sb == null || uid.isEmpty) return;
    final today = DateTime.now().toUtc().toIso8601String().split('T').first;
    try {
      await sb.from('vox_daily_drops').upsert({
        'id': '${uid}_$today',
        'user_id': uid,
        'song_id': song.id,
        'song_title': song.title,
        'artist_name': artistName,
        'note': note,
        'drop_date': today,
        'dropped_at_label': 'Today',
        'within_window': true,
      });
    } on Object catch (error) {
      debugPrint('Supabase syncDailyDrop ignored: $error');
    }
  }

  /// Fetches all persisted Echo markers from `vox_track_echoes`.
  Future<List<EchoMarker>?> fetchTrackEchoes() async {
    final sb = client;
    if (sb == null) return null;
    try {
      final rows = await sb.from('vox_track_echoes').select();
      if (rows.isEmpty) return const [];
      return rows.map((row) {
        final kindStr = row['kind']?.toString() ?? 'text';
        final kind = switch (kindStr) {
          'emoji' => EchoKind.emoji,
          'voice' => EchoKind.voice,
          _ => EchoKind.text,
        };
        final authorId = row['author_id']?.toString() ?? '';
        return EchoMarker(
          id: row['id']?.toString() ?? '',
          songId: row['song_id']?.toString() ?? '',
          atSeconds: (row['at_seconds'] as num?)?.toInt() ?? 0,
          authorId: authorId,
          authorName: row['author_name']?.toString() ?? 'Listener',
          crew: CrewIdentity.forUserId(authorId),
          kind: kind,
          circleId: row['circle_id']?.toString() ?? '',
          text: row['body']?.toString(),
          emoji: row['emoji']?.toString(),
          voiceDurationSeconds:
              (row['voice_duration_seconds'] as num?)?.toInt(),
        );
      }).toList();
    } on Object {
      return null;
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

  /// Safely removes a Supabase Realtime channel subscription.
  Future<void> removeChannel(RealtimeChannel? channel) async {
    final sb = client;
    if (sb == null || channel == null) return;
    try {
      await sb.removeChannel(channel);
    } on Object {
      // Ignore cleanup errors on dispose.
    }
  }

  // ---------------------------------------------------------------------------
  // Private Parsing Helpers
  // ---------------------------------------------------------------------------

  static CrewIdentity _crewFromName(String? name) {
    for (final value in CrewIdentity.values) {
      if (value.name == name) return value;
    }
    return CrewIdentity.forUserId(name ?? 'me');
  }

  static PlaylistPrivacy _privacyFromLabel(String? label) {
    for (final value in PlaylistPrivacy.values) {
      if (value.label == label || value.name == label) return value;
    }
    return PlaylistPrivacy.privateOnly;
  }

  static DisappearingPolicy _disappearingFromLabel(String? label) {
    for (final value in DisappearingPolicy.values) {
      if (value.label == label || value.name == label) return value;
    }
    return DisappearingPolicy.off;
  }

  static ChatMessageType _msgTypeFromName(String? name) {
    for (final value in ChatMessageType.values) {
      if (value.name == name) return value;
    }
    return ChatMessageType.text;
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((e) => e.toString()).toList();
  }

  static Map<String, dynamic> _stringDynamicMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return const <String, dynamic>{};
  }
}
