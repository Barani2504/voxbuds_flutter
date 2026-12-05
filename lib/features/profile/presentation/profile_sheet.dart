import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/theme_controller.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Opens the Listening Room avatar sheet from Home or Chats (`radius 28`).
Future<void> showProfileSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      final colors = context.voxColors;
      return Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: colors.line),
        ),
        child: const _ProfileSheetContent(),
      );
    },
  );
}

class _ProfileSheetContent extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final brightness = Theme.of(context).brightness;
    final profile = ref.watch(userProfileControllerProvider);

    void pushAndClose(String route) {
      Navigator.of(context).pop();
      unawaited(context.push(route));
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => pushAndClose('/profile'),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: profile.crew.gradient,
                          ),
                          child: VoxAvatar(
                            name: profile.displayName,
                            color: profile.crew.color,
                            size: 54,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(profile.displayName, style: type.title),
                              Text(
                                '@${profile.username}, View profile',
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
                IconButton(
                  tooltip: 'My Sound Sigil',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => pushAndClose('/add-friend'),
                  icon: Icon(Icons.qr_code_2, color: colors.text),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: PressSquish(
                    onTap: () => pushAndClose('/profile'),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.raised,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.eco_outlined,
                            color: CrewIdentity.moss.color,
                          ),
                          const SizedBox(height: 18),
                          Text('Taste Garden', style: type.bodyStrong),
                          Text('3 sprouts this week', style: type.caption),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PressSquish(
                    onTap: () => pushAndClose('/profile'),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.raised,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.book_outlined,
                            color: CrewIdentity.orchid.color,
                          ),
                          const SizedBox(height: 18),
                          Text('Vox Journal', style: type.bodyStrong),
                          Text('Synced notes', style: type.caption),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 52,
              leading: Icon(Icons.lock_outline, color: colors.muted),
              title: Text('Privacy and safety', style: type.body),
              subtitle: Text(
                'Disappearing messages, blocked users, deletion',
                style: type.caption,
              ),
              onTap: () => pushAndClose('/settings'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 52,
              leading: Icon(Icons.settings_outlined, color: colors.muted),
              title: Text('Settings', style: type.body),
              subtitle: Text(
                'Motion, haptics, theme, language',
                style: type.caption,
              ),
              onTap: () => pushAndClose('/settings'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 52,
              leading: Icon(
                brightness == Brightness.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                color: colors.muted,
              ),
              title: Text(
                brightness == Brightness.dark
                    ? 'Switch to Day theme'
                    : 'Switch to Night theme',
                style: type.body,
              ),
              onTap: () {
                ref
                    .read(themeModeControllerProvider.notifier)
                    .toggleDayNight(brightness);
                Navigator.of(context).pop();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 52,
              leading: Icon(Icons.logout_rounded, color: colors.error),
              title: Text(
                'Sign out',
                style: type.bodyStrong.copyWith(color: colors.error),
              ),
              subtitle: Text(
                'Switch or verify another backend account',
                style: type.caption,
              ),
              onTap: () {
                Navigator.of(context).pop();
                unawaited(
                  ref.read(userProfileControllerProvider.notifier).signOut(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
