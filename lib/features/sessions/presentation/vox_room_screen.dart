import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/sessions/domain/session_models.dart';
import 'package:voxbuds/features/sessions/domain/session_sync_engine.dart';
import 'package:voxbuds/features/sessions/presentation/controllers/sessions_controller.dart';

/// Full-screen live listening room aligned to React `VoxRoom` (`doS1CdQ5L673qLPtomtkwe.frame`):
/// `VoxMeshBackground`, full-bleed radial Pass-the-Aux orbit around `SongArt` +
/// `AUX` badge, Sync Room leaning `PresenceOrb` row + 32-bar `VoxVisualizer`,
/// crisp white Play/Pause orb + 5 emoji reaction pills with floating upward
/// reaction animations, voted queue, and full `Room chat`.
class VoxRoomScreen extends ConsumerStatefulWidget {
  /// Creates a [VoxRoomScreen].
  const new({required this.sessionId, super.key});

  /// Canonical room ID (`sl2`, `sl3`, or created session ID).
  final String sessionId;

  @override
  ConsumerState<VoxRoomScreen> createState() => _VoxRoomScreenState();
}

class _VoxRoomScreenState extends ConsumerState<VoxRoomScreen> {
  final TextEditingController _chatController = TextEditingController();
  int _reactionPulse = 0;
  String? _floatingEmoji;

  @override
  void initState() {
    super.initState();
    _joinCurrentRoom();
  }

