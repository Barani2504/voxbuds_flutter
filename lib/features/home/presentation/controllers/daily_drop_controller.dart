import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/social/data/mock_social_repository.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Shared social repository provider (swappable with Firestore in Phase 4/5).
final socialRepositoryProvider = Provider<SocialRepository>(
  (ref) => const MockSocialRepository(),
);

/// Daily Drop ritual state: user notification window, quiet hours, 2-minute
/// drop timer, streak count, and friend drops gated behind posting today's song.
@immutable
class DailyDropState {
  const new({
    required this.windowActive,
    required this.secondsRemaining,
    required this.streakDays,
    required this.windowStartHour,
    required this.windowEndHour,
    required this.quietHoursEnabled,
    required this.muted,
    required this.weeklySongIds,
    required this.friendDrops,
    this.postedSong,
    this.postedNote,
  });

  /// Whether the 2-minute Daily Drop capture window is currently active.
  final bool windowActive;

  /// Seconds remaining in the 2-minute capture window (`0..120`).
  final int secondsRemaining;

  /// Consecutive days the user completed a Daily Drop.
  final int streakDays;

  /// Earliest local hour (`0..23`) for random Daily Drop dispatch.
  final int windowStartHour;

  /// Latest local hour (`0..23`) for random Daily Drop dispatch.
  final int windowEndHour;

  /// Whether overnight quiet hours suppress notifications (10 PM to 8 AM).
  final bool quietHoursEnabled;

  /// User mute override pausing Daily Drop alerts.
  final bool muted;

  /// Ordered recent 7-day song IDs shown on the Weekly Recap card.
  final List<String> weeklySongIds;

  /// Circle friends' Daily Drops (hidden in UI until [hasPostedToday] is true).
  final List<DailyDropEntry> friendDrops;

  /// User's Daily Drop pick for today (`null` until posted).
  final Song? postedSong;

  /// Optional short note attached to today's drop.
  final String? postedNote;

  /// Friends' drops unlock strictly after the user posts today's drop.
  bool get hasPostedToday => postedSong != null;

  /// Computes a deterministic-yet-varied trigger minute inside the user window,
  /// avoiding quiet hours (`22:00..08:00`) when enabled.
  DateTime nextScheduledDispatch(DateTime day) {
    var start = windowStartHour.clamp(0, 22);
    var end = windowEndHour.clamp(start + 1, 23);
    if (quietHoursEnabled) {
      start = math.max(start, 8);
      end = math.min(end, 22);
      if (end <= start) end = start + 1;
    }
    final seed = day.year * 10000 + day.month * 100 + day.day;
    final rng = math.Random(seed);
    final totalMinutes = (end - start) * 60;
    final offset = rng.nextInt(math.max(1, totalMinutes));
    return DateTime(
      day.year,
      day.month,
      day.day,
      start,
    ).add(Duration(minutes: offset));
  }

  /// Returns a copy with updated fields.
  DailyDropState copyWith({
    bool? windowActive,
    int? secondsRemaining,
    int? streakDays,
    int? windowStartHour,
    int? windowEndHour,
    bool? quietHoursEnabled,
    bool? muted,
    List<String>? weeklySongIds,
    List<DailyDropEntry>? friendDrops,
    Song? postedSong,
    String? postedNote,
  }) {
    return DailyDropState(
      windowActive: windowActive ?? this.windowActive,
      secondsRemaining: secondsRemaining ?? this.secondsRemaining,
      streakDays: streakDays ?? this.streakDays,
      windowStartHour: windowStartHour ?? this.windowStartHour,
      windowEndHour: windowEndHour ?? this.windowEndHour,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      muted: muted ?? this.muted,
      weeklySongIds: weeklySongIds ?? this.weeklySongIds,
      friendDrops: friendDrops ?? this.friendDrops,
      postedSong: postedSong ?? this.postedSong,
      postedNote: postedNote ?? this.postedNote,
    );
  }
}

/// Manages Daily Drop 2-minute countdown, streak, and friend unlock gating.
final dailyDropControllerProvider =
    NotifierProvider<DailyDropController, DailyDropState>(
      DailyDropController.new,
    );

/// Daily Drop notifier.
class DailyDropController extends Notifier<DailyDropState> {
  Timer? _countdownTimer;

