import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/auth/vox_password_strength.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

enum _OnboardingStep { intro, authAndInvite, tastePick, welcomeSession }

/// Listening Room onboarding, Sign In, and Sign Up flow.
///
/// Authenticates strictly against Supabase Auth + `vox_profiles` (no static
/// auto-login), includes an animated Sign In / Create Account switcher with
/// live [VoxPasswordStrength] evaluation & criteria checklist, dynamic API
/// taste selection, and animated welcome feedback.
class OnboardingScreen extends ConsumerStatefulWidget {
  /// Creates an [OnboardingScreen].
  const new({super.key, this.initialInviteCode});

  /// Deep-linked 8-char invite code (`/i/:code`) when launched via link.
  final String? initialInviteCode;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  _OnboardingStep _step = _OnboardingStep.intro;
  int _slide = 0;
  bool _isSignUp = false;
  bool _obscurePassword = true;

  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final TextEditingController _displayNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _inviteController;
  late final AnimationController _shakeController;

  final Set<String> _pickedSongIds = {};
  String? _localError;
  String? _inviteError;
  String? _redeemedPartnerName;
  int _welcomePulse = 0;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _passwordController = TextEditingController()
      ..addListener(() => setState(() {}));
    _displayNameController = TextEditingController();
    _usernameController = TextEditingController();
    _inviteController = TextEditingController(
      text: widget.initialInviteCode ?? '',
    );
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );

    if (widget.initialInviteCode != null &&
        widget.initialInviteCode!.trim().isNotEmpty) {
      _step = _OnboardingStep.authAndInvite;
      _isSignUp = true;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _displayNameController.dispose();
    _usernameController.dispose();
    _inviteController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  void _triggerShake(String message, {bool isInvite = false}) {
    setState(() {
      if (isInvite) {
        _inviteError = message;
      } else {
        _localError = message;
      }
    });
    _shakeController.forward(from: 0);
  }

  Future<void> _submitAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final rawCode = _inviteController.text.trim();
    final profileNotifier = ref.read(userProfileControllerProvider.notifier)
      ..clearAuthError();

    if (email.isEmpty || !email.contains('@')) {
      _triggerShake('Enter a valid email address.');
      return;
    }
    if (password.isEmpty) {
      _triggerShake('Enter your password.');
      return;
    }
    if (rawCode.isNotEmpty && !InviteCodeCodec.isValidFormat(rawCode)) {
      _triggerShake(
        'Invite codes use 8 characters without 0, O, 1, I, or L.',
        isInvite: true,
      );
      return;
    }

    setState(() {
      _localError = null;
      _inviteError = null;
    });

    if (_isSignUp) {
      final displayName = _displayNameController.text.trim();
      final username = _usernameController.text.trim();
      final strength = VoxPasswordStrength.evaluate(password);
      if (displayName.length < 2) {
        _triggerShake('Enter your display name (at least 2 characters).');
        return;
      }
      if (username.length < 2) {
        _triggerShake('Choose a handle (at least 2 characters).');
        return;
      }
      if (!strength.isAcceptable) {
        _triggerShake(
          'Password must be at least 8 characters and meet 4 of 5 strength rules.',
        );
        return;
      }
      final ok = await profileNotifier.signUp(
        email: email,
        password: password,
        displayName: displayName,
        username: username,
      );
      if (!mounted) return;
      if (!ok) {
        _shakeController.forward(from: 0);
        return;
      }
      setState(() => _step = _OnboardingStep.tastePick);
      return;
    }

    final ok = await profileNotifier.signIn(email: email, password: password);
    if (!mounted) return;
    if (!ok) {
      _shakeController.forward(from: 0);
      return;
    }
    if (rawCode.isNotEmpty && InviteCodeCodec.isValidFormat(rawCode)) {
      setState(() => _step = _OnboardingStep.tastePick);
    } else {
      profileNotifier.completeOnboarding();
      context.go('/home');
    }
  }

  int _computeCompatibilityScore() {
    final count = _pickedSongIds.length.clamp(1, 5);
    return (74 + count * 4).clamp(68, 96);
  }

  void _finishToWelcomeOrHome() {
    final code = InviteCodeCodec.normalize(_inviteController.text);
    final compatibility = _computeCompatibilityScore();
    final hasValidInvite = InviteCodeCodec.isValidFormat(code);
    if (hasValidInvite) {
      final partner = ref
          .read(chatsControllerProvider.notifier)
          .redeemInviteCode(code);
      setState(() {
        _redeemedPartnerName = partner;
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
    final profile = ref.watch(userProfileControllerProvider);
    final liveFeed = ref.watch(liveCatalogProvider);
    final motion = ref.watch(motionLevelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tasteSongs = liveFeed.value ?? catalog.songs;
    final strength = VoxPasswordStrength.evaluate(_passwordController.text);
    final activeError = _localError ?? profile.authError;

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
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: AnimatedBuilder(
                      animation: _shakeController,
                      builder: (context, child) {
                        final offset = _shakeController.isAnimating
                            ? math.sin(_shakeController.value * math.pi * 6) *
                                  (1 - _shakeController.value) *
                                  10
                            : 0.0;
                        return Transform.translate(
                          offset: Offset(offset, 0),
                          child: child,
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const VoxHeadphoneLogo(
                                size: 32,
                                showWordmark: true,
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => setState(
                                  () => _step = _OnboardingStep.intro,
                                ),
                                child: const Text('Back'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: Align(
                              key: ValueKey(_isSignUp),
                              alignment: Alignment.centerLeft,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isSignUp
                                        ? 'Create your account'
                                        : 'Welcome back',
                                    style: type.display,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _isSignUp
                                        ? 'Saved securely in Supabase. Your crews, chats & playlists stay synced.'
                                        : 'Sign in with your registered VoxBuds account.',
                                    style: type.body.copyWith(
                                      color: colors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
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
                                for (final mode in [false, true])
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _isSignUp = mode;
                                          _localError = null;
                                          _inviteError = null;
                                        });
                                        ref
                                            .read(
                                              userProfileControllerProvider
                                                  .notifier,
                                            )
                                            .clearAuthError();
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: _isSignUp == mode
                                              ? colors.auroraGradient
                                              : null,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          mode ? 'Create account' : 'Sign in',
                                          style: type.bodyStrong.copyWith(
                                            color: _isSignUp == mode
                                                ? Colors.white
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
                          PrismGlass(
                            borderRadius: 22,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AnimatedCrossFade(
                                  duration: const Duration(milliseconds: 240),
                                  crossFadeState: _isSignUp
                                      ? CrossFadeState.showFirst
                                      : CrossFadeState.showSecond,
                                  firstChild: Column(
                                    children: [
                                      TextField(
                                        controller: _displayNameController,
                                        textInputAction: TextInputAction.next,
                                        decoration: _fieldDecoration(
                                          colors,
                                          label: 'Display name',
                                          hint: 'How friends see you',
                                          icon: Icons.person_outline_rounded,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      TextField(
                                        controller: _usernameController,
                                        textInputAction: TextInputAction.next,
                                        decoration: _fieldDecoration(
                                          colors,
                                          label: 'Handle',
                                          hint: 'e.g. aarav_beats',
                                          icon: Icons.alternate_email_rounded,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                  ),
                                  secondChild: const SizedBox.shrink(),
                                ),
                                TextField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: _fieldDecoration(
                                    colors,
                                    label: 'Email address',
                                    hint: 'you@example.com',
                                    icon: Icons.mail_outline_rounded,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: _isSignUp
                                      ? TextInputAction.next
                                      : TextInputAction.done,
                                  onSubmitted: (_) {
                                    if (!_isSignUp) unawaited(_submitAuth());
                                  },
                                  decoration: _fieldDecoration(
                                    colors,
                                    label: 'Password',
                                    hint: _isSignUp
                                        ? '8+ chars with upper, digit & symbol'
                                        : 'Enter your account password',
                                    icon: Icons.lock_outline_rounded,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 20,
                                        color: colors.muted,
                                      ),
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                    ),
                                  ),
                                ),
                                AnimatedCrossFade(
                                  duration: const Duration(milliseconds: 240),
                                  crossFadeState: _isSignUp
                                      ? CrossFadeState.showFirst
                                      : CrossFadeState.showSecond,
                                  firstChild: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const SizedBox(height: 12),
                                      _PasswordStrengthMeter(
                                        strength: strength,
                                      ),
                                      const SizedBox(height: 14),
                                      TextField(
                                        controller: _inviteController,
                                        textCapitalization:
                                            TextCapitalization.characters,
                                        maxLength: 8,
                                        decoration: _fieldDecoration(
                                          colors,
                                          label:
                                              'Friend invite code (optional)',
                                          hint: '8 characters, e.g. VX7K2Q9M',
                                          icon: Icons.qr_code_2_rounded,
                                          errorText: _inviteError,
                                        ),
                                      ),
                                    ],
                                  ),
                                  secondChild: const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            child: activeError == null
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.error.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: colors.error.withValues(
                                            alpha: 0.5,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.error_outline_rounded,
                                            size: 18,
                                            color: colors.error,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              activeError,
                                              style: type.caption.copyWith(
                                                color: colors.error,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 18),
                          VoxInkButton(
                            label: profile.authBusy
                                ? (_isSignUp
                                      ? 'Creating account...'
                                      : 'Checking account...')
                                : (_isSignUp
                                      ? 'Create account & continue'
                                      : 'Sign in'),
                            icon: profile.authBusy
                                ? null
                                : Icons.arrow_forward_rounded,
                            expand: true,
                            onPressed: profile.authBusy
                                ? null
                                : () => unawaited(_submitAuth()),
                          ),
                        ],
                      ),
                    ),
                  ),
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
                    'Picked live from VibeTube, Audius, Jamendo & iTunes.',
                    style: type.body.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: tasteSongs.isEmpty
                        ? Center(
                            child: liveFeed.isLoading
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Loading live tracks from music APIs...',
                                        style: type.caption,
                                      ),
                                    ],
                                  )
                                : Text(
                                    'No live tracks loaded yet. You can continue cleanly and search any track inside.',
                                    textAlign: TextAlign.center,
                                    style: type.body.copyWith(
                                      color: colors.muted,
                                    ),
                                  ),
                          )
                        : ListView.builder(
                            itemCount: tasteSongs.take(10).length,
                            itemBuilder: (context, index) {
                              final song = tasteSongs[index];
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
                                          ? VoxPalette.violet.withValues(
                                              alpha: 0.16,
                                            )
                                          : colors.surface.withValues(
                                              alpha: 0.55,
                                            ),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: selected
                                            ? VoxPalette.violet.withValues(
                                                alpha: 0.6,
                                              )
                                            : colors.line,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        SonicFingerprintArt(
                                          seedId: song.albumId,
                                          imageUrl: song.effectiveThumbnailUrl,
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
                                                : Border.all(
                                                    color: colors.line,
                                                  ),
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
                    label: tasteSongs.isEmpty
                        ? 'Enter VoxBuds'
                        : 'Finish setup',
                    expand: true,
                    onPressed: (tasteSongs.isNotEmpty && _pickedSongIds.isEmpty)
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
                                  gradient: profile.crew.gradient,
                                ),
                                child: VoxAvatar(
                                  name: profile.displayName.isEmpty
                                      ? 'You'
                                      : profile.displayName,
                                  color: profile.crew.color,
                                  size: 52,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: CrewIdentity.forUserId(
                                    _redeemedPartnerName ?? 'bud',
                                  ).gradient,
                                ),
                                child: VoxAvatar(
                                  name: _redeemedPartnerName ?? 'Friend',
                                  color: CrewIdentity.forUserId(
                                    _redeemedPartnerName ?? 'bud',
                                  ).color,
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
                          '${_computeCompatibilityScore()}% match with ${_redeemedPartnerName ?? 'your friend'}',
                          textAlign: TextAlign.center,
                          style: type.display,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your session queue is synced from your live picks.',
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
                      if (_pickedSongIds.isNotEmpty) {
                        final firstSong = catalog.findSongById(
                          _pickedSongIds.first,
                        );
                        if (firstSong != null) {
                          unawaited(
                            ref
                                .read(playerControllerProvider.notifier)
                                .playSong(
                                  firstSong,
                                  contextIds: _pickedSongIds.toList(),
                                  contextName: 'Welcome Session',
                                ),
                          );
                        }
                      }
                      ref
                          .read(userProfileControllerProvider.notifier)
                          .completeOnboarding(
                            welcomePartnerName: _redeemedPartnerName,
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

  InputDecoration _fieldDecoration(
    VoxColors colors, {
    required String label,
    required String hint,
    required IconData icon,
    String? errorText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      errorText: errorText,
      prefixIcon: Icon(icon, size: 19, color: colors.muted),
      suffixIcon: suffixIcon,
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
    );
  }
}

class _PasswordStrengthMeter extends StatelessWidget {
  const new({required this.strength});
  final VoxPasswordStrength strength;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    final meterColor = switch (strength.score) {
      <= 1 => colors.error,
      2 => VoxPalette.amber,
      3 => VoxPalette.cyan,
      4 => CrewIdentity.moss.color,
      _ => VoxPalette.violet,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: 5,
                  margin: EdgeInsets.only(right: i < 4 ? 4 : 0),
                  decoration: BoxDecoration(
                    color: i < strength.score ? meterColor : colors.line,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            const SizedBox(width: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Text(
                strength.label,
                key: ValueKey(strength.label),
                style: type.caption.copyWith(
                  color: strength.score == 0 ? colors.muted : meterColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _CriterionPill(label: '8+ chars', met: strength.hasMinLength),
            _CriterionPill(label: 'A-Z', met: strength.hasUppercase),
            _CriterionPill(label: 'a-z', met: strength.hasLowercase),
            _CriterionPill(label: '0-9', met: strength.hasDigit),
            _CriterionPill(label: 'Symbol', met: strength.hasSpecial),
          ],
        ),
      ],
    );
  }
}

class _CriterionPill extends StatelessWidget {
  const new({required this.label, required this.met});
  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: met
            ? CrewIdentity.moss.color.withValues(alpha: 0.16)
            : colors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: met
              ? CrewIdentity.moss.color.withValues(alpha: 0.55)
              : colors.line,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedScale(
            scale: met ? 1.0 : 0.7,
            duration: const Duration(milliseconds: 180),
            child: Icon(
              met ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 12,
              color: met ? CrewIdentity.moss.color : colors.muted,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: type.caption.copyWith(
              fontSize: 11,
              color: met ? colors.text : colors.muted,
              fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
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
                      name: 'Crew',
                      color: CrewIdentity.orchid.color,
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
                            Text('Pinned Audio Echo', style: type.bodyStrong),
                            Text(
                              '01:42 • Live reaction',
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
