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
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

enum _OnboardingStep { intro, authAndInvite, tastePick, welcomeSession }

/// Listening Room onboarding flow supporting 3 intro slides, email/phone auth,
/// 8-char unambiguous invite code entry, quick 5-song taste compatibility pick,
/// and an instant pre-seeded Welcome Session fun with even one friend.
class OnboardingScreen extends ConsumerStatefulWidget {
  /// Creates an [OnboardingScreen].
  const new({super.key, this.initialInviteCode});

  /// Deep-linked 8-char invite code (`/i/:code`) when launched via link.
  final String? initialInviteCode;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  _OnboardingStep _step = _OnboardingStep.intro;
  int _slide = 0;
  bool _usePhone = false;
  late final TextEditingController _authController;
  late final TextEditingController _inviteController;
  final Set<String> _pickedSongIds = {'s1', 's4', 's10'};
  String? _inviteError;
  int _welcomePulse = 0;

  @override
  void initState() {
    super.initState();
    _authController = TextEditingController(text: 'ari@vance.studio');
    _inviteController = TextEditingController(
      text: widget.initialInviteCode ?? '',
    );
    if (widget.initialInviteCode != null &&
        widget.initialInviteCode!.trim().isNotEmpty) {
      _step = _OnboardingStep.authAndInvite;
    }
  }

  @override
  void dispose() {
    _authController.dispose();
    _inviteController.dispose();
    super.dispose();
  }

  int _computeCompatibilityScore() {
    // Seeded deterministic taste calculation matching friend preferences.
    final count = _pickedSongIds.length.clamp(1, 5);
    return (72 + count * 4 + (_pickedSongIds.contains('s10') ? 3 : 0)).clamp(
      68,
      98,
    );
  }

  void _proceedFromAuth() {
    final rawCode = _inviteController.text.trim();
    if (rawCode.isNotEmpty && !InviteCodeCodec.isValidFormat(rawCode)) {
      setState(() {
        _inviteError = 'Invite codes use 8 characters without 0, O, 1, I, or L. Leave blank to continue without a code.';
      });
      return;
    }
    setState(() {
      _inviteError = null;
      _step = _OnboardingStep.tastePick;
    });
  }

