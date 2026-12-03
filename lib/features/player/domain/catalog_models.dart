import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';

/// Audio streaming / download quality tier.
enum AudioQualityTier {
  /// 96 kbps data-saving stream.
  normal('Normal', '96 kbps, saves data'),

  /// 320 kbps high-bitrate stream.
  high('High', '320 kbps'),

  /// Lossless up to 24-bit / 192 kHz FLAC.
  lossless('Lossless', 'Up to 24-bit / 192 kHz FLAC');

  new(this.label, this.description);

  /// User-facing sentence-case label.
  final String label;

  /// Technical bitrate description.
  final String description;
}

/// Queue shuffle mode.
enum ShuffleMode {
  /// Plays in queue order.
  off,

  /// Randomized queue order.
  on,

  /// Random order that avoids back-to-back tracks from the same artist.
  smart,
}

/// Queue repeat mode.
enum VoxRepeatMode {
  /// Stop after the queue completes unless autoplay is enabled.
  off,

  /// Loop the active context queue.
  all,

  /// Loop the current track.
  one,
}

/// Recording release category.
enum ReleaseType {
  /// Full studio album.
  album('Album'),

  /// Single release.
  single('Single'),

  /// Extended play.
  ep('EP');

  new(this.label);

  /// User-facing label.
  final String label;
}

/// Playlist visibility setting.
enum PlaylistPrivacy {
  /// Visible only to the owner.
  privateOnly('Private'),

  /// Visible to accepted friends.
  friendsOnly('Friends only'),

  /// Shared via invite link.
  inviteOnly('Invite-only'),

  /// Discoverable by listeners.
  public('Public');

  new(this.label);

  /// User-facing label.
  final String label;
}

/// Artist profile in the catalog.
@immutable
class Artist {
  /// Creates an [Artist].
  const new({
    required this.id,
    required this.name,
    required this.genre,
    required this.listeners,
    required this.crew,
    required this.bio,
  });

  /// Stable artist identifier.
  final String id;

  /// Display name.
  final String name;

  /// Primary musical genre.
  final String genre;

  /// Monthly listener count.
  final int listeners;

  /// Deterministic flat crew identity for avatar & artwork framing.
  final CrewIdentity crew;

  /// Editorial artist bio.
  final String bio;
}

/// Album or single collection metadata.
@immutable
class Album {
  /// Creates an [Album].
  const new({
    required this.id,
    required this.title,
    required this.artistId,
    required this.year,
    required this.type,
    required this.crewColors,
    required this.shapeIndex,
  });

  /// Stable album identifier.
  final String id;

  /// Release title.
  final String title;

  /// Performing [Artist.id].
  final String artistId;

  /// Release year.
  final int year;

  /// Album, Single, or EP.
  final ReleaseType type;

  /// Crew colors driving geometric `SonicFingerprintArt`.
  final List<CrewIdentity> crewColors;

  /// Geometric variant index.
  final int shapeIndex;
}

/// Playable music track.
@immutable
class Song {
  /// Creates a [Song].
  const new({
    required this.id,
    required this.title,
    required this.artistId,
    required this.albumId,
    required this.durationSeconds,
    required this.plays,
    required this.quality,
    required this.bpm,
    this.youtubeVideoId = '',
    this.streamUrl = '',
    this.thumbnailUrl,
    this.audioAssetPath = '',
    this.license = 'YouTube Stream',
    this.explicit = false,
  });

  /// Stable track identifier.
  final String id;

  /// Track title.
  final String title;

  /// Performing [Artist.id].
  final String artistId;

  /// Parent [Album.id].
  final String albumId;

  /// Track length in whole seconds.
  final int durationSeconds;

  /// Play count.
  final int plays;

  /// Maximum available stream quality.
  final AudioQualityTier quality;

  /// Tempo in beats per minute for `BeatClock` & kinetic lyrics.
  final int bpm;

  /// YouTube 11-character video identifier streamed via InnerTube / IFrame.
  final String youtubeVideoId;

  /// Direct audio stream URL (e.g. Audius or Jamendo MP3 stream).
  final String streamUrl;

  /// Optional explicit thumbnail URL (falls back to YouTube `hqdefault`).
  final String? thumbnailUrl;

  /// Legacy/optional fallback asset path.
  final String audioAssetPath;

  /// Stream source attribution label.
  final String license;

  /// Whether track carries explicit lyrics metadata.
  final bool explicit;

  /// Best available artwork URL for cover tiles and lock-screen MediaSession.
  String get effectiveThumbnailUrl {
    final explicitUrl = thumbnailUrl;
    if (explicitUrl != null && explicitUrl.isNotEmpty) return explicitUrl;
    if (youtubeVideoId.isNotEmpty) {
      return 'https://i.ytimg.com/vi/$youtubeVideoId/hqdefault.jpg';
    }
    return '';
  }
}

