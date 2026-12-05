import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Track metadata extracted from YouTube Music & YouTube InnerTube endpoints
/// (ported and expanded from `Code-Stride/VibeTube`).
@immutable
class VibeTubeTrack {
  /// Creates a [VibeTubeTrack].
  const new({
    required this.id,
    required this.title,
    required this.channelName,
    required this.thumbnailUrl,
    this.albumName = '',
    this.channelId = '',
    this.durationSeconds = 210,
    this.viewCount = 0,
    this.isLive = false,
  });

  /// 11-character YouTube video id.
  final String id;

  /// Clean track title.
  final String title;

  /// Performing artist(s) or channel name.
  final String channelName;

  /// Album / single release name when available from YouTube Music.
  final String albumName;

  /// High-resolution square or 16:9 cover artwork URL.
  final String thumbnailUrl;

  /// Channel or artist browse identifier (`UC...`).
  final String channelId;

  /// Parsed track length in seconds.
  final int durationSeconds;

  /// Parsed view / play count.
  final int viewCount;

  /// Whether this stream is currently live.
  final bool isLive;
}

/// Resolved direct playable audio/media URL + client User-Agent header.
@immutable
class VibeTubeAudioStream {
  /// Creates a [VibeTubeAudioStream].
  const new({
    required this.url,
    required this.userAgent,
    required this.mimeType,
    required this.duration,
  });

  /// Direct unciphered googlevideo / HLS stream URL.
  final String url;

  /// Client User-Agent header matching the InnerTube minting client.
  final String userAgent;

  /// Stream MIME type (`audio/mp4`, `audio/webm`, `video/mp4`, or `hls`).
  final String mimeType;

  /// Resolved stream duration.
  final Duration duration;
}

class _CachedAudioStream {
  const new({required this.stream, required this.cachedAt});

  final VibeTubeAudioStream stream;
  final DateTime cachedAt;
}

/// Direct YouTube Music (`WEB_REMIX`) & YouTube InnerTube HTTP client ported from
/// `Code-Stride/VibeTube`, powering API-key-free global & Indian music discovery
/// and direct audio stream extraction.
class VibeTubeInnerTubeService {
  /// Creates a [VibeTubeInnerTubeService].
  new({http.Client? client}) : _http = client ?? http.Client();

  /// Shared singleton instance used by catalog & playback layers.
  static final VibeTubeInnerTubeService instance = VibeTubeInnerTubeService();

  static const String _ytBaseUrl = 'https://www.youtube.com/youtubei/v1';
  static const String _ytmBaseUrl = 'https://music.youtube.com/youtubei/v1';
  // Optional build-time key override; InnerTube search/next/browse/player
  // endpoints operate cleanly without a committed API key.
  static const String _innerTubeKey = String.fromEnvironment(
    'INNERTUBE_API_KEY',
  );

  static const String _filterVideos = 'EgIQAQ==';
  static const String _ytmFilterSongs = 'EgWKAQIIAWoMEAMQBBAJEAoQBRAV';
  static const Duration _streamCacheTtl = Duration(hours: 3);

  static const Map<String, dynamic> _ytmClient = {
    'hl': 'en',
    'gl': 'IN',
    'clientName': 'WEB_REMIX',
    'clientVersion': '1.20250714.01.00',
    'userAgent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
  };

  static const Map<String, dynamic> _webClient = {
    'hl': 'en',
    'gl': 'IN',
    'clientName': 'WEB',
    'clientVersion': '2.20250713.00.00',
    'userAgent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
  };

