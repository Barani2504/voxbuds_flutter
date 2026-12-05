import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

/// Vibe Status viewer & composer matching React `src/dcYiow1yT3R7ghSKdgtjSc.frame`.
///
/// Opens in composer mode when [who] == `'me'`, or story-viewer mode with
/// segmented 6-second auto-advance bars, hold-to-pause, song snippet bar,
/// quick reactions, and reply input for friends.
class VibeStatusScreen extends ConsumerStatefulWidget {
  /// Creates a [VibeStatusScreen].
  const new({required this.who, super.key});

  /// Friend ID (`'f1'`, `'f2'`, ...) or `'me'` for composing.
  final String who;

  @override
  ConsumerState<VibeStatusScreen> createState() => _VibeStatusScreenState();
}

class _VibeStatusScreenState extends ConsumerState<VibeStatusScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _storyProgress;
  final TextEditingController _replyController = TextEditingController();
  final TextEditingController _composeTextController = TextEditingController();

  late int _friendIndex;
  int _storyIndex = 0;
  String? _selectedReaction;
  String _composeKind = 'Song';
  String _composeMood = 'Nocturnal';
  bool _recordingVoice = false;

  static const _kinds = ['Song', 'Mood', 'Photo', 'Text', 'Voice'];
  static const _moods = [
    'Nocturnal',
    'Euphoric',
    'Mellow',
    'Driving',
    'Dreamy',
  ];
  static const _reactions = ['🔥', '💜', '🙌', '😭', '🪩'];

  @override
  void initState() {
    super.initState();
    _friendIndex = _friendIds
        .indexOf(widget.who)
        .clamp(0, _friendIds.length - 1);
    _storyProgress =
        AnimationController(vsync: this, duration: const Duration(seconds: 6))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              _nextStory();
            }
          });

    if (widget.who != 'me' && !isFlutterTestEnv) {
      _storyProgress.forward(from: 0);
    }
  }

  static const _friendIds = ['f1', 'f2', 'f3', 'f4'];

  @override
  void dispose() {
    _storyProgress.dispose();
    _replyController.dispose();
    _composeTextController.dispose();
    super.dispose();
  }

  void _nextStory() {
    setState(() {
      if (_storyIndex < 1) {
        _storyIndex++;
      } else if (_friendIndex < _friendIds.length - 1) {
        _friendIndex++;
        _storyIndex = 0;
      } else {
        context.pop();
        return;
      }
      _selectedReaction = null;
    });
    if (!isFlutterTestEnv) {
      _storyProgress.forward(from: 0);
    }
  }

  void _prevStory() {
    setState(() {
      if (_storyIndex > 0) {
        _storyIndex--;
      } else if (_friendIndex > 0) {
        _friendIndex--;
        _storyIndex = 0;
      }
      _selectedReaction = null;
    });
    if (!isFlutterTestEnv) {
      _storyProgress.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isComposer = widget.who == 'me';
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: isComposer ? _buildComposer(context) : _buildViewer(context),
      ),
    );
  }

  Widget _buildViewer(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);

    final friendId = _friendIds[_friendIndex];
    final friend = catalog.friendById(friendId);
    final song = catalog.songById(
      friend.listeningSongId ?? catalog.songs[_friendIndex].id,
    );
    final artist = catalog.artistById(song.artistId);

    return GestureDetector(
      onLongPressStart: (_) => _storyProgress.stop(),
      onLongPressEnd: (_) {
        if (!isFlutterTestEnv) {
          _storyProgress.forward();
        }
      },
      onTapUp: (details) {
        final w = MediaQuery.sizeOf(context).width;
        if (details.localPosition.dx < w / 3) {
          _prevStory();
        } else {
          _nextStory();
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          fit: StackFit.expand,
          children: [
            SonicFingerprintArt(
              seedId: '${song.albumId}_$_storyIndex',
              size: 600,
              radius: 0,
            ),
            ColoredBox(color: Colors.black.withValues(alpha: 0.36)),
            Column(
              children: [
                // Top progress bars
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                  child: Row(
                    children: [
                      for (var i = 0; i < 2; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              height: 3,
                              color: Colors.white.withValues(alpha: 0.25),
                              child: AnimatedBuilder(
                                animation: _storyProgress,
                                builder: (context, _) {
                                  final v = i < _storyIndex
                                      ? 1.0
                                      : i == _storyIndex
                                      ? _storyProgress.value
                                      : 0.0;
                                  return FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: v.clamp(0.0, 1.0),
                                    child: const ColoredBox(
                                      color: Colors.white,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      VoxAvatar(
                        name: friend.name,
                        color: friend.crew.color,
                        size: 38,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              friend.name,
                              style: type.bodyStrong.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              _storyIndex == 0 ? '14m ago' : '2h ago',
                              style: type.caption.copyWith(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close vibe status',
                        onPressed: () => context.pop(),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Story centerpiece
                if (_storyIndex == 0)
                  Column(
                    children: [
                      SonicFingerprintArt(
                        seedId: song.albumId,
                        size: 220,
                        radius: 28,
                        showShadow: true,
                      ),
                      const SizedBox(height: 18),
                      VoxGlass.pill(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        child: Text(
                          'Now playing',
                          style: type.caption.copyWith(color: VoxPalette.cyan),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        song.title,
                        textAlign: TextAlign.center,
                        style: type.title.copyWith(color: Colors.white),
                      ),
                      Text(
                        artist.name,
                        style: type.body.copyWith(
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      children: [
                        Text(
                          'feeling',
                          style: type.body.copyWith(
                            color: Colors.white.withValues(alpha: 0.70),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Midnight Violet',
                          textAlign: TextAlign.center,
                          style: type.display.copyWith(
                            fontSize: 44,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),

                const Spacer(),

                // Floating song snippet bar
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.48),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    children: [
                      SonicFingerprintArt(
                        seedId: song.albumId,
                        size: 44,
                        radius: 10,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.bodyStrong.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              artist.name,
                              style: type.caption.copyWith(
                                color: Colors.white.withValues(alpha: 0.70),
                              ),
                            ),
                          ],
                        ),
                      ),
                      VoxEqualizer(playing: playerState.playing),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Add to queue',
                        onPressed: () => playerController.addToQueue(song),
                        icon: const Icon(
                          Icons.playlist_add,
                          color: Colors.white,
                        ),
                      ),
                      PressSquish(
                        onTap: () => unawaited(playerController.playSong(song)),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow,
                            color: Color(0xFF0B0B12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Quick reaction row
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final emoji in _reactions)
                      GestureDetector(
                        onTap: () {
                          setState(() => _selectedReaction = emoji);
                          playerController.notify(
                            'Reacted $emoji to ${friend.name}',
                          );
                        },
                        child: AnimatedScale(
                          scale: _selectedReaction == emoji ? 1.18 : 1.0,
                          duration: const Duration(milliseconds: 160),
                          child: Container(
                            width: 40,
                            height: 40,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _selectedReaction == emoji
                                  ? Colors.white.withValues(alpha: 0.24)
                                  : Colors.black.withValues(alpha: 0.35),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 18),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Reply bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.24),
                            ),
                          ),
                          child: TextField(
                            controller: _replyController,
                            style: type.body.copyWith(color: Colors.white),
                            decoration: InputDecoration(
                              hintText:
                                  'Reply to ${friend.name.split(' ').first}...',
                              hintStyle: type.caption.copyWith(
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PressSquish(
                        onTap: () {
                          final txt = _replyController.text.trim();
                          if (txt.isNotEmpty) {
                            _replyController.clear();
                            playerController.notify(
                              'Sent reply to ${friend.name}',
                            );
                            context.pop();
                          }
                        },
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: colors.auroraButtonGradient,
                          ),
                          child: const Icon(
                            Icons.send,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);
    final currentSong = playerState.currentSong;

    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SonicFingerprintArt(
            seedId: currentSong?.albumId ?? 'mood',
            imageUrl: currentSong?.effectiveThumbnailUrl,
            size: 600,
            radius: 0,
          ),
          ColoredBox(color: Colors.black.withValues(alpha: 0.48)),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 14, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                    Expanded(
                      child: Text(
                        'New Vibe Status',
                        style: type.sectionTitle.copyWith(color: Colors.white),
                      ),
                    ),
                    VoxGlass.pill(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.visibility_outlined,
                            size: 15,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Buds',
                            style: type.caption.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (_composeKind == 'Song') ...[
                SonicFingerprintArt(
                  seedId: currentSong?.albumId ?? 'mood',
                  imageUrl: currentSong?.effectiveThumbnailUrl,
                  size: 196,
                  radius: 26,
                  showShadow: true,
                ),
                const SizedBox(height: 16),
                Text(
                  currentSong?.title ?? 'No track playing',
                  style: type.title.copyWith(color: Colors.white),
                ),
                Text(
                  'Sharing what is playing now',
                  style: type.caption.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ] else if (_composeKind == 'Mood') ...[
                Text(
                  'feeling',
                  style: type.body.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _composeMood,
                  style: type.display.copyWith(
                    fontSize: 44,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final mood in _moods)
                      ChoiceChip(
                        label: Text(mood),
                        selected: _composeMood == mood,
                        onSelected: (_) => setState(() => _composeMood = mood),
                      ),
                  ],
                ),
              ] else if (_composeKind == 'Voice') ...[
                GestureDetector(
                  onTap: () =>
                      setState(() => _recordingVoice = !_recordingVoice),
                  child: AnimatedScale(
                    scale: _recordingVoice ? 1.12 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _recordingVoice
                            ? null
                            : colors.auroraButtonGradient,
                        color: _recordingVoice ? VoxPalette.magenta : null,
                      ),
                      child: const Icon(
                        Icons.mic,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _recordingVoice
                      ? 'Recording clip...'
                      : 'Tap to record 10s vibe',
                  style: type.bodyStrong.copyWith(color: Colors.white),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: TextField(
                    controller: _composeTextController,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    style: type.title.copyWith(
                      color: Colors.white,
                      fontSize: 28,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Write your vibe...',
                      hintStyle: type.title.copyWith(
                        color: Colors.white.withValues(alpha: 0.45),
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0B12).withValues(alpha: 0.88),
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    VoxPills<String>(
                      items: _kinds,
                      value: _composeKind,
                      labelOf: (k) => k,
                      onChanged: (k) => setState(() => _composeKind = k),
                    ),
                    const SizedBox(height: 12),
                    VoxAuroraButton(
                      label: 'Post Vibe Status',
                      expand: true,
                      onPressed: () {
                        playerController.notify(
                          'Posted your $_composeKind vibe',
                        );
                        context.pop();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
