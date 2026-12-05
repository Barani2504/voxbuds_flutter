import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

/// Explore discovery hub matching React `src/mGYhpAzpwTvz1KXyn6Bv17.frame`:
/// Human-made filter, search trigger bar, Describe-it prompt mix builder,
/// Discovery Dial, Artist Bridge Builder, tilted-art genre cards, and Channels.
class ExploreScreen extends ConsumerStatefulWidget {
  /// Creates an [ExploreScreen].
  const new({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final TextEditingController _promptController = TextEditingController();
  String? _builtPrompt;
  double _dial = 35;
  bool _humanOnly = false;
  String _fromArtistId = 'a1';
  String _toArtistId = 'a2';
  String? _openChannelId = 'ch1';
  final Set<String> _followedChannels = {'ch1'};
  final Map<String, int> _channelPollVotes = {};
  List<Song> _remoteMix = const [];

  static const _suggestions = [
    'rainy tram ride, hopeful',
    'late night neon drive',
    'Arijit Singh T-Series romantic',
    'sunday coffee lo-fi',
  ];

  void _buildMixForPrompt(String prompt) {
    final clean = prompt.trim();
    if (clean.isEmpty) return;
    setState(() => _builtPrompt = clean);
    unawaited(
      ref.read(catalogRepositoryProvider).searchYouTube(clean).then((found) {
        if (!mounted || _builtPrompt != clean || found.isEmpty) return;
        setState(() => _remoteMix = found.take(5).toList());
      }),
    );
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  List<Song> _describeMix(String prompt, List<Song> pool) {
    final q = prompt.toLowerCase();
    final scored = pool.map((s) {
      var score = 0;
      if (q.contains('rain') || q.contains('lo-fi') || q.contains('coffee')) {
        if (s.bpm < 105) score += 3;
      }
      if (q.contains('drive') || q.contains('neon') || q.contains('night')) {
        if (s.bpm >= 105 && s.bpm <= 130) score += 3;
      }
      if (q.contains('energy') || q.contains('126') || q.contains('gym')) {
        if (s.bpm >= 120) score += 4;
      }
      if (s.title.toLowerCase().contains(q.split(' ').first)) score += 2;
      return (s, score);
    }).toList()..sort((a, b) => b.$2.compareTo(a.$2));
    return scored.map((e) => e.$1).take(5).toList();
  }

  List<Song> _buildBridge(List<Song> pool) {
    final fromSong = pool.firstWhere(
      (s) => s.artistId == _fromArtistId,
      orElse: () => pool.first,
    );
    final toSong = pool.firstWhere(
      (s) => s.artistId == _toArtistId,
      orElse: () => pool.last,
    );
    final sorted = [...pool]..sort((a, b) => a.bpm.compareTo(b.bpm));
    final mids = sorted
        .where((s) => s.id != fromSong.id && s.id != toSong.id)
        .take(3)
        .toList();
    return [fromSong, ...mids, if (toSong.id != fromSong.id) toSong];
  }

  String _dialLabel(double v) {
    if (v < 25) return 'Your comfort zone';
    if (v < 50) return 'Close to home';
    if (v < 75) return 'Somewhere new';
    return 'Deep unknown';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final player = ref.read(playerControllerProvider.notifier);
    final liveFeed = ref.watch(liveCatalogProvider).value ?? const <Song>[];
    final seenIds = <String>{};
    final combinedSongs = <Song>[
      for (final s in [...liveFeed, ...catalog.songs])
        if (seenIds.add(s.id)) s,
    ];

    final pool = _humanOnly
        ? combinedSongs.where((s) => !s.id.endsWith('9')).toList()
        : combinedSongs;
    final localMix = _builtPrompt == null
        ? const <Song>[]
        : _describeMix(_builtPrompt!, pool);
    final mix = _remoteMix.isNotEmpty && _builtPrompt != null
        ? _remoteMix
        : localMix;
    final sortedPool = [...pool]..sort((a, b) => b.bpm.compareTo(a.bpm));
    final maxStart = math.max(0, sortedPool.length - 4);
    final dialStart = ((_dial / 100) * maxStart).round().clamp(0, maxStart);
    final dialPicks = sortedPool.skip(dialStart).take(4).toList();
    final bridge = _buildBridge(pool);
    final artists = catalog.artists;
    if (artists.length >= 2 && _fromArtistId == _toArtistId) {
      _toArtistId = artists[1].id;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 132),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Explore',
                    style: type.display.copyWith(fontSize: 30),
                  ),
                ),
                Icon(
                  Icons.verified_outlined,
                  size: 18,
                  color: _humanOnly ? colors.cyan : colors.muted,
                ),
                const SizedBox(width: 6),
                Text(
                  'Human-made only',
                  style: type.caption.copyWith(color: colors.muted),
                ),
                const SizedBox(width: 8),
                VoxToggle(
                  value: _humanOnly,
                  semanticLabel: 'Human-made only',
                  onChanged: (v) {
                    setState(() => _humanOnly = v);
                    player.notify(
                      v
                          ? 'Showing human-made music only'
                          : 'Showing everything',
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            PressSquish(
              onTap: () => context.push('/search'),
              child: VoxGlass.pill(
                darkOverlay: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 19, color: colors.faint),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Artists, songs, Buds, channels',
                        style: type.body.copyWith(color: colors.faint),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            if (liveFeed.isNotEmpty) ...[
              VoxSectionHeader(
                title: 'Top Charts · Global & India',
                subtitle: 'Tap any track to stream instantly',
                actionLabel: 'Search',
                onAction: () => context.push('/search'),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 174,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: liveFeed.take(16).length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final song = liveFeed[index];
                    final artist = catalog.artistById(song.artistId);
                    return PressSquish(
                      onTap: () => unawaited(
                        player.playSong(
                          song,
                          contextIds: liveFeed.map((s) => s.id).toList(),
                          contextName: 'Top Charts · Global & India',
                        ),
                      ),
                      child: SizedBox(
                        width: 128,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SonicFingerprintArt(
                              seedId: song.albumId,
                              imageUrl: song.effectiveThumbnailUrl,
                              size: 120,
                              radius: 16,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.bodyStrong.copyWith(fontSize: 13),
                            ),
                            Text(
                              artist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.caption.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 22),
            ],

            // Describe it card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: colors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Describe it', style: type.title),
                  const SizedBox(height: 4),
                  Text(
                    'Say what it should feel like. We’ll build the mix.',
                    style: type.caption.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: colors.raised,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _promptController,
                            maxLines: 2,
                            minLines: 2,
                            style: type.body,
                            decoration: InputDecoration(
                              hintText: 'rainy tram ride, a bit hopeful, no sad piano',
                              hintStyle: type.body.copyWith(
                                color: colors.faint,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 6,
                              ),
                            ),
                            onSubmitted: (v) {
                              if (v.trim().isNotEmpty) {
                                _buildMixForPrompt(v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        VoxAuroraButton(
                          label: 'Build',
                          icon: Icons.auto_awesome,
                          height: 42,
                          horizontalPadding: 14,
                          onPressed: () {
                            final q = _promptController.text.trim();
                            if (q.isEmpty) {
                              _promptController.text = _suggestions.first;
                              _buildMixForPrompt(_suggestions.first);
                            } else {
                              _buildMixForPrompt(q);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final s in _suggestions) ...[
                          PressSquish(
                            onTap: () {
                              _promptController.text = s;
                              _buildMixForPrompt(s);
                            },
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: colors.line),
                              ),
                              child: Text(
                                s,
                                style: type.caption.copyWith(
                                  color: colors.muted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: VoxMotionCurves.easeOut,
                    child: _builtPrompt == null
                        ? const SizedBox.shrink()
                        : Column(
                            children: [
                              const SizedBox(height: 16),
                              Divider(color: colors.line, height: 1),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '“$_builtPrompt”',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: type.sectionTitle,
                                        ),
                                        Text(
                                          '${mix.length} songs · synth · nocturnal',
                                          style: type.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  PressSquish(
                                    onTap: () {
                                      final prompt = _builtPrompt;
                                      if (mix.isEmpty || prompt == null) return;
                                      unawaited(
                                        player.playSong(
                                          mix.first,
                                          contextIds: mix
                                              .map((s) => s.id)
                                              .toList(),
                                          contextName: prompt,
                                        ),
                                      );
                                    },
                                    child: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: colors.ink,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.play_arrow,
                                        color: colors.bg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              for (var i = 0; i < mix.length; i++)
                                VoxStagger(
                                  index: i,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () {
                                      final prompt = _builtPrompt;
                                      if (prompt == null) return;
                                      unawaited(
                                        player.playSong(
                                          mix[i],
                                          contextIds: mix
                                              .map((s) => s.id)
                                              .toList(),
                                          contextName: prompt,
                                        ),
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      child: Row(
                                        children: [
                                          SonicFingerprintArt(
                                            seedId: mix[i].albumId,
                                            imageUrl:
                                                mix[i].effectiveThumbnailUrl,
                                            size: 44,
                                            radius: 10,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  mix[i].title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: type.body,
                                                ),
                                                Text(
                                                  catalog
                                                      .artistById(
                                                        mix[i].artistId,
                                                      )
                                                      .name,
                                                  style: type.caption,
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            formatTrackSeconds(
                                              mix[i].durationSeconds,
                                            ),
                                            style: type.caption.copyWith(
                                              color: colors.faint,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Discovery Dial
            Text('Discovery Dial', style: type.sectionTitle),
            Text('Turn from familiar towards the unknown', style: type.caption),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: colors.line),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _dialLabel(_dial),
                        style: type.bodyStrong.copyWith(color: colors.link),
                      ),
                      Text('${_dial.round()}%', style: type.numeric),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: VoxPalette.violet,
                      inactiveTrackColor: colors.line,
                      thumbColor: Colors.white,
                      trackHeight: 4,
                    ),
                    child: Slider(
                      value: _dial,
                      max: 100,
                      onChanged: (v) => setState(() => _dial = v),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final s in dialPicks)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => unawaited(
                  player.playSong(
                    s,
                    contextIds: dialPicks.map((x) => x.id).toList(),
                    contextName: 'Discovery Dial',
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SonicFingerprintArt(
                        seedId: s.albumId,
                        imageUrl: s.effectiveThumbnailUrl,
                        size: 42,
                        radius: 10,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.title, style: type.body),
                            Text(
                              catalog.artistById(s.artistId).name,
                              style: type.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 28),

            // Bridge Builder
            Text('Bridge Builder', style: type.sectionTitle),
            Text(
              'A path of songs from one artist to another',
              style: type.caption,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ArtistDropdownPill(
                    label: 'From',
                    value: _fromArtistId,
                    artists: artists,
                    onChanged: (v) => setState(() => _fromArtistId = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: colors.faint,
                  ),
                ),
                Expanded(
                  child: _ArtistDropdownPill(
                    label: 'To',
                    value: _toArtistId,
                    artists: artists,
                    onChanged: (v) => setState(() => _toArtistId = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < bridge.length; i++)
              InkWell(
                onTap: () => unawaited(
                  player.playSong(
                    bridge[i],
                    contextIds: bridge.map((x) => x.id).toList(),
                    contextName: 'Bridge',
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: i == 0 || i == bridge.length - 1
                              ? const LinearGradient(
                                  colors: VoxPalette.auroraCyanStops,
                                )
                              : null,
                          color: i == 0 || i == bridge.length - 1
                              ? null
                              : colors.line,
                        ),
                      ),
                      const SizedBox(width: 12),
                      SonicFingerprintArt(
                        seedId: bridge[i].albumId,
                        imageUrl: bridge[i].effectiveThumbnailUrl,
                        size: 38,
                        radius: 10,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bridge[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.body,
                            ),
                            Text(
                              '${catalog.artistById(bridge[i].artistId).name} · ${bridge[i].bpm} bpm',
                              style: type.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: PressSquish(
                onTap: () {
                  if (bridge.isEmpty) return;
                  unawaited(
                    player.playSong(
                      bridge.first,
                      contextIds: bridge.map((x) => x.id).toList(),
                      contextName: 'Bridge',
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.raised,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.play_arrow, size: 16, color: colors.ink),
                      const SizedBox(width: 6),
                      Text('Play the bridge', style: type.bodyStrong),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),

            // Browse by genre
            const VoxSectionHeader(
              title: 'Browse by genre',
              subtitle: 'Global & Indian genres',
              actionLabel: null,
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: catalog.genres.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.15,
              ),
              itemBuilder: (context, index) {
                final genre = catalog.genres[index];
                final bg = Color.lerp(
                  genre.color,
                  const Color(0xFF0B0B12),
                  0.22,
                )!;
                return VoxStagger(
                  index: index,
                  child: PressSquish(
                    onTap: () => context.push(
                      '/search?q=${Uri.encodeComponent(genre.name)}',
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        color: bg,
                        padding: const EdgeInsets.all(14),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Text(
                              genre.name,
                              style: type.sectionTitle.copyWith(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                            ),
                            Positioned(
                              right: -14,
                              bottom: -18,
                              child: Transform.rotate(
                                angle: 0.31,
                                child: Opacity(
                                  opacity: 0.85,
                                  child: SonicFingerprintArt(
                                    seedId: genre.name,
                                    size: 56,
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
                  ),
                );
              },
            ),
            const SizedBox(height: 28),

            // Channels
            Text('Channels', style: type.sectionTitle),
            Text(
              'Artists and curators post, you listen and vote',
              style: type.caption,
            ),
            const SizedBox(height: 10),
            for (final ch in _channels)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: colors.line)),
                ),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: SonicFingerprintArt(
                        seedId: ch.id,
                        size: 42,
                        radius: 12,
                      ),
                      title: Text(ch.title, style: type.bodyStrong),
                      subtitle: Text(ch.subtitle, style: type.caption),
                      trailing: PressSquish(
                        onTap: () {
                          setState(() {
                            if (_followedChannels.contains(ch.id)) {
                              _followedChannels.remove(ch.id);
                            } else {
                              _followedChannels.add(ch.id);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: _followedChannels.contains(ch.id)
                                ? colors.raised
                                : colors.ink,
                          ),
                          child: Text(
                            _followedChannels.contains(ch.id)
                                ? 'Following'
                                : 'Follow',
                            style: type.caption.copyWith(
                              color: _followedChannels.contains(ch.id)
                                  ? colors.ink
                                  : colors.bg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      onTap: () => setState(() {
                        _openChannelId = _openChannelId == ch.id ? null : ch.id;
                      }),
                    ),
                    if (_openChannelId == ch.id)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: colors.line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(ch.postText, style: type.body),
                              const SizedBox(height: 10),
                              SingingWave(
                                activeColor: VoxPalette.cyan,
                                inactiveColor: colors.line,
                                progress: 0.42,
                                seed: ch.id.hashCode,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  for (
                                    var i = 0;
                                    i < ch.pollOptions.length;
                                    i++
                                  )
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          right: i == 0 ? 8 : 0,
                                        ),
                                        child: PressSquish(
                                          onTap: () => setState(
                                            () => _channelPollVotes[ch.id] = i,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 9,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  _channelPollVotes[ch.id] == i
                                                  ? VoxPalette.violet
                                                        .withValues(alpha: 0.25)
                                                  : colors.raised,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color:
                                                    _channelPollVotes[ch.id] ==
                                                        i
                                                    ? VoxPalette.lavender
                                                    : colors.line,
                                              ),
                                            ),
                                            child: Text(
                                              ch.pollOptions[i],
                                              textAlign: TextAlign.center,
                                              style: type.caption.copyWith(
                                                color: colors.ink,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ArtistDropdownPill extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.artists,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<Artist> artists;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.line),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          dropdownColor: colors.raised,
          style: type.bodyStrong,
          items: [
            for (final a in artists)
              DropdownMenuItem<String>(
                value: a.id,
                child: Text(
                  '$label: ${a.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.caption.copyWith(color: colors.ink),
                ),
              ),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
      ),
    );
  }
}

class _ChannelItem {
  const new({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.postText,
    required this.pollOptions,
  });

  final String id;
  final String title;
  final String subtitle;
  final String postText;
  final List<String> pollOptions;
}

const List<_ChannelItem> _channels = [
  _ChannelItem(
    id: 'ch1',
    title: 'Nova Lux Studio Feed',
    subtitle: '42.1K members · 3 new drops',
    postText: 'Recorded the rainy bridge vocal in one take at 2 AM.',
    pollOptions: ['Release demo', 'Keep acoustic'],
  ),
  _ChannelItem(
    id: 'ch2',
    title: 'Late Night Curators',
    subtitle: '18.4K members · Live poll',
    postText: 'Friday Midnight listening party theme?',
    pollOptions: ['Synthwave', 'Ambient dub'],
  ),
];
