import 'package:flutter_riverpod/misc.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/features/home/presentation/controllers/daily_drop_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/sessions/data/in_memory_session_bus.dart';
import 'package:voxbuds/features/sessions/presentation/controllers/sessions_controller.dart';
import 'package:voxbuds/features/social/data/mock_social_repository.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Deterministic test-only catalog fixtures (isolated from production `lib/`).
class TestCatalogRepository implements CatalogRepository {
  const new();

  static const _songsList = [
    Song(
      id: 's1',
      title: 'Midnight Frequencies',
      artistId: 'a1',
      albumId: 'al1',
      durationSeconds: 214,
      plays: 18420331,
      quality: AudioQualityTier.lossless,
      bpm: 118,
      youtubeVideoId: 'dQw4w9WgXcQ',
    ),
    Song(
      id: 's2',
      title: 'Neon Horizon',
      artistId: 'a1',
      albumId: 'al1',
      durationSeconds: 198,
      plays: 9200412,
      quality: AudioQualityTier.high,
      bpm: 122,
    ),
    Song(
      id: 's3',
      title: 'Night Bus',
      artistId: 'a10',
      albumId: 'al1',
      durationSeconds: 185,
      plays: 5401200,
      quality: AudioQualityTier.high,
      bpm: 120,
    ),
    Song(
      id: 's4',
      title: 'Velvet Undertow',
      artistId: 'a2',
      albumId: 'al2',
      durationSeconds: 205,
      plays: 12905118,
      quality: AudioQualityTier.lossless,
      bpm: 96,
    ),
    Song(
      id: 's7',
      title: 'Echoes in Chrome',
      artistId: 'a3',
      albumId: 'al3',
      durationSeconds: 230,
      plays: 6220740,
      quality: AudioQualityTier.high,
      bpm: 112,
    ),
    Song(
      id: 's10',
      title: 'Sol de Noche',
      artistId: 'a4',
      albumId: 'al4',
      durationSeconds: 192,
      plays: 21337902,
      quality: AudioQualityTier.high,
      bpm: 108,
    ),
    Song(
      id: 's13',
      title: 'City Pulse',
      artistId: 'a5',
      albumId: 'al5',
      durationSeconds: 210,
      plays: 15018664,
      quality: AudioQualityTier.high,
      bpm: 102,
    ),
    Song(
      id: 's18',
      title: 'Glass Stillness',
      artistId: 'a7',
      albumId: 'al6',
      durationSeconds: 246,
      plays: 2140509,
      quality: AudioQualityTier.lossless,
      bpm: 86,
    ),
    Song(
      id: 's25',
      title: 'Tum Hi Ho',
      artistId: 'a_ts',
      albumId: 'al1',
      durationSeconds: 262,
      plays: 44100200,
      quality: AudioQualityTier.lossless,
      bpm: 94,
    ),
  ];

  static const _artistsList = [
    Artist(
      id: 'a_ts',
      name: 'Arijit Singh · T-Series',
      genre: 'Bollywood · T-Series',
      listeners: 44100200,
      crew: CrewIdentity.rose,
      bio: 'Test T-Series Bollywood artist.',
    ),
    Artist(
      id: 'a1',
      name: 'Nova Lux',
      genre: 'Synth-pop',
      listeners: 18420331,
      crew: CrewIdentity.orchid,
      bio: 'Test synth-pop artist.',
    ),
    Artist(
      id: 'a2',
      name: 'Kairo Blue',
      genre: 'R&B',
      listeners: 12905118,
      crew: CrewIdentity.sky,
      bio: 'Test R&B artist.',
    ),
    Artist(
      id: 'a3',
      name: 'The Velvet Static',
      genre: 'Indie rock',
      listeners: 6220740,
      crew: CrewIdentity.persimmon,
      bio: 'Test indie band.',
    ),
    Artist(
      id: 'a4',
      name: 'Mira Sol',
      genre: 'Latin pop',
      listeners: 21337902,
      crew: CrewIdentity.rose,
      bio: 'Test Latin artist.',
    ),
    Artist(
      id: 'a5',
      name: 'Juno Reyes',
      genre: 'Hip-hop',
      listeners: 15018664,
      crew: CrewIdentity.moss,
      bio: 'Test hip-hop artist.',
    ),
    Artist(
      id: 'a7',
      name: 'Lumen Drift',
      genre: 'Ambient',
      listeners: 2140509,
      crew: CrewIdentity.sky,
      bio: 'Test ambient artist.',
    ),
    Artist(
      id: 'a10',
      name: 'Neon Saints',
      genre: 'Dance',
      listeners: 8420000,
      crew: CrewIdentity.persimmon,
      bio: 'Test dance artist.',
    ),
  ];