  @override
  DailyDropState build() {
    ref.watch(userProfileControllerProvider.select((p) => p.id));
    final social = ref.read(socialRepositoryProvider);
    ref.onDispose(() {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    });
    if (!isFlutterTestEnv) {
      unawaited(_hydrateFromBackend());
    }

    return DailyDropState(
      windowActive: true,
      secondsRemaining: 120,
      streakDays: 0,
      windowStartHour: 11,
      windowEndHour: 20,
      quietHoursEnabled: true,
      muted: false,
      weeklySongIds: const [],
      friendDrops: social.friendDailyDrops,
    );
  }

  Future<void> _hydrateFromBackend() async {
    final backend = ref.read(supabaseBackendProvider);
    if (!backend.isReady) return;
    final drops = await backend.fetchDailyDrops();
    if (!ref.mounted) return;
    if (drops != null && drops.isNotEmpty) {
      state = state.copyWith(friendDrops: drops);
    }
    final userState = await backend.fetchUserState();
    if (!ref.mounted || userState == null) return;
    final cfg = userState.dailyDropConfigJson;
    if (cfg.isNotEmpty) {
      state = state.copyWith(
        windowStartHour: (cfg['windowStartHour'] as num?)?.toInt(),
        windowEndHour: (cfg['windowEndHour'] as num?)?.toInt(),
        quietHoursEnabled: cfg['quietHoursEnabled'] as bool?,
        muted: cfg['muted'] as bool?,
        streakDays: (cfg['streakDays'] as num?)?.toInt(),
      );
    }
  }

  void _syncDropConfig() {
    unawaited(
      ref
          .read(supabaseBackendProvider)
          .syncUserState(
            dailyDropConfigJson: {
              'windowStartHour': state.windowStartHour,
              'windowEndHour': state.windowEndHour,
              'quietHoursEnabled': state.quietHoursEnabled,
              'muted': state.muted,
              'streakDays': state.streakDays,
            },
          ),
    );
  }

  /// Starts a fresh 2-minute Daily Drop countdown (when user taps notification
  /// or runs a window preview).
  void startWindowCountdown() {
    _countdownTimer?.cancel();
    state = state.copyWith(windowActive: true, secondsRemaining: 120);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final remaining = state.secondsRemaining - 1;
      if (remaining <= 0) {
        _countdownTimer?.cancel();
        _countdownTimer = null;
        state = state.copyWith(windowActive: false, secondsRemaining: 0);
      } else {
        state = state.copyWith(secondsRemaining: remaining);
      }
    });
  }

  /// Posts [song] as today's Daily Drop, incrementing streak and unlocking friends' drops.
  void postDrop(Song song, {String? note}) {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    final cleanNote = note?.trim().isEmpty ?? true ? null : note!.trim();
    final combined = [...state.weeklySongIds, song.id];
    final updatedWeek = combined.length > 7
        ? combined.sublist(combined.length - 7)
        : combined;
    state = state.copyWith(
      windowActive: false,
      secondsRemaining: 0,
      postedSong: song,
      postedNote: cleanNote,
      streakDays: state.hasPostedToday
          ? state.streakDays
          : state.streakDays + 1,
      weeklySongIds: updatedWeek,
    );
    final artistName = ref
        .read(catalogRepositoryProvider)
        .artistById(song.artistId)
        .name;
    unawaited(
      ref
          .read(supabaseBackendProvider)
          .syncDailyDrop(song: song, artistName: artistName, note: cleanNote),
    );
    _syncDropConfig();
  }

  /// Updates user Daily Drop delivery hours.
  void setWindowHours(int startHour, int endHour) {
    final start = startHour.clamp(0, 22);
    final end = endHour.clamp(start + 1, 23);
    state = state.copyWith(windowStartHour: start, windowEndHour: end);
    _syncDropConfig();
  }

  /// Toggles quiet hours protection (10 PM - 8 AM).
  void setQuietHours(bool enabled) {
    state = state.copyWith(quietHoursEnabled: enabled);
    _syncDropConfig();
  }

  /// Mutes or unmutes Daily Drop alerts.
  void setMuted(bool muted) {
    state = state.copyWith(muted: muted);
    _syncDropConfig();
  }
}
