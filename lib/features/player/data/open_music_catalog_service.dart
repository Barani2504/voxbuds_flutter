import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:voxbuds/core/config/vox_env.dart';

/// Track metadata fetched from open music APIs (Audius & Jamendo) with
/// direct stream URLs and square cover artwork.
@immutable
class OpenMusicTrack {
  /// Creates an [OpenMusicTrack].
  const new({
    required this.id,
    required this.source,
    required this.title,
    required this.artistName,
    required this.streamUrl,
    required this.artworkUrl,
    this.albumTitle = '',
    this.genre = 'Music',
    this.durationSeconds = 210,
    this.plays = 0,
  });

  /// Provider-namespaced identifier (`aud_<id>` or `jam_<id>`).
  final String id;

  /// Provider attribution label (`Audius` or `Jamendo`).
  final String source;

  /// Track title.
  final String title;

  /// Artist or creator display name.
  final String artistName;

  /// Album title when available.
  final String albumTitle;

  /// Music genre tag.
  final String genre;

  /// Direct playable audio stream URL (MP3/HLS redirect).
  final String streamUrl;

  /// High-resolution cover artwork URL.
  final String artworkUrl;

  /// Track duration in seconds.
  final int durationSeconds;

  /// Total play / listen count.
  final int plays;
}

/// Client for **Audius** (keyless, CORS-friendly global independent music +
/// cover art + direct MP3 streams), **Jamendo** (Creative Commons catalog via
/// `--dart-define=JAMENDO_CLIENT_ID`), and **iTunes Search** high-resolution
/// album artwork enrichment (`600x600bb`).
class OpenMusicCatalogService {
  /// Creates an [OpenMusicCatalogService].
  new({http.Client? client, String? jamendoClientId})
    : _http = client ?? http.Client(),
      _explicitJamendoClientId = jamendoClientId;

  /// Shared singleton used across catalog & Now Playing artwork lookup.
  static final OpenMusicCatalogService instance = OpenMusicCatalogService();

  static const String _audiusBase = 'https://api.audius.co/v1';
  static const String _audiusAppName = 'VoxBuds';
  static const String _jamendoBase = 'https://api.jamendo.com/v3.0';

  final http.Client _http;
  final String? _explicitJamendoClientId;
  String get _jamendoClientId =>
      _explicitJamendoClientId ?? VoxEnv.jamendoClientId;
  final Map<String, String> _artworkCache = <String, String>{};

  /// Fetches trending tracks from Audius (`api.audius.co/v1/tracks/trending`).
  Future<List<OpenMusicTrack>> fetchAudiusTrending({int limit = 20}) async {
    try {
      final uri = Uri.parse(
        '$_audiusBase/tracks/trending?limit=$limit&app_name=$_audiusAppName',
      );
      final res = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const <OpenMusicTrack>[];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      return _parseAudiusList(decoded['data'] as List<dynamic>? ?? const []);
    } on Object {
      return const <OpenMusicTrack>[];
    }
  }