  static const _albumsList = [
    Album(
      id: 'al1',
      title: 'Midnight Frequencies',
      artistId: 'a1',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.orchid, CrewIdentity.rose, CrewIdentity.sky],
      shapeIndex: 0,
    ),
    Album(
      id: 'al2',
      title: 'Velvet Undertow',
      artistId: 'a2',
      year: 2025,
      type: ReleaseType.album,
      crewColors: [CrewIdentity.sky, CrewIdentity.lagoon, CrewIdentity.clay],
      shapeIndex: 1,
    ),
  ];

  static const _playlistsList = [
    Playlist(
      id: 'p1',
      title: 'Late Night Drive',
      description: 'Test night drive mix.',
      crewColors: [CrewIdentity.orchid, CrewIdentity.rose, CrewIdentity.sky],
      shapeIndex: 0,
      songIds: ['s1', 's4', 's10', 's13', 's18'],
      ownerId: 'me',
      collaboratorIds: ['f1'],
      privacy: PlaylistPrivacy.friendsOnly,
      pinned: true,
      updatedLabel: '2d',
    ),
  ];

  static final _friendsList = [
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
  ];

  @override
  List<Artist> get artists => _artistsList;

  @override
  List<Album> get albums => _albumsList;

  @override
  List<Song> get songs => _songsList;

  @override
  List<Playlist> get playlists => _playlistsList;

  @override
  List<GenreCategory> get genres => [
    GenreCategory(
      name: 'T-Series',
      color: CrewIdentity.persimmon.color,
      shapeIndex: 0,
    ),
    GenreCategory(name: 'Pop', color: CrewIdentity.orchid.color, shapeIndex: 1),
  ];

  @override
  List<PodcastShow> get podcasts => const [];

  @override
  List<CatalogFriend> get friends => _friendsList;

  @override
  List<String> get recentSearches => const ['Kairo Blue', 'T-Series'];

  @override
  List<String> get trendingSearches => const ['Arijit Singh', 'Tum Hi Ho'];

  @override
  void recordRecentSearch(String query) {}

  @override
  Song? findSongById(String id) {
    for (final s in _songsList) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Song songById(String id) => findSongById(id) ?? _songsList.first;

  @override
  Artist? findArtistById(String id) {
    for (final a in _artistsList) {
      if (a.id == id) return a;
    }
    return null;
  }

  @override
  Artist artistById(String id) => findArtistById(id) ?? _artistsList.first;

  @override
  Album? findAlbumById(String id) {
    for (final al in _albumsList) {
      if (al.id == id) return al;
    }
    return null;
  }

  @override
  Album albumById(String id) => findAlbumById(id) ?? _albumsList.first;

  @override
  Playlist playlistById(String id) => _playlistsList.first;

  @override
  CatalogFriend friendById(String id) => _friendsList.first;

  @override
  List<LyricLine> lyricsForSong(String songId) => const [
    LyricLine(seconds: 0, text: '♪'),
    LyricLine(seconds: 12, text: 'Midnight frequencies'),
    LyricLine(seconds: 24, text: 'Carry me where you are'),
  ];

  @override
  LyricSection lyricSectionForIndex(int lineIndex) =>
      const LyricSection(name: 'Chorus', energy: 0.8);

  @override
  List<EchoMarker> echoesForSong(String songId, {String? circleId}) => [
    EchoMarker(
      id: 'e1',
      songId: songId,
      atSeconds: 42,
      authorId: 'f1',
      authorName: 'Maya Chen',
      crew: CrewIdentity.forUserId('f1'),
      kind: EchoKind.emoji,
      circleId: 'c1',
      emoji: '🔥',
    ),
  ];

  @override
  Future<List<Song>> searchYouTube(String query) async {
    final q = query.toLowerCase();
    return _songsList
        .where(
          (s) =>
              s.title.toLowerCase().contains(q) ||
              artistById(s.artistId).name.toLowerCase().contains(q) ||
              artistById(s.artistId).genre.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Future<List<Song>> fetchGlobalMusicCatalog({String region = 'IN'}) async =>
      _songsList;

  @override
  Future<List<Song>> fetchRelatedSongs(String videoId) async => _songsList;

  @override
  void registerDynamicTracks({
    required List<Song> songs,
    required List<Artist> artists,
    required List<Album> albums,
  }) {}
}

/// Deterministic test-only social fixtures isolated in `test/`.
class TestSocialRepository implements SocialRepository {
  const new();

  @override
  String get myName => 'Test Listener';

  @override
  String get myUsername => 'testvox';

  @override
  String get myBio => 'Test account bio.';

  @override
  String get myInviteCode => 'VX7K2Q9M';

  @override
  List<ChatThread> get initialThreads => [
    ChatThread(
      id: 'c1',
      kind: ChatKind.dm,
      title: 'Maya Chen',
      crew: CrewIdentity.forUserId('f1'),
      friendId: 'f1',
      previewText: 'Sol de Noche',
      timeLabel: '9:41 PM',
      unreadCount: 1,
      pinned: true,
    ),
    ChatThread(
      id: 'c2',
      kind: ChatKind.group,
      title: 'Road Trip Crew',
      crew: CrewIdentity.forUserId('c2'),
      memberIds: const ['me', 'f1', 'f2'],
      previewText: 'Poll: Next song?',
      timeLabel: '9:30 PM',
      unreadCount: 2,
      isLive: true,
    ),
  ];

  @override
  List<ChatMessage> messagesForChat(String chatId) {
    if (chatId == 'c2') {
      return const [
        ChatMessage(
          id: 'g6',
          senderId: 'f1',
          type: ChatMessageType.poll,
          dayLabel: 'Today',
          timeLabel: '9:30 PM',
          pollQuestion: 'Next song?',
          pollOptions: [
            ChatPollOption(label: 'Sol de Noche', voterIds: ['f1']),
            ChatPollOption(label: 'City Pulse', voterIds: []),
          ],
        ),
      ];
    }
    return const [
      ChatMessage(
        id: 'm1',
        senderId: 'f1',
        type: ChatMessageType.text,
        dayLabel: 'Today',
        timeLabel: '9:40 PM',
        text: 'Hey!',
      ),
      ChatMessage(
        id: 'm8',
        senderId: 'me',
        type: ChatMessageType.text,
        dayLabel: 'Today',
        timeLabel: '9:41 PM',
        text: 'Secret clip',
      ),
    ];
  }

  @override
  List<ChatMusicBridgeItem> get fromChatBridges => const [];

  @override
  List<FriendRequestItem> get incomingRequests => const [];

  @override
  List<FriendRequestItem> get sentRequests => const [];

  @override
  List<FriendRequestItem> get suggestedFriends => const [];

  @override
  List<FriendRequestItem> get initialBlockedUsers => const [];

  @override
  List<LiveRoomSummary> get liveNowRooms => const [];

  @override
  List<DailyDropEntry> get friendDailyDrops => const [
    DailyDropEntry(
      friendId: 'f1',
      songId: 's10',
      note: 'Afternoon walk',
      droppedAtLabel: 'Today',
      withinWindow: true,
    ),
  ];
}

/// Signed-in profile controller override for shell/screen widget tests.
class AuthenticatedTestUserProfileController extends UserProfileController {
  @override
  UserProfileState build() {
    return UserProfileState(
      id: 'me',
      displayName: 'Test Listener',
      username: 'testvox',
      email: 'test@voxbuds.app',
      bio: 'Test listener',
      crew: CrewIdentity.orchid,
      inviteCode: InviteCodeCodec.deterministicFor('testvox'),
      authenticated: true,
      onboardingComplete: true,
    );
  }
}

/// Seeded player override for screen widget tests.
class TestPlayerController extends PlayerController {
  @override
  PlayerState build() {
    final catalog = ref.read(catalogRepositoryProvider);
    final initialSong = catalog.songById('s1');
    return PlayerState(
      currentSong: initialSong,
      playing: false,
      position: const Duration(seconds: 75),
      userQueue: [catalog.songById('s10'), catalog.songById('s13')],
      contextQueue: [catalog.songById('s4')],
      contextName: 'Late Night Drive',
      autoplay: true,
      likedIds: const {'s1', 's10'},
      hiddenIds: const {},
      shuffle: ShuffleMode.off,
      repeat: VoxRepeatMode.off,
      quality: AudioQualityTier.lossless,
      speed: 1,
      activeDevice: 'This test device',
      scrubbing: false,
      artStyle: PlayerArtStyle.cover,
      activeCircleId: 'c1',
      echoesBySong: {'s1': catalog.echoesForSong('s1')},
      echoBurstCount: 0,
    );
  }
}

/// Complete test overrides enabling shell navigation without production mocks.
List<Override> voxTestOverrides() => [
  userProfileControllerProvider.overrideWith(
    AuthenticatedTestUserProfileController.new,
  ),
  catalogRepositoryProvider.overrideWithValue(const TestCatalogRepository()),
  socialRepositoryProvider.overrideWithValue(const TestSocialRepository()),
  playerControllerProvider.overrideWith(TestPlayerController.new),
  sessionBusProvider.overrideWith(
    (ref) => InMemorySessionBus(seedDefaults: true),
  ),
];
