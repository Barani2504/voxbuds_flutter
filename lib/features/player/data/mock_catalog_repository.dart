import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/core/config/vox_env.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/features/player/data/open_music_catalog_service.dart';
import 'package:voxbuds/features/player/data/vibetube_innertube_service.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';

/// YouTube-backed [CatalogRepository] powered by `Code-Stride/VibeTube`
/// InnerTube endpoints (API-key-free global & Indian music discovery across
/// T-Series, Zee Music Company, Sony Music India, and global catalogs) with
/// optional YouTube Data API v3 and CORS Web fallbacks.
class YoutubeCatalogRepository implements CatalogRepository {
  /// Creates a [YoutubeCatalogRepository].
  const new();

  static String get _ytApiKey => VoxEnv.youtubeApiKey;
  static const String _sourceLabel = 'VibeTube · YouTube Music';

  static final Map<String, Song> _dynamicSongs = <String, Song>{};
  static final Map<String, Artist> _dynamicArtists = <String, Artist>{};
  static final Map<String, Album> _dynamicAlbums = <String, Album>{};
  static final List<String> _recentSearchHistory = <String>[];
  static List<Song>? _discoverCache;
  static Future<List<Song>>? _discoverInFlight;

  static const Artist _fallbackArtist = Artist(
    id: '',
    name: 'VoxBuds',
    genre: 'Music',
    listeners: 0,
    crew: CrewIdentity.orchid,
    bio: 'Streaming via VibeTube, Audius, Jamendo & iTunes.',
  );

  static const Album _fallbackAlbum = Album(
    id: '',
    title: 'Live Catalog',
    artistId: '',
    year: 2026,
    type: ReleaseType.single,
    crewColors: [CrewIdentity.orchid, CrewIdentity.sky, CrewIdentity.rose],
    shapeIndex: 0,
  );

  static const Song _fallbackSong = Song(
    id: '',
    title: 'Select a track',
    artistId: '',
    albumId: '',
    durationSeconds: 0,
    plays: 0,
    quality: AudioQualityTier.high,
    bpm: 118,
  );

  static const Playlist _fallbackPlaylist = Playlist(
    id: '',
    title: 'Playlist',
    description: '',
    crewColors: [CrewIdentity.orchid, CrewIdentity.sky],
    shapeIndex: 0,
    songIds: [],
    ownerId: '',
    collaboratorIds: [],
    privacy: PlaylistPrivacy.privateOnly,
    updatedLabel: 'Now',
  );

  static const CatalogFriend _fallbackFriend = CatalogFriend(
    id: '',
    name: 'Listener',
    username: 'listener',
    crew: CrewIdentity.orchid,
    online: false,
    matchPercent: 0,
  );

  @override
  List<Artist> get artists => _dynamicArtists.values.toList(growable: false);

  @override
  List<Album> get albums => _dynamicAlbums.values.toList(growable: false);

  @override
  List<Song> get songs => _dynamicSongs.values.toList(growable: false);

  @override
  List<Playlist> get playlists => const [];

  @override
  List<GenreCategory> get genres => _genres;

  @override
  List<PodcastShow> get podcasts => const [];

  @override
  List<CatalogFriend> get friends => const [];

  @override
  List<String> get recentSearches => List.unmodifiable(_recentSearchHistory);

