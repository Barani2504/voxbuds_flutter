import 'dart:async';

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
import 'package:voxbuds/features/profile/presentation/profile_sheet.dart';
import 'package:voxbuds/features/sessions/domain/session_models.dart';
import 'package:voxbuds/features/sessions/presentation/controllers/sessions_controller.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Sessions hub aligned to React `Sessions` (`o8GoKzZwv6nYPdcLDZ2Rbb.frame`):
/// `AV` avatar + `Sessions` header, single hero `PrismGlass` Pass the Aux card
/// with crew orbs + crisp white `Start Pass the Aux` CTA, clean `Other sessions`
/// divider list (`Sync Room`, `Blind Taste`, `Silent Disco`), `Live with your buds`,
/// `Coming up`, and `Recent` history.
class SessionsScreen extends ConsumerStatefulWidget {
  /// Creates a [SessionsScreen].
  const new({super.key});

  @override
  ConsumerState<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends ConsumerState<SessionsScreen> {
  Stream<Offset>? _tiltStream;
  final Set<String> _remindedIds = {'u1'};

  @override
  void initState() {
    super.initState();
    _tiltStream = createSafeTiltStream();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final roomState = ref.watch(sessionsControllerProvider);
    final catalog = ref.watch(catalogRepositoryProvider);
    final profile = ref.watch(userProfileControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 132),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Header
                  Row(
                    children: [
                      PressSquish(
                        onTap: () => unawaited(showProfileSheet(context)),
                        child: VoxAvatar(
                          name: profile.displayName,
                          color: profile.crew.color,
                          size: 34,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Sessions',
                          style: type.title.copyWith(fontSize: 28),
                        ),
                      ),
                      VoxGlassButton(
                        label: 'Go live',
                        icon: Icons.sensors_rounded,
                        height: 38,
                        onPressed: () => _openCreateSheet(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Hero Pass the Aux PrismGlass card
                  PrismGlass(
                    glowColor: VoxPalette.violet,
                    tiltStream: _tiltStream,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('Pass the Aux', style: type.title),
                            ),
                            Icon(
                              Icons.shuffle,
                              color: colors.link,
                              size: 20,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Take turns picking the next track. The aux travels round the circle; everyone leans in.',
                          style: type.body.copyWith(color: colors.muted),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            for (var i = 0; i < 4; i++)
                              if (i == 0 || i - 1 < catalog.friends.length)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: PresenceOrb(
                                    name: i == 0
                                        ? (profile.displayName.isEmpty
                                              ? 'You'
                                              : profile.displayName)
                                        : catalog.friends[i - 1].name,
                                    crewColor: i == 0
                                        ? profile.crew.color
                                        : catalog.friends[i - 1].crew.color,
                                    labelColor: const Color(0xFF0B0B12),
                                    size: 36,
                                    seed: i,
                                  ),
                                ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${roomState.rooms.length} live sessions open',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.caption,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        VoxInkButton(
                          label: 'Start Pass the Aux',
                          expand: true,
                          height: 48,
                          onPressed: () {
                            if (roomState.rooms.isNotEmpty) {
                              unawaited(
                                context.push(
                                  '/vox-room?id=${roomState.rooms.first.id}',
                                ),
                              );
                            } else {
                              unawaited(
                                _openCreateSheet(
                                  context,
                                  initialMode: SessionMode.passTheAux,
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Other sessions clean divider list
                  Text(
                    'Other sessions',
                    style: type.caption.copyWith(
                      color: colors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _OtherSessionRow(
                    icon: Icons.headphones_outlined,
                    title: 'Sync Room',
                    subtitle: 'Same song, same second, everyone',
                    onTap: () => unawaited(_openCreateSheet(context)),
                  ),
                  Divider(color: colors.line, height: 1),
                  _OtherSessionRow(
                    icon: Icons.visibility_off_outlined,
                    title: 'Blind Taste',
                    subtitle: 'Guess who picked it before the reveal',
                    onTap: () => _openCreateSheet(
                      context,
                      initialMode: SessionMode.passTheAux,
                    ),
                  ),
                  Divider(color: colors.line, height: 1),
                  _OtherSessionRow(
                    icon: Icons.podcasts_outlined,
                    title: 'Silent Disco',
                    subtitle: 'Two channels, pick your floor',
                    onTap: () => _openCreateSheet(context),
                  ),
                  const SizedBox(height: 26),

                  // Live with your buds
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Live with your buds',
                          style: type.sectionTitle,
                        ),
                      ),
                      Text(
                        '${roomState.rooms.length} open',
                        style: type.caption.copyWith(color: colors.cyan),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < roomState.rooms.length; i++)
                    VoxStagger(
                      index: i,
                      child: _LiveRoomRow(
                        room: roomState.rooms[i],
                        songTitle: catalog
                            .songById(roomState.rooms[i].state.trackId)
                            .title,
                        artistName: catalog
                            .artistById(
                              catalog
                                  .songById(roomState.rooms[i].state.trackId)
                                  .artistId,
                            )
                            .name,
                        onJoin: () => context.push(
                          '/vox-room?id=${roomState.rooms[i].id}',
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),

                  // Coming up
                  Text('Coming up', style: type.sectionTitle),
                  const SizedBox(height: 10),
                  for (final up in _upcoming)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: colors.line),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  up.day,
                                  style: type.caption.copyWith(
                                    fontSize: 10.5,
                                    color: colors.cyan,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(up.time, style: type.bodyStrong),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(up.title, style: type.bodyStrong),
                                Text(up.host, style: type.caption),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remind me',
                            onPressed: () {
                              setState(() {
                                if (_remindedIds.contains(up.id)) {
                                  _remindedIds.remove(up.id);
                                } else {
                                  _remindedIds.add(up.id);
                                }
                              });
                              playerController.notify(
                                _remindedIds.contains(up.id)
                                    ? 'Reminder set for ${up.title}'
                                    : 'Reminder removed',
                              );
                            },
                            icon: Icon(
                              _remindedIds.contains(up.id)
                                  ? Icons.notifications_active
                                  : Icons.notifications_none,
                              color: _remindedIds.contains(up.id)
                                  ? colors.link
                                  : colors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCreateSheet(
    BuildContext context, {
    SessionMode initialMode = SessionMode.syncRoom,
  }) async {
    final titleController = TextEditingController(
      text: initialMode == SessionMode.passTheAux
          ? 'Midnight Aux Club'
          : 'After Hours Sync',
    );
    var mode = initialMode;

    final created = await showModalBottomSheet<LiveSessionSnapshot>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final colors = sheetCtx.voxColors;
        final type = sheetCtx.voxType;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: VoxGlass.surface(
                borderRadius: 26,
                scrimOpacity: 0.92,
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Start a live room', style: type.title),
                    const SizedBox(height: 4),
                    Text(
                      'Invite friends or drop a link right after opening.',
                      style: type.caption,
                    ),
                    const SizedBox(height: 16),
                    VoxPills<SessionMode>(
                      items: const [
                        SessionMode.syncRoom,
                        SessionMode.passTheAux,
                      ],
                      value: mode,
                      labelOf: (m) => m.label,
                      onChanged: (next) => setSheetState(() => mode = next),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: titleController,
                      style: type.body.copyWith(color: colors.ink),
                      decoration: InputDecoration(
                        labelText: 'Room title',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    VoxAuroraButton(
                      label: 'Open room',
                      expand: true,
                      onPressed: () async {
                        final createdRoom = await ref
                            .read(sessionsControllerProvider.notifier)
                            .createAndJoinRoom(
                              title: titleController.text,
                              mode: mode,
                            );
                        if (sheetCtx.mounted) {
                          Navigator.of(sheetCtx).pop(createdRoom);
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    titleController.dispose();

    if (created != null && context.mounted) {
      unawaited(context.push('/vox-room?id=${created.id}'));
    }
  }
}

class _OtherSessionRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: colors.muted, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: type.bodyStrong),
                  Text(subtitle, style: type.caption),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.faint, size: 18),
          ],
        ),
      ),
    );
  }
}

class _LiveRoomRow extends StatelessWidget {
  const new({
    required this.room,
    required this.songTitle,
    required this.artistName,
    required this.onJoin,
  });

  final LiveSessionSnapshot room;
  final String songTitle;
  final String artistName;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final listeners = room.onlineParticipants;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onJoin,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            SonicFingerprintArt(
              seedId: room.state.trackId,
              size: 56,
              radius: 14,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.bodyStrong,
                  ),
                  Text(
                    '${room.mode.label} · $songTitle · $artistName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.caption,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final p in listeners.take(4))
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: PresenceOrb(
                            name: p.name,
                            crewColor: CrewIdentity.forUserId(p.uid).color,
                            labelColor: const Color(0xFF0B0B12),
                            size: 22,
                            liveAmbientEnabled: false,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Join',
              style: type.bodyStrong.copyWith(color: colors.link),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpcomingSession {
  const new({
    required this.id,
    required this.day,
    required this.time,
    required this.title,
    required this.host,
  });

  final String id;
  final String day;
  final String time;
  final String title;
  final String host;
}

const _upcoming = [
  _UpcomingSession(
    id: 'u1',
    day: 'SUN',
    time: '19:00',
    title: 'Lo-fi Study Hall',
    host: 'Hosted by Priya · Sync Room',
  ),
  _UpcomingSession(
    id: 'u2',
    day: 'FRI',
    time: '22:00',
    title: 'Late Night Vinyl Swap',
    host: 'Hosted by Noor · Pass the Aux',
  ),
];
