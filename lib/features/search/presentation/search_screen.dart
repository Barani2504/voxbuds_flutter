import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_contrast_helpers.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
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

  const SearchFilter(this.label);

  /// Sentence-case pill label.
  final String label;
}

/// Search & genre browse surface with debounced suggestions, filter pills,
/// voice/song recognition simulation overlays, and zero gradients/drop shadows.
class SearchScreen extends ConsumerStatefulWidget {
  /// Creates a [SearchScreen].
  const new({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  Timer? _debounce;
  String _debouncedTerm = '';
  SearchFilter _filter = SearchFilter.all;
  String? _listenMode;

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 160), () {
      if (!mounted) return;
      setState(() => _debouncedTerm = value.trim().toLowerCase());
    });
  }

  void _applyQuery(String value) {
    _debounce?.cancel();
    _queryController.text = value;
    _queryController.selection = TextSelection.fromPosition(
      TextPosition(offset: value.length),
    );
    setState(() => _debouncedTerm = value.trim().toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);

    final matchedSongs = _debouncedTerm.isEmpty
        ? const <Song>[]
        : catalog.songs
              .where(
                (s) =>
                    s.title.toLowerCase().contains(_debouncedTerm) ||
                    catalog
                        .artistById(s.artistId)
                        .name
                        .toLowerCase()
                        .contains(_debouncedTerm),
              )
              .toList();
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
      body: Stack(
        children: [
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Text('Search', style: type.display),
                const SizedBox(height: 16),
                Container(
                  height: 54,
                  padding: const EdgeInsets.only(left: 14, right: 4),
                  decoration: BoxDecoration(
                    color: colors.raised,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.line),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search, color: colors.muted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _queryController,
                          onChanged: _onQueryChanged,
                          decoration: const InputDecoration(
                            hintText: 'Songs, artists, podcasts, friends',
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
                        onPressed: () => setState(() => _listenMode = 'voice'),
                        icon: Icon(Icons.mic_none, color: colors.ink),
                      ),
                      IconButton(
                        tooltip: 'Recognize song',
                        onPressed: () =>
                            setState(() => _listenMode = 'recognize'),
                        icon: Icon(Icons.graphic_eq, color: colors.brand),
                      ),
                    ],
                  ),
                ),
                if (suggestions.isNotEmpty && _filter == SearchFilter.all) ...[
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.line),
                    ),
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
                  Text('Recent searches', style: type.title),
                  const SizedBox(height: 8),
                  for (final recent in catalog.recentSearches)
                    InkWell(
                      onTap: () => _applyQuery(recent),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: colors.line),
                          ),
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
                  const SizedBox(height: 24),
                  Text('Trending searches', style: type.title),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final trend in catalog.trendingSearches)
                        ActionChip(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          side: BorderSide(color: colors.line),
                          backgroundColor: colors.surface,
                          label: Text(trend),
                          onPressed: () => _applyQuery(trend),
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text('Browse all', style: type.title),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 1.8,
                        ),
                    itemCount: catalog.genres.length,
                    itemBuilder: (context, index) {
                      final genre = catalog.genres[index];
                      final labelColor = bestInkOrWhiteOn(genre.color);
                      return InkWell(
                        onTap: () => _applyQuery(genre.name),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: genre.color,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Text(
                              genre.name,
                              style: type.title.copyWith(color: labelColor),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final pill in SearchFilter.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              label: Text(pill.label),
                              selected: _filter == pill,
                              onSelected: (_) => setState(() => _filter = pill),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (matchedSongs.isEmpty &&
                      matchedArtists.isEmpty &&
                      matchedAlbums.isEmpty &&
                      matchedPlaylists.isEmpty &&
                      matchedPodcasts.isEmpty &&
                      matchedFriends.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.line),
                      ),
                      child: Column(
                        children: [
                          Text('No matches found', style: type.title),
                          const SizedBox(height: 6),
                          Text(
                            'Check the spelling, or clear the search to browse genres.',
                            textAlign: TextAlign.center,
                            style: type.body.copyWith(color: colors.muted),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => _applyQuery(''),
                            child: const Text('Clear search'),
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
                        _filter == SearchFilter.songs ? 30 : 6,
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
                      for (final artist in matchedArtists)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          minTileHeight: 60,
                          leading: PresenceOrb(
                            name: artist.name,
                            crewColor: artist.crew.color,
                            labelColor: artist.crew.contrastLabel,
                            glyph: artist.crew.glyph,
                            size: 44,
                            liveAmbientEnabled: false,
                          ),
                          title: Text(artist.name, style: type.body),
                          subtitle: Text(artist.genre, style: type.caption),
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
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SonicFingerprintArt(
                              seedId: album.id,
                              size: 48,
                              palette: [
                                for (final crew in album.crewColors) crew.color,
                              ],
                            ),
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
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SonicFingerprintArt(
                              seedId: playlist.id,
                              size: 48,
                              palette: [
                                for (final crew in playlist.crewColors)
                                  crew.color,
                              ],
                            ),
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
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SonicFingerprintArt(
                              seedId: show.id,
                              size: 48,
                              palette: [show.crew.color, CrewIdentity.sky.color],
                            ),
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
      child: ColoredBox(
        color: colors.bg,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    tooltip: 'Cancel',
                    onPressed: onClose,
                    icon: Icon(Icons.close, color: colors.ink),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: colors.brand,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isVoice ? Icons.mic : Icons.graphic_eq,
                    size: 40,
                    color: colors.onBrand,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  isVoice ? 'Try voice search' : 'Hold near the music',
                  style: type.headline,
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
                FilledButton(
                  onPressed: () =>
                      onResult(isVoice ? 'Mira Sol' : 'Corazón Neón'),
                  child: Text(
                    isVoice
                        ? 'Search "Mira Sol"'
                        : 'Match "Corazón Neón"',
                  ),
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
