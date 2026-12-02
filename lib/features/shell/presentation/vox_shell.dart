import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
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
    final isWide = MediaQuery.sizeOf(context).width >= 900;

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
                    VoxGlass.surface(
                      borderRadius: 0,
                      child: SizedBox(
                        width: 240,
                        child: SafeArea(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Padding(
                                padding: EdgeInsets.fromLTRB(20, 22, 20, 18),
                                child: VoxHeadphoneLogo(
                                  size: 30,
                                  showWordmark: true,
                                ),
                              ),
                              for (var i = 0; i < _tabs.length; i++)
                                _RailTabItem(
                                  spec: _tabs[i],
                                  badgeCount: i == 2 ? unreadChats : 0,
                                  selected:
                                      widget.navigationShell.currentIndex == i,
                                  onTap: () => _selectBranch(i),
                                ),
                              const Spacer(),
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: ListTile(
                                  leading: Icon(
                                    Icons.settings_outlined,
                                    color: colors.muted,
                                  ),
                                  title: Text('Settings', style: type.body),
                                  onTap: () => context.push('/settings'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: isWide ? 0 : 66),
                      child: widget.navigationShell,
                    ),
                  ),
                ],
              ),
              if (!isWide)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _BottomNavBar(
                    selectedIndex: widget.navigationShell.currentIndex,
                    unreadChats: unreadChats,
                    onSelect: _selectBranch,
                  ),
                ),
              Positioned.fill(
                child: VoxOrb(
                  bottomClearance: isWide
                      ? 24
                      : widget.navigationShell.currentIndex == 2
                      ? 152
                      : 84,
                  onOpenNowPlaying: () => context.push('/now-playing'),
                  onOpenQueue: () => context.push('/queue'),
                ),
              ),
              if (playerNotice != null)
                Positioned(
                  left: isWide ? 244 : 16,
                  right: 16,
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
    final moodColor = moodRampColor(context.voxColors.brightness == Brightness.dark
        ? MoodPoint.neutral
        : MoodPoint.neutral);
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