  static const List<Map<String, dynamic>> _playerClients = [
    {
      'clientName': 'ANDROID_VR',
      'clientVersion': '1.62.27',
      'deviceMake': 'Oculus',
      'deviceModel': 'Quest 3',
      'androidSdkVersion': 32,
      'osName': 'Android',
      'osVersion': '12L',
      'hl': 'en',
      'gl': 'IN',
      '_ua': 'com.google.android.apps.youtube.vr.oculus/1.62.27 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip',
      '_clientNameId': '28',
    },
    {
      'clientName': 'IOS',
      'clientVersion': '20.10.4',
      'deviceMake': 'Apple',
      'deviceModel': 'iPhone16,2',
      'osName': 'iPhone',
      'osVersion': '18.3.2.22D82',
      'hl': 'en',
      'gl': 'IN',
      '_ua': 'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
      '_clientNameId': '5',
    },
    {
      'clientName': 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
      'clientVersion': '2.0',
      'hl': 'en',
      'gl': 'IN',
      '_thirdPartyEmbedUrl': 'https://www.youtube.com/',
      '_ua': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
      '_clientNameId': '85',
    },
    {
      'clientName': 'ANDROID',
      'clientVersion': '20.10.38',
      'androidSdkVersion': 34,
      'osName': 'Android',
      'osVersion': '14',
      'hl': 'en',
      'gl': 'IN',
      '_ua': 'com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip',
      '_clientNameId': '3',
    },
  ];

  final http.Client _http;
  final Map<String, _CachedAudioStream> _streamCache =
      <String, _CachedAudioStream>{};

  /// Drops any cached stream URL for [videoId] so the next resolution fetches fresh links.
  void invalidateStreamCache(String videoId) {
    _streamCache.remove(videoId);
  }

