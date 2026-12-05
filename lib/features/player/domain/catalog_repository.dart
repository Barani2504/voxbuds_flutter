import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';

/// Read/search contract for music catalog, playlists, lyrics, and circle Echoes.
abstract interface class CatalogRepository {
  /// All tracks in the catalog.
  List<Song> get songs;

  /// All artists in the catalog.
  List<Artist> get artists;

  /// All albums in the catalog.
  List<Album> get albums;

  /// All curated and collaborative playlists.
  List<Playlist> get playlists;

  /// Browse genres.
  List<GenreCategory> get genres;

  /// Podcast shows.
  List<PodcastShow> get podcasts;

  /// Friends shown in Search and Listening With rows.
  List<CatalogFriend> get friends;

  /// Timed lyric lines for tracks.
  List<LyricLine> lyricsForSong(String songId);

  /// Lyric section classification for a line index.
  LyricSection lyricSectionForIndex(int lineIndex);

  /// Initial Echo markers for [songId] scoped to [circleId] (or all user circles when `null`).
  List<EchoMarker> echoesForSong(String songId, {String? circleId});

  /// Lookup helpers (safe neutral fallback when id is not yet in dynamic cache).
  Song songById(String id);

  /// Returns `null` when [id] is not present in dynamic catalog cache.
  Song? findSongById(String id);

  /// Looks up an artist by id.
  Artist artistById(String id);

  /// Returns `null` when [id] is not present in dynamic catalog cache.
  Artist? findArtistById(String id);

  /// Looks up an album by id.
  Album albumById(String id);

  /// Returns `null` when [id] is not present in dynamic catalog cache.
  Album? findAlbumById(String id);

  /// Looks up a playlist by id.
  Playlist playlistById(String id);

  /// Looks up a friend summary by id.
  CatalogFriend friendById(String id);

  /// Recent Search suggestions recorded from user searches.
  List<String> get recentSearches;

  /// Records a search query in session recent searches.
  void recordRecentSearch(String query);

  /// Trending Search queries.
  List<String> get trendingSearches;

  /// Searches YouTube via VibeTube InnerTube / Data API v3 / global catalog
  /// for [query], registering resolved [Song], [Artist], and [Album] models.
  Future<List<Song>> searchYouTube(String query);

  /// Fetches live trending & curated global/Indian music from VibeTube InnerTube.
  Future<List<Song>> fetchGlobalMusicCatalog({String region = 'IN'});

  /// Fetches YouTube-related music recommendations for [videoId].
  Future<List<Song>> fetchRelatedSongs(String videoId);

  /// Registers dynamically discovered YouTube metadata into ID lookup caches.
  void registerDynamicTracks({
    required List<Song> songs,
    required List<Artist> artists,
    required List<Album> albums,
  });
}