/// Curated or collaborative playlist.
@immutable
class Playlist {
  /// Creates a [Playlist].
  const new({
    required this.id,
    required this.title,
    required this.description,
    required this.crewColors,
    required this.shapeIndex,
    required this.songIds,
    required this.ownerId,
    required this.collaboratorIds,
    required this.privacy,
    required this.updatedLabel,
    this.pinned = false,
    this.folder,
    this.downloaded = false,
  });

  /// Stable playlist identifier.
  final String id;

  /// Playlist title.
  final String title;

  /// Editorial description.
  final String description;

  /// Crew colors driving geometric cover art.
  final List<CrewIdentity> crewColors;

  /// Geometric cover variant index.
  final int shapeIndex;

  /// Ordered list of [Song.id] entries.
  final List<String> songIds;

  /// Owner user id (`'me'` or friend id).
  final String ownerId;

  /// Collaborator user ids.
  final List<String> collaboratorIds;

  /// Visibility setting.
  final PlaylistPrivacy privacy;

  /// Relative update timestamp label (`2d`, `5h`).
  final String updatedLabel;

  /// Whether pinned to the top of Library.
  final bool pinned;

  /// Optional Library folder name (`Moods`).
  final String? folder;

  /// Whether available offline.
  final bool downloaded;

  /// Returns a copy with updated fields.
  Playlist copyWith({List<String>? songIds, bool? downloaded}) {
    return Playlist(
      id: id,
      title: title,
      description: description,
      crewColors: crewColors,
      shapeIndex: shapeIndex,
      songIds: songIds ?? this.songIds,
      ownerId: ownerId,
      collaboratorIds: collaboratorIds,
      privacy: privacy,
      updatedLabel: updatedLabel,
      pinned: pinned,
      folder: folder,
      downloaded: downloaded ?? this.downloaded,
    );
  }
}

/// Genre tile shown on the Search browse surface.
@immutable
class GenreCategory {
  /// Creates a [GenreCategory].
  const new({
    required this.name,
    required this.color,
    required this.shapeIndex,
  });

  /// Genre display label.
  final String name;

  /// Flat Listening Room surface color (passes WCAG contrast with white label).
  final Color color;

  /// Corner badge geometric variant.
  final int shapeIndex;
}

/// Podcast show summary for Search and Library tabs.
@immutable
class PodcastShow {
  /// Creates a [PodcastShow].
  const new({
    required this.id,
    required this.title,
    required this.host,
    required this.category,
    required this.crew,
  });

  /// Show identifier.
  final String id;

  /// Show title.
  final String title;

  /// Host name.
  final String host;

  /// Category label.
  final String category;

  /// Accent crew color for cover art.
  final CrewIdentity crew;
}

/// Minimal friend summary exposed for listening-with & Search `People` filter.
@immutable
class CatalogFriend {
  /// Creates a [CatalogFriend].
  const new({
    required this.id,
    required this.name,
    required this.username,
    required this.crew,
    required this.online,
    required this.matchPercent,
    this.listeningSongId,
  });

  /// Friend identifier.
  final String id;

  /// Full name.
  final String name;

  /// Handle without leading `@`.
  final String username;

  /// Assigned deterministic [CrewIdentity].
  final CrewIdentity crew;

  /// Online status.
  final bool online;

  /// Taste compatibility score (`0..100`).
  final int matchPercent;

  /// Currently playing [Song.id] if active.
  final String? listeningSongId;
}

/// Timed lyric line used by the kinetic Lyrics view.
@immutable
class LyricLine {
  /// Creates a [LyricLine].
  const new({required this.seconds, required this.text});

  /// Timestamp in seconds within the 78s synced loop.
  final int seconds;

  /// Lyric text line.
  final String text;
}

/// Named musical section metadata driving kinetic variable-font weight/width.
@immutable
class LyricSection {
  /// Creates a [LyricSection].
  const new({required this.name, required this.energy});

  /// Section title (`Intro`, `Verse`, `Chorus`, `Bridge`).
  final String name;

  /// Normalized energy (`0.0..1.0`) mapping to `wght` and `wdth`.
  final double energy;
}

/// Formats seconds as `m:ss`.
String formatTrackSeconds(num seconds) {
  final safe = seconds.isNaN || seconds < 0 ? 0 : seconds.floor();
  final mins = safe ~/ 60;
  final secs = safe % 60;
  return '$mins:${secs.toString().padLeft(2, '0')}';
}

/// Formats compact listener counts (`18.4M`, `420K`).
String formatCompactCount(int value) {
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1)}M';
  }
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(1)}K';
  }
  return '$value';
}

/// Smart shuffle: randomizes [list] while avoiding consecutive tracks by the same artist.
List<Song> smartShuffleSongs(List<Song> list) {
  final pool = [...list]..shuffle();
  final out = <Song>[];
  while (pool.isNotEmpty) {
    final lastArtist = out.isEmpty ? null : out.last.artistId;
    final idx = pool.indexWhere(
      (song) => lastArtist == null || song.artistId != lastArtist,
    );
    out.add(pool.removeAt(idx == -1 ? 0 : idx));
  }
  return out;
}
