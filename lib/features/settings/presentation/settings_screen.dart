import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/l10n/supported_locales.dart';
import 'package:voxbuds/core/theme/theme_controller.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/home/presentation/controllers/daily_drop_controller.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Application Settings: Calm Switch & motion budget reason, haptics, Low Power,
/// Focus Flow, Day/Night/System theme, 18-language switcher, Daily Drop schedule
/// & quiet hours, honest privacy policy, UGC safety, and in-app Account Deletion.
class SettingsScreen extends ConsumerWidget {
  /// Creates a [SettingsScreen].
  const new({super.key});

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final colors = context.voxColors;
    final type = context.voxType;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.raised,
        title: Text('Delete account and data?', style: type.title),
        content: Text(
          'This removes your profile, chats, and Echoes from VoxBuds. You can also manage deletion on the web at voxbuds.app/account/delete.',
          style: type.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      ref.read(userProfileControllerProvider.notifier).deleteAccount();
      ref
          .read(playerControllerProvider.notifier)
          .notify(
            'Account deleted. Web deletion info at voxbuds.app/account/delete.',
          );
      context.go('/onboarding');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final settings = ref.watch(settingsControllerProvider);
    final settingsController = ref.read(settingsControllerProvider.notifier);
    final dropState = ref.watch(dailyDropControllerProvider);
    final dropController = ref.read(dailyDropControllerProvider.notifier);
    final themeMode = ref.watch(themeModeControllerProvider);
    final localeOverride = ref.watch(localeControllerProvider);
    final profile = ref.watch(userProfileControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left),
        ),
        title: Text('Settings', style: type.title),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InkWell(
            onTap: () => unawaited(context.push('/profile')),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.raised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.line),
              ),
              child: Row(
                children: [
                  PresenceOrb(
                    name: profile.displayName,
                    crewColor: profile.crew.color,
                    labelColor: profile.crew.contrastLabel,
                    glyph: profile.crew.glyph,
                    size: 48,
                    liveAmbientEnabled: false,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(profile.displayName, style: type.bodyStrong),
                        Text(
                          'View profile and crew identity',
                          style: type.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Motion', style: type.title),
          const SizedBox(height: 8),
          const CalmSwitch(),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Haptics', style: type.body),
            subtitle: Text(
              'Taps on sends, reactions, and Feel Mode',
              style: type.caption,
            ),
            value: settings.hapticsEnabled,
            onChanged: settingsController.setHaptics,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Low power mode', style: type.body),
            subtitle: Text(
              'Caps motion at Gentle while enabled',
              style: type.caption,
            ),
            value: settings.lowPowerEnabled,
            onChanged: settingsController.setLowPower,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Focus Flow', style: type.body),
            subtitle: Text(
              'Quiets motion to Gentle while working',
              style: type.caption,
            ),
            value: settings.focusFlowEnabled,
            onChanged: settingsController.setFocusFlow,
          ),
          const Divider(),
          const SizedBox(height: 12),
          Text('Appearance and language', style: type.title),
          const SizedBox(height: 10),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('System')),
              ButtonSegment(value: ThemeMode.light, label: Text('Day')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Night')),
            ],
            selected: {themeMode},
            onSelectionChanged: (sel) {
              ref.read(themeModeControllerProvider.notifier).themeMode =
                  sel.first;
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: localeOverride?.languageCode ?? 'system',
            decoration: const InputDecoration(
              labelText: 'Language',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(
                value: 'system',
                child: Text('System default'),
              ),
              for (final opt in VoxLocales.options)
                DropdownMenuItem(
                  value: opt.locale.languageCode,
                  child: Text(opt.nativeName),
                ),
            ],
            onChanged: (code) {
              ref.read(localeControllerProvider.notifier).locale =
                  (code == null || code == 'system') ? null : Locale(code);
            },
          ),
          const Divider(height: 32),
          Text('Daily Drop ritual', style: type.title),
          const SizedBox(height: 8),
          Text(
            'Notification window, ${dropState.windowStartHour}:00 to ${dropState.windowEndHour}:00',
            style: type.body,
          ),
          RangeSlider(
            min: 6,
            max: 23,
            divisions: 17,
            values: RangeValues(
              dropState.windowStartHour.toDouble(),
              dropState.windowEndHour.toDouble(),
            ),
            onChanged: (values) => dropController.setWindowHours(
              values.start.round(),
              values.end.round(),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Quiet hours', style: type.body),
            subtitle: Text(
              'Suppress alerts from 10 PM to 8 AM',
              style: type.caption,
            ),
            value: dropState.quietHoursEnabled,
            onChanged: dropController.setQuietHours,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Mute Daily Drop', style: type.body),
            value: dropState.muted,
            onChanged: dropController.setMuted,
          ),
          const Divider(height: 32),
          Text('Playback and privacy', style: type.title),
          const SizedBox(height: 8),
          Text('Crossfade, ${settings.crossfadeSeconds}s', style: type.body),
          Slider(
            min: 0,
            max: 12,
            divisions: 12,
            value: settings.crossfadeSeconds.toDouble(),
            onChanged: (v) => settingsController.setCrossfade(v.round()),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Share listening activity', style: type.body),
            subtitle: Text(
              'Friends see what you play live',
              style: type.caption,
            ),
            value: settings.shareActivity,
            onChanged: settingsController.setShareActivity,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Private session', style: type.body),
            subtitle: Text('Hide activity for 6 hours', style: type.caption),
            value: settings.privateSession,
            onChanged: settingsController.setPrivateSession,
          ),
          const Divider(height: 32),
          Text('Safety and support', style: type.title),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('How messages stay private', style: type.bodyStrong),
            subtitle: Text(
              'VoxBuds encrypts traffic in transit (TLS) and stores messages encrypted at rest. Messages are not end-to-end encrypted unless explicitly labeled.',
              style: type.caption,
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Manage blocked accounts', style: type.body),
            onTap: () => unawaited(context.push('/contacts?panel=blocked')),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('System states and diagnostics', style: type.body),
            onTap: () => unawaited(context.push('/system-states')),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Send feedback', style: type.body),
            onTap: () => playerController.notify(
              'Feedback channel opened at voxbuds.app/support',
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
              side: BorderSide(color: colors.error),
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => unawaited(_confirmDeleteAccount(context, ref)),
            child: const Text('Delete account'),
          ),
          const SizedBox(height: 10),
          Text(
            'Account deletion is available here and online at voxbuds.app/account/delete.',
            textAlign: TextAlign.center,
            style: type.caption,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
