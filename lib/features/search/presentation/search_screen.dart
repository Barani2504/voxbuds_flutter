import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_contrast_helpers.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_row.dart';

/// Filter categories on Search results.
enum SearchFilter {
  /// Show all matching categories.
  all('All'),

  /// Show matching songs.
  songs('Songs'),

  /// Show matching artists.
  artists('Artists'),

  /// Show matching albums.
  albums('Albums'),

  /// Show matching playlists.
  playlists('Playlists'),

  /// Show matching podcasts.
  podcasts('Podcasts'),

  /// Show matching friends.
  friends('Friends');

  new(this.label);

  /// Sentence-case pill label.
  final String label;
}

/// Search & genre browse surface with debounced YouTube + catalog search,
/// route query (`?q=...`) prefill, filter pills, and voice/song recognition.
class SearchScreen extends ConsumerStatefulWidget {
  /// Creates a [SearchScreen].
  const new({super.key, this.initialQuery});

  /// Optional query passed from routes like `/search?q=Bollywood`.
  final String? initialQuery;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  Timer? _debounce;
  String _debouncedTerm = '';
  SearchFilter _filter = SearchFilter.all;
  String? _listenMode;
  List<Song> _remoteSongs = const [];
  bool _searchingRemote = false;
  int _searchSeq = 0;

