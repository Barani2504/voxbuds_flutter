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
  static List<Song>? _discoverCache;
  static Future<List<Song>>? _discoverInFlight;

  @override
  List<Artist> get artists => [..._artists, ..._dynamicArtists.values];

  @override
  List<Album> get albums => [..._albums, ..._dynamicAlbums.values];

  @override
  List<Song> get songs => [..._songs, ..._dynamicSongs.values];

  @override
  List<Playlist> get playlists => _playlists;

  @override
  List<GenreCategory> get genres => _genres;

  @override
  List<PodcastShow> get podcasts => _podcasts;

  @override
  List<CatalogFriend> get friends => _friends;

  @override
  List<String> get recentSearches => const [
    'Kairo Blue',
    'T-Series hits',
    'Zee Music',
    'Sony Music India',
    'Maya Chen',
  ];

  @override
  List<String> get trendingSearches => const [
    'Arijit Singh',
    'Corazón Neón',
    'T-Series romantic',
    'Sony Music India chill',
    'Afterglow City',
    'lofi study beats',
  ];

  @override
  Song songById(String id) =>
      _dynamicSongs[id] ??
      _songs.firstWhere((s) => s.id == id, orElse: () => _songs.first);

  @override
  Artist artistById(String id) =>
      _dynamicArtists[id] ??
      _artists.firstWhere((a) => a.id == id, orElse: () => _artists.first);

  @override
  Album albumById(String id) =>
      _dynamicAlbums[id] ??
      _albums.firstWhere((a) => a.id == id, orElse: () => _albums.first);

  @override
  Playlist playlistById(String id) =>
      _playlists.firstWhere((p) => p.id == id, orElse: () => _playlists.first);

  @override
  CatalogFriend friendById(String id) =>
      _friends.firstWhere((f) => f.id == id, orElse: () => _friends.first);

  @override
  List<LyricLine> lyricsForSong(String songId) => _syncedLyrics;

  @override
  LyricSection lyricSectionForIndex(int lineIndex) {
    if (lineIndex <= 0) return const LyricSection(name: 'Intro', energy: 0.2);
    if (lineIndex < 5) return const LyricSection(name: 'Verse', energy: 0.45);
    if (lineIndex < 9) return const LyricSection(name: 'Chorus', energy: 0.85);
    if (lineIndex < 13) return const LyricSection(name: 'Bridge', energy: 0.95);
    return const LyricSection(name: 'Outro', energy: 0.65);
  }

  @override
  List<EchoMarker> echoesForSong(String songId, {String? circleId}) {
    return _seededEchoes.where((e) {
      final matchesSong = e.songId == songId;
      final matchesCircle = circleId == null || e.circleId == circleId;
      return matchesSong && matchesCircle;
    }).toList();
  }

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
            .then((tracks) => _registerOpenMusicTracks(tracks, genreHint: trimmed))
            .catchError((_) => const <Song>[]),
        open
            .searchJamendo(trimmed)
            .then((tracks) => _registerOpenMusicTracks(tracks, genreHint: trimmed))
            .catchError((_) => const <Song>[]),
        open
            .searchItunesTracks(trimmed)
            .then((tracks) => _registerOpenMusicTracks(tracks, genreHint: trimmed))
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
      return _songs;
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
                (tracks) => _registerOpenMusicTracks(
                  tracks,
                  genreHint: 'Jamendo',
                ),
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
        // Return static seeded tracks cleanly if offline.
      } finally {
        _discoverInFlight = null;
      }
      return _songs;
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
      final artistId = '${t.source.toLowerCase()}_a_${t.artistName.hashCode.abs()}';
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
          type: t.albumTitle.isNotEmpty ? ReleaseType.album : ReleaseType.single,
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
        final list = (decoded is Map ? decoded['items'] as List<dynamic>? : decoded as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .take(10)
            .toList() ?? const [];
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
              ((item['views'] ?? item['viewCount']) as num?)?.toInt() ?? 1000000;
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
    final match = RegExp(r'PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?').firstMatch(iso);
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

  static final List<Artist> _artists = [
    const Artist(
      id: 'a1',
      name: 'Nova Lux',
      genre: 'Synth-pop',
      listeners: 18420331,
      crew: CrewIdentity.orchid,
      bio: 'London-born synth-pop artist writing love letters to the night bus.',
    ),
    const Artist(
      id: 'a2',
      name: 'Kairo Blue',
      genre: 'R&B',
      listeners: 12905118,
      crew: CrewIdentity.sky,
      bio: 'Velvet-voiced R&B from Atlanta. Records everything in one take.',
    ),
    const Artist(
      id: 'a3',
      name: 'The Velvet Static',
      genre: 'Indie rock',
      listeners: 6220740,
      crew: CrewIdentity.persimmon,
      bio: 'Four friends, one van, and far too many fuzz pedals.',
    ),
    const Artist(
      id: 'a4',
      name: 'Mira Sol',
      genre: 'Latin pop',
      listeners: 21337902,
      crew: CrewIdentity.rose,
      bio: 'Sunset anthems from Medellín, sung in two languages at once.',
    ),
    const Artist(
      id: 'a5',
      name: 'Juno Reyes',
      genre: 'Hip-hop',
      listeners: 15018664,
      crew: CrewIdentity.moss,
      bio: 'Bronx storyteller. Every verse a short film.',
    ),
    const Artist(
      id: 'a6',
      name: 'Aster & Vale',
      genre: 'Electronic',
      listeners: 4802215,
      crew: CrewIdentity.lagoon,
      bio: 'Berlin duo building cathedral-sized drops from modular synths.',
    ),
    const Artist(
      id: 'a7',
      name: 'Lumen Drift',
      genre: 'Ambient',
      listeners: 2140509,
      crew: CrewIdentity.sky,
      bio: 'Slow music for fast lives.',
    ),
    const Artist(
      id: 'a8',
      name: 'Sable Kid',
      genre: 'Lo-fi',
      listeners: 3904118,
      crew: CrewIdentity.clay,
      bio: 'Bedroom beats with tape hiss and rain on the window.',
    ),
    const Artist(
      id: 'a9',
      name: 'Ivy Harlow',
      genre: 'Singer-songwriter',
      listeners: 7660234,
      crew: CrewIdentity.moss,
      bio: 'Folk songs about small towns and big feelings.',
    ),
    const Artist(
      id: 'a10',
      name: 'Neon Saints',
      genre: 'Dance',
      listeners: 9871002,
      crew: CrewIdentity.rose,
      bio: 'Late-night dance floor fillers from Ibiza.',
    ),
    const Artist(
      id: 'a11',
      name: 'Orbit Theory',
      genre: 'Alternative',
      listeners: 5118450,
      crew: CrewIdentity.orchid,
      bio: 'Alt-rock with orbital mechanics and big choruses.',
    ),
    const Artist(
      id: 'a12',
      name: 'Rhea Monroe',
      genre: 'Jazz soul',
      listeners: 3320871,
      crew: CrewIdentity.marigold,
      bio: 'Smoky-room soul with a brass section that never sleeps.',
    ),
    const Artist(
      id: 'a13',
      name: 'T-Series · Arijit Singh',
      genre: 'Bollywood',
      listeners: 48200000,
      crew: CrewIdentity.persimmon,
      bio: 'Official Bollywood & Indian classical-pop releases on T-Series.',
    ),
    const Artist(
      id: 'a14',
      name: 'Sony Music India',
      genre: 'Indian Pop',
      listeners: 34500000,
      crew: CrewIdentity.marigold,
      bio: 'Chart-topping Hindi, Tamil, and Pan-Indian anthems.',
    ),
    const Artist(
      id: 'a15',
      name: 'Zee Music Company',
      genre: 'Bollywood',
      listeners: 39100000,
      crew: CrewIdentity.sky,
      bio: 'Official soundtracks and indie Hindi singles from Zee Music.',
    ),
  ];

  static final List<Album> _albums = [
    const Album(
      id: 'al1',
      title: 'Afterglow City',
      artistId: 'a1',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.orchid, CrewIdentity.rose, CrewIdentity.sky],
      shapeIndex: 0,
    ),
    const Album(
      id: 'al2',
      title: 'Blue Hours',
      artistId: 'a2',
      year: 2024,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.sky, CrewIdentity.lagoon, CrewIdentity.orchid],
      shapeIndex: 1,
    ),
    const Album(
      id: 'al3',
      title: 'Static Bloom',
      artistId: 'a3',
      year: 2024,
      type: ReleaseType.album,
      crewColors: [
        CrewIdentity.persimmon,
        CrewIdentity.marigold,
        CrewIdentity.rose,
      ],
      shapeIndex: 2,
    ),
    const Album(
      id: 'al4',
      title: 'Sol de Noche',
      artistId: 'a4',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [
        CrewIdentity.rose,
        CrewIdentity.marigold,
        CrewIdentity.persimmon,
      ],
      shapeIndex: 3,
    ),
    const Album(
      id: 'al5',
      title: 'Concrete Psalms',
      artistId: 'a5',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.moss, CrewIdentity.orchid, CrewIdentity.lagoon],
      shapeIndex: 1,
    ),
    const Album(
      id: 'al6',
      title: 'Modular Hearts',
      artistId: 'a6',
      year: 2024,
      type: ReleaseType.ep,
      crewColors: [CrewIdentity.lagoon, CrewIdentity.orchid, CrewIdentity.sky],
      shapeIndex: 4,
    ),
    const Album(
      id: 'al7',
      title: 'Weightless',
      artistId: 'a7',
      year: 2023,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.sky, CrewIdentity.lagoon, CrewIdentity.clay],
      shapeIndex: 0,
    ),
    const Album(
      id: 'al8',
      title: 'Tape Weather',
      artistId: 'a8',
      year: 2024,
      type: ReleaseType.ep,
      crewColors: [CrewIdentity.clay, CrewIdentity.marigold, CrewIdentity.moss],
      shapeIndex: 2,
    ),
    const Album(
      id: 'al9',
      title: 'Porchlight',
      artistId: 'a9',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.moss, CrewIdentity.clay, CrewIdentity.lagoon],
      shapeIndex: 3,
    ),
    const Album(
      id: 'al10',
      title: 'Strobe Saints',
      artistId: 'a10',
      year: 2025,
      type: ReleaseType.single,
      crewColors: [CrewIdentity.rose, CrewIdentity.lagoon, CrewIdentity.orchid],
      shapeIndex: 4,
    ),
    const Album(
      id: 'al11',
      title: 'Escape Velocity',
      artistId: 'a11',
      year: 2024,
      type: ReleaseType.album,
      crewColors: [
        CrewIdentity.orchid,
        CrewIdentity.sky,
        CrewIdentity.persimmon,
      ],
      shapeIndex: 0,
    ),
    const Album(
      id: 'al12',
      title: 'Smoke & Honey',
      artistId: 'a12',
      year: 2023,
      type: ReleaseType.album,
      crewColors: [
        CrewIdentity.marigold,
        CrewIdentity.clay,
        CrewIdentity.persimmon,
      ],
      shapeIndex: 1,
    ),
    const Album(
      id: 'al13',
      title: 'Aashiqui & T-Series Essentials',
      artistId: 'a13',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [
        CrewIdentity.persimmon,
        CrewIdentity.rose,
        CrewIdentity.marigold,
      ],
      shapeIndex: 2,
    ),
    const Album(
      id: 'al14',
      title: 'Brahmāstra & Sony India',
      artistId: 'a14',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [
        CrewIdentity.marigold,
        CrewIdentity.orchid,
        CrewIdentity.sky,
      ],
      shapeIndex: 3,
    ),
    const Album(
      id: 'al15',
      title: 'Zee Music Unplugged',
      artistId: 'a15',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [
        CrewIdentity.sky,
        CrewIdentity.rose,
        CrewIdentity.lagoon,
      ],
      shapeIndex: 4,
    ),
  ];

  static final List<Song> _songs = [
    const Song(
      id: 's1',
      title: 'Midnight Frequencies',
      artistId: 'a1',
      albumId: 'al1',
      durationSeconds: 222,
      plays: 284110202,
      quality: AudioQualityTier.lossless,
      bpm: 118,
      youtubeVideoId: '4NRXx6U8ABQ',
      license: _sourceLabel,
    ),
    const Song(
      id: 's2',
      title: 'Glass Hearts',
      artistId: 'a1',
      albumId: 'al1',
      durationSeconds: 198,
      plays: 190442018,
      quality: AudioQualityTier.lossless,
      bpm: 124,
      youtubeVideoId: 'JGwWNGJdvx8',
      license: _sourceLabel,
    ),
    const Song(
      id: 's3',
      title: 'Night Bus Romance',
      artistId: 'a1',
      albumId: 'al1',
      durationSeconds: 241,
      plays: 98230551,
      quality: AudioQualityTier.high,
      bpm: 112,
      youtubeVideoId: 'TUVcZfQe-Kw',
      license: _sourceLabel,
    ),
    const Song(
      id: 's4',
      title: 'Velvet Undertow',
      artistId: 'a2',
      albumId: 'al2',
      durationSeconds: 235,
      plays: 160021884,
      quality: AudioQualityTier.lossless,
      bpm: 92,
      youtubeVideoId: 'kJQP7kiw5Fk',
      license: _sourceLabel,
    ),
    const Song(
      id: 's5',
      title: 'Slow Burn Avenue',
      artistId: 'a2',
      albumId: 'al2',
      durationSeconds: 252,
      plays: 88440310,
      quality: AudioQualityTier.high,
      bpm: 86,
      youtubeVideoId: 'OPf0YbXqDm0',
      license: _sourceLabel,
    ),
    const Song(
      id: 's6',
      title: 'Indigo Calls',
      artistId: 'a2',
      albumId: 'al2',
      durationSeconds: 207,
      plays: 64221090,
      quality: AudioQualityTier.high,
      bpm: 96,
      youtubeVideoId: '09R8_2nJtjg',
      license: _sourceLabel,
    ),
    const Song(
      id: 's7',
      title: 'Fuzz Cathedral',
      artistId: 'a3',
      albumId: 'al3',
      durationSeconds: 229,
      plays: 41880002,
      quality: AudioQualityTier.high,
      bpm: 132,
      youtubeVideoId: 'fRh_vgS2dFE',
      license: _sourceLabel,
    ),
    const Song(
      id: 's8',
      title: 'Paper Planets',
      artistId: 'a3',
      albumId: 'al3',
      durationSeconds: 191,
      plays: 37119540,
      quality: AudioQualityTier.normal,
      bpm: 140,
      youtubeVideoId: '2Vv-BfVoq4g',
      license: _sourceLabel,
    ),
    const Song(
      id: 's9',
      title: 'Bloom & Static',
      artistId: 'a3',
      albumId: 'al3',
      durationSeconds: 268,
      plays: 22004871,
      quality: AudioQualityTier.high,
      bpm: 126,
      youtubeVideoId: 'RgKAFK5djSk',
      license: _sourceLabel,
    ),
    const Song(
      id: 's10',
      title: 'Sol de Noche',
      artistId: 'a4',
      albumId: 'al4',
      durationSeconds: 202,
      plays: 402771310,
      quality: AudioQualityTier.lossless,
      bpm: 100,
      youtubeVideoId: 'pRpeEdMmmQ0',
      license: _sourceLabel,
    ),
    const Song(
      id: 's11',
      title: 'Corazón Neón',
      artistId: 'a4',
      albumId: 'al4',
      durationSeconds: 178,
      plays: 211090448,
      quality: AudioQualityTier.lossless,
      bpm: 104,
      youtubeVideoId: '60ItHLz5WEA',
      license: _sourceLabel,
    ),
    const Song(
      id: 's12',
      title: 'Malecón',
      artistId: 'a4',
      albumId: 'al4',
      durationSeconds: 215,
      plays: 120552901,
      quality: AudioQualityTier.high,
      bpm: 98,
      youtubeVideoId: 'SlPhMPnQ58k',
      license: _sourceLabel,
    ),
    const Song(
      id: 's13',
      title: 'Concrete Psalms',
      artistId: 'a5',
      albumId: 'al5',
      durationSeconds: 221,
      plays: 133004119,
      quality: AudioQualityTier.high,
      bpm: 90,
      explicit: true,
      youtubeVideoId: 'fHI8X4OXluQ',
      license: _sourceLabel,
    ),
    const Song(
      id: 's14',
      title: 'Block Lights',
      artistId: 'a5',
      albumId: 'al5',
      durationSeconds: 169,
      plays: 98552330,
      quality: AudioQualityTier.high,
      bpm: 94,
      explicit: true,
      youtubeVideoId: 'UceaB4D0jpo',
      license: _sourceLabel,
    ),
    const Song(
      id: 's15',
      title: 'Mother Tongue',
      artistId: 'a5',
      albumId: 'al5',
      durationSeconds: 245,
      plays: 70221816,
      quality: AudioQualityTier.lossless,
      bpm: 82,
      youtubeVideoId: 'papuvlVeZg8',
      license: _sourceLabel,
    ),
    const Song(
      id: 's16',
      title: 'Modular Hearts',
      artistId: 'a6',
      albumId: 'al6',
      durationSeconds: 312,
      plays: 33440982,
      quality: AudioQualityTier.lossless,
      bpm: 126,
      youtubeVideoId: 'ebXbLfLACGM',
      license: _sourceLabel,
    ),
    const Song(
      id: 's17',
      title: 'Patch Cable Love',
      artistId: 'a6',
      albumId: 'al6',
      durationSeconds: 284,
      plays: 21908412,
      quality: AudioQualityTier.lossless,
      bpm: 122,
      youtubeVideoId: 'IcrbM1l_BoI',
      license: _sourceLabel,
    ),
    const Song(
      id: 's18',
      title: 'Weightless',
      artistId: 'a7',
      albumId: 'al7',
      durationSeconds: 380,
      plays: 18220551,
      quality: AudioQualityTier.lossless,
      bpm: 64,
      youtubeVideoId: 'UfcAVejslrU',
      license: _sourceLabel,
    ),
    const Song(
      id: 's19',
      title: 'Satellite Lullaby',
      artistId: 'a7',
      albumId: 'al7',
      durationSeconds: 341,
      plays: 12004318,
      quality: AudioQualityTier.lossless,
      bpm: 60,
      youtubeVideoId: '5qap5aO4i9A',
      license: _sourceLabel,
    ),
    const Song(
      id: 's20',
      title: 'Tape Weather',
      artistId: 'a8',
      albumId: 'al8',
      durationSeconds: 151,
      plays: 56330119,
      quality: AudioQualityTier.normal,
      bpm: 78,
      youtubeVideoId: 'jfKfPfyJRdk',
      license: _sourceLabel,
    ),
    const Song(
      id: 's21',
      title: 'Rain on 4th St',
      artistId: 'a8',
      albumId: 'al8',
      durationSeconds: 132,
      plays: 48118027,
      quality: AudioQualityTier.normal,
      bpm: 74,
      youtubeVideoId: 'rUxyKA_-grg',
      license: _sourceLabel,
    ),
    const Song(
      id: 's22',
      title: 'Study Hall Ghosts',
      artistId: 'a8',
      albumId: 'al8',
      durationSeconds: 166,
      plays: 39004552,
      quality: AudioQualityTier.normal,
      bpm: 80,
      youtubeVideoId: 'lTRiuFIWV54',
      license: _sourceLabel,
    ),
    const Song(
      id: 's23',
      title: 'Porchlight',
      artistId: 'a9',
      albumId: 'al9',
      durationSeconds: 238,
      plays: 77210448,
      quality: AudioQualityTier.high,
      bpm: 88,
      youtubeVideoId: 'rtOvBOyX00o',
      license: _sourceLabel,
    ),
    const Song(
      id: 's24',
      title: 'Gravel Roads',
      artistId: 'a9',
      albumId: 'al9',
      durationSeconds: 204,
      plays: 52441220,
      quality: AudioQualityTier.high,
      bpm: 92,
      youtubeVideoId: '8xg3vE8Ie_E',
      license: _sourceLabel,
    ),
    const Song(
      id: 's25',
      title: 'Strobe Saints',
      artistId: 'a10',
      albumId: 'al10',
      durationSeconds: 194,
      plays: 144009337,
      quality: AudioQualityTier.lossless,
      bpm: 128,
      youtubeVideoId: 'kOkQ4T5WO9E',
      license: _sourceLabel,
    ),
    const Song(
      id: 's26',
      title: 'Afterparty Gospel',
      artistId: 'a10',
      albumId: 'al10',
      durationSeconds: 219,
      plays: 90771408,
      quality: AudioQualityTier.high,
      bpm: 126,
      youtubeVideoId: 'YqeW9_5kURI',
      license: _sourceLabel,
    ),
    const Song(
      id: 's27',
      title: 'Escape Velocity',
      artistId: 'a11',
      albumId: 'al11',
      durationSeconds: 247,
      plays: 61552090,
      quality: AudioQualityTier.high,
      bpm: 136,
      youtubeVideoId: '7wtfhZwyrcc',
      license: _sourceLabel,
    ),
    const Song(
      id: 's28',
      title: 'Low Earth Orbit',
      artistId: 'a11',
      albumId: 'al11',
      durationSeconds: 231,
      plays: 44310662,
      quality: AudioQualityTier.high,
      bpm: 120,
      youtubeVideoId: 'ktvTqknDobU',
      license: _sourceLabel,
    ),
    const Song(
      id: 's29',
      title: 'Smoke & Honey',
      artistId: 'a12',
      albumId: 'al12',
      durationSeconds: 273,
      plays: 29880415,
      quality: AudioQualityTier.lossless,
      bpm: 72,
      youtubeVideoId: 'fLexgOxsZu0',
      license: _sourceLabel,
    ),
    const Song(
      id: 's30',
      title: 'Brass in the Rain',
      artistId: 'a12',
      albumId: 'al12',
      durationSeconds: 226,
      plays: 18221640,
      quality: AudioQualityTier.lossless,
      bpm: 76,
      youtubeVideoId: 'uelHwf8o7_U',
      license: _sourceLabel,
    ),
    const Song(
      id: 's31',
      title: 'Tum Hi Ho (T-Series Official)',
      artistId: 'a13',
      albumId: 'al13',
      durationSeconds: 262,
      plays: 315000000,
      quality: AudioQualityTier.lossless,
      bpm: 86,
      youtubeVideoId: 'Umqb9KENgmk',
      license: 'T-Series · YouTube',
    ),
    const Song(
      id: 's32',
      title: 'Kesariya (Sony Music India)',
      artistId: 'a14',
      albumId: 'al14',
      durationSeconds: 268,
      plays: 410000000,
      quality: AudioQualityTier.lossless,
      bpm: 96,
      youtubeVideoId: 'BddP6PYo2gs',
      license: 'Sony Music India · YouTube',
    ),
    const Song(
      id: 's33',
      title: 'Apna Bana Le (Zee Music)',
      artistId: 'a15',
      albumId: 'al15',
      durationSeconds: 261,
      plays: 280000000,
      quality: AudioQualityTier.lossless,
      bpm: 94,
      youtubeVideoId: 'ElZfdU54Cp8',
      license: 'Zee Music Company · YouTube',
    ),
    const Song(
      id: 's34',
      title: 'Chaleya (T-Series)',
      artistId: 'a13',
      albumId: 'al13',
      durationSeconds: 200,
      plays: 245000000,
      quality: AudioQualityTier.lossless,
      bpm: 110,
      youtubeVideoId: 'VAdLs77q9m4',
      license: 'T-Series · YouTube',
    ),
  ];

  static final List<Playlist> _playlists = [
    const Playlist(
      id: 'p1',
      title: 'Late Night Drive',
      description: 'Tail-lights and synths for the empty motorway.',
      crewColors: [CrewIdentity.orchid, CrewIdentity.rose, CrewIdentity.sky],
      shapeIndex: 0,
      songIds: [
        's1',
        's4',
        's16',
        's2',
        's11',
        's27',
        's31',
        's5',
        's25',
        's28',
        's6',
        's3',
      ],
      ownerId: 'me',
      collaboratorIds: ['f1', 'f5'],
      privacy: PlaylistPrivacy.friendsOnly,
      pinned: true,
      updatedLabel: '2d',
      downloaded: true,
    ),
    const Playlist(
      id: 'p2',
      title: 'Road Trip ’25',
      description: 'Collaborative. Everyone adds two, no skipping.',
      crewColors: [
        CrewIdentity.persimmon,
        CrewIdentity.rose,
        CrewIdentity.lagoon,
      ],
      shapeIndex: 3,
      songIds: ['s10', 's24', 's7', 's14', 's32', 's26', 's23', 's8', 's12'],
      ownerId: 'me',
      collaboratorIds: ['f1', 'f2', 'f4', 'f9'],
      privacy: PlaylistPrivacy.inviteOnly,
      pinned: true,
      updatedLabel: '5h',
    ),
    const Playlist(
      id: 'p3',
      title: 'Deep Focus',
      description: 'Ambient and lo-fi with no vocals to pull you out.',
      crewColors: [CrewIdentity.sky, CrewIdentity.lagoon, CrewIdentity.clay],
      shapeIndex: 4,
      songIds: ['s18', 's19', 's20', 's21', 's22', 's17'],
      ownerId: 'me',
      collaboratorIds: [],
      privacy: PlaylistPrivacy.public,
      updatedLabel: '1w',
      folder: 'Moods',
      downloaded: true,
    ),
    const Playlist(
      id: 'p4',
      title: 'Gym Mode',
      description: 'Heavy BPM, zero ballads.',
      crewColors: [
        CrewIdentity.moss,
        CrewIdentity.persimmon,
        CrewIdentity.orchid,
      ],
      shapeIndex: 1,
      songIds: ['s13', 's25', 's14', 's27', 's7', 's26', 's16'],
      ownerId: 'me',
      collaboratorIds: [],
      privacy: PlaylistPrivacy.public,
      updatedLabel: '3d',
      folder: 'Moods',
    ),
    const Playlist(
      id: 'p5',
      title: 'Sunday Slow',
      description: 'Coffee, porch, nowhere to be.',
      crewColors: [
        CrewIdentity.moss,
        CrewIdentity.clay,
        CrewIdentity.persimmon,
      ],
      shapeIndex: 2,
      songIds: ['s23', 's33', 's29', 's30', 's24', 's20', 's19'],
      ownerId: 'f3',
      collaboratorIds: ['me'],
      privacy: PlaylistPrivacy.friendsOnly,
      updatedLabel: '6d',
    ),
    const Playlist(
      id: 'p6',
      title: 'India Global Mix',
      description: 'T-Series, Zee Music, Sony Music India & late night hits.',
      crewColors: [CrewIdentity.rose, CrewIdentity.sky, CrewIdentity.orchid],
      shapeIndex: 4,
      songIds: ['s31', 's32', 's33', 's34', 's25', 's11', 's10'],
      ownerId: 'f5',
      collaboratorIds: ['me', 'f1'],
      privacy: PlaylistPrivacy.public,
      updatedLabel: '1d',
    ),
    const Playlist(
      id: 'p7',
      title: 'Rainy Window',
      description: 'For when the sky is doing the crying.',
      crewColors: [CrewIdentity.lagoon, CrewIdentity.sky, CrewIdentity.clay],
      shapeIndex: 0,
      songIds: ['s21', 's5', 's29', 's18', 's9', 's33'],
      ownerId: 'me',
      collaboratorIds: [],
      privacy: PlaylistPrivacy.privateOnly,
      updatedLabel: '2w',
      folder: 'Moods',
    ),
    const Playlist(
      id: 'p8',
      title: 'Throwbacks Vol. 3',
      description: 'Songs we will not stop playing.',
      crewColors: [
        CrewIdentity.persimmon,
        CrewIdentity.orchid,
        CrewIdentity.clay,
      ],
      shapeIndex: 2,
      songIds: ['s8', 's3', 's12', 's24', 's6', 's30'],
      ownerId: 'f2',
      collaboratorIds: [],
      privacy: PlaylistPrivacy.public,
      updatedLabel: '1mo',
    ),
  ];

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
    GenreCategory(
      name: 'Telugu',
      color: CrewIdentity.sky.color,
      shapeIndex: 2,
    ),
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
    GenreCategory(
      name: 'K-Pop',
      color: CrewIdentity.rose.color,
      shapeIndex: 7,
    ),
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
    GenreCategory(name: 'Indie', color: CrewIdentity.clay.color, shapeIndex: 12),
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

  static final List<PodcastShow> _podcasts = [
    const PodcastShow(
      id: 'pc1',
      title: 'Liner Notes',
      host: 'Dana Ruiz',
      category: 'Music',
      crew: CrewIdentity.persimmon,
    ),
    const PodcastShow(
      id: 'pc2',
      title: 'The Sample Room',
      host: 'Marcus Lee',
      category: 'Music history',
      crew: CrewIdentity.lagoon,
    ),
    const PodcastShow(
      id: 'pc3',
      title: 'Slow Mornings',
      host: 'Hana Ito',
      category: 'Wellness',
      crew: CrewIdentity.moss,
    ),
    const PodcastShow(
      id: 'pc4',
      title: 'Signal & Noise',
      host: 'Ben Ashford',
      category: 'Tech',
      crew: CrewIdentity.sky,
    ),
    const PodcastShow(
      id: 'pc5',
      title: 'Backstage Pass',
      host: 'Mira Sol',
      category: 'Interviews',
      crew: CrewIdentity.rose,
    ),
  ];

  static final List<CatalogFriend> _friends = [
    CatalogFriend(
      id: 'f1',
      name: 'Maya Chen',
      username: 'mayabeats',
      crew: CrewIdentity.forUserId('f1'),
      online: true,
      matchPercent: 92,
      listeningSongId: 's10',
    ),
    CatalogFriend(
      id: 'f2',
      name: 'Leo Okafor',
      username: 'leo.loops',
      crew: CrewIdentity.forUserId('f2'),
      online: true,
      matchPercent: 84,
      listeningSongId: 's13',
    ),
    CatalogFriend(
      id: 'f3',
      name: 'Priya Nair',
      username: 'priyaplays',
      crew: CrewIdentity.forUserId('f3'),
      online: true,
      matchPercent: 78,
      listeningSongId: 's18',
    ),
    CatalogFriend(
      id: 'f4',
      name: 'Sam Rivera',
      username: 'samr',
      crew: CrewIdentity.forUserId('f4'),
      online: false,
      matchPercent: 71,
    ),
    CatalogFriend(
      id: 'f5',
      name: 'Noor Haddad',
      username: 'noorwaves',
      crew: CrewIdentity.forUserId('f5'),
      online: true,
      matchPercent: 88,
      listeningSongId: 's25',
    ),
    CatalogFriend(
      id: 'f6',
      name: 'Theo Lindqvist',
      username: 'theol',
      crew: CrewIdentity.forUserId('f6'),
      online: false,
      matchPercent: 64,
    ),
    CatalogFriend(
      id: 'f7',
      name: 'Jas Patel',
      username: 'jasjams',
      crew: CrewIdentity.forUserId('f7'),
      online: true,
      matchPercent: 81,
      listeningSongId: 's4',
    ),
    CatalogFriend(
      id: 'f8',
      name: 'Ines Duarte',
      username: 'inesd',
      crew: CrewIdentity.forUserId('f8'),
      online: false,
      matchPercent: 59,
    ),
    CatalogFriend(
      id: 'f9',
      name: 'Kofi Mensah',
      username: 'kofi.fm',
      crew: CrewIdentity.forUserId('f9'),
      online: true,
      matchPercent: 76,
      listeningSongId: 's27',
    ),
    CatalogFriend(
      id: 'f10',
      name: 'Bea Laurent',
      username: 'beabop',
      crew: CrewIdentity.forUserId('f10'),
      online: false,
      matchPercent: 69,
    ),
  ];

  static const List<LyricLine> _syncedLyrics = [
    LyricLine(seconds: 0, text: '♪'),
    LyricLine(seconds: 12, text: 'City hums in a minor key'),
    LyricLine(seconds: 17, text: 'Streetlights spelling out your name'),
    LyricLine(seconds: 22, text: 'Radio static, you and me'),
    LyricLine(seconds: 27, text: 'Tuning in to the same old flame'),
    LyricLine(seconds: 33, text: 'Midnight frequencies'),
    LyricLine(seconds: 37, text: 'Carry me where you are'),
    LyricLine(seconds: 41, text: 'Every signal sings'),
    LyricLine(seconds: 45, text: 'Closer than the stars'),
    LyricLine(seconds: 50, text: 'Turn it up, turn it up'),
    LyricLine(seconds: 54, text: 'Till the speakers learn to live'),
    LyricLine(seconds: 59, text: 'We were never out of touch'),
    LyricLine(seconds: 63, text: 'Just a station on the radio'),
    LyricLine(seconds: 69, text: 'Midnight frequencies'),
    LyricLine(seconds: 73, text: 'Carry me where you are'),
  ];

  static final List<EchoMarker> _seededEchoes = [
    EchoMarker(
      id: 'e1',
      songId: 's1',
      atSeconds: 42,
      authorId: 'f1',
      authorName: 'Maya Chen',
      crew: CrewIdentity.forUserId('f1'),
      kind: EchoKind.emoji,
      circleId: 'c1',
      emoji: '🔥',
    ),
    EchoMarker(
      id: 'e2',
      songId: 's1',
      atSeconds: 130,
      authorId: 'me',
      authorName: 'Ari Vance',
      crew: CrewIdentity.forUserId('me'),
      kind: EchoKind.text,
      circleId: 'c1',
      text: 'Trust me on this bridge',
    ),
    EchoMarker(
      id: 'e3',
      songId: 's1',
      atSeconds: 168,
      authorId: 'f2',
      authorName: 'Leo Okafor',
      crew: CrewIdentity.forUserId('f2'),
      kind: EchoKind.voice,
      circleId: 'c1',
      voiceDurationSeconds: 9,
    ),
    EchoMarker(
      id: 'e4',
      songId: 's11',
      atSeconds: 74,
      authorId: 'f1',
      authorName: 'Maya Chen',
      crew: CrewIdentity.forUserId('f1'),
      kind: EchoKind.emoji,
      circleId: 'c1',
      emoji: '😭',
    ),
    EchoMarker(
      id: 'e5',
      songId: 's25',
      atSeconds: 62,
      authorId: 'f5',
      authorName: 'Noor Haddad',
      crew: CrewIdentity.forUserId('f5'),
      kind: EchoKind.text,
      circleId: 'c2',
      text: 'This drop at 1:02',
    ),
  ];
}
