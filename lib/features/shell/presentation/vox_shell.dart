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

/// 5-tab mobile-first Midnight Violet Glass shell:
/// `Home | Search | LIVE (glowing center orb) | Chats | Library`.
///
/// Wraps tabbed routes inside [AuroraBackdrop], renders a frosted glass
/// bottom bar with liquid sliding tab indicator (wide sidebar only >= 900dp),
/// hosts the floating [VoxOrb], and surfaces translucent glass notices.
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
        child: Stack(
          children: [
            Row(
              children: [
                if (isWide)
                  VoxGlass.surface(
                    borderRadius: 0,
                    scrimOpacity: 0.78,
                    showGrain: false,
                    child: SizedBox(
                      width: 224,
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
                                selected:
                                    widget.navigationShell.currentIndex == i,
                                onTap: () => _selectBranch(i),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isWide ? 0 : 78),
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
                  onSelect: _selectBranch,
                ),
              ),
            Positioned.fill(
              child: VoxOrb(
                bottomClearance: isWide
                    ? 24
                    : widget.navigationShell.currentIndex == 3
                    ? 156
                    : 92,
                onOpenNowPlaying: () => context.push('/now-playing'),
                onOpenQueue: () => context.push('/queue'),
              ),
            ),
            if (playerNotice != null)
              Positioned(
                left: isWide ? 244 : 16,
                right: 16,
                bottom: isWide ? 24 : 96,
                child: IgnorePointer(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: VoxGlass.pill(
                      blurSigma: 14,
                      scrimOpacity: 0.78,
                      glowColor: VoxPalette.violet,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: VoxPalette.cyan,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              playerNotice,
                              textAlign: TextAlign.center,
                              style: type.bodyStrong.copyWith(
                                color: colors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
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

class _TabSpec {
  const new({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.isLive = false,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool isLive;
}

const List<_TabSpec> _tabs = [
  _TabSpec(label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home),
  _TabSpec(label: 'Search', icon: Icons.search, activeIcon: Icons.search),
  _TabSpec(
    label: 'LIVE',
    icon: Icons.graphic_eq,
    activeIcon: Icons.graphic_eq,
    isLive: true,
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
];

class _BottomNavBar extends StatelessWidget {
  const new({required this.selectedIndex, required this.onSelect});

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = context.voxMotion;

    return VoxGlass.surface(
      borderRadius: 0,
      blurSigma: 24,
      scrimOpacity: 0.78,
      showGrain: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 72,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final tabWidth = constraints.maxWidth / _tabs.length;
                final showLiquidPill = !_tabs[selectedIndex].isLive;

                return Stack(
                  alignment: Alignment.center,
                  children: [
                    if (showLiquidPill)
                      AnimatedPositioned(
                        duration: motion.calmLevel == CalmLevel.still
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        left: selectedIndex * tabWidth + 6,
                        top: 8,
                        bottom: 8,
                        width: tabWidth - 12,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  VoxPalette.violet.withValues(alpha: 0.24),
                                  VoxPalette.magenta.withValues(alpha: 0.14),
                                ],
                              ),
                              border: Border.all(
                                color: VoxPalette.lavender.withValues(
                                  alpha: 0.24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        for (var i = 0; i < _tabs.length; i++)
                          Expanded(
                            child: _tabs[i].isLive
                                ? _LiveCenterTab(
                                    selected: selectedIndex == i,
                                    onTap: () => onSelect(i),
                                  )
                                : PressSquish(
                                    onTap: () => onSelect(i),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minHeight: 48,
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            selectedIndex == i
                                                ? _tabs[i].activeIcon
                                                : _tabs[i].icon,
                                            size: 22,
                                            color: selectedIndex == i
                                                ? colors.link
                                                : colors.muted,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            _tabs[i].label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: type.caption.copyWith(
                                              color: selectedIndex == i
                                                  ? colors.ink
                                                  : colors.muted,
                                              fontWeight: selectedIndex == i
                                                  ? FontWeight.w700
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

class _LiveCenterTab extends StatelessWidget {
  const new({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.voxType;

    return Center(
      child: PressSquish(
        onTap: onTap,
        enableHaptic: true,
        child: Container(
          constraints: const BoxConstraints(minWidth: 58, minHeight: 50),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: VoxPalette.auroraButtonStops,
              stops: [0.0, 0.5, 1.0],
            ),
            border: Border.all(
              color: selected
                  ? VoxPalette.cyan
                  : Colors.white.withValues(alpha: 0.28),
              width: selected ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: VoxPalette.magenta.withValues(
                  alpha: selected ? 0.5 : 0.3,
                ),
                blurRadius: selected ? 20 : 14,
                spreadRadius: selected ? 1 : -2,
              ),
              BoxShadow(
                color: VoxPalette.violet.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: VoxPalette.cyan,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.graphic_eq, size: 16, color: Colors.white),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                'LIVE',
                style: type.caption.copyWith(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailTabItem extends StatelessWidget {
  const new({required this.spec, required this.selected, required this.onTap});

  final _TabSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: PressSquish(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: spec.isLive
                ? colors.auroraButtonGradient
                : selected
                ? LinearGradient(
                    colors: [
                      VoxPalette.violet.withValues(alpha: 0.24),
                      VoxPalette.magenta.withValues(alpha: 0.14),
                    ],
                  )
                : null,
            border: selected || spec.isLive
                ? Border.all(
                    color: spec.isLive
                        ? Colors.white.withValues(alpha: 0.22)
                        : colors.line,
                  )
                : null,
          ),
          child: Row(
            children: [
              Icon(
                selected ? spec.activeIcon : spec.icon,
                size: 20,
                color: spec.isLive
                    ? Colors.white
                    : selected
                    ? colors.link
                    : colors.muted,
              ),
              const SizedBox(width: 12),
              Text(
                spec.label,
                style: type.body.copyWith(
                  color: spec.isLive
                      ? Colors.white
                      : selected
                      ? colors.ink
                      : colors.muted,
                  fontWeight: selected || spec.isLive
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