  void _finishToWelcomeOrHome() {
    final code = InviteCodeCodec.normalize(_inviteController.text);
    final compatibility = _computeCompatibilityScore();
    final hasValidInvite = InviteCodeCodec.isValidFormat(code);
    if (hasValidInvite) {
      ref.read(chatsControllerProvider.notifier).redeemInviteCode(code);
      setState(() {
        _welcomePulse++;
        _step = _OnboardingStep.welcomeSession;
      });
      return;
    }

    ref
        .read(userProfileControllerProvider.notifier)
        .completeOnboarding(welcomeCompatibility: compatibility);
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final motion = ref.watch(motionLevelProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: colors.bg,
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: switch (_step) {
              _OnboardingStep.intro => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const VoxHeadphoneLogo(size: 32, showWordmark: true),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(
                          () => _step = _OnboardingStep.authAndInvite,
                        ),
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 360),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: _OnboardingSlideArt(
                        key: ValueKey(_slide),
                        slideIndex: _slide,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    child: Column(
                      key: ValueKey('copy_$_slide'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(_introSlides[_slide].title, style: type.display),
                        const SizedBox(height: 10),
                        Text(
                          _introSlides[_slide].body,
                          style: type.body.copyWith(color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      for (var i = 0; i < _introSlides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          width: i == _slide ? 26 : 8,
                          height: 6,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            gradient: i == _slide
                                ? colors.auroraGradient
                                : null,
                            color: i == _slide ? null : colors.line,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      const Spacer(),
                      VoxInkButton(
                        label: _slide < _introSlides.length - 1
                            ? 'Next'
                            : 'Get started',
                        icon: Icons.arrow_forward_rounded,
                        onPressed: () {
                          if (_slide < _introSlides.length - 1) {
                            setState(() => _slide++);
                          } else {
                            setState(
                              () => _step = _OnboardingStep.authAndInvite,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
              _OnboardingStep.authAndInvite => SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: VoxHeadphoneLogo(size: 32, showWordmark: true),
                    ),
                    const SizedBox(height: 24),
                    Text('Create your account', style: type.display),
                    const SizedBox(height: 6),
                    Text(
                      'Private by default. Bring one friend or your whole crew.',
                      style: type.body.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: colors.line),
                      ),
                      child: Row(
                        children: [
                          for (final isPhone in [false, true])
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _usePhone = isPhone;
                                    _authController.text = _usePhone
                                        ? '+44 7700 900 412'
                                        : 'ari@vance.studio';
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _usePhone == isPhone
                                        ? colors.raised
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    isPhone ? 'Phone' : 'Email',
                                    style: type.bodyStrong.copyWith(
                                      color: _usePhone == isPhone
                                          ? colors.text
                                          : colors.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.raised.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _authController,
                            keyboardType: _usePhone
                                ? TextInputType.phone
                                : TextInputType.emailAddress,
                            decoration: InputDecoration(
                              labelText: _usePhone
                                  ? 'Phone number'
                                  : 'Email address',
                              filled: true,
                              fillColor: colors.surface.withValues(alpha: 0.7),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: colors.line),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: colors.line),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _inviteController,
                            textCapitalization: TextCapitalization.characters,
                            maxLength: 8,
                            decoration: InputDecoration(
                              labelText: 'Friend invite code (optional)',
                              hintText: '8 characters, e.g. VX7K2Q9M',
                              errorText: _inviteError,
                              filled: true,
                              fillColor: colors.surface.withValues(alpha: 0.7),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: colors.line),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: colors.line),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    VoxInkButton(
                      label: 'Pick 5 songs for taste match',
                      expand: true,
                      onPressed: _proceedFromAuth,
                    ),
                  ],
                ),
              ),
              _OnboardingStep.tastePick => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Pick up to 5 tracks (${_pickedSongIds.length}/5)',
                    style: type.display,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Used to calculate compatibility with friends right away.',
                    style: type.body.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView.builder(
                      itemCount: catalog.songs.take(8).length,
                      itemBuilder: (context, index) {
                        final song = catalog.songs[index];
                        final artist = catalog.artistById(song.artistId);
                        final selected = _pickedSongIds.contains(song.id);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              setState(() {
                                if (selected) {
                                  _pickedSongIds.remove(song.id);
                                } else if (_pickedSongIds.length < 5) {
                                  _pickedSongIds.add(song.id);
                                }
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? VoxPalette.violet.withValues(alpha: 0.16)
                                    : colors.surface.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: selected
                                      ? VoxPalette.violet.withValues(alpha: 0.6)
                                      : colors.line,
                                ),
                              ),
                              child: Row(
                                children: [
                                  SonicFingerprintArt(
                                    seedId: song.albumId,
                                    size: 46,
                                    radius: 11,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          song.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: type.bodyStrong,
                                        ),
                                        Text(
                                          artist.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: type.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: selected
                                          ? colors.auroraGradient
                                          : null,
                                      border: selected
                                          ? null
                                          : Border.all(color: colors.line),
                                    ),
                                    child: selected
                                        ? const Icon(
                                            Icons.check_rounded,
                                            size: 15,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  VoxInkButton(
                    label: 'Finish setup',
                    expand: true,
                    onPressed: _pickedSongIds.isEmpty
                        ? null
                        : _finishToWelcomeOrHome,
                  ),
                ],
              ),
              _OnboardingStep.welcomeSession => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: SizedBox(
                      width: 152,
                      height: 152,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (!motion.isStill)
                            RingBurst(
                              trigger: _welcomePulse,
                              color: VoxPalette.magenta,
                              radius: 99,
                              maxScale: 1.5,
                            ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: CrewIdentity.forUserId('me')
                                      .gradient,
                                ),
                                child: VoxAvatar(
                                  name: 'Ari Vance',
                                  color: CrewIdentity.forUserId('me').color,
                                  size: 52,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: CrewIdentity.forUserId('tiamusic')
                                      .gradient,
                                ),
                                child: VoxAvatar(
                                  name: 'Tia Morales',
                                  color: CrewIdentity.forUserId('tiamusic')
                                      .color,
                                  size: 52,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  PrismGlass(
                    borderRadius: 26,
                    glowColor: VoxPalette.violet,
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: VoxPalette.cyan.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: VoxPalette.cyan.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            'Welcome Session ready',
                            style: type.caption.copyWith(
                              color: colors.cyan,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${_computeCompatibilityScore()}% match with Tia Morales',
                          textAlign: TextAlign.center,
                          style: type.display,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'You both landed in a pre-seeded two-person session queued from your 5 picks.',
                          textAlign: TextAlign.center,
                          style: type.body.copyWith(color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  VoxInkButton(
                    label: 'Start Welcome Session',
                    expand: true,
                    onPressed: () {
                      final pickId = _pickedSongIds.first;
                      unawaited(
                        ref
                            .read(playerControllerProvider.notifier)
                            .playSong(
                              catalog.songById(pickId),
                              contextIds: _pickedSongIds.toList(),
                              contextName: 'Welcome Session',
                            ),
                      );
                      ref
                          .read(userProfileControllerProvider.notifier)
                          .completeOnboarding(
                            welcomePartnerName: 'Tia Morales',
                            welcomeCompatibility: _computeCompatibilityScore(),
                          );
                      context.go('/home');
                    },
                  ),
                ],
              ),
            },
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlide {
  const new({required this.title, required this.body});
  final String title;
  final String body;
}

class _OnboardingSlideArt extends StatelessWidget {
  const new({required this.slideIndex, super.key});
  final int slideIndex;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    if (slideIndex == 0) {
      return SizedBox(
        width: 220,
        height: 196,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: -0.1,
              child: const SonicFingerprintArt(
                seedId: 'al2',
                size: 132,
                radius: 22,
              ),
            ),
            Positioned(
              right: 12,
              top: 14,
              child: Transform.rotate(
                angle: 0.08,
                child: const SonicFingerprintArt(
                  seedId: 'al1',
                  size: 126,
                  radius: 22,
                ),
              ),
            ),
            Positioned(
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: colors.raised.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: VoxPalette.cyan.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VoxAvatar(
                      name: 'Tia',
                      color: CrewIdentity.forUserId('tiamusic').color,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Synced in real time',
                      style: type.caption.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colors.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (slideIndex == 1) {
      return SizedBox(
        width: 220,
        height: 196,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.raised.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.line),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SonicFingerprintArt(
                        seedId: 'al3',
                        size: 48,
                        radius: 10,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Midnight Frequencies', style: type.bodyStrong),
                            Text(
                              '01:42 • Echo pinned',
                              style: type.caption.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SingingWave(
                    activeColor: colors.cyan,
                    inactiveColor: colors.line,
                    seed: 12,
                    progress: 0.48,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: 220,
      height: 196,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 164,
            height: 164,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: VoxPalette.magenta.withValues(alpha: 0.28),
                  blurRadius: 36,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: const SonicFingerprintArt(
              seedId: 'al5',
              size: 164,
              radius: 28,
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                gradient: colors.auroraGradient,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '2:00 DROP',
                style: type.caption.copyWith(
                  fontSize: 11,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const List<_OnboardingSlide> _introSlides = [
  _OnboardingSlide(
    title: 'Listen with your people, live and in sync',
    body: 'Pass the Aux or spin up a Sync Room with one friend or a full crew.',
  ),
  _OnboardingSlide(
    title: 'Pin Echoes onto the exact second',
    body: 'Leave voice clips, reactions, and notes inside your circle.',
  ),
  _OnboardingSlide(
    title: 'Keep a Daily Drop ritual',
    body: "Share one track during your daily two-minute window to see friends' picks.",
  ),
];