  @override
  void initState() {
    super.initState();
    final seedQuery = widget.initialQuery?.trim() ?? '';
    if (seedQuery.isNotEmpty) {
      _queryController.text = seedQuery;
      _debouncedTerm = seedQuery.toLowerCase();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_runRemoteSearch(seedQuery));
        }
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _runRemoteSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (mounted) {
        setState(() {
          _remoteSongs = const [];
          _searchingRemote = false;
        });
      }
      return;
    }
    final seq = ++_searchSeq;
    setState(() => _searchingRemote = true);
    final results = await ref
        .read(catalogRepositoryProvider)
        .searchYouTube(trimmed);
    if (!mounted || seq != _searchSeq) return;
    setState(() {
      _remoteSongs = results;
      _searchingRemote = false;
    });
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    final trimmedNow = value.trim();
    if (trimmedNow.isEmpty) {
      setState(() {
        _debouncedTerm = '';
        _remoteSongs = const [];
        _searchingRemote = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      final trimmed = value.trim();
      setState(() {
        _debouncedTerm = trimmed.toLowerCase();
        _remoteSongs = const [];
      });
      unawaited(_runRemoteSearch(trimmed));
    });
  }

  void _applyQuery(String value) {
    _debounce?.cancel();
    _queryController.text = value;
    _queryController.selection = TextSelection.fromPosition(
      TextPosition(offset: value.length),
    );
    final trimmed = value.trim();
    setState(() {
      _debouncedTerm = trimmed.toLowerCase();
      _remoteSongs = const [];
    });
    unawaited(_runRemoteSearch(trimmed));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);

    final localSongs = _debouncedTerm.isEmpty
        ? const <Song>[]
        : catalog.songs
              .where(
                (s) =>
                    s.title.toLowerCase().contains(_debouncedTerm) ||
                    catalog
                        .artistById(s.artistId)
                        .name
                        .toLowerCase()
                        .contains(_debouncedTerm) ||
                    catalog
                        .artistById(s.artistId)
                        .genre
                        .toLowerCase()
                        .contains(_debouncedTerm) ||
                    s.youtubeVideoId.toLowerCase() == _debouncedTerm,
              )
              .toList();
    final seenSongIds = <String>{};
    final matchedSongs = <Song>[
      for (final s in [..._remoteSongs, ...localSongs])
        if (seenSongIds.add(s.id)) s,
    ];
    final matchedArtists = _debouncedTerm.isEmpty
        ? const <Artist>[]
        : catalog.artists
              .where(
                (a) =>
                    a.name.toLowerCase().contains(_debouncedTerm) ||
                    a.genre.toLowerCase().contains(_debouncedTerm),
              )
              .toList();
    final matchedAlbums = _debouncedTerm.isEmpty
        ? const <Album>[]
        : catalog.albums
              .where(
                (a) =>
                    a.title.toLowerCase().contains(_debouncedTerm) ||
                    catalog
                        .artistById(a.artistId)
                        .name
                        .toLowerCase()
                        .contains(_debouncedTerm),
              )
              .toList();
    final matchedPlaylists = _debouncedTerm.isEmpty
        ? const <Playlist>[]
        : catalog.playlists
              .where((p) => p.title.toLowerCase().contains(_debouncedTerm))
              .toList();
    final matchedPodcasts = _debouncedTerm.isEmpty
        ? const <PodcastShow>[]
        : catalog.podcasts
              .where(
                (p) =>
                    p.title.toLowerCase().contains(_debouncedTerm) ||
                    p.host.toLowerCase().contains(_debouncedTerm),
              )
              .toList();
    final matchedFriends = _debouncedTerm.isEmpty
        ? const <CatalogFriend>[]
        : catalog.friends
              .where(
                (f) =>
                    f.name.toLowerCase().contains(_debouncedTerm) ||
                    f.username.toLowerCase().contains(_debouncedTerm),
              )
              .toList();

    final suggestions = _debouncedTerm.isEmpty
        ? const <String>[]
        : <String>[
            ...matchedSongs.map((s) => s.title),
            ...matchedArtists.map((a) => a.name),
          ].take(5).toList();

    return Scaffold(
      backgroundColor: colors.bg,
      body: Stack(
        children: [
          SafeArea(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                voxHorizontalInset(context, minPadding: 16, maxWidth: 780),
                12,
                voxHorizontalInset(context, minPadding: 16, maxWidth: 780),
                108,
              ),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => context.pop(),
                      icon: Icon(Icons.arrow_back, color: colors.ink),
                    ),
                    const SizedBox(width: 4),
                    Text('Search', style: type.display),
                  ],
                ),
                const SizedBox(height: 16),
                VoxGlass.pill(
                  blurSigma: 18,
                  darkOverlay: false,
                  padding: const EdgeInsets.only(left: 14, right: 4),
                  child: SizedBox(
                    height: 52,
                    child: Row(
                      children: [
                        Icon(Icons.search, color: colors.link),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _queryController,
                            textInputAction: TextInputAction.search,
                            onChanged: _onQueryChanged,
                            onSubmitted: _applyQuery,
                            style: type.body,
                            decoration: InputDecoration(
                              hintText: 'Songs, artists, podcasts, friends',
                              hintStyle: type.caption,
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        if (_queryController.text.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => _applyQuery(''),
                            icon: Icon(Icons.close, color: colors.muted),
                          ),
                        IconButton(
                          tooltip: 'Voice search',
                          onPressed: () =>
                              setState(() => _listenMode = 'voice'),
                          icon: Icon(Icons.mic_none, color: colors.ink),
                        ),
                        IconButton(
                          tooltip: 'Recognize song',
                          onPressed: () =>
                              setState(() => _listenMode = 'recognize'),
                          icon: Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: VoxPalette.auroraCyanStops,
                              ),
                            ),
                            child: const Icon(
                              Icons.graphic_eq,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (suggestions.isNotEmpty && _filter == SearchFilter.all) ...[
                  const SizedBox(height: 10),
                  VoxGlass.readable(
                    borderRadius: 22,
                    child: Column(
                      children: [
                        for (final item in suggestions)
                          InkWell(
                            onTap: () => _applyQuery(item),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: colors.line),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.search,
                                    size: 16,
                                    color: colors.muted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _HighlightedMatch(
                                      text: item,
                                      query: _debouncedTerm,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (_debouncedTerm.isEmpty) ...[
                  const SizedBox(height: 24),
                  Text('Recent searches', style: type.sectionTitle),
                  const SizedBox(height: 8),
                  for (final recent in catalog.recentSearches)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _applyQuery(recent),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.history, size: 18, color: colors.muted),
                            const SizedBox(width: 12),
                            Expanded(child: Text(recent, style: type.body)),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Icon(Icons.trending_up, size: 18, color: colors.cyan),
                      const SizedBox(width: 8),
                      Text('Trending searches', style: type.sectionTitle),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final trend in catalog.trendingSearches)
                        PressSquish(
                          onTap: () => _applyQuery(trend),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: colors.line),
                            ),
                            child: Text(
                              trend,
                              style: type.caption.copyWith(color: colors.ink),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Text('Browse all', style: type.sectionTitle),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 1.9,
                        ),
                    itemCount: catalog.genres.length,
                    itemBuilder: (context, index) {
                      final genre = catalog.genres[index];
                      final labelColor = bestInkOrWhiteOn(genre.color);
                      return PressSquish(
                        onTap: () => _applyQuery(genre.name),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            color: genre.color,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Align(
                                  alignment: Alignment.topLeft,
                                  child: Text(
                                    genre.name,
                                    style: type.sectionTitle.copyWith(
                                      color: labelColor,
                                      fontSize: 17,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: -14,
                                  bottom: -18,
                                  child: Transform.rotate(
                                    angle: 0.30,
                                    child: Opacity(
                                      opacity: 0.85,
                                      child: SonicFingerprintArt(
                                        seedId: genre.name,
                                        size: 58,
                                        radius: 10,
                                        paletteOverride: [
                                          genre.color,
                                          Colors.white,
                                          const Color(0xFF0B0B12),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  if (_searchingRemote) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 2,
                        color: colors.cyan,
                        backgroundColor: colors.line,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  VoxPills<SearchFilter>(
                    items: SearchFilter.values,
                    value: _filter,
                    labelOf: (f) => f.label,
                    onChanged: (pill) => setState(() => _filter = pill),
                  ),
                  const SizedBox(height: 16),
                  if (!_searchingRemote &&
                      matchedSongs.isEmpty &&
                      matchedArtists.isEmpty &&
                      matchedAlbums.isEmpty &&
                      matchedPlaylists.isEmpty &&
                      matchedPodcasts.isEmpty &&
                      matchedFriends.isEmpty)
                    VoxGlass.readable(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Text('No matches found', style: type.title),
                          const SizedBox(height: 6),
                          Text(
                            'Check the spelling, or clear the search to browse genres.',
                            textAlign: TextAlign.center,
                            style: type.body.copyWith(color: colors.muted),
                          ),
                          const SizedBox(height: 14),
                          VoxGlassButton(
                            label: 'Clear search',
                            onPressed: () => _applyQuery(''),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    if ((_filter == SearchFilter.all ||
                            _filter == SearchFilter.songs) &&
                        matchedSongs.isNotEmpty) ...[
                      Text('Songs', style: type.title),
                      const SizedBox(height: 8),
                      for (final song in matchedSongs.take(
                        _filter == SearchFilter.songs ? 40 : 12,
                      ))
                        SongRow(
                          song: song,
                          contextSongIds: matchedSongs
                              .map((s) => s.id)
                              .toList(),
                          contextName: 'Search results',
                        ),
                      const SizedBox(height: 20),
                    ],
                    if ((_filter == SearchFilter.all ||
                            _filter == SearchFilter.artists) &&
                        matchedArtists.isNotEmpty) ...[
                      Text('Artists', style: type.title),
                      const SizedBox(height: 8),
                      for (final artist in matchedArtists.take(12))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          minTileHeight: 60,
                          onTap: () => context.push('/artist/${artist.id}'),
                          leading: VoxAvatar(
                            name: artist.name,
                            color: artist.crew.color,
                            size: 44,
                          ),
                          title: Text(artist.name, style: type.body),
                          subtitle: Text(artist.genre, style: type.caption),
                          trailing: Icon(
                            Icons.arrow_forward_ios,
                            size: 14,
                            color: colors.faint,
                          ),
                        ),
                      const SizedBox(height: 16),
                    ],
                    if ((_filter == SearchFilter.all ||
                            _filter == SearchFilter.albums) &&
                        matchedAlbums.isNotEmpty) ...[
                      Text('Albums', style: type.title),
                      const SizedBox(height: 8),
                      for (final album in matchedAlbums)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          minTileHeight: 60,
                          leading: SonicFingerprintArt(
                            seedId: album.id,
                            size: 48,
                          ),
                          title: Text(album.title, style: type.body),
                          subtitle: Text(
                            '${album.type.label}, ${catalog.artistById(album.artistId).name}',
                            style: type.caption,
                          ),
                        ),
                      const SizedBox(height: 16),
                    ],
                    if ((_filter == SearchFilter.all ||
                            _filter == SearchFilter.playlists) &&
                        matchedPlaylists.isNotEmpty) ...[
                      Text('Playlists', style: type.title),
                      const SizedBox(height: 8),
                      for (final playlist in matchedPlaylists)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          minTileHeight: 60,
                          onTap: () =>
                              context.push('/library/playlist/${playlist.id}'),
                          leading: SonicFingerprintArt(
                            seedId: playlist.id,
                            size: 48,
                          ),
                          title: Text(playlist.title, style: type.body),
                          subtitle: Text(
                            'Playlist, ${playlist.songIds.length} songs',
                            style: type.caption,
                          ),
                        ),
                      const SizedBox(height: 16),
                    ],
                    if ((_filter == SearchFilter.all ||
                            _filter == SearchFilter.podcasts) &&
                        matchedPodcasts.isNotEmpty) ...[
                      Text('Podcasts', style: type.title),
                      const SizedBox(height: 8),
                      for (final show in matchedPodcasts)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          minTileHeight: 60,
                          leading: SonicFingerprintArt(
                            seedId: show.id,
                            size: 48,
                          ),
                          title: Text(show.title, style: type.body),
                          subtitle: Text(
                            '${show.category}, ${show.host}',
                            style: type.caption,
                          ),
                        ),
                      const SizedBox(height: 16),
                    ],
                    if ((_filter == SearchFilter.all ||
                            _filter == SearchFilter.friends) &&
                        matchedFriends.isNotEmpty) ...[
                      Text('Friends', style: type.title),
                      const SizedBox(height: 8),
                      for (final friend in matchedFriends)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          minTileHeight: 60,
                          leading: PresenceOrb(
                            name: friend.name,
                            crewColor: friend.crew.color,
                            labelColor: friend.crew.contrastLabel,
                            glyph: friend.crew.glyph,
                            size: 44,
                            liveAmbientEnabled: false,
                          ),
                          title: Text(friend.name, style: type.body),
                          subtitle: Text(
                            '@${friend.username}, ${friend.matchPercent}% match',
                            style: type.caption,
                          ),
                        ),
                    ],
                  ],
                ],
              ],
            ),
          ),
          const _SearchMiniPlayer(),
          if (_listenMode != null)
            _ListenOverlay(
              mode: _listenMode!,
              onClose: () => setState(() => _listenMode = null),
              onResult: (result) {
                setState(() => _listenMode = null);
                _applyQuery(result);
              },
            ),
        ],
      ),
    );
  }
}

class _SearchMiniPlayer extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerState = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);
    final song = playerState.currentSong;
    if (song == null) return const SizedBox.shrink();
    final artist = catalog.artistById(song.artistId);
    final coverUrl =
        ref.watch(currentTrackArtworkProvider).value ??
        song.effectiveThumbnailUrl;

    return Positioned(
      left: 14,
      right: 14,
      bottom: 14,
      child: SafeArea(
        top: false,
        child: PressSquish(
          onTap: () => context.push('/now-playing'),
          child: VoxGlass.surface(
            borderRadius: 20,
            scrimOpacity: 0.92,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                SonicFingerprintArt(
                  seedId: song.albumId,
                  imageUrl: coverUrl,
                  size: 44,
                  radius: 10,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyStrong.copyWith(fontSize: 13.5),
                      ),
                      Text(
                        artist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.caption.copyWith(color: colors.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: playerState.playing ? 'Pause' : 'Play',
                  onPressed: () => unawaited(controller.togglePlay()),
                  icon: Icon(
                    playerState.playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: colors.ink,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightedMatch extends StatelessWidget {
  const new({required this.text, required this.query});

  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final lower = text.toLowerCase();
    final idx = lower.indexOf(query);
    if (idx < 0 || query.isEmpty) {
      return Text(text, style: type.body);
    }

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: type.body,
        children: [
          TextSpan(text: text.substring(0, idx)),
          TextSpan(
            text: text.substring(idx, idx + query.length),
            style: type.body.copyWith(
              color: colors.brand,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(text: text.substring(idx + query.length)),
        ],
      ),
    );
  }
}

class _ListenOverlay extends StatelessWidget {
  const new({
    required this.mode,
    required this.onClose,
    required this.onResult,
  });

  final String mode;
  final VoidCallback onClose;
  final ValueChanged<String> onResult;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final isVoice = mode == 'voice';

    return Positioned.fill(
      child: AuroraBackdrop(
        isDark: colors.brightness == Brightness.dark,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: VoxGlass.pill(
                    darkOverlay: false,
                    child: IconButton(
                      tooltip: 'Cancel',
                      onPressed: onClose,
                      icon: Icon(Icons.close, color: colors.ink),
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    gradient: colors.auroraButtonGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: VoxPalette.violet.withValues(alpha: 0.45),
                        blurRadius: 28,
                      ),
                    ],
                  ),
                  child: Icon(
                    isVoice ? Icons.mic : Icons.graphic_eq,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  isVoice ? 'Try voice search' : 'Hold near the music',
                  style: type.title,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  isVoice
                      ? 'Microphone permission is optional. You can preview a sample match below.'
                      : 'Audio recognition preview works offline with sample track matching.',
                  style: type.body.copyWith(color: colors.muted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                VoxAuroraButton(
                  label: isVoice ? 'Search "Mira Sol"' : 'Match "Corazón Neón"',
                  onPressed: () =>
                      onResult(isVoice ? 'Mira Sol' : 'Corazón Neón'),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
