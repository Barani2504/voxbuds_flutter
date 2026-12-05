import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/core/config/vox_env.dart';
import 'package:voxbuds/core/l10n/supported_locales.dart';
import 'package:voxbuds/core/theme/theme_controller.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/home/presentation/controllers/daily_drop_controller.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Application Settings aligned to React `Settings` (`8Woa6DE5zceipEgRtdRnL3.frame`):
/// Clean raised profile card, `CalmSwitch` + `MotionPreview` beat orb banner,
/// gradient `VoxToggle` switches, sleek Theme pill toggle (no yellow Material
/// SegmentedButton), clean Language picker row, Daily Drop ritual, Playback,
/// honest Privacy disclosure, and Delete Account.
class SettingsScreen extends ConsumerWidget {
  /// Creates a [SettingsScreen].
  const new({super.key});

  Future<void> _showImportKeysDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final colors = context.voxColors;
    final type = context.voxType;
    final ytCtrl = TextEditingController(text: VoxEnv.youtubeApiKey);
    final jamCtrl = TextEditingController(text: VoxEnv.jamendoClientId);

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: colors.raised,
        title: Text('Import API keys to Supabase', style: type.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Keys saved here are pushed to Supabase `vox_app_config` and shared dynamically across Android, iOS, and Web.',
              style: type.caption,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ytCtrl,
              decoration: const InputDecoration(
                labelText: 'YOUTUBE_API_KEY (optional)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: jamCtrl,
              decoration: const InputDecoration(
                labelText: 'JAMENDO_CLIENT_ID (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          VoxAuroraButton(
            label: 'Save to backend',
            height: 40,
            onPressed: () => Navigator.of(dialogCtx).pop(true),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      final keys = <String, String>{
        if (ytCtrl.text.trim().isNotEmpty)
          'YOUTUBE_API_KEY': ytCtrl.text.trim(),
        if (jamCtrl.text.trim().isNotEmpty)
          'JAMENDO_CLIENT_ID': jamCtrl.text.trim(),
      };
      VoxEnv.setRemoteConfig(keys);
      final backend = ref.read(supabaseBackendProvider);
      await backend.importKeysToBackend(keys);
      ref
          .read(playerControllerProvider.notifier)
          .notify(
            backend.isReady ? 'Keys imported to Supabase backend' : 'Saved locally (add SUPABASE_ANON_KEY in .env for cloud sync)',
          );
    }
    ytCtrl.dispose();
    jamCtrl.dispose();
  }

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

  Future<void> _showLanguagePicker(
    BuildContext context,
    WidgetRef ref,
    String currentCode,
  ) async {
    final colors = context.voxColors;
    final type = context.voxType;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return VoxGlass.surface(
          borderRadius: 28,
          scrimOpacity: 0.92,
          child: SafeArea(
            child: SizedBox(
              height: 420,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Text('Language', style: type.title),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        ListTile(
                          title: Text('System default', style: type.body),
                          trailing: currentCode == 'system'
                              ? Icon(Icons.check, color: colors.cyan)
                              : null,
                          onTap: () {
                            ref.read(localeControllerProvider.notifier).locale =
                                null;
                            Navigator.of(sheetCtx).pop();
                          },
                        ),
                        for (final opt in VoxLocales.options)
                          ListTile(
                            title: Text(opt.nativeName, style: type.body),
                            trailing: currentCode == opt.locale.languageCode
                                ? Icon(Icons.check, color: colors.cyan)
                                : null,
                            onTap: () {
                              ref
                                  .read(localeControllerProvider.notifier)
                                  .locale = Locale(
                                opt.locale.languageCode,
                              );
                              Navigator.of(sheetCtx).pop();
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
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
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final motion = ref.watch(motionLevelProvider);
    final currentLocaleCode = localeOverride?.languageCode ?? 'system';
    final currentLocaleLabel = currentLocaleCode == 'system'
        ? 'System default'
        : VoxLocales.options
              .firstWhere(
                (o) => o.locale.languageCode == currentLocaleCode,
                orElse: () => VoxLocales.options.first,
              )
              .nativeName;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left, size: 28),
        ),
        title: Text('Settings', style: type.title),
      ),
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            voxHorizontalInset(context, minPadding: 18, maxWidth: 680),
            8,
            voxHorizontalInset(context, minPadding: 18, maxWidth: 680),
            40,
          ),
          children: [
            // Raised Profile card matching React Settings
            PressSquish(
              onTap: () => unawaited(context.push('/profile')),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: colors.line),
                ),
                child: Row(
                  children: [
                    VoxAvatar(
                      name: profile.displayName,
                      color: profile.crew.color,
                      size: 48,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(profile.displayName, style: type.bodyStrong),
                          Text('View profile', style: type.caption),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: colors.muted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            Text('Motion', style: type.sectionTitle),
            const SizedBox(height: 10),
            const CalmSwitch(),
            const SizedBox(height: 10),
            // MotionPreview BeatClock banner matching React Settings
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colors.line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: VoxPalette.violet.withValues(alpha: 0.25),
                    ),
                    alignment: Alignment.center,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${motion.effectiveLevel.name[0].toUpperCase()}${motion.effectiveLevel.name.substring(1)}: the orb breathes with ${playerState.currentSong?.title ?? 'your active track'} at ${playerState.currentSong?.bpm ?? 118} BPM.',
                      style: type.caption.copyWith(color: colors.muted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _SettingToggleRow(
              title: 'Haptics',
              subtitle: 'Taps on sends, reactions, and Feel Mode',
              value: settings.hapticsEnabled,
              onChanged: settingsController.setHaptics,
            ),
            _SettingToggleRow(
              title: 'Low power mode',
              subtitle: 'Drops motion to Gentle while on',
              value: settings.lowPowerEnabled,
              onChanged: settingsController.setLowPower,
            ),
            _SettingToggleRow(
              title: 'Focus Flow',
              subtitle: 'Quiets the interface to Gentle while you work',
              value: settings.focusFlowEnabled,
              onChanged: settingsController.setFocusFlow,
            ),
            Divider(color: colors.line, height: 28),

            Text('Appearance and language', style: type.sectionTitle),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Theme', style: type.bodyStrong),
                      Text(
                        themeMode == ThemeMode.dark
                            ? 'Dark'
                            : themeMode == ThemeMode.light
                            ? 'Light'
                            : 'System',
                        style: type.caption,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ThemeOptionPill(
                        label: 'Auto',
                        active: themeMode == ThemeMode.system,
                        onTap: () =>
                            ref
                                    .read(themeModeControllerProvider.notifier)
                                    .themeMode =
                                ThemeMode.system,
                      ),
                      _ThemeOptionPill(
                        icon: Icons.dark_mode_outlined,
                        active: themeMode == ThemeMode.dark,
                        onTap: () =>
                            ref
                                    .read(themeModeControllerProvider.notifier)
                                    .themeMode =
                                ThemeMode.dark,
                      ),
                      _ThemeOptionPill(
                        icon: Icons.light_mode_outlined,
                        active: themeMode == ThemeMode.light,
                        onTap: () =>
                            ref
                                    .read(themeModeControllerProvider.notifier)
                                    .themeMode =
                                ThemeMode.light,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _showLanguagePicker(context, ref, currentLocaleCode),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Language', style: type.bodyStrong),
                          Text(currentLocaleLabel, style: type.caption),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: colors.muted),
                  ],
                ),
              ),
            ),
            Divider(color: colors.line, height: 28),

            Text('Daily Drop ritual', style: type.sectionTitle),
            const SizedBox(height: 6),
            Text(
              'Notification window, ${dropState.windowStartHour}:00 to ${dropState.windowEndHour}:00',
              style: type.caption,
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: VoxPalette.violet,
                inactiveTrackColor: colors.line,
                thumbColor: Colors.white,
                trackHeight: 4,
              ),
              child: RangeSlider(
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
            ),
            _SettingToggleRow(
              title: 'Quiet hours',
              subtitle: 'Suppress alerts from 10 PM to 8 AM',
              value: dropState.quietHoursEnabled,
              onChanged: dropController.setQuietHours,
            ),
            _SettingToggleRow(
              title: 'Mute Daily Drop',
              subtitle: 'Pause daily drop notifications',
              value: dropState.muted,
              onChanged: dropController.setMuted,
            ),
            Divider(color: colors.line, height: 28),

            Text('Playback and privacy', style: type.sectionTitle),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Crossfade', style: type.bodyStrong),
                Text('${settings.crossfadeSeconds}s', style: type.numeric),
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
                min: 0,
                max: 12,
                divisions: 12,
                value: settings.crossfadeSeconds.toDouble(),
                onChanged: (v) => settingsController.setCrossfade(v.round()),
              ),
            ),
            _SettingToggleRow(
              title: 'Share listening activity',
              subtitle: 'Friends see what you play live',
              value: settings.shareActivity,
              onChanged: settingsController.setShareActivity,
            ),
            _SettingToggleRow(
              title: 'Private session',
              subtitle: 'Hide activity for 6 hours',
              value: settings.privateSession,
              onChanged: settingsController.setPrivateSession,
            ),
            Divider(color: colors.line, height: 28),

            Text('Backend & API keys', style: type.sectionTitle),
            const SizedBox(height: 8),
            VoxGlass(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: SupabaseBackendService.instance.isReady
                              ? VoxPalette.cyan
                              : VoxPalette.amber,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          SupabaseBackendService.instance.isReady
                              ? 'Supabase connected'
                              : 'Supabase URL set · add SUPABASE_ANON_KEY in .env',
                          style: type.bodyStrong,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(VoxEnv.supabaseUrl, style: type.caption),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: VoxGlassButton(
                          label: 'Import keys',
                          height: 40,
                          onPressed: () =>
                              unawaited(_showImportKeysDialog(context, ref)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: VoxAuroraButton(
                          label: 'Sync now',
                          height: 40,
                          onPressed: () async {
                            final ok = await ref
                                .read(supabaseBackendProvider)
                                .reconnectWithCurrentEnv();
                            playerController.notify(
                              ok
                                  ? 'Backend synced with Supabase'
                                  : 'Add SUPABASE_ANON_KEY in .env to sync',
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(color: colors.line, height: 28),

            Text('Safety and support', style: type.sectionTitle),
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
              trailing: Icon(Icons.chevron_right, color: colors.faint),
              onTap: () => unawaited(context.push('/contacts?panel=blocked')),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('System states and diagnostics', style: type.body),
              trailing: Icon(Icons.chevron_right, color: colors.faint),
              onTap: () => unawaited(context.push('/system-states')),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Send feedback', style: type.body),
              trailing: Icon(Icons.chevron_right, color: colors.faint),
              onTap: () => playerController.notify(
                'Feedback channel opened at voxbuds.app/support',
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.error,
                side: BorderSide(color: colors.line),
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
          ],
        ),
      ),
    );
  }
}

class _SettingToggleRow extends StatelessWidget {
  const new({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = context.voxType;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: type.bodyStrong),
                Text(subtitle, style: type.caption),
              ],
            ),
          ),
          const SizedBox(width: 12),
          VoxToggle(value: value, semanticLabel: title, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ThemeOptionPill extends StatelessWidget {
  const new({required this.active, required this.onTap, this.label, this.icon});

  final String? label;
  final IconData? icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? colors.raised : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: icon != null
            ? Icon(icon, size: 18, color: active ? colors.ink : colors.muted)
            : Text(
                label ?? '',
                style: type.caption.copyWith(
                  color: active ? colors.ink : colors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}
