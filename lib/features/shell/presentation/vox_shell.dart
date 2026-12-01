import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/vox_orb.dart';

/// 5-tab adaptive shell: `Home | Search | LIVE (center, emphasized) | Chats | Library`.
///
/// Renders flat hairline-separated navigation (bottom bar on phones, left rail on
/// foldables/tablets), hosts the floating `VoxOrb`, and displays player notices.
class VoxShell extends ConsumerStatefulWidget {
  /// Creates a [VoxShell].
  const new({
    required this.navigationShell,
    super.key,
  });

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
    final playerNotice = ref.watch(
      playerControllerProvider.select((s) => s.notice),
    );
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    if (playerNotice != null) {
      _noticeTimer?.cancel();
      _noticeTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        ref.read(playerControllerProvider.notifier).clearNotice();
      });
    }

    return Scaffold(
      body: Stack(
        children: [
          Row(
            children: [
              if (isWide)
                Container(
                  width: 220,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(right: BorderSide(color: colors.line)),
                  ),
                  child: SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                          child: Text('VoxBuds', style: type.title),
                        ),
                        for (var i = 0; i < _tabs.length; i++)
                          _RailTabItem(
                            spec: _tabs[i],
                            selected: widget.navigationShell.currentIndex == i,
                            onTap: () => _selectBranch(i),
                          ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isWide ? 0 : 72),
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
              bottomClearance: isWide ? 24 : 84,
              onOpenNowPlaying: () => context.push('/now-playing'),
              onOpenQueue: () => context.push('/queue'),
            ),
          ),
          if (playerNotice != null)
            Positioned(
              left: isWide ? 244 : 16,
              right: 16,
              bottom: isWide ? 24 : 88,
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.ink,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      playerNotice,
                      textAlign: TextAlign.center,
                      style: type.body.copyWith(color: colors.bg),
                    ),
                  ),
                ),
              ),
            ),
        ],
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
  const new({
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: _tabs[i].isLive
                      ? _LiveCenterTab(
                          selected: selectedIndex == i,
                          onTap: () => onSelect(i),
                        )
                      : InkWell(
                          onTap: () => onSelect(i),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  selectedIndex == i
                                      ? _tabs[i].activeIcon
                                      : _tabs[i].icon,
                                  size: 22,
                                  color: selectedIndex == i
                                      ? colors.brand
                                      : colors.muted,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _tabs[i].label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.caption.copyWith(
                                    color: selectedIndex == i
                                        ? colors.brand
                                        : colors.muted,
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
    final colors = context.voxColors;
    final type = context.voxType;

    return Center(
      child: Material(
        color: colors.sodium,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: selected
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.ink, width: 1.5),
                  )
                : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.graphic_eq, size: 18, color: colors.onSodium),
                Text(
                  'LIVE',
                  style: type.caption.copyWith(
                    color: colors.onSodium,
                    fontWeight: FontWeight.w700,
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

class _RailTabItem extends StatelessWidget {
  const new({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final _TabSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: spec.isLive
            ? colors.sodium
            : selected
            ? colors.raised
            : Colors.transparent,
        child: Row(
          children: [
            Icon(
              selected ? spec.activeIcon : spec.icon,
              size: 20,
              color: spec.isLive
                  ? colors.onSodium
                  : selected
                  ? colors.brand
                  : colors.muted,
            ),
            const SizedBox(width: 12),
            Text(
              spec.label,
              style: type.body.copyWith(
                color: spec.isLive
                    ? colors.onSodium
                    : selected
                    ? colors.ink
                    : colors.muted,
                fontWeight: selected || spec.isLive
                    ? FontWeight.w600
                    : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