  /// Searches Audius tracks by [query] (`api.audius.co/v1/tracks/search`).
  Future<List<OpenMusicTrack>> searchAudius(
    String query, {
    int limit = 16,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <OpenMusicTrack>[];
    try {
      final uri = Uri.https('api.audius.co', '/v1/tracks/search', {
        'query': trimmed,
        'limit': '$limit',
        'app_name': _audiusAppName,
      });
      final res = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const <OpenMusicTrack>[];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      return _parseAudiusList(decoded['data'] as List<dynamic>? ?? const []);
    } on Object {
      return const <OpenMusicTrack>[];
    }
  }

  /// Fetches popular Jamendo Creative Commons tracks when `JAMENDO_CLIENT_ID`
  /// is configured via `--dart-define`.
  Future<List<OpenMusicTrack>> fetchJamendoTrending({int limit = 20}) async {
    if (_jamendoClientId.isEmpty) return const <OpenMusicTrack>[];
    try {
      final uri = Uri.parse('$_jamendoBase/tracks/').replace(
        queryParameters: {
          'client_id': _jamendoClientId,
          'format': 'json',
          'limit': '$limit',
          'order': 'popularity_week',
          'imagesize': '600',
          'audioformat': 'mp32',
        },
      );
      final res = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const <OpenMusicTrack>[];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      return _parseJamendoList(decoded['results'] as List<dynamic>? ?? const []);
    } on Object {
      return const <OpenMusicTrack>[];
    }
  }

  /// Searches Jamendo tracks by [query] when `JAMENDO_CLIENT_ID` is configured.
  Future<List<OpenMusicTrack>> searchJamendo(
    String query, {
    int limit = 16,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || _jamendoClientId.isEmpty) {
      return const <OpenMusicTrack>[];
    }
    try {
      final uri = Uri.parse('$_jamendoBase/tracks/').replace(
        queryParameters: {
          'client_id': _jamendoClientId,
          'format': 'json',
          'limit': '$limit',
          'search': trimmed,
          'imagesize': '600',
          'audioformat': 'mp32',
        },
      );
      final res = await _http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const <OpenMusicTrack>[];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      return _parseJamendoList(decoded['results'] as List<dynamic>? ?? const []);
    } on Object {
      return const <OpenMusicTrack>[];
    }
  }

  /// Resolves a high-resolution `600x600` music-related cover artwork URL via
  /// iTunes Search (keyless, CORS-friendly) for display in Now Playing & Orb.
  Future<String?> resolveRelatedArtwork({
    required String title,
    required String artist,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return null;
    final key = '${cleanTitle.toLowerCase()}|${artist.trim().toLowerCase()}';
    final cached = _artworkCache[key];
    if (cached != null) return cached.isEmpty ? null : cached;

    try {
      final term = '$cleanTitle ${artist.trim()}'.trim();
      final uri = Uri.https('itunes.apple.com', '/search', {
        'term': term,
        'media': 'music',
        'entity': 'song',
        'limit': '1',
      });
      final res = await _http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final results = decoded['results'] as List<dynamic>? ?? const [];
      if (results.isEmpty || results.first is! Map) {
        _artworkCache[key] = '';
        return null;
      }
      final first = results.first as Map;
      final rawArt =
          (first['artworkUrl100'] ?? first['artworkUrl60'])?.toString() ?? '';
      if (rawArt.isEmpty) {
        _artworkCache[key] = '';
        return null;
      }
      final highRes = rawArt.replaceAll(RegExp(r'\d+x\d+bb'), '600x600bb');
      _artworkCache[key] = highRes;
      return highRes;
    } on Object {
      return null;
    }
  }

  List<OpenMusicTrack> _parseAudiusList(List<dynamic> items) {
    final out = <OpenMusicTrack>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final id = raw['id']?.toString() ?? '';
      final title = raw['title']?.toString().trim() ?? '';
      if (id.isEmpty || title.isEmpty) continue;
      if (raw['is_streamable'] == false) continue;

      final user = raw['user'] as Map? ?? const {};
      final artistName = user['name']?.toString().trim() ?? 'Audius Artist';
      final artMap = raw['artwork'] as Map? ?? const {};
      final profileArtMap = user['profile_picture'] as Map? ?? const {};
      final artworkUrl =
          (artMap['1000x1000'] ??
                  artMap['480x480'] ??
                  artMap['150x150'] ??
                  profileArtMap['480x480'] ??
                  profileArtMap['150x150'])
              ?.toString() ??
          '';
      final duration = (raw['duration'] as num?)?.toInt() ?? 180;
      final plays = (raw['play_count'] as num?)?.toInt() ?? 0;
      final genre = raw['genre']?.toString().trim() ?? 'Audius';

      out.add(
        OpenMusicTrack(
          id: 'aud_$id',
          source: 'Audius',
          title: title,
          artistName: artistName.isEmpty ? 'Audius Artist' : artistName,
          albumTitle: genre.isEmpty ? 'Audius Single' : genre,
          genre: genre.isEmpty ? 'Audius' : genre,
          streamUrl: '$_audiusBase/tracks/$id/stream?app_name=$_audiusAppName',
          artworkUrl: artworkUrl,
          durationSeconds: duration > 0 ? duration : 180,
          plays: plays,
        ),
      );
    }
    return out;
  }

  List<OpenMusicTrack> _parseJamendoList(List<dynamic> items) {
    final out = <OpenMusicTrack>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final id = raw['id']?.toString() ?? '';
      final title = raw['name']?.toString().trim() ?? '';
      final audio = raw['audio']?.toString().trim() ?? '';
      if (id.isEmpty || title.isEmpty || audio.isEmpty) continue;

      final artistName = raw['artist_name']?.toString().trim() ?? 'Jamendo Artist';
      final albumTitle = raw['album_name']?.toString().trim() ?? '';
      final art =
          (raw['album_image'] ?? raw['image'])?.toString().trim() ?? '';
      final duration =
          int.tryParse(raw['duration']?.toString() ?? '') ??
          (raw['duration'] as num?)?.toInt() ??
          180;

      out.add(
        OpenMusicTrack(
          id: 'jam_$id',
          source: 'Jamendo',
          title: title,
          artistName: artistName.isEmpty ? 'Jamendo Artist' : artistName,
          albumTitle: albumTitle,
          genre: 'Jamendo',
          streamUrl: audio,
          artworkUrl: art,
          durationSeconds: duration > 0 ? duration : 180,
        ),
      );
    }
    return out;
  }

  /// Releases underlying HTTP resources.
  void dispose() => _http.close();
}