  @override
  void didUpdateWidget(VoxRoomScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionId != widget.sessionId) {
      _joinCurrentRoom();
    }
  }

  void _joinCurrentRoom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(sessionsControllerProvider.notifier)
            .joinRoom(widget.sessionId),
      );
    });
  }

  @override
  void dispose() {
    _chatController.dispose();
    super.dispose();
  }

  void _sendReaction(String emoji) {
    setState(() {
      _reactionPulse++;
      _floatingEmoji = emoji;
    });
    unawaited(
      ref
          .read(sessionsControllerProvider.notifier)
          .sendRoomMessage('Reacted $emoji'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final engine = ref.watch(sessionSyncEngineProvider);
    final repo = ref.watch(sessionRepositoryProvider);
    final roomState = ref.watch(sessionsControllerProvider);
    final session = roomState.activeSession;

    if (session == null) {
      return Scaffold(
        backgroundColor: colors.bg,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final hostCrew = CrewIdentity.forUserId(session.hostUid);
    final song = catalog.songById(session.state.trackId);
    final artist = catalog.artistById(song.artistId);
    final album = catalog.albumById(song.albumId);
    final isHostOrDj = session.hostUid == 'me' || session.state.djUid == 'me';
    final decision = roomState.lastDecision;
    final serverNowMs = repo.serverNowMs();
    final remainingTurnSec =
        (engine.remainingTurnMs(session: session, serverNowMs: serverNowMs) /
                1000)
            .ceil();

    final syncLabel = switch (decision?.kind) {
      SyncActionKind.pauseSourceMismatch => 'Source mismatch',
      SyncActionKind.trackUnavailable => 'Track fallback',
      SyncActionKind.hardSeek => 'Seeking into sync',
      SyncActionKind.nudgeSpeed =>
        'Nudging ${roomState.appliedSpeed.toStringAsFixed(2)}x',
      _ => 'In sync (${decision?.driftMs ?? 0} ms)',
    };

    return Scaffold(
      backgroundColor: colors.bg,
      body: VoxMeshBackground(
        palette: album.crewColors.map((c) => c.color).toList(),
        child: SafeArea(
          child: Column(
            children: [
              _RoomTopBar(
                session: session,
                hostCrew: hostCrew,
                syncLabel: syncLabel,
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/sessions');
                  }
                },
                onLeave: () async {
                  await ref
                      .read(sessionsControllerProvider.notifier)
                      .leaveCurrentRoom();
                  if (context.mounted) context.go('/sessions');
                },
                onSimulateHostDrop: () => ref
                    .read(sessionsControllerProvider.notifier)
                    .claimHostForDemo(),
                onToggleSourceMismatch: () {
                  ref
                      .read(sessionsControllerProvider.notifier)
                      .setLocalSourceId(
                        roomState.localSourceId == 'voxbuds_catalog_v1'
                            ? 'external_preview_source'
                            : 'voxbuds_catalog_v1',
                      );
                },
              ),
              if (roomState.bannerMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                  child: VoxGlass(
                    borderRadius: 16,
                    tintColor: VoxPalette.amber.withValues(alpha: 0.16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: VoxPalette.amber,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            roomState.bannerMessage!,
                            style: type.caption.copyWith(color: colors.ink),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    voxHorizontalInset(
                      context,
                      minPadding: 18,
                      maxWidth: 680,
                    ),
                    6,
                    voxHorizontalInset(
                      context,
                      minPadding: 18,
                      maxWidth: 680,
                    ),
                    20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (session.mode == SessionMode.passTheAux)
                        _PassTheAuxStage(
                          session: session,
                          songId: song.albumId,
                          songShapeIndex: album.shapeIndex,
                          songPalette: album.crewColors
                              .map((c) => c.color)
                              .toList(),
                          songImageUrl: song.effectiveThumbnailUrl,
                          songTitle: song.title,
                          artistName: artist.name,
                          remainingSeconds: remainingTurnSec,
                          pulse: _reactionPulse,
                          songTitles: {
                            for (final s in catalog.songs) s.id: s.title,
                          },
                          songBpms: {
                            for (final s in catalog.songs) s.id: s.bpm,
                          },
                          songArtists: {
                            for (final s in catalog.songs)
                              s.id: catalog.artistById(s.artistId).name,
                          },
                          songAlbums: {
                            for (final s in catalog.songs) s.id: s.albumId,
                          },
                          onPickTrack: (songId) => ref
                              .read(sessionsControllerProvider.notifier)
                              .hostPlayTrack(songId),
                          onPassAux: () => ref
                              .read(sessionsControllerProvider.notifier)
                              .passAuxNow(),
                        )
                      else
                        _SyncRoomStage(
                          session: session,
                          songTitle: song.title,
                          artistName: artist.name,
                          albumId: song.albumId,
                          isHostOrDj: isHostOrDj,
                          pulse: _reactionPulse,
                          songsById: {
                            for (final s in catalog.songs) s.id: s.title,
                          },
                          onTogglePlay: () => ref
                              .read(sessionsControllerProvider.notifier)
                              .toggleHostPlayPause(),
                          onSkip: () => ref
                              .read(sessionsControllerProvider.notifier)
                              .hostPlayTrack(),
                          onToggleVote: (songId) => ref
                              .read(sessionsControllerProvider.notifier)
                              .toggleVote(songId),
                          onAddTrack: () => _openAddTrackSheet(context),
                        ),
                      const SizedBox(height: 16),

                      // Progress bar + Play/Pause + 5 emoji reaction pills
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: Stack(
                          children: [
                            Container(height: 5, color: colors.line),
                            FractionallySizedBox(
                              widthFactor: 0.36,
                              child: Container(
                                height: 5,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: VoxPalette.auroraCyanStops,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          PressSquish(
                            onTap: () => ref
                                .read(sessionsControllerProvider.notifier)
                                .toggleHostPlayPause(),
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: colors.ink,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                session.state.playing
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                color: colors.bg,
                                size: 26,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final emoji in const [
                                    '🔥',
                                    '💜',
                                    '🙌',
                                    '😭',
                                    '🕺',
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: PressSquish(
                                        onTap: () => _sendReaction(emoji),
                                        child: Semantics(
                                          label: emoji,
                                          button: true,
                                          child: Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: colors.surface,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: colors.line,
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: _buildReactionGlyph(emoji),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_floatingEmoji != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey(_reactionPulse),
                            tween: Tween(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 520),
                            builder: (context, t, child) {
                              return Opacity(
                                opacity: (1.0 - t * 0.4).clamp(0.0, 1.0),
                                child: Transform.translate(
                                  offset: Offset(0, -14 * t),
                                  child: child,
                                ),
                              );
                            },
                            child: Text(
                              'Sent $_floatingEmoji to the room',
                              style: type.caption.copyWith(color: colors.cyan),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),

                      // Room chat
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: colors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Room chat', style: type.bodyStrong),
                            const SizedBox(height: 10),
                            for (final msg in session.messages.reversed.take(6))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    VoxAvatar(
                                      name: msg.senderName,
                                      color: CrewIdentity.forUserId(
                                        msg.senderId,
                                      ).color,
                                      size: 28,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            msg.senderName,
                                            style: type.caption.copyWith(
                                              color: colors.muted,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                          Text(
                                            msg.text,
                                            style: type.body.copyWith(
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.raised,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: colors.line),
                                    ),
                                    child: TextField(
                                      controller: _chatController,
                                      style: type.body,
                                      decoration: InputDecoration(
                                        hintText: 'Message the room...',
                                        hintStyle: type.caption,
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                PressSquish(
                                  onTap: () {
                                    final txt = _chatController.text.trim();
                                    if (txt.isEmpty) return;
                                    _chatController.clear();
                                    unawaited(
                                      ref
                                          .read(
                                            sessionsControllerProvider.notifier,
                                          )
                                          .sendRoomMessage(txt),
                                    );
                                  },
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: colors.auroraButtonGradient,
                                    ),
                                    child: const Icon(
                                      Icons.send,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddTrackSheet(BuildContext context) async {
    final catalog = ref.read(catalogRepositoryProvider);
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final type = ctx.voxType;
        return Padding(
          padding: const EdgeInsets.all(16),
          child: VoxGlass.surface(
            borderRadius: 24,
            scrimOpacity: 0.92,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Queue next track', style: type.title),
                const SizedBox(height: 10),
                for (final song in catalog.songs.take(5))
                  ListTile(
                    leading: SonicFingerprintArt(
                      seedId: song.albumId,
                      size: 40,
                      radius: 10,
                    ),
                    title: Text(song.title, style: type.bodyStrong),
                    subtitle: Text(
                      catalog.artistById(song.artistId).name,
                      style: type.caption,
                    ),
                    onTap: () => Navigator.of(ctx).pop(song.id),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null) {
      await ref.read(sessionsControllerProvider.notifier).queueTrack(selected);
    }
  }
}

class _RoomTopBar extends StatelessWidget {
  const new({
    required this.session,
    required this.hostCrew,
    required this.syncLabel,
    required this.onBack,
    required this.onLeave,
    required this.onSimulateHostDrop,
    required this.onToggleSourceMismatch,
  });

  final LiveSessionSnapshot session;
  final CrewIdentity hostCrew;
  final String syncLabel;
  final VoidCallback onBack;
  final VoidCallback onLeave;
  final VoidCallback onSimulateHostDrop;
  final VoidCallback onToggleSourceMismatch;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final hostName = session.hostParticipant?.name ?? session.hostUid;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: onBack,
            icon: const Icon(Icons.keyboard_arrow_down, size: 28),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.sectionTitle,
                ),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: VoxPalette.cyan,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '$hostName · $syncLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.caption.copyWith(
                          fontSize: 12,
                          color: colors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Room options',
            onSelected: (value) {
              if (value == 'drop') onSimulateHostDrop();
              if (value == 'source') onToggleSourceMismatch();
              if (value == 'leave') onLeave();
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'drop',
                child: Text('Simulate host disconnect'),
              ),
              PopupMenuItem(
                value: 'source',
                child: Text('Toggle MusicSource match'),
              ),
              PopupMenuItem(value: 'leave', child: Text('Leave room')),
            ],
          ),
        ],
      ),
    );
  }
}

class _PassTheAuxStage extends StatelessWidget {
  const new({
    required this.session,
    required this.songId,
    required this.songShapeIndex,
    required this.songPalette,
    required this.songImageUrl,
    required this.songTitle,
    required this.artistName,
    required this.remainingSeconds,
    required this.pulse,
    required this.songTitles,
    required this.songBpms,
    required this.songArtists,
    required this.songAlbums,
    required this.onPickTrack,
    required this.onPassAux,
  });

  final LiveSessionSnapshot session;
  final String songId;
  final int songShapeIndex;
  final List<Color> songPalette;
  final String songImageUrl;
  final String songTitle;
  final String artistName;
  final int remainingSeconds;
  final int pulse;
  final Map<String, String> songTitles;
  final Map<String, int> songBpms;
  final Map<String, String> songArtists;
  final Map<String, String> songAlbums;
  final ValueChanged<String> onPickTrack;
  final VoidCallback onPassAux;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final participants = session.onlineParticipants;
    final activeDjName = session.djParticipant?.name ?? session.state.djUid;
    final isMyTurn = session.state.djUid == 'me';

    return Column(
      children: [
        // Radial orbital stage matching React VoxRoom (with clearance for bottom participant label)
        SizedBox(
          height: 286,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final center = Offset(
                constraints.maxWidth / 2,
                constraints.maxHeight / 2,
              );
              const radius = 94.0;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: Container(
                      width: radius * 2,
                      height: radius * 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.line),
                      ),
                    ),
                  ),
                  Center(
                    child: SonicFingerprintArt(
                      seedId: songId,
                      paletteOverride: songPalette,
                      shapeIndex: songShapeIndex,
                      imageUrl: songImageUrl,
                      size: 108,
                      radius: 22,
                      showShadow: true,
                    ),
                  ),
                  for (var i = 0; i < participants.length; i++)
                    () {
                      final angle =
                          (-math.pi / 2) +
                          (2 *
                              math.pi *
                              i /
                              math.max(1, participants.length));
                      final member = participants[i];
                      final isDj = member.uid == session.state.djUid;
                      const orbSize = 44.0;
                      final dx =
                          center.dx +
                          radius * math.cos(angle) -
                          orbSize / 2;
                      final dy =
                          center.dy +
                          radius * math.sin(angle) -
                          orbSize / 2;
                      final crew = CrewIdentity.forUserId(member.uid);
                      return Positioned(
                        left: dx,
                        top: dy,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PresenceOrb(
                              name: member.name,
                              crewColor: crew.color,
                              labelColor: const Color(0xFF0B0B12),
                              pulse: pulse,
                              speaking: isDj,
                              leanRadians: angle + math.pi,
                              seed: i,
                              badge: isDj
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: VoxPalette.amber,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: const Text(
                                        'AUX',
                                        style: TextStyle(
                                          color: Color(0xFF0B0B12),
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              member.name.split(' ').first,
                              style: type.caption.copyWith(
                                fontSize: 11,
                                color: colors.ink,
                              ),
                            ),
                          ],
                        ),
                      );
                    }(),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Text(songTitle, style: type.title, textAlign: TextAlign.center),
        Text(
          artistName,
          style: type.caption.copyWith(color: colors.muted),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),

        // Turn / Pick next track card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isMyTurn
                          ? "You've got the aux"
                          : '$activeDjName holds the aux',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.sectionTitle,
                    ),
                  ),
                  Text(
                    '${remainingSeconds}s turn',
                    style: type.caption.copyWith(
                      color: VoxPalette.magenta,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Pick what plays next for the circle.',
                style: type.caption,
              ),
              const SizedBox(height: 12),
              for (final pickId in session.djPicks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SonicFingerprintArt(
                        seedId: songAlbums[pickId] ?? pickId,
                        size: 42,
                        radius: 10,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              songTitles[pickId] ?? pickId,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.bodyStrong,
                            ),
                            Text(
                              '${songArtists[pickId] ?? 'Artist'} · ${songBpms[pickId] ?? 120} BPM',
                              style: type.caption,
                            ),
                          ],
                        ),
                      ),
                      VoxInkButton(
                        label: 'Play',
                        height: 36,
                        onPressed: () => onPickTrack(pickId),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              VoxGlassButton(
                label: 'Pass aux to next listener',
                expand: true,
                height: 42,
                onPressed: onPassAux,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SyncRoomStage extends StatelessWidget {
  const new({
    required this.session,
    required this.songTitle,
    required this.artistName,
    required this.albumId,
    required this.isHostOrDj,
    required this.pulse,
    required this.songsById,
    required this.onTogglePlay,
    required this.onSkip,
    required this.onToggleVote,
    required this.onAddTrack,
  });

  final LiveSessionSnapshot session;
  final String songTitle;
  final String artistName;
  final String albumId;
  final bool isHostOrDj;
  final int pulse;
  final Map<String, String> songsById;
  final VoidCallback onTogglePlay;
  final VoidCallback onSkip;
  final ValueChanged<String> onToggleVote;
  final VoidCallback onAddTrack;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final member in session.onlineParticipants)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    children: [
                      PresenceOrb(
                        name: member.name,
                        crewColor: CrewIdentity.forUserId(member.uid).color,
                        labelColor: const Color(0xFF0B0B12),
                        size: 38,
                        pulse: pulse,
                        speaking: member.uid == session.hostUid,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        member.name.split(' ').first,
                        style: type.caption.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            SonicFingerprintArt(
              seedId: albumId,
              size: 110,
              radius: 24,
              showShadow: true,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    songTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.title,
                  ),
                  Text(artistName, style: type.caption),
                  const SizedBox(height: 10),
                  VoxVisualizer(
                    playing: session.state.playing,
                    count: 24,
                    height: 30,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Voted queue', style: type.bodyStrong),
                  ),
                  TextButton.icon(
                    onPressed: onAddTrack,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add track'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final songId in session.state.queue)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SonicFingerprintArt(
                        seedId: songId,
                        size: 38,
                        radius: 10,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          songsById[songId] ?? songId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.body,
                        ),
                      ),
                      PressSquish(
                        onTap: () => onToggleVote(songId),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient:
                                (session.votes[songId]?.contains('me') ?? false)
                                ? colors.auroraButtonGradient
                                : null,
                            color:
                                (session.votes[songId]?.contains('me') ?? false)
                                ? null
                                : colors.raised,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.thumb_up_alt_outlined,
                                size: 13,
                                color:
                                    (session.votes[songId]?.contains('me') ??
                                        false)
                                    ? Colors.white
                                    : colors.muted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${session.votesFor(songId)}',
                                style: type.caption.copyWith(
                                  color:
                                      (session.votes[songId]?.contains('me') ??
                                          false)
                                      ? Colors.white
                                      : colors.ink,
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
          ),
        ),
      ],
    );
  }
}

Widget _buildReactionGlyph(String emoji) {
  final (icon, color) = switch (emoji) {
    '🔥' => (Icons.local_fire_department_rounded, const Color(0xFFFF6B3D)),
    '💜' => (Icons.favorite_rounded, VoxPalette.violet),
    '🙌' => (Icons.celebration_rounded, const Color(0xFFFFB84D)),
    '😭' => (Icons.water_drop_rounded, VoxPalette.cyan),
    '🕺' => (Icons.music_note_rounded, VoxPalette.magenta),
    _ => (Icons.auto_awesome_rounded, VoxPalette.violet),
  };
  return Icon(icon, size: 19, color: color);
}