  @override
  void recordRecentSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _recentSearchHistory
      ..removeWhere((q) => q.toLowerCase() == trimmed.toLowerCase())
      ..insert(0, trimmed);
    if (_recentSearchHistory.length > 8) {
      _recentSearchHistory.removeRange(8, _recentSearchHistory.length);
    }
  }

  @override
  List<String> get trendingSearches => const [
    'Bollywood Hits',
    'Arijit Singh',
    'T-Series',
    'Audius Electronic',
    'Jamendo Chill',
    'Lo-Fi Beats',
  ];

  @override
  Song? findSongById(String id) => _dynamicSongs[id];

  @override
  Song songById(String id) => _dynamicSongs[id] ?? _fallbackSong;

  @override
  Artist? findArtistById(String id) => _dynamicArtists[id];

  @override
  Artist artistById(String id) => _dynamicArtists[id] ?? _fallbackArtist;

  @override
  Album? findAlbumById(String id) => _dynamicAlbums[id];

  @override
  Album albumById(String id) => _dynamicAlbums[id] ?? _fallbackAlbum;

  @override
  Playlist playlistById(String id) => _fallbackPlaylist;

  @override
  CatalogFriend friendById(String id) => _fallbackFriend;

  @override
  List<LyricLine> lyricsForSong(String songId) => const [];

  @override
  LyricSection lyricSectionForIndex(int lineIndex) {
    if (lineIndex <= 0) return const LyricSection(name: 'Intro', energy: 0.2);
    if (lineIndex < 5) return const LyricSection(name: 'Verse', energy: 0.45);
    if (lineIndex < 9) return const LyricSection(name: 'Chorus', energy: 0.85);
    if (lineIndex < 13) return const LyricSection(name: 'Bridge', energy: 0.95);
    return const LyricSection(name: 'Outro', energy: 0.65);
  }

  @override
  List<EchoMarker> echoesForSong(String songId, {String? circleId}) => const [];

  @override
  void registerDynamicTracks({
    required List<Song> songs,
    required List<Artist> artists,
    required List<Album> albums,
  }) {
    for (final a in artists) {
      _dynamicArtists[a.id] = a;
    }
    for (final al in albums) {
      _dynamicAlbums[al.id] = al;
    }
    for (final s in songs) {
      _dynamicSongs[s.id] = s;
    }
    if (!isFlutterTestEnv && SupabaseBackendService.instance.isReady) {
      unawaited(
        SupabaseBackendService.instance.syncDynamicTracks(
          songs: songs,
          artistsById: _dynamicArtists,
          albumsById: _dynamicAlbums,
        ),
      );
    }
  }

  @override
  Future<List<Song>> searchYouTube(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <Song>[];

    final qLower = trimmed.toLowerCase();
    final localMatches = songs
        .where(
          (s) =>
              s.title.toLowerCase().contains(qLower) ||
              artistById(s.artistId).name.toLowerCase().contains(qLower) ||
              artistById(s.artistId).genre.toLowerCase().contains(qLower) ||
              s.youtubeVideoId.toLowerCase() == qLower,
        )
        .toList();

    if (isFlutterTestEnv) {
      return localMatches;
    }
    recordRecentSearch(trimmed);

    try {
      final open = OpenMusicCatalogService.instance;
      final results = await Future.wait<List<Song>>([
        if (!kIsWeb)
          VibeTubeInnerTubeService.instance
              .searchMusic(trimmed)
              .then(
                (tracks) => _registerVibeTubeTracks(tracks, genreHint: trimmed),
              )
              .catchError((_) => const <Song>[])
        else
          Future<List<Song>>.syncValue(const <Song>[]),
        open
            .searchAudius(trimmed)
            .then(
              (tracks) => _registerOpenMusicTracks(tracks, genreHint: trimmed),
            )
            .catchError((_) => const <Song>[]),
        open
            .searchJamendo(trimmed)
            .then(
              (tracks) => _registerOpenMusicTracks(tracks, genreHint: trimmed),
            )
            .catchError((_) => const <Song>[]),
        open
            .searchItunesTracks(trimmed)
            .then(
              (tracks) => _registerOpenMusicTracks(tracks, genreHint: trimmed),
            )
            .catchError((_) => const <Song>[]),
      ]);

      final merged = _interleaveUniqueSongs(results, maxCount: 48);
      if (merged.isNotEmpty) {
        return merged;
      }

      // Secondary: YouTube Data API v3 (when key defined) or CORS Web wrapper.
      final remote = _ytApiKey.isNotEmpty
          ? await _queryYoutubeDataApiV3(trimmed)
          : await _queryPublicSearchWrapper(trimmed);
      if (remote.isNotEmpty) {
        return remote;
      }
    } on Object {
      // Fall back cleanly to curated + cached matches when offline.
    }
    return localMatches;
  }

  @override
  Future<List<Song>> fetchGlobalMusicCatalog({String region = 'IN'}) async {
    if (_discoverCache != null && _discoverCache!.isNotEmpty) {
      return _discoverCache!;
    }
    if (isFlutterTestEnv) {
      return _dynamicSongs.values.toList(growable: false);
    }
    final existing = _discoverInFlight;
    if (existing != null) return await existing;

    final future = () async {
      try {
        final open = OpenMusicCatalogService.instance;
        final lists = await Future.wait<List<Song>>([
          if (!kIsWeb)
            VibeTubeInnerTubeService.instance
                .getDiscoverMusicFeed(region: region)
                .then(
                  (tracks) => _registerVibeTubeTracks(
                    tracks,
                    genreHint: 'VibeTube Global',
                  ),
                )
                .catchError((_) => const <Song>[])
          else
            Future<List<Song>>.syncValue(const <Song>[]),
          open
              .fetchAudiusTrending()
              .then(
                (tracks) => _registerOpenMusicTracks(
                  tracks,
                  genreHint: 'Audius Trending',
                ),
              )
              .catchError((_) => const <Song>[]),
          open
              .fetchJamendoTrending()
              .then(
                (tracks) =>
                    _registerOpenMusicTracks(tracks, genreHint: 'Jamendo'),
              )
              .catchError((_) => const <Song>[]),
          open
              .fetchItunesTrending()
              .then(
                (tracks) => _registerOpenMusicTracks(
                  tracks,
                  genreHint: 'India & Global',
                ),
              )
              .catchError((_) => const <Song>[]),
        ]);

        final merged = _interleaveUniqueSongs(lists, maxCount: 72);
        if (merged.isNotEmpty) {
          _discoverCache = merged;
          return merged;
        }
      } on Object {
        // Return cached dynamic tracks cleanly if offline.
      } finally {
        _discoverInFlight = null;
      }
      return _dynamicSongs.values.toList(growable: false);
    }();

    _discoverInFlight = future;
    return await future;
  }

  List<Song> _interleaveUniqueSongs(
    List<List<Song>> sources, {
    int maxCount = 64,
  }) {
    final active = [
      for (final list in sources)
        if (list.isNotEmpty) list,
    ];
    final seenIds = <String>{};
    final out = <Song>[];
    var idx = 0;
    var progressed = true;
    while (progressed && out.length < maxCount) {
      progressed = false;
      for (final list in active) {
        if (idx < list.length) {
          final song = list[idx];
          if (seenIds.add(song.id)) {
            out.add(song);
            progressed = true;
          }
        }
      }
      idx++;
    }
    return out;
  }

  List<Song> _registerOpenMusicTracks(
    List<OpenMusicTrack> tracks, {
    required String genreHint,
  }) {
    final resolvedSongs = <Song>[];
    final resolvedArtists = <Artist>[];
    final resolvedAlbums = <Album>[];

    for (var i = 0; i < tracks.length; i++) {
      final t = tracks[i];
      if (t.id.isEmpty || t.streamUrl.isEmpty) continue;
      final crew = CrewIdentity.forUserId('${t.source}_${t.artistName}');
      final artistId =
          '${t.source.toLowerCase()}_a_${t.artistName.hashCode.abs()}';
      final albumId = '${t.source.toLowerCase()}_al_${t.id.hashCode.abs()}';

      resolvedArtists.add(
        Artist(
          id: artistId,
          name: t.artistName,
          genre: t.genre.isNotEmpty ? t.genre : genreHint,
          listeners: t.plays > 0 ? t.plays : 420000,
          crew: crew,
          bio: '${t.source} artist (${t.artistName}).',
        ),
      );
      resolvedAlbums.add(
        Album(
          id: albumId,
          title: t.albumTitle.isNotEmpty ? t.albumTitle : t.artistName,
          artistId: artistId,
          year: 2026,
          type: t.albumTitle.isNotEmpty
              ? ReleaseType.album
              : ReleaseType.single,
          crewColors: [crew, CrewIdentity.orchid, CrewIdentity.sky],
          shapeIndex: i % 5,
        ),
      );
      resolvedSongs.add(
        Song(
          id: t.id,
          title: t.title,
          artistId: artistId,
          albumId: albumId,
          durationSeconds: t.durationSeconds > 0 ? t.durationSeconds : 180,
          plays: t.plays > 0 ? t.plays : 540000,
          quality: AudioQualityTier.high,
          bpm: 96 + (t.id.hashCode.abs() % 42),
          streamUrl: t.streamUrl,
          thumbnailUrl: t.artworkUrl.isNotEmpty ? t.artworkUrl : null,
          license: '${t.source} Stream',
        ),
      );
    }

    registerDynamicTracks(
      songs: resolvedSongs,
      artists: resolvedArtists,
      albums: resolvedAlbums,
    );
    return resolvedSongs;
  }

  @override
  Future<List<Song>> fetchRelatedSongs(String videoId) async {
    if (isFlutterTestEnv || kIsWeb || videoId.isEmpty) {
      return const <Song>[];
    }
    try {
      final tracks = await VibeTubeInnerTubeService.instance.getRelatedMusic(
        videoId,
      );
      if (tracks.isEmpty) return const <Song>[];
      return _registerVibeTubeTracks(tracks, genreHint: 'Up Next');
    } on Object {
      return const <Song>[];
    }
  }

  List<Song> _registerVibeTubeTracks(
    List<VibeTubeTrack> tracks, {
    required String genreHint,
  }) {
    final resolvedSongs = <Song>[];
    final resolvedArtists = <Artist>[];
    final resolvedAlbums = <Album>[];

    for (var i = 0; i < tracks.length; i++) {
      final t = tracks[i];
      if (t.id.isEmpty) continue;
      final channelKey = t.channelId.isNotEmpty ? t.channelId : t.channelName;
      final crew = CrewIdentity.forUserId(channelKey);
      final artistId = 'vt_a_${channelKey.hashCode.abs()}';
      final albumId = 'vt_al_${t.id.hashCode.abs()}';

      resolvedArtists.add(
        Artist(
          id: artistId,
          name: t.channelName,
          genre: genreHint,
          listeners: t.viewCount > 0 ? t.viewCount : 1500000,
          crew: crew,
          bio: 'VibeTube · YouTube channel (${t.channelName}).',
        ),
      );
      resolvedAlbums.add(
        Album(
          id: albumId,
          title: t.albumName.isNotEmpty ? t.albumName : t.channelName,
          artistId: artistId,
          year: 2026,
          type: t.albumName.isNotEmpty ? ReleaseType.album : ReleaseType.single,
          crewColors: [crew, CrewIdentity.orchid, CrewIdentity.sky],
          shapeIndex: i % 5,
        ),
      );
      resolvedSongs.add(
        Song(
          id: 'vt_${t.id}',
          title: t.title,
          artistId: artistId,
          albumId: albumId,
          durationSeconds: t.durationSeconds > 0 ? t.durationSeconds : 210,
          plays: t.viewCount > 0 ? t.viewCount : 2400000,
          quality: AudioQualityTier.lossless,
          bpm: 94 + (t.id.hashCode.abs() % 44),
          youtubeVideoId: t.id,
          thumbnailUrl: t.thumbnailUrl,
          license: _sourceLabel,
        ),
      );
    }

    registerDynamicTracks(
      songs: resolvedSongs,
      artists: resolvedArtists,
      albums: resolvedAlbums,
    );
    return resolvedSongs;
  }

  Future<List<Song>> _queryYoutubeDataApiV3(String query) async {
    final searchUri = Uri.https('www.googleapis.com', '/youtube/v3/search', {
      'part': 'snippet',
      'type': 'video',
      'videoCategoryId': '10',
      'maxResults': '12',
      'q': query,
      'key': _ytApiKey,
    });
    final res = await http.get(searchUri).timeout(const Duration(seconds: 4));
    if (res.statusCode != 200) return const <Song>[];

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (decoded['items'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList();
    if (items.isEmpty) return const <Song>[];

    final videoIds = items
        .map((e) => (e['id'] as Map<String, dynamic>?)?['videoId'] as String?)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toList();

    final durationsByVideoId = <String, int>{};
    if (videoIds.isNotEmpty) {
      final detailsUri = Uri.https('www.googleapis.com', '/youtube/v3/videos', {
        'part': 'contentDetails,statistics',
        'id': videoIds.join(','),
        'key': _ytApiKey,
      });
      final detailsRes = await http
          .get(detailsUri)
          .timeout(const Duration(seconds: 4));
      if (detailsRes.statusCode == 200) {
        final dMap = jsonDecode(detailsRes.body) as Map<String, dynamic>;
        final dItems = (dMap['items'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>();
        for (final item in dItems) {
          final id = item['id'] as String?;
          final contentDetails =
              item['contentDetails'] as Map<String, dynamic>?;
          final iso = contentDetails?['duration'] as String?;
          if (id != null && iso != null) {
            durationsByVideoId[id] = _parseIso8601Duration(iso);
          }
        }
      }
    }

    final resolvedSongs = <Song>[];
    final resolvedArtists = <Artist>[];
    final resolvedAlbums = <Album>[];

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final videoId =
          (item['id'] as Map<String, dynamic>?)?['videoId'] as String? ?? '';
      if (videoId.isEmpty) continue;

      final snippet = item['snippet'] as Map<String, dynamic>? ?? const {};
      final title = _unescapeHtml((snippet['title'] as String?) ?? 'Track');
      final channel = _unescapeHtml(
        (snippet['channelTitle'] as String?) ?? 'YouTube Music',
      );
      final channelId =
          (snippet['channelId'] as String?) ?? 'yt_ch_${channel.hashCode}';
      final thumbs = snippet['thumbnails'] as Map<String, dynamic>? ?? const {};
      final thumbUrl =
          ((thumbs['high'] ?? thumbs['medium'] ?? thumbs['default'])
                  as Map<String, dynamic>?)?['url']
              as String? ??
          'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

      final crew = CrewIdentity.forUserId(channelId);
      final artistId = 'yt_a_${channelId.hashCode.abs()}';
      final albumId = 'yt_al_${videoId.hashCode.abs()}';
      final songId = 'yt_$videoId';

      resolvedArtists.add(
        Artist(
          id: artistId,
          name: channel,
          genre: query,
          listeners: 1200000 + i * 150000,
          crew: crew,
          bio: 'Streaming on YouTube ($channel).',
        ),
      );
      resolvedAlbums.add(
        Album(
          id: albumId,
          title: channel,
          artistId: artistId,
          year: 2026,
          type: ReleaseType.single,
          crewColors: [crew, CrewIdentity.orchid, CrewIdentity.sky],
          shapeIndex: i % 5,
        ),
      );
      resolvedSongs.add(
        Song(
          id: songId,
          title: title,
          artistId: artistId,
          albumId: albumId,
          durationSeconds: durationsByVideoId[videoId] ?? 210,
          plays: 4500000 - i * 250000,
          quality: AudioQualityTier.lossless,
          bpm: 100 + (i * 7) % 38,
          youtubeVideoId: videoId,
          thumbnailUrl: thumbUrl,
          license: _sourceLabel,
        ),
      );
    }

    registerDynamicTracks(
      songs: resolvedSongs,
      artists: resolvedArtists,
      albums: resolvedAlbums,
    );
    return resolvedSongs;
  }

  Future<List<Song>> _queryPublicSearchWrapper(String query) async {
    const mirrors = [
      'pipedapi.kavin.rocks',
      'pipedapi.adminforge.de',
      'inv.nadeko.net',
    ];
    for (final host in mirrors) {
      try {
        final isPiped = host.contains('piped');
        final uri = isPiped
            ? Uri.https(host, '/search', {'q': query, 'filter': 'music_songs'})
            : Uri.https(host, '/api/v1/search', {'q': query, 'type': 'video'});
        final res = await http.get(uri).timeout(const Duration(seconds: 4));
        if (res.statusCode != 200) continue;

        final decoded = jsonDecode(res.body);
        final list =
            (decoded is Map
                    ? decoded['items'] as List<dynamic>?
                    : decoded as List<dynamic>?)
                ?.whereType<Map<String, dynamic>>()
                .take(10)
                .toList() ??
            const [];
        if (list.isEmpty) continue;

        final resolvedSongs = <Song>[];
        final resolvedArtists = <Artist>[];
        final resolvedAlbums = <Album>[];

        for (var i = 0; i < list.length; i++) {
          final item = list[i];
          var videoId = item['videoId'] as String? ?? '';
          if (videoId.isEmpty && item['url'] is String) {
            final uriVal = Uri.tryParse(item['url'] as String);
            videoId = uriVal?.queryParameters['v'] ?? '';
          }
          if (videoId.isEmpty) continue;

          final title = (item['title'] as String?) ?? 'Track';
          final author =
              (item['uploaderName'] ?? item['author']) as String? ??
              'YouTube Music';
          final lengthSeconds =
              ((item['duration'] ?? item['lengthSeconds']) as num?)?.toInt() ??
              210;
          final views =
              ((item['views'] ?? item['viewCount']) as num?)?.toInt() ??
              1000000;
          final thumbUrl = item['thumbnail'] as String?;
          final crew = CrewIdentity.forUserId(author);
          final artistId = 'yt_a_${author.hashCode.abs()}';
          final albumId = 'yt_al_${videoId.hashCode.abs()}';

          resolvedArtists.add(
            Artist(
              id: artistId,
              name: author,
              genre: query,
              listeners: views,
              crew: crew,
              bio: 'YouTube channel · $author',
            ),
          );
          resolvedAlbums.add(
            Album(
              id: albumId,
              title: author,
              artistId: artistId,
              year: 2026,
              type: ReleaseType.single,
              crewColors: [crew, CrewIdentity.orchid, CrewIdentity.sky],
              shapeIndex: i % 5,
            ),
          );
          resolvedSongs.add(
            Song(
              id: 'yt_$videoId',
              title: title,
              artistId: artistId,
              albumId: albumId,
              durationSeconds: lengthSeconds > 0 ? lengthSeconds : 210,
              plays: views,
              quality: AudioQualityTier.high,
              bpm: 98 + (i * 9) % 40,
              youtubeVideoId: videoId,
              thumbnailUrl: thumbUrl?.isNotEmpty ?? false
                  ? thumbUrl
                  : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
              license: _sourceLabel,
            ),
          );
        }

        if (resolvedSongs.isNotEmpty) {
          registerDynamicTracks(
            songs: resolvedSongs,
            artists: resolvedArtists,
            albums: resolvedAlbums,
          );
          return resolvedSongs;
        }
      } on Object {
        continue;
      }
    }
    return const <Song>[];
  }

  static int _parseIso8601Duration(String iso) {
    final match = RegExp(r'PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?')
        .firstMatch(iso);
    if (match == null) return 210;
    final h = int.tryParse(match.group(1) ?? '') ?? 0;
    final m = int.tryParse(match.group(2) ?? '') ?? 0;
    final s = int.tryParse(match.group(3) ?? '') ?? 0;
    final total = h * 3600 + m * 60 + s;
    return total > 0 ? total : 210;
  }

  static String _unescapeHtml(String input) => input
      .replaceAll('&amp;', '&')
      .replaceAll('&#39;', "'")
      .replaceAll('&quot;', '"')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');

  static final List<GenreCategory> _genres = [
    GenreCategory(
      name: 'Bollywood',
      color: CrewIdentity.marigold.color,
      shapeIndex: 8,
    ),
    GenreCategory(
      name: 'Hindi Hits',
      color: CrewIdentity.rose.color,
      shapeIndex: 0,
    ),
    GenreCategory(
      name: 'Tamil',
      color: CrewIdentity.persimmon.color,
      shapeIndex: 4,
    ),
    GenreCategory(name: 'Telugu', color: CrewIdentity.sky.color, shapeIndex: 2),
    GenreCategory(
      name: 'Punjabi',
      color: CrewIdentity.moss.color,
      shapeIndex: 1,
    ),
    GenreCategory(name: 'Pop', color: CrewIdentity.orchid.color, shapeIndex: 3),
    GenreCategory(
      name: 'Hip-hop',
      color: CrewIdentity.moss.color,
      shapeIndex: 5,
    ),
    GenreCategory(name: 'R&B', color: CrewIdentity.sky.color, shapeIndex: 6),
    GenreCategory(name: 'K-Pop', color: CrewIdentity.rose.color, shapeIndex: 7),
    GenreCategory(
      name: 'Lo-Fi Chill',
      color: CrewIdentity.lagoon.color,
      shapeIndex: 9,
    ),
    GenreCategory(
      name: 'Electronic',
      color: CrewIdentity.orchid.color,
      shapeIndex: 10,
    ),
    GenreCategory(
      name: 'Latin',
      color: CrewIdentity.persimmon.color,
      shapeIndex: 11,
    ),
    GenreCategory(
      name: 'Indie',
      color: CrewIdentity.clay.color,
      shapeIndex: 12,
    ),
    GenreCategory(
      name: 'Ambient',
      color: CrewIdentity.lagoon.color,
      shapeIndex: 13,
    ),
    const GenreCategory(name: 'Jazz', color: Color(0xFF2340F0), shapeIndex: 14),
    GenreCategory(
      name: 'T-Series',
      color: CrewIdentity.persimmon.color,
      shapeIndex: 15,
    ),
    GenreCategory(
      name: 'Zee Music',
      color: CrewIdentity.sky.color,
      shapeIndex: 16,
    ),
    GenreCategory(
      name: 'Sony Music India',
      color: CrewIdentity.orchid.color,
      shapeIndex: 17,
    ),
  ];
}