  Map<String, String> _headers(
    String? ua, {
    String origin = 'https://www.youtube.com',
  }) => {
    'Content-Type': 'application/json',
    'User-Agent': ua ?? 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    'Accept': '*/*',
    'Accept-Language': 'en-US,en;q=0.9',
    'Origin': origin,
    'Referer': '$origin/',
  };

  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> body, {
    String baseUrl = _ytBaseUrl,
    String origin = 'https://www.youtube.com',
    String? userAgent,
    String? clientNameId,
    String? clientVersion,
  }) async {
    final keyParam = _innerTubeKey.isNotEmpty ? '&key=$_innerTubeKey' : '';
    final uri = Uri.parse('$baseUrl/$endpoint?prettyPrint=false$keyParam');
    final headers = {
      ..._headers(userAgent, origin: origin),
      'X-YouTube-Client-Name': clientNameId ?? '1',
      'X-YouTube-Client-Version':
          clientVersion ??
          (_webClient['clientVersion'] as String?) ??
          '2.20250713.00.00',
    };
    final res = await _http
        .post(uri, headers: headers, body: jsonEncode(body))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw Exception('InnerTube $endpoint HTTP ${res.statusCode}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<VibeTubeTrack>> _searchYtm(
    String query, {
    required String region,
    String? params,
  }) async {
    final client = Map<String, dynamic>.from(_ytmClient)
      ..['gl'] = region.toUpperCase();
    final body = <String, dynamic>{
      'query': query,
      'context': {'client': client},
      'params': ?params,
    };
    final res = await _post(
      'search',
      body,
      baseUrl: _ytmBaseUrl,
      origin: 'https://music.youtube.com',
      userAgent: _ytmClient['userAgent'] as String?,
      clientNameId: '67',
      clientVersion: _ytmClient['clientVersion'] as String?,
    );
    return _parseYtmTracksDeep(res)
        .where((t) => !t.isLive && t.durationSeconds >= 20)
        .toList();
  }

  Future<List<VibeTubeTrack>> _searchYoutubeWeb(
    String query, {
    required String region,
  }) async {
    final client = Map<String, dynamic>.from(_webClient)
      ..['gl'] = region.toUpperCase();
    try {
      final response = await _post('search', {
        'query': query,
        'context': {'client': client},
        'params': _filterVideos,
      }, userAgent: _webClient['userAgent'] as String?);
      final parsed = _parseTracksDeep(response)
          .where((t) => !t.isLive && t.durationSeconds >= 20)
          .toList();
      if (parsed.isNotEmpty) return parsed;
    } on Object {
      // Fall through to ANDROID InnerTube client.
    }

    try {
      final androidClient = {
        'clientName': 'ANDROID',
        'clientVersion': '20.10.38',
        'androidSdkVersion': 34,
        'hl': 'en',
        'gl': region.toUpperCase(),
      };
      final response = await _post(
        'search',
        {
          'query': query,
          'context': {'client': androidClient},
          'params': _filterVideos,
        },
        userAgent:
            'com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip',
        clientNameId: '3',
        clientVersion: '20.10.38',
      );
      return _parseTracksDeep(response)
          .where((t) => !t.isLive && t.durationSeconds >= 20)
          .toList();
    } on Object {
      return const <VibeTubeTrack>[];
    }
  }

  /// Searches YouTube Music (`WEB_REMIX` clean song catalog) with automatic
  /// fallback to general YouTube Music and YouTube (`WEB` / `ANDROID`) so any
  /// global or Indian song, album track, or remix loads cleanly.
  Future<List<VibeTubeTrack>> searchMusic(
    String query, {
    String region = 'IN',
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <VibeTubeTrack>[];

    final out = <VibeTubeTrack>[];
    final seen = <String>{};
    void addAll(List<VibeTubeTrack> list) {
      for (final t in list) {
        if (t.id.isNotEmpty && seen.add(t.id)) {
          out.add(t);
        }
      }
    }

    try {
      addAll(
        await _searchYtm(trimmed, region: region, params: _ytmFilterSongs),
      );
    } on Object {
      // Fall through cleanly.
    }

    if (out.length < 6) {
      try {
        addAll(await _searchYtm(trimmed, region: region));
      } on Object {
        // Fall through cleanly.
      }
    }

    if (out.length < 6) {
      addAll(await _searchYoutubeWeb(trimmed, region: region));
    }
    return out;
  }

  /// Loads live Spotify-style India & Global songs from YouTube Music
  /// (`FEmusic_explore` + multi-language/regional song queries).
  Future<List<VibeTubeTrack>> getDiscoverMusicFeed({
    String region = 'IN',
  }) async {
    const queries = [
      'Arijit Singh Kesariya Tum Hi Ho Hindi',
      'Anirudh Ravichander Tamil hits',
      'Telugu hit songs',
      'Diljit Dosanjh Karan Aujla Punjabi',
      'The Weeknd Dua Lipa global pop hits',
      'Sabrina Carpenter Bruno Mars global hits',
      'Kendrick Lamar Drake hip hop hits',
      'Chill lo-fi indie night songs',
    ];

    final exploreFuture = () async {
      try {
        final client = Map<String, dynamic>.from(_ytmClient)
          ..['gl'] = region.toUpperCase();
        final res = await _post(
          'browse',
          {
            'browseId': 'FEmusic_explore',
            'context': {'client': client},
          },
          baseUrl: _ytmBaseUrl,
          origin: 'https://music.youtube.com',
          userAgent: _ytmClient['userAgent'] as String?,
          clientNameId: '67',
          clientVersion: _ytmClient['clientVersion'] as String?,
        );
        return _parseYtmTracksDeep(res).where((t) => !t.isLive).toList();
      } on Object {
        return const <VibeTubeTrack>[];
      }
    }();

    final searchFutures = queries.map((q) async {
      try {
        return await _searchYtm(q, region: region, params: _ytmFilterSongs);
      } on Object {
        return const <VibeTubeTrack>[];
      }
    });

    final allLists = await Future.wait([exploreFuture, ...searchFutures]);
    final lists = <List<VibeTubeTrack>>[
      for (final l in allLists)
        if (l.isNotEmpty) l,
    ];
    if (lists.isEmpty) {
      return await _searchYoutubeWeb(
        'Bollywood top official songs',
        region: region,
      );
    }

    final seen = <String>{};
    final out = <VibeTubeTrack>[];
    var idx = 0;
    var progressed = true;
    while (progressed && out.length < 64) {
      progressed = false;
      for (final list in lists) {
        if (idx < list.length) {
          final track = list[idx];
          if (track.id.isNotEmpty && seen.add(track.id)) {
            out.add(track);
            progressed = true;
          }
        }
      }
      idx++;
    }
    return out;
  }

  /// Fetches related music tracks for [videoId] from InnerTube `/next`.
  Future<List<VibeTubeTrack>> getRelatedMusic(String videoId) async {
    if (videoId.isEmpty) return const <VibeTubeTrack>[];
    try {
      final response = await _post(
        'next',
        {
          'videoId': videoId,
          'context': {'client': _ytmClient},
        },
        baseUrl: _ytmBaseUrl,
        origin: 'https://music.youtube.com',
        userAgent: _ytmClient['userAgent'] as String?,
        clientNameId: '67',
        clientVersion: _ytmClient['clientVersion'] as String?,
      );
      final ytmTracks = _parseYtmTracksDeep(response)
          .where((t) => t.id != videoId && !t.isLive)
          .toList();
      if (ytmTracks.isNotEmpty) return ytmTracks;
    } on Object {
      // Fall back to standard YouTube /next.
    }

    try {
      final response = await _post('next', {
        'videoId': videoId,
        'context': {'client': _webClient},
      }, userAgent: _webClient['userAgent'] as String?);
      return _parseTracksDeep(response)
          .where((t) => t.id != videoId && !t.isLive)
          .toList();
    } on Object {
      return const <VibeTubeTrack>[];
    }
  }

  /// Resolves an unciphered playable audio-only (or muxed/HLS fallback) stream
  /// using VibeTube's parallel `IOS`, `ANDROID`, `MEDIACONNECT` client ladder.
  Future<VibeTubeAudioStream?> resolveAudioStream(
    String videoId, {
    String region = 'IN',
  }) async {
    if (videoId.isEmpty) return null;
    final cached = _streamCache[videoId];
    if (cached != null &&
        DateTime.now().difference(cached.cachedAt) < _streamCacheTtl) {
      return cached.stream;
    }

    final candidates = <_ParsedFormat>[];
    String? fallbackHls;
    var fallbackUa = _playerClients.first['_ua'] as String;
    var resolvedDuration = Duration.zero;

    await Future.wait(
      _playerClients.map((raw) async {
        final cfg = Map<String, dynamic>.from(raw)
          ..['gl'] = region.toUpperCase();
        final ua = cfg.remove('_ua') as String?;
        final clientId = cfg.remove('_clientNameId') as String?;
        final thirdPartyEmbed = cfg.remove('_thirdPartyEmbedUrl') as String?;
        final version = cfg['clientVersion'] as String?;

        try {
          final contextMap = <String, dynamic>{
            'client': cfg,
            if (thirdPartyEmbed != null)
              'thirdParty': {'embedUrl': thirdPartyEmbed},
          };
          final res = await _post(
            'player',
            {
              'videoId': videoId,
              'context': contextMap,
              'playbackContext': {
                'contentPlaybackContext': {
                  'html5Preference': 'HTML5_PREF_WANTS',
                },
              },
              'contentCheckOk': true,
              'racyCheckOk': true,
            },
            userAgent: ua,
            clientNameId: clientId,
            clientVersion: version,
          );
          final playability = res['playabilityStatus'] as Map<String, dynamic>?;
          if (playability?['status']?.toString() != 'OK') return;

          final vd = res['videoDetails'] as Map<String, dynamic>? ?? const {};
          final lengthSec =
              int.tryParse(vd['lengthSeconds']?.toString() ?? '0') ?? 0;
          if (lengthSec > 0 && resolvedDuration == Duration.zero) {
            resolvedDuration = Duration(seconds: lengthSec);
          }

          final sd = res['streamingData'] as Map<String, dynamic>? ?? const {};
          final hls = sd['hlsManifestUrl']?.toString();
          if (hls != null && hls.isNotEmpty && fallbackHls == null) {
            fallbackHls = hls;
            if (ua != null) fallbackUa = ua;
          }

          final rawFormats = <dynamic>[
            ...(sd['adaptiveFormats'] as List<dynamic>? ?? const []),
            ...(sd['formats'] as List<dynamic>? ?? const []),
          ];
          for (final item in rawFormats) {
            if (item is! Map) continue;
            final url = item['url']?.toString() ?? '';
            if (url.isEmpty) continue;
            final mime = (item['mimeType']?.toString() ?? '').toLowerCase();
            final bitrate = (item['bitrate'] as num?)?.toInt() ?? 0;
            final isAudioOnly = mime.startsWith('audio/');
            final isMp4Audio = isAudioOnly && mime.contains('mp4a');
            final hasAudio =
                isAudioOnly ||
                mime.contains('mp4a') ||
                item['audioQuality'] != null;
            if (!hasAudio) continue;

            candidates.add(
              _ParsedFormat(
                url: url,
                userAgent: ua ?? fallbackUa,
                mimeType: mime,
                bitrate: bitrate,
                isAudioOnly: isAudioOnly,
                isMp4Audio: isMp4Audio,
              ),
            );
          }
        } on Object {
          // Ignore single-client error while sibling clients respond.
        }
      }),
    );

    candidates.sort((a, b) {
      // Prefer audio-only mp4a (AAC) -> any audio-only -> muxed video+audio -> highest bitrate.
      final tierA = a.isMp4Audio ? 3 : (a.isAudioOnly ? 2 : 1);
      final tierB = b.isMp4Audio ? 3 : (b.isAudioOnly ? 2 : 1);
      if (tierA != tierB) return tierB.compareTo(tierA);
      return b.bitrate.compareTo(a.bitrate);
    });

    VibeTubeAudioStream? resolved;
    if (candidates.isNotEmpty) {
      final best = candidates.first;
      resolved = VibeTubeAudioStream(
        url: best.url,
        userAgent: best.userAgent,
        mimeType: best.mimeType,
        duration: resolvedDuration,
      );
    } else if (fallbackHls != null) {
      resolved = VibeTubeAudioStream(
        url: fallbackHls!,
        userAgent: fallbackUa,
        mimeType: 'application/x-mpegURL',
        duration: resolvedDuration,
      );
    }

    if (resolved != null) {
      _streamCache[videoId] = _CachedAudioStream(
        stream: resolved,
        cachedAt: DateTime.now(),
      );
    }
    return resolved;
  }

  List<VibeTubeTrack> _parseYtmTracksDeep(Map<String, dynamic> response) {
    final out = <VibeTubeTrack>[];
    void walk(dynamic node) {
      if (node is Map) {
        final item = node['musicResponsiveListItemRenderer'];
        if (item is Map) {
          final parsed = _extractYtmListItem(Map<String, dynamic>.from(item));
          if (parsed != null) out.add(parsed);
        }
        final twoRow = node['musicTwoRowItemRenderer'];
        if (twoRow is Map) {
          final parsed = _extractYtmTwoRow(Map<String, dynamic>.from(twoRow));
          if (parsed != null) out.add(parsed);
        }
        node.values.forEach(walk);
      } else if (node is List) {
        node.forEach(walk);
      }
    }

    walk(response);
    final seen = <String>{};
    return out.where((t) => t.id.isNotEmpty && seen.add(t.id)).toList();
  }

  VibeTubeTrack? _extractYtmListItem(Map<String, dynamic> r) {
    final overlayContent =
        ((r['overlay'] as Map?)?['musicItemThumbnailOverlayRenderer']
                as Map?)?['content']
            as Map?;
    final playButton = overlayContent?['musicPlayButtonRenderer'] as Map?;
    final overlayNav = playButton?['playNavigationEndpoint'] as Map?;
    final id =
        (r['playlistItemData'] as Map?)?['videoId']?.toString() ??
        (overlayNav?['watchEndpoint'] as Map?)?['videoId']?.toString() ??
        '';
    if (id.length != 11) return null;

    final flexCols = r['flexColumns'] as List<dynamic>? ?? const [];
    if (flexCols.isEmpty) return null;

    String colText(int idx) {
      if (idx >= flexCols.length) return '';
      final col = flexCols[idx] as Map?;
      final renderer =
          col?['musicResponsiveListItemFlexColumnRenderer'] as Map?;
      return _text(renderer?['text']).trim();
    }

    final title = colText(0);
    if (title.isEmpty) return null;

    final metaRaw = colText(1);
    final segments = metaRaw
        .split('•')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (segments.isNotEmpty &&
        const {
          'song',
          'video',
          'single',
          'ep',
        }.contains(segments.first.toLowerCase())) {
      segments.removeAt(0);
    }

    var durationSec = 210;
    if (segments.isNotEmpty) {
      final parsedLast = _parseDurationText(segments.last);
      if (parsedLast > Duration.zero) {
        durationSec = parsedLast.inSeconds;
        segments.removeLast();
      }
    }
    if (durationSec == 210) {
      final fixedCols = r['fixedColumns'] as List<dynamic>? ?? const [];
      if (fixedCols.isNotEmpty) {
        final fixedRenderer =
            (fixedCols.first
                    as Map?)?['musicResponsiveListItemFixedColumnRenderer']
                as Map?;
        final fixedText = _text(fixedRenderer?['text']).trim();
        final fixedDur = _parseDurationText(fixedText);
        if (fixedDur > Duration.zero) {
          durationSec = fixedDur.inSeconds;
        }
      }
    }

    final filteredSegments = segments
        .where(
          (s) =>
              !s.toLowerCase().contains('views') &&
              !s.toLowerCase().contains('plays'),
        )
        .toList();
    final artistName = filteredSegments.isNotEmpty
        ? filteredSegments.first
        : 'YouTube Music';
    final albumName = filteredSegments.length >= 2 ? filteredSegments[1] : '';

    var channelId = '';
    if (flexCols.length > 1) {
      final colRenderer =
          (flexCols[1] as Map?)?['musicResponsiveListItemFlexColumnRenderer']
              as Map?;
      final textMap = colRenderer?['text'] as Map?;
      final runs = textMap?['runs'] as List<dynamic>? ?? const [];
      for (final run in runs) {
        if (run is! Map) continue;
        final browseId =
            ((run['navigationEndpoint'] as Map?)?['browseEndpoint']
                    as Map?)?['browseId']
                ?.toString();
        if (browseId != null && browseId.startsWith('UC')) {
          channelId = browseId;
          break;
        }
      }
    }

    final thumbs =
        (((r['thumbnail'] as Map?)?['musicThumbnailRenderer']
                    as Map?)?['thumbnail']
                as Map?)?['thumbnails']
            as List<dynamic>? ??
        const [];
    final rawThumb = thumbs.isNotEmpty
        ? ((thumbs.last as Map?)?['url']?.toString() ?? '')
        : '';
    final thumb = _upgradeArtworkUrl(rawThumb, id);

    return VibeTubeTrack(
      id: id,
      title: title,
      channelName: artistName,
      albumName: albumName,
      channelId: channelId,
      thumbnailUrl: thumb,
      durationSeconds: durationSec,
    );
  }

  VibeTubeTrack? _extractYtmTwoRow(Map<String, dynamic> r) {
    final nav = r['navigationEndpoint'] as Map?;
    final id = (nav?['watchEndpoint'] as Map?)?['videoId']?.toString() ?? '';
    if (id.length != 11) return null;

    final title = _text(r['title']).trim();
    if (title.isEmpty) return null;

    final subParts = _text(r['subtitle'])
        .split('•')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (subParts.isNotEmpty &&
        const {'song', 'video'}.contains(subParts.first.toLowerCase())) {
      subParts.removeAt(0);
    }
    final artistName = subParts.isNotEmpty ? subParts.first : 'YouTube Music';

    final thumbs =
        (((r['thumbnailRenderer'] as Map?)?['musicThumbnailRenderer']
                    as Map?)?['thumbnail']
                as Map?)?['thumbnails']
            as List<dynamic>? ??
        const [];
    final rawThumb = thumbs.isNotEmpty
        ? ((thumbs.last as Map?)?['url']?.toString() ?? '')
        : '';
    final thumb = _upgradeArtworkUrl(rawThumb, id);

    return VibeTubeTrack(
      id: id,
      title: title,
      channelName: artistName,
      thumbnailUrl: thumb,
    );
  }

  static String _upgradeArtworkUrl(String raw, String videoId) {
    var thumb = raw;
    if (thumb.startsWith('//')) thumb = 'https:$thumb';
    if (thumb.isEmpty) return 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
    return thumb.replaceAll(RegExp(r'=w\d+-h\d+'), '=w544-h544');
  }

  List<VibeTubeTrack> _parseTracksDeep(Map<String, dynamic> response) {
    final out = <VibeTubeTrack>[];
    void walk(dynamic node) {
      if (node is Map) {
        for (final key in const [
          'videoRenderer',
          'compactVideoRenderer',
          'gridVideoRenderer',
          'playlistVideoRenderer',
        ]) {
          final renderer = node[key];
          if (renderer is Map) {
            final t = _extractVideo(Map<String, dynamic>.from(renderer));
            if (t != null) out.add(t);
          }
        }
        final lockup = node['lockupViewModel'];
        if (lockup is Map) {
          final t = _extractLockup(Map<String, dynamic>.from(lockup));
          if (t != null) out.add(t);
        }
        node.values.forEach(walk);
      } else if (node is List) {
        node.forEach(walk);
      }
    }

    walk(response);
    final seen = <String>{};
    return out.where((t) => t.id.isNotEmpty && seen.add(t.id)).toList();
  }

  VibeTubeTrack? _extractVideo(Map<String, dynamic> r) {
    final id = r['videoId']?.toString() ?? '';
    if (id.length != 11) return null;

    final thumbs =
        (r['thumbnail'] as Map?)?['thumbnails'] as List<dynamic>? ?? const [];
    final rawThumb = thumbs.isNotEmpty
        ? ((thumbs.last as Map?)?['url']?.toString() ?? '')
        : '';
    final thumb = _upgradeArtworkUrl(rawThumb, id);

    var channelName = _text(r['ownerText']);
    if (channelName.isEmpty) channelName = _text(r['shortBylineText']);
    if (channelName.isEmpty) channelName = _text(r['longBylineText']);
    if (channelName.isEmpty) channelName = 'YouTube Music';

    var channelId = '';
    for (final key in const ['ownerText', 'shortBylineText']) {
      final runs = (r[key] as Map?)?['runs'] as List<dynamic>?;
      final nav = (runs?.firstOrNull as Map?)?['navigationEndpoint'] as Map?;
      final browseId = (nav?['browseEndpoint'] as Map?)?['browseId']
          ?.toString();
      if (browseId != null && browseId.isNotEmpty) {
        channelId = browseId;
        break;
      }
    }

    final viewsText = _text(r['viewCountText']).isNotEmpty
        ? _text(r['viewCountText'])
        : _text(r['shortViewCountText']);
    final lengthText = _text(r['lengthText']);
    final dur = _parseDurationText(lengthText);

    var isLive = false;
    for (final b in (r['badges'] as List<dynamic>? ?? const [])) {
      if (b is Map) {
        final mbr = b['metadataBadgeRenderer'] as Map?;
        final label =
            '${_text(mbr?['label'])} ${mbr?['style']?.toString() ?? ''}'
                .toUpperCase();
        if (label.contains('LIVE')) isLive = true;
      }
    }
    if (r['thumbnailOverlays'] is List) {
      for (final o in r['thumbnailOverlays'] as List<dynamic>) {
        if (o.toString().toUpperCase().contains('LIVE')) isLive = true;
      }
    }

    final title = _text(r['title']);
    if (title.isEmpty) return null;

    return VibeTubeTrack(
      id: id,
      title: title,
      channelName: channelName,
      channelId: channelId,
      thumbnailUrl: thumb,
      durationSeconds: dur.inSeconds > 0 ? dur.inSeconds : 210,
      viewCount: _parseCount(viewsText),
      isLive: isLive,
    );
  }

  VibeTubeTrack? _extractLockup(Map<String, dynamic> r) {
    var id = r['contentId']?.toString() ?? '';
    if (id.length != 11) id = _findVideoIdDeep(r) ?? '';
    if (id.length != 11) return null;

    var title = '';
    void scan(dynamic n) {
      if (n is Map) {
        if (n['text'] is Map) {
          final tx = _text(n['text']);
          if (title.isEmpty && tx.length > 3) title = tx;
        }
        n.values.forEach(scan);
      } else if (n is List) {
        n.forEach(scan);
      }
    }

    scan(r['metadata']);
    if (title.isEmpty) return null;

    return VibeTubeTrack(
      id: id,
      title: title,
      channelName: 'YouTube Music',
      thumbnailUrl: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
    );
  }

  String? _findVideoIdDeep(dynamic node, {int depth = 0}) {
    if (depth > 6) return null;
    if (node is Map) {
      final vid = node['videoId']?.toString();
      if (vid != null && vid.length == 11) return vid;
      final nav = node['navigationEndpoint'];
      if (nav is Map) {
        final watchId = (nav['watchEndpoint'] as Map?)?['videoId']?.toString();
        if (watchId != null && watchId.length == 11) return watchId;
      }
      for (final v in node.values) {
        final found = _findVideoIdDeep(v, depth: depth + 1);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final item in node) {
        final found = _findVideoIdDeep(item, depth: depth + 1);
        if (found != null) return found;
      }
    }
    return null;
  }

  String _text(dynamic o) {
    if (o == null) return '';
    if (o is String) return o;
    if (o is Map) {
      if (o['simpleText'] != null) return o['simpleText'].toString();
      if (o['runs'] is List) {
        return (o['runs'] as List<dynamic>)
            .map((r) => (r is Map ? r['text'] : null) ?? '')
            .join();
      }
    }
    return '';
  }

  static Duration _parseDurationText(String text) {
    if (text.isEmpty) return Duration.zero;
    final parts = text
        .split(':')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^\d]'), '')) ?? -1)
        .toList();
    if (parts.any((p) => p < 0)) return Duration.zero;
    if (parts.length == 3) {
      return Duration(hours: parts[0], minutes: parts[1], seconds: parts[2]);
    }
    if (parts.length == 2) {
      return Duration(minutes: parts[0], seconds: parts[1]);
    }
    if (parts.length == 1) return Duration(seconds: parts[0]);
    return Duration.zero;
  }

  static int _parseCount(String text) {
    if (text.isEmpty) return 0;
    final trimmed = text.trim();
    final lower = trimmed.toLowerCase();
    final token = RegExp(r'[\d][\d.,\u00A0\u202F ]*[\d]|[\d]')
        .firstMatch(trimmed);
    if (token == null) {
      return int.tryParse(trimmed.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;
    }
    final suffixMatch = RegExp(r'^\s*([KMBTkmbt])\b')
        .firstMatch(trimmed.substring(token.end));
    final n = _parseLocalisedNumber(token.group(0)!);

    const wordMultipliers = <String, double>{
      'crore': 1e7,
      'lakh': 1e5,
      'lac': 1e5,
      'thousand': 1e3,
      'million': 1e6,
      'billion': 1e9,
    };
    for (final entry in wordMultipliers.entries) {
      if (lower.contains(entry.key)) return (n * entry.value).round();
    }

    return switch ((suffixMatch?.group(1) ?? '').toUpperCase()) {
      'K' => (n * 1e3).round(),
      'M' => (n * 1e6).round(),
      'B' => (n * 1e9).round(),
      'T' => (n * 1e12).round(),
      _ => n.round(),
    };
  }

  static double _parseLocalisedNumber(String raw) {
    var t = raw.replaceAll(RegExp(r'[\s\u00A0\u202F]'), '');
    if (t.isEmpty) return 0;
    final hasDot = t.contains('.');
    final hasComma = t.contains(',');
    if (hasDot && hasComma) {
      final decimal = t.lastIndexOf('.') > t.lastIndexOf(',') ? '.' : ',';
      final grouping = decimal == '.' ? ',' : '.';
      t = t.replaceAll(grouping, '').replaceAll(decimal, '.');
      return double.tryParse(t) ?? 0;
    }
    if (hasDot || hasComma) {
      final sep = hasDot ? '.' : ',';
      final parts = t.split(sep);
      final isGrouped =
          parts.length > 1 &&
          parts.first.isNotEmpty &&
          parts.first.length <= 3 &&
          parts.skip(1).every((p) => p.length == 3);
      if (isGrouped) return double.tryParse(parts.join()) ?? 0;
      return double.tryParse(t.replaceAll(sep, '.')) ?? 0;
    }
    return double.tryParse(t) ?? 0;
  }

  /// Releases HTTP sockets.
  void dispose() => _http.close();
}

class _ParsedFormat {
  const new({
    required this.url,
    required this.userAgent,
    required this.mimeType,
    required this.bitrate,
    required this.isAudioOnly,
    required this.isMp4Audio,
  });

  final String url;
  final String userAgent;
  final String mimeType;
  final int bitrate;
  final bool isAudioOnly;
  final bool isMp4Audio;
}
