import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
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

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: switch (_step) {
            _OnboardingStep.intro => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SonicFingerprintArt(seedId: 'voxbuds_seed', size: 32),
                    const SizedBox(width: 10),
                    Text('VoxBuds', style: type.title),
                    const Spacer(),
                    TextButton(
                      onPressed: () =>
                          setState(() => _step = _OnboardingStep.authAndInvite),
                      child: const Text('Skip'),
                    ),
                  ],
                ),
                const Spacer(),
                Center(
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.line),
                    ),
                    alignment: Alignment.center,
                    child: SonicFingerprintArt(
                      seedId: 'intro_slide_$_slide',
                      size: 120,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(_introSlides[_slide].title, style: type.display),
                const SizedBox(height: 10),
                Text(
                  _introSlides[_slide].body,
                  style: type.body.copyWith(color: colors.muted),
                ),
                const Spacer(),
                Row(
                  children: [
                    for (var i = 0; i < _introSlides.length; i++)
                      Container(
                        width: i == _slide ? 24 : 8,
                        height: 6,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: i == _slide ? colors.brand : colors.line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () {
                        if (_slide < _introSlides.length - 1) {
                          setState(() => _slide++);
                        } else {
                          setState(() => _step = _OnboardingStep.authAndInvite);
                        }
                      },
                      child: Text(
                        _slide < _introSlides.length - 1
                            ? 'Next'
                            : 'Get started',
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _OnboardingStep.authAndInvite => SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const SonicFingerprintArt(
                        seedId: 'voxbuds_seed',
                        size: 32,
                      ),
                      const SizedBox(width: 10),
                      Text('VoxBuds', style: type.title),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text('Create your account', style: type.display),
                  const SizedBox(height: 6),
                  Text(
                    'Private by default. Bring one friend or your whole crew.',
                    style: type.body.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: 20),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Email')),
                      ButtonSegment(value: true, label: Text('Phone')),
                    ],
                    selected: {_usePhone},
                    onSelectionChanged: (sel) {
                      setState(() {
                        _usePhone = sel.first;
                        _authController.text = _usePhone
                            ? '+44 7700 900 412'
                            : 'ari@vance.studio';
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _authController,
                    keyboardType: _usePhone
                        ? TextInputType.phone
                        : TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: _usePhone ? 'Phone number' : 'Email address',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _inviteController,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 8,
                    decoration: InputDecoration(
                      labelText: 'Friend invite code (optional)',
                      hintText: '8 characters, e.g. VX7K2Q9M',
                      errorText: _inviteError,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _proceedFromAuth,
                    child: const Text('Pick 5 songs for taste match'),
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
                      return CheckboxListTile(
                        value: selected,
                        title: Text(song.title, style: type.bodyStrong),
                        subtitle: Text(artist.name, style: type.caption),
                        secondary: SonicFingerprintArt(
                          seedId: song.albumId,
                          size: 44,
                        ),
                        onChanged: (_) {
                          setState(() {
                            if (selected) {
                              _pickedSongIds.remove(song.id);
                            } else if (_pickedSongIds.length < 5) {
                              _pickedSongIds.add(song.id);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _pickedSongIds.isEmpty
                      ? null
                      : _finishToWelcomeOrHome,
                  child: const Text('Finish setup'),
                ),
              ],
            ),
            _OnboardingStep.welcomeSession => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: SizedBox(
                    width: 140,
                    height: 140,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (!motion.isStill)
                          RingBurst(
                            trigger: _welcomePulse,
                            color: colors.sodium,
                            radius: 99,
                            maxScale: 1.5,
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            PresenceOrb(
                              name: 'Ari Vance',
                              crewColor: CrewIdentity.forUserId('me').color,
                              labelColor: CrewIdentity.forUserId('me')
                                  .contrastLabel,
                              glyph: CrewIdentity.forUserId('me').glyph,
                              size: 52,
                              liveAmbientEnabled: false,
                            ),
                            const SizedBox(width: 8),
                            PresenceOrb(
                              name: 'Tia Morales',
                              crewColor: CrewIdentity.forUserId('tiamusic')
                                  .color,
                              labelColor: CrewIdentity.forUserId('tiamusic')
                                  .contrastLabel,
                              glyph: CrewIdentity.forUserId('tiamusic').glyph,
                              size: 52,
                              liveAmbientEnabled: false,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.raised,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.line),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.sodium,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Welcome Session ready',
                          style: type.caption.copyWith(
                            color: colors.onSodium,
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
                FilledButton(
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
                  child: const Text('Start Welcome Session'),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}

class _IntroSlide {
  const new({required this.title, required this.body});
  final String title;
  final String body;
}

const List<_IntroSlide> _introSlides = [
  _IntroSlide(
    title: 'Listen with your people, live and in sync',
    body: 'Pass the Aux or spin up a Sync Room with one friend or a full crew.',
  ),
  _IntroSlide(
    title: 'Pin Echoes onto the exact second',
    body: 'Leave voice clips, reactions, and notes inside your circle.',
  ),
  _IntroSlide(
    title: 'Keep a Daily Drop ritual',
    body: "Share one track during your daily two-minute window to see friends' picks.",
  ),
];
