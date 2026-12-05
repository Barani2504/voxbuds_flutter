import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/theme_controller.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/vox_orb.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// 5-tab Midnight Violet Glass shell matching React `Shell.tsx`:
/// `Home | Explore | Chats | Library | Sessions`.
///
/// Wraps tabbed routes inside [AuroraBackdrop] + [DropLayer], renders a sleek
/// frosted bottom bar with a thin mood-colored top indicator bar, unread
/// magenta badge on `Chats`, floating [VoxOrb], and top-aligned toast notices.
class VoxShell extends ConsumerStatefulWidget {
  /// Creates a [VoxShell].
  const new({required this.navigationShell, super.key});

  /// Stateful `go_router` branch container for the 5 tabs.
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<VoxShell> createState() => _VoxShellState();
}

class _VoxShellState extends ConsumerState<VoxShell> {
  Timer? _noticeTimer;

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }

  void _selectBranch(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = ref.watch(motionLevelProvider);
    final playerNotice = ref.watch(
      playerControllerProvider.select((s) => s.notice),
    );
    final unreadChats = ref.watch(
      chatsControllerProvider.select(
        (s) => s.threads.fold<int>(0, (sum, t) => sum + t.unreadCount),
      ),
    );
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 900;
    final showRightPanel = size.width >= 1240;

    if (playerNotice != null) {
      _noticeTimer?.cancel();
      _noticeTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        ref.read(playerControllerProvider.notifier).clearNotice();
      });
    }

    return Scaffold(
      backgroundColor: colors.bg,
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: colors.brightness == Brightness.dark,
        child: DropLayer(
          child: Stack(
            children: [
              Row(
                children: [
                  if (isWide)
                    _DesktopSidebar(
                      selectedIndex: widget.navigationShell.currentIndex,
                      unreadChats: unreadChats,
                      onSelect: _selectBranch,
                    ),
                  Expanded(
                    child: Stack(
                      children: [
                        Padding(
                          padding: EdgeInsets.only(bottom: isWide ? 104 : 66),
                          child: isWide
                              ? VoxCenteredStage(
                                  maxWidth: 960,
                                  child: widget.navigationShell,
                                )
                              : widget.navigationShell,
                        ),
                        if (!isWide)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: _BottomNavBar(
                              selectedIndex:
                                  widget.navigationShell.currentIndex,
                              unreadChats: unreadChats,
                              onSelect: _selectBranch,
                            ),
                          ),
                        if (!isWide)
                          Positioned.fill(
                            child: VoxOrb(
                              bottomClearance:
                                  widget.navigationShell.currentIndex == 2
                                  ? 152
                                  : 84,
                              onOpenNowPlaying: () =>
                                  context.push('/now-playing'),
                              onOpenQueue: () => context.push('/queue'),
                            ),
                          )
                        else
                          const Positioned(
                            left: 16,
                            right: 16,
                            bottom: 14,
                            child: _DesktopPlayerDock(),
                          ),
                      ],
                    ),
                  ),
                  if (showRightPanel) const _DesktopRightPanel(),
                ],
              ),
              if (playerNotice != null)
                Positioned(
                  left: isWide ? 256 : 16,
                  right: showRightPanel ? 336 : 16,
                  top: MediaQuery.paddingOf(context).top + 12,
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: VoxGlass.pill(
                        blurSigma: 16,
                        scrimOpacity: 0.72,
                        glowColor: VoxPalette.violet,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Text(
                          playerNotice,
                          textAlign: TextAlign.center,
                          style: type.bodyStrong.copyWith(color: colors.ink),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabSpec {
  const new({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const List<_TabSpec> _tabs = [
  _TabSpec(label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home),
  _TabSpec(
    label: 'Explore',
    icon: Icons.explore_outlined,
    activeIcon: Icons.explore,
  ),
  _TabSpec(
    label: 'Chats',
    icon: Icons.chat_bubble_outline,
    activeIcon: Icons.chat_bubble,
  ),
  _TabSpec(
    label: 'Library',
    icon: Icons.library_music_outlined,
    activeIcon: Icons.library_music,
  ),
  _TabSpec(
    label: 'Sessions',
    icon: Icons.graphic_eq,
    activeIcon: Icons.graphic_eq,
  ),
];

class _BottomNavBar extends StatelessWidget {
  const new({
    required this.selectedIndex,
    required this.unreadChats,
    required this.onSelect,
  });

  final int selectedIndex;
  final int unreadChats;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = context.voxMotion;
    final moodColor = moodRampColor(motion.mood);
    final activeDotColor = colors.moodAccent;

    return VoxGlass.surface(
      borderRadius: 0,
      blurSigma: 24,
      scrimOpacity: 0.80,
      showBorder: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final tabWidth = constraints.maxWidth / _tabs.length;

                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: motion.calmLevel == CalmLevel.still
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: VoxMotionCurves.easeOut,
                      left: selectedIndex * tabWidth + (tabWidth - 32) / 2,
                      top: 0,
                      width: 32,
                      height: 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: activeDotColor == Colors.transparent
                              ? moodColor
                              : activeDotColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < _tabs.length; i++)
                          Expanded(
                            child: PressSquish(
                              onTap: () => onSelect(i),
                              child: SizedBox(
                                height: 64,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Icon(
                                          selectedIndex == i
                                              ? _tabs[i].activeIcon
                                              : _tabs[i].icon,
                                          size: 22,
                                          color: selectedIndex == i
                                              ? colors.ink
                                              : colors.faint,
                                        ),
                                        if (i == 2 && unreadChats > 0)
                                          Positioned(
                                            right: -12,
                                            top: -5,
                                            child: Container(
                                              height: 18,
                                              constraints: const BoxConstraints(
                                                minWidth: 18,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: VoxPalette.magenta,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: colors.bg,
                                                  width: 1.5,
                                                ),
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                unreadChats > 99
                                                    ? '99+'
                                                    : '$unreadChats',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  height: 1,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _tabs[i].label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption.copyWith(
                                        fontSize: 11,
                                        color: selectedIndex == i
                                            ? colors.ink
                                            : colors.faint,
                                        fontWeight: selectedIndex == i
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _RailTabItem extends StatelessWidget {
  const new({
    required this.spec,
    required this.badgeCount,
    required this.selected,
    required this.onTap,
  });

  final _TabSpec spec;
  final int badgeCount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: PressSquish(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: selected ? colors.glassFill : Colors.transparent,
          ),
          child: Row(
            children: [
              Icon(
                selected ? spec.activeIcon : spec.icon,
                size: 20,
                color: selected ? colors.link : colors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  spec.label,
                  style: type.body.copyWith(
                    color: selected ? colors.ink : colors.muted,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: VoxPalette.magenta,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopSidebar extends ConsumerWidget {
  const new({
    required this.selectedIndex,
    required this.unreadChats,
    required this.onSelect,
  });

  final int selectedIndex;
  final int unreadChats;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final playlists = ref.watch(libraryControllerProvider).playlists;
    final isDark = colors.brightness == Brightness.dark;

    return VoxGlass.surface(
      borderRadius: 0,
      showBorder: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: colors.line)),
        ),
        child: SizedBox(
          width: 248,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 22, 20, 18),
                  child: VoxHeadphoneLogo(size: 30, showWordmark: true),
                ),
                for (var i = 0; i < _tabs.length; i++)
                  _RailTabItem(
                    spec: _tabs[i],
                    badgeCount: i == 2 ? unreadChats : 0,
                    selected: selectedIndex == i,
                    onTap: () => onSelect(i),
                  ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Your playlists',
                          style: type.caption.copyWith(
                            color: colors.faint,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Create playlist',
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => context.push('/library/create'),
                        icon: Icon(Icons.add, size: 18, color: colors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount: playlists.length,
                    itemBuilder: (context, index) {
                      final playlist = playlists[index];
                      return PressSquish(
                        onTap: () =>
                            context.push('/library/playlist/${playlist.id}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: Row(
                            children: [
                              SonicFingerprintArt(
                                seedId: playlist.id,
                                paletteOverride: playlist.crewColors
                                    .map((c) => c.color)
                                    .toList(),
                                shapeIndex: playlist.shapeIndex,
                                size: 36,
                                radius: 10,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      playlist.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.body.copyWith(
                                        fontSize: 13.5,
                                        color: colors.ink,
                                      ),
                                    ),
                                    Text(
                                      playlist.collaboratorIds.isNotEmpty
                                          ? 'Collab · ${playlist.collaboratorIds.length + 1}'
                                          : 'Playlist',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption.copyWith(
                                        fontSize: 11.5,
                                        color: colors.faint,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Divider(height: 1, color: colors.line),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: PressSquish(
                          onTap: () => context.push('/settings'),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.settings_outlined,
                                  size: 18,
                                  color: colors.muted,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Settings',
                                  style: type.body.copyWith(
                                    fontSize: 14,
                                    color: colors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      PressSquish(
                        onTap: () => ref
                            .read(themeModeControllerProvider.notifier)
                            .toggleDayNight(colors.brightness),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colors.glassFill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isDark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                            size: 18,
                            color: colors.muted,
                          ),
                        ),
                      ),
                    ],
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

class _DesktopPlayerDock extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final state = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);
    final catalog = ref.watch(catalogRepositoryProvider);
    final song = state.currentSong;
    final artist = catalog.artistById(song?.artistId ?? '');
    final album = catalog.albumById(song?.albumId ?? '');
    final coverUrl =
        ref.watch(currentTrackArtworkProvider).value ??
        song?.effectiveThumbnailUrl;
    final progress = state.progress.clamp(0.0, 1.0);
    final posSeconds = (progress * (song?.durationSeconds ?? 0)).round();

    return VoxGlass.surface(
      borderRadius: 24,
      blurSigma: 22,
      scrimOpacity: 0.86,
      glowColor: VoxPalette.violet,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: SizedBox(
        height: 68,
        child: Row(
          children: [
            Expanded(
              child: PressSquish(
                onTap: () => context.push('/now-playing'),
                child: Row(
                  children: [
                    SonicFingerprintArt(
                      seedId: album.id,
                      paletteOverride: album.crewColors
                          .map((c) => c.color)
                          .toList(),
                      shapeIndex: album.shapeIndex,
                      imageUrl: coverUrl,
                      size: 52,
                      radius: 12,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song?.title ?? 'Pick a song to play',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.bodyStrong.copyWith(color: colors.ink),
                          ),
                          Text(
                            song == null ? 'Live API Catalog' : artist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 280,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _DockIconButton(
                        icon: Icons.shuffle_rounded,
                        tooltip: 'Shuffle',
                        active: state.shuffle != ShuffleMode.off,
                        onPressed: controller.cycleShuffle,
                      ),
                      _DockIconButton(
                        icon: Icons.skip_previous_rounded,
                        tooltip: 'Previous',
                        size: 22,
                        onPressed: () => unawaited(controller.prev()),
                      ),
                      const SizedBox(width: 6),
                      PressSquish(
                        onTap: () => unawaited(controller.togglePlay()),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: colors.ink,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            state.playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 22,
                            color: colors.bg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _DockIconButton(
                        icon: Icons.skip_next_rounded,
                        tooltip: 'Next',
                        size: 22,
                        onPressed: () => unawaited(controller.next()),
                      ),
                      _DockIconButton(
                        icon: state.repeat == VoxRepeatMode.one
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        tooltip: 'Repeat',
                        active: state.repeat != VoxRepeatMode.off,
                        onPressed: controller.cycleRepeat,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        formatTrackSeconds(posSeconds),
                        style: type.numeric.copyWith(
                          fontSize: 11,
                          color: colors.faint,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            void seekAt(Offset local) {
                              final ratio =
                                  (local.dx / constraints.maxWidth).clamp(
                                    0.0,
                                    1.0,
                                  );
                              unawaited(controller.seekProgress(ratio));
                            }

                            return MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (d) => seekAt(d.localPosition),
                                onHorizontalDragUpdate: (d) =>
                                    seekAt(d.localPosition),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: Stack(
                                      children: [
                                        Container(
                                          height: 4,
                                          color: colors.line,
                                        ),
                                        FractionallySizedBox(
                                          widthFactor: progress,
                                          child: Container(
                                            height: 4,
                                            decoration: const BoxDecoration(
                                              gradient: LinearGradient(
                                                colors:
                                                    VoxPalette.auroraCyanStops,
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
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatTrackSeconds(song?.durationSeconds ?? 0),
                        style: type.numeric.copyWith(
                          fontSize: 11,
                          color: colors.faint,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: VoxPalette.cyan.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          (song?.quality ?? AudioQualityTier.high)
                              .label
                              .toUpperCase(),
                          style: type.caption.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: VoxPalette.cyan,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      _DockIconButton(
                        icon: Icons.mic_none_rounded,
                        tooltip: 'Lyrics',
                        onPressed: () => context.push('/lyrics'),
                      ),
                      _DockIconButton(
                        icon: Icons.queue_music_rounded,
                        tooltip: 'Queue',
                        onPressed: () => context.push('/queue'),
                      ),
                      _DockIconButton(
                        icon: Icons.speaker_group_outlined,
                        tooltip: 'Devices',
                        onPressed: () => controller.notify(
                          'Playing on ${state.activeDevice}',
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
    );
  }
}

class _DockIconButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
    this.size = 18,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: size,
            color: active ? colors.link : colors.muted,
          ),
          if (active) ...[
            const SizedBox(height: 2),
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: colors.link,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DesktopRightPanel extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final state = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);
    final catalog = ref.watch(catalogRepositoryProvider);
    final chats = ref.watch(chatsControllerProvider).threads;
    final song = state.currentSong;
    final artist = catalog.artistById(song?.artistId ?? '');
    final album = catalog.albumById(song?.albumId ?? '');
    final coverUrl =
        ref.watch(currentTrackArtworkProvider).value ??
        song?.effectiveThumbnailUrl;
    final upNext = [...state.userQueue, ...state.contextQueue].take(4).toList();
    final listeningFriends = catalog.friends
        .where((f) => f.online && f.listeningSongId != null)
        .take(4)
        .toList();

    return VoxGlass.surface(
      borderRadius: 0,
      showBorder: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: colors.line)),
        ),
        child: SizedBox(
          width: 316,
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 112),
              children: [
                Text(
                  'Now playing',
                  style: type.bodyStrong.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 12),
                PressSquish(
                  onTap: () => context.push('/now-playing'),
                  child: Center(
                    child: SonicFingerprintArt(
                      seedId: album.id,
                      paletteOverride: album.crewColors
                          .map((c) => c.color)
                          .toList(),
                      shapeIndex: album.shapeIndex,
                      imageUrl: coverUrl,
                      size: 276,
                      radius: 24,
                      showShadow: true,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song?.title ?? 'No track selected',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.sectionTitle,
                          ),
                          PressSquish(
                            onTap: song == null
                                ? null
                                : () => context.push('/artist/${artist.id}'),
                            child: Text(
                              song == null
                                  ? 'Pick any song from Home or Search'
                                  : artist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.body.copyWith(
                                fontSize: 13.5,
                                color: colors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    VoxHeartButton(
                      liked: song != null && state.isLiked(song.id),
                      onToggle: song == null
                          ? () {}
                          : () => controller.toggleLike(song.id),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    SizedBox(
                      width: 58,
                      height: 24,
                      child: Stack(
                        children: [
                          for (var i = 0; i < 3; i++)
                            if (i < catalog.friends.length)
                              Positioned(
                                left: i * 16.0,
                                child: VoxAvatar(
                                  name: catalog.friends[i].name,
                                  color: catalog.friends[i].crew.color,
                                  size: 24,
                                  ring: true,
                                ),
                              ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Listening with Maya, Leo and Priya',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.caption.copyWith(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Next in queue',
                        style: type.bodyStrong.copyWith(color: colors.muted),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: () => context.push('/queue'),
                      child: Text(
                        'Open queue',
                        style: type.caption.copyWith(color: colors.link),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                for (var i = 0; i < upNext.length; i++)
                  Builder(
                    builder: (context) {
                      final nextSong = upNext[i];
                      final nextAlbum = catalog.albumById(nextSong.albumId);
                      final nextArtist = catalog.artistById(nextSong.artistId);
                      return PressSquish(
                        onTap: () => unawaited(controller.playSong(nextSong)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              SonicFingerprintArt(
                                seedId: nextAlbum.id,
                                paletteOverride: nextAlbum.crewColors
                                    .map((c) => c.color)
                                    .toList(),
                                shapeIndex: nextAlbum.shapeIndex,
                                imageUrl: nextSong.effectiveThumbnailUrl,
                                size: 40,
                                radius: 10,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      nextSong.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.body.copyWith(
                                        fontSize: 13.5,
                                        color: colors.ink,
                                      ),
                                    ),
                                    Text(
                                      nextArtist.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption.copyWith(
                                        fontSize: 11.5,
                                        color: colors.faint,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (i < state.userQueue.length)
                                Text(
                                  'QUEUED',
                                  style: type.caption.copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: VoxPalette.cyan,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 22),
                Text(
                  'Buds are listening',
                  style: type.bodyStrong.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 8),
                for (final friend in listeningFriends)
                  Builder(
                    builder: (context) {
                      final track = catalog.songById(friend.listeningSongId!);
                      final trackArtist = catalog.artistById(track.artistId);
                      final thread = chats
                          .where((t) => t.friendId == friend.id)
                          .firstOrNull;
                      return PressSquish(
                        onTap: () => context.push(
                          '/chats/thread/${thread?.id ?? 'c1'}',
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              VoxAvatar(
                                name: friend.name,
                                color: friend.crew.color,
                                size: 36,
                                online: true,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      friend.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.body.copyWith(
                                        fontSize: 13.5,
                                        color: colors.ink,
                                      ),
                                    ),
                                    Text(
                                      '${track.title} · ${trackArtist.name}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.caption.copyWith(
                                        fontSize: 11.5,
                                        color: colors.faint,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              const VoxEqualizer(bars: 3),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
