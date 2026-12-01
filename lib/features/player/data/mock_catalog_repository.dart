// MOCKED: Seeded catalog, lyrics, and circle Echo fixtures behind [CatalogRepository].
// Replace with Cloud Firestore + licensed audio metadata feed in remote production mode.

import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';

/// Offline seeded catalog implementing [CatalogRepository] with CC0 stems.
class MockCatalogRepository implements CatalogRepository {
  /// Creates a [MockCatalogRepository].
  const new();

  static const String _cc0 = 'CC0 1.0';
  static const String _synthStem = 'assets/audio/stem_synth.wav';
  static const String _rnbStem = 'assets/audio/stem_rnb.wav';
  static const String _indieStem = 'assets/audio/stem_indie.wav';
  static const String _latinStem = 'assets/audio/stem_latin.wav';
  static const String _lofiStem = 'assets/audio/stem_lofi.wav';
  static const String _electronicStem = 'assets/audio/stem_electronic.wav';

  @override
  List<Artist> get artists => _artists;

  @override
  List<Album> get albums => _albums;

  @override
  List<Song> get songs => _songs;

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
    'lo-fi rain',
    'Sol de Noche',
    'Maya Chen',
  ];

  @override
  List<String> get trendingSearches => const [
    'Corazón Neón',
    'Juno Reyes',
    'gym 140 bpm',
    'Afterglow City',
    'study ambient',
    'Neon Saints live',
  ];

  @override
  Song songById(String id) =>
      _songs.firstWhere((s) => s.id == id, orElse: () => _songs.first);

  @override
  Artist artistById(String id) =>
      _artists.firstWhere((a) => a.id == id, orElse: () => _artists.first);

  @override
  Album albumById(String id) =>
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
      crewColors: [CrewIdentity.persimmon, CrewIdentity.marigold, CrewIdentity.rose],
      shapeIndex: 2,
    ),
    const Album(
      id: 'al4',
      title: 'Sol de Noche',
      artistId: 'a4',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.rose, CrewIdentity.marigold, CrewIdentity.persimmon],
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
      crewColors: [CrewIdentity.orchid, CrewIdentity.sky, CrewIdentity.persimmon],
      shapeIndex: 0,
    ),
    const Album(
      id: 'al12',
      title: 'Smoke & Honey',
      artistId: 'a12',
      year: 2023,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.marigold, CrewIdentity.clay, CrewIdentity.persimmon],
      shapeIndex: 1,
    ),
  ];

  static final List<Song> _songs = [
    const Song(id: 's1', title: 'Midnight Frequencies', artistId: 'a1', albumId: 'al1', durationSeconds: 222, plays: 284110202, quality: AudioQualityTier.lossless, bpm: 118, audioAssetPath: _synthStem, license: _cc0),
    const Song(id: 's2', title: 'Glass Hearts', artistId: 'a1', albumId: 'al1', durationSeconds: 198, plays: 190442018, quality: AudioQualityTier.lossless, bpm: 124, audioAssetPath: _synthStem, license: _cc0),
    const Song(id: 's3', title: 'Night Bus Romance', artistId: 'a1', albumId: 'al1', durationSeconds: 241, plays: 98230551, quality: AudioQualityTier.high, bpm: 112, audioAssetPath: _synthStem, license: _cc0),
    const Song(id: 's4', title: 'Velvet Undertow', artistId: 'a2', albumId: 'al2', durationSeconds: 235, plays: 160021884, quality: AudioQualityTier.lossless, bpm: 92, audioAssetPath: _rnbStem, license: _cc0),
    const Song(id: 's5', title: 'Slow Burn Avenue', artistId: 'a2', albumId: 'al2', durationSeconds: 252, plays: 88440310, quality: AudioQualityTier.high, bpm: 86, audioAssetPath: _rnbStem, license: _cc0),
    const Song(id: 's6', title: 'Indigo Calls', artistId: 'a2', albumId: 'al2', durationSeconds: 207, plays: 64221090, quality: AudioQualityTier.high, bpm: 96, audioAssetPath: _rnbStem, license: _cc0),
    const Song(id: 's7', title: 'Fuzz Cathedral', artistId: 'a3', albumId: 'al3', durationSeconds: 229, plays: 41880002, quality: AudioQualityTier.high, bpm: 132, audioAssetPath: _indieStem, license: _cc0),
    const Song(id: 's8', title: 'Paper Planets', artistId: 'a3', albumId: 'al3', durationSeconds: 191, plays: 37119540, quality: AudioQualityTier.normal, bpm: 140, audioAssetPath: _indieStem, license: _cc0),
    const Song(id: 's9', title: 'Bloom & Static', artistId: 'a3', albumId: 'al3', durationSeconds: 268, plays: 22004871, quality: AudioQualityTier.high, bpm: 126, audioAssetPath: _indieStem, license: _cc0),
    const Song(id: 's10', title: 'Sol de Noche', artistId: 'a4', albumId: 'al4', durationSeconds: 202, plays: 402771310, quality: AudioQualityTier.lossless, bpm: 100, audioAssetPath: _latinStem, license: _cc0),
    const Song(id: 's11', title: 'Corazón Neón', artistId: 'a4', albumId: 'al4', durationSeconds: 178, plays: 211090448, quality: AudioQualityTier.lossless, bpm: 104, audioAssetPath: _latinStem, license: _cc0),
    const Song(id: 's12', title: 'Malecón', artistId: 'a4', albumId: 'al4', durationSeconds: 215, plays: 120552901, quality: AudioQualityTier.high, bpm: 98, audioAssetPath: _latinStem, license: _cc0),
    const Song(id: 's13', title: 'Concrete Psalms', artistId: 'a5', albumId: 'al5', durationSeconds: 221, plays: 133004119, quality: AudioQualityTier.high, bpm: 90, explicit: true, audioAssetPath: _latinStem, license: _cc0),
    const Song(id: 's14', title: 'Block Lights', artistId: 'a5', albumId: 'al5', durationSeconds: 169, plays: 98552330, quality: AudioQualityTier.high, bpm: 94, explicit: true, audioAssetPath: _latinStem, license: _cc0),
    const Song(id: 's15', title: 'Mother Tongue', artistId: 'a5', albumId: 'al5', durationSeconds: 245, plays: 70221816, quality: AudioQualityTier.lossless, bpm: 82, audioAssetPath: _rnbStem, license: _cc0),
    const Song(id: 's16', title: 'Modular Hearts', artistId: 'a6', albumId: 'al6', durationSeconds: 312, plays: 33440982, quality: AudioQualityTier.lossless, bpm: 126, audioAssetPath: _electronicStem, license: _cc0),
    const Song(id: 's17', title: 'Patch Cable Love', artistId: 'a6', albumId: 'al6', durationSeconds: 284, plays: 21908412, quality: AudioQualityTier.lossless, bpm: 122, audioAssetPath: _electronicStem, license: _cc0),
    const Song(id: 's18', title: 'Weightless', artistId: 'a7', albumId: 'al7', durationSeconds: 380, plays: 18220551, quality: AudioQualityTier.lossless, bpm: 64, audioAssetPath: _lofiStem, license: _cc0),
    const Song(id: 's19', title: 'Satellite Lullaby', artistId: 'a7', albumId: 'al7', durationSeconds: 341, plays: 12004318, quality: AudioQualityTier.lossless, bpm: 60, audioAssetPath: _lofiStem, license: _cc0),
    const Song(id: 's20', title: 'Tape Weather', artistId: 'a8', albumId: 'al8', durationSeconds: 151, plays: 56330119, quality: AudioQualityTier.normal, bpm: 78, audioAssetPath: _lofiStem, license: _cc0),
    const Song(id: 's21', title: 'Rain on 4th St', artistId: 'a8', albumId: 'al8', durationSeconds: 132, plays: 48118027, quality: AudioQualityTier.normal, bpm: 74, audioAssetPath: _lofiStem, license: _cc0),
    const Song(id: 's22', title: 'Study Hall Ghosts', artistId: 'a8', albumId: 'al8', durationSeconds: 166, plays: 39004552, quality: AudioQualityTier.normal, bpm: 80, audioAssetPath: _lofiStem, license: _cc0),
    const Song(id: 's23', title: 'Porchlight', artistId: 'a9', albumId: 'al9', durationSeconds: 238, plays: 77210448, quality: AudioQualityTier.high, bpm: 88, audioAssetPath: _lofiStem, license: _cc0),
    const Song(id: 's24', title: 'Gravel Roads', artistId: 'a9', albumId: 'al9', durationSeconds: 204, plays: 52441220, quality: AudioQualityTier.high, bpm: 92, audioAssetPath: _lofiStem, license: _cc0),
    const Song(id: 's25', title: 'Strobe Saints', artistId: 'a10', albumId: 'al10', durationSeconds: 194, plays: 144009337, quality: AudioQualityTier.lossless, bpm: 128, audioAssetPath: _electronicStem, license: _cc0),
    const Song(id: 's26', title: 'Afterparty Gospel', artistId: 'a10', albumId: 'al10', durationSeconds: 219, plays: 90771408, quality: AudioQualityTier.high, bpm: 126, audioAssetPath: _electronicStem, license: _cc0),
    const Song(id: 's27', title: 'Escape Velocity', artistId: 'a11', albumId: 'al11', durationSeconds: 247, plays: 61552090, quality: AudioQualityTier.high, bpm: 136, audioAssetPath: _indieStem, license: _cc0),
    const Song(id: 's28', title: 'Low Earth Orbit', artistId: 'a11', albumId: 'al11', durationSeconds: 231, plays: 44310662, quality: AudioQualityTier.high, bpm: 120, audioAssetPath: _indieStem, license: _cc0),
    const Song(id: 's29', title: 'Smoke & Honey', artistId: 'a12', albumId: 'al12', durationSeconds: 273, plays: 29880415, quality: AudioQualityTier.lossless, bpm: 72, audioAssetPath: _rnbStem, license: _cc0),
    const Song(id: 's30', title: 'Brass in the Rain', artistId: 'a12', albumId: 'al12', durationSeconds: 226, plays: 18221640, quality: AudioQualityTier.lossless, bpm: 76, audioAssetPath: _rnbStem, license: _cc0),
    const Song(id: 's31', title: 'Neon Psalm (feat. Juno Reyes)', artistId: 'a1', albumId: 'al1', durationSeconds: 216, plays: 75118004, quality: AudioQualityTier.lossless, bpm: 104, audioAssetPath: _synthStem, license: _cc0),
    const Song(id: 's32', title: 'Gold Hour Drive', artistId: 'a4', albumId: 'al4', durationSeconds: 189, plays: 66220118, quality: AudioQualityTier.high, bpm: 108, audioAssetPath: _latinStem, license: _cc0),
    const Song(id: 's33', title: 'Sunday Static', artistId: 'a9', albumId: 'al9', durationSeconds: 182, plays: 18442001, quality: AudioQualityTier.high, bpm: 84, audioAssetPath: _lofiStem, license: _cc0),
    const Song(id: 's34', title: 'Weekday Ritual', artistId: 'a8', albumId: 'al8', durationSeconds: 144, plays: 22311870, quality: AudioQualityTier.normal, bpm: 76, audioAssetPath: _lofiStem, license: _cc0),
  ];

  static final List<Playlist> _playlists = [
    const Playlist(id: 'p1', title: 'Late Night Drive', description: 'Tail-lights and synths for the empty motorway.', crewColors: [CrewIdentity.orchid, CrewIdentity.rose, CrewIdentity.sky], shapeIndex: 0, songIds: ['s1', 's4', 's16', 's2', 's11', 's27', 's31', 's5', 's25', 's28', 's6', 's3'], ownerId: 'me', collaboratorIds: ['f1', 'f5'], privacy: PlaylistPrivacy.friendsOnly, pinned: true, updatedLabel: '2d', downloaded: true),
    const Playlist(id: 'p2', title: 'Road Trip ’25', description: 'Collaborative. Everyone adds two, no skipping.', crewColors: [CrewIdentity.persimmon, CrewIdentity.rose, CrewIdentity.lagoon], shapeIndex: 3, songIds: ['s10', 's24', 's7', 's14', 's32', 's26', 's23', 's8', 's12'], ownerId: 'me', collaboratorIds: ['f1', 'f2', 'f4', 'f9'], privacy: PlaylistPrivacy.inviteOnly, pinned: true, updatedLabel: '5h'),
    const Playlist(id: 'p3', title: 'Deep Focus', description: 'Ambient and lo-fi with no vocals to pull you out.', crewColors: [CrewIdentity.sky, CrewIdentity.lagoon, CrewIdentity.clay], shapeIndex: 4, songIds: ['s18', 's19', 's20', 's21', 's22', 's34', 's17'], ownerId: 'me', collaboratorIds: [], privacy: PlaylistPrivacy.public, updatedLabel: '1w', folder: 'Moods', downloaded: true),
    const Playlist(id: 'p4', title: 'Gym Mode', description: 'Heavy BPM, zero ballads.', crewColors: [CrewIdentity.moss, CrewIdentity.persimmon, CrewIdentity.orchid], shapeIndex: 1, songIds: ['s13', 's25', 's14', 's27', 's7', 's26', 's16'], ownerId: 'me', collaboratorIds: [], privacy: PlaylistPrivacy.public, updatedLabel: '3d', folder: 'Moods'),
    const Playlist(id: 'p5', title: 'Sunday Slow', description: 'Coffee, porch, nowhere to be.', crewColors: [CrewIdentity.moss, CrewIdentity.clay, CrewIdentity.persimmon], shapeIndex: 2, songIds: ['s23', 's33', 's29', 's30', 's24', 's20', 's19'], ownerId: 'f3', collaboratorIds: ['me'], privacy: PlaylistPrivacy.friendsOnly, updatedLabel: '6d'),
    const Playlist(id: 'p6', title: 'Party Starter', description: 'From pre-drinks to last call.', crewColors: [CrewIdentity.rose, CrewIdentity.sky, CrewIdentity.orchid], shapeIndex: 4, songIds: ['s25', 's26', 's11', 's10', 's2', 's14', 's32'], ownerId: 'f5', collaboratorIds: ['me', 'f1'], privacy: PlaylistPrivacy.public, updatedLabel: '1d'),
    const Playlist(id: 'p7', title: 'Rainy Window', description: 'For when the sky is doing the crying.', crewColors: [CrewIdentity.lagoon, CrewIdentity.sky, CrewIdentity.clay], shapeIndex: 0, songIds: ['s21', 's5', 's29', 's18', 's9', 's33'], ownerId: 'me', collaboratorIds: [], privacy: PlaylistPrivacy.privateOnly, updatedLabel: '2w', folder: 'Moods'),
    const Playlist(id: 'p8', title: 'Throwbacks Vol. 3', description: 'Songs we will not stop playing.', crewColors: [CrewIdentity.persimmon, CrewIdentity.orchid, CrewIdentity.clay], shapeIndex: 2, songIds: ['s8', 's3', 's12', 's24', 's6', 's30'], ownerId: 'f2', collaboratorIds: [], privacy: PlaylistPrivacy.public, updatedLabel: '1mo'),
  ];

  static final List<GenreCategory> _genres = [
    GenreCategory(name: 'Pop', color: CrewIdentity.rose.color, shapeIndex: 0),
    GenreCategory(name: 'Hip-hop', color: CrewIdentity.moss.color, shapeIndex: 1),
    GenreCategory(name: 'R&B', color: CrewIdentity.sky.color, shapeIndex: 2),
    GenreCategory(name: 'Electronic', color: CrewIdentity.orchid.color, shapeIndex: 3),
    GenreCategory(name: 'Latin', color: CrewIdentity.persimmon.color, shapeIndex: 4),
    GenreCategory(name: 'Indie', color: CrewIdentity.clay.color, shapeIndex: 5),
    GenreCategory(name: 'Ambient', color: CrewIdentity.lagoon.color, shapeIndex: 6),
    GenreCategory(name: 'Jazz', color: const Color(0xFF2340F0), shapeIndex: 7),
  ];

  static final List<PodcastShow> _podcasts = [
    const PodcastShow(id: 'pc1', title: 'Liner Notes', host: 'Dana Ruiz', category: 'Music', crew: CrewIdentity.persimmon),
    const PodcastShow(id: 'pc2', title: 'The Sample Room', host: 'Marcus Lee', category: 'Music history', crew: CrewIdentity.lagoon),
    const PodcastShow(id: 'pc3', title: 'Slow Mornings', host: 'Hana Ito', category: 'Wellness', crew: CrewIdentity.moss),
    const PodcastShow(id: 'pc4', title: 'Signal & Noise', host: 'Ben Ashford', category: 'Tech', crew: CrewIdentity.sky),
    const PodcastShow(id: 'pc5', title: 'Backstage Pass', host: 'Mira Sol', category: 'Interviews', crew: CrewIdentity.rose),
  ];

  static final List<CatalogFriend> _friends = [
    CatalogFriend(id: 'f1', name: 'Maya Chen', username: 'mayabeats', crew: CrewIdentity.forUserId('f1'), online: true, matchPercent: 92, listeningSongId: 's10'),
    CatalogFriend(id: 'f2', name: 'Leo Okafor', username: 'leo.loops', crew: CrewIdentity.forUserId('f2'), online: true, matchPercent: 84, listeningSongId: 's13'),
    CatalogFriend(id: 'f3', name: 'Priya Nair', username: 'priyaplays', crew: CrewIdentity.forUserId('f3'), online: true, matchPercent: 78, listeningSongId: 's18'),
    CatalogFriend(id: 'f4', name: 'Sam Rivera', username: 'samr', crew: CrewIdentity.forUserId('f4'), online: false, matchPercent: 71),
    CatalogFriend(id: 'f5', name: 'Noor Haddad', username: 'noorwaves', crew: CrewIdentity.forUserId('f5'), online: true, matchPercent: 88, listeningSongId: 's25'),
    CatalogFriend(id: 'f6', name: 'Theo Lindqvist', username: 'theol', crew: CrewIdentity.forUserId('f6'), online: false, matchPercent: 64),
    CatalogFriend(id: 'f7', name: 'Jas Patel', username: 'jasjams', crew: CrewIdentity.forUserId('f7'), online: true, matchPercent: 81, listeningSongId: 's4'),
    CatalogFriend(id: 'f8', name: 'Ines Duarte', username: 'inesd', crew: CrewIdentity.forUserId('f8'), online: false, matchPercent: 59),
    CatalogFriend(id: 'f9', name: 'Kofi Mensah', username: 'kofi.fm', crew: CrewIdentity.forUserId('f9'), online: true, matchPercent: 76, listeningSongId: 's27'),
    CatalogFriend(id: 'f10', name: 'Bea Laurent', username: 'beabop', crew: CrewIdentity.forUserId('f10'), online: false, matchPercent: 69),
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
