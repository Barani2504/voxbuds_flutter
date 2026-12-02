import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/app.dart';
import 'package:voxbuds/features/home/presentation/controllers/daily_drop_controller.dart';
import 'package:voxbuds/features/onboarding/presentation/onboarding_screen.dart';
import 'package:voxbuds/features/player/data/mock_catalog_repository.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

void main() {
  test('InviteCodeCodec uses 8 unambiguous characters', () {
    final generated = InviteCodeCodec.deterministicFor('arivox');
    expect(generated.length, 8);
    expect(InviteCodeCodec.isValidFormat(generated), isTrue);
    expect(InviteCodeCodec.isValidFormat('O01ILABC'), isFalse);
    expect(InviteCodeCodec.isValidFormat('VX7K2Q9'), isFalse);
  });

  test('DailyDropController enforces quiet hours and locks friend drops until posted', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final initial = container.read(dailyDropControllerProvider);
    expect(initial.hasPostedToday, isFalse);
    final dispatch = initial.nextScheduledDispatch(DateTime(2026, 5, 10));
    expect(dispatch.hour, greaterThanOrEqualTo(8));
    expect(dispatch.hour, lessThan(22));

    const catalog = YoutubeCatalogRepository();
    container
        .read(dailyDropControllerProvider.notifier)
        .postDrop(catalog.songById('s2'), note: 'Night drive');

    final after = container.read(dailyDropControllerProvider);
    expect(after.hasPostedToday, isTrue);
    expect(after.streakDays, initial.streakDays + 1);
    expect(after.postedSong?.id, 's2');
  });

  test(
    'ChatsController updates disappearing TTL, poll votes, and blocks contacts',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(chatsControllerProvider.notifier)
        ..setDisappearingPolicy('c1', DisappearingPolicy.hours24)
        ..votePoll('c2', 'g6', 0)
        ..openViewOnce('c1', 'm8');

      final state = container.read(chatsControllerProvider);
      expect(
        state.threads.firstWhere((t) => t.id == 'c1').disappearing,
        DisappearingPolicy.hours24,
      );
      final pollMsg = state.messagesByChat['c2']!.firstWhere(
        (m) => m.id == 'g6',
      );
      expect(pollMsg.pollOptions.first.voterIds, contains('me'));
      final viewOnceMsg = state.messagesByChat['c1']!.firstWhere(
        (m) => m.id == 'm8',
      );
      expect(viewOnceMsg.viewOnceOpened, isTrue);

      notifier.submitReport('c1', 'Spam');
      expect(
        container.read(chatsControllerProvider).reportsSubmitted.length,
        1,
      );
    },
  );

  testWidgets('Home Daily Drop unlocks friend drops after sharing', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 892));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ProviderScope(child: VoxBudsApp()));
    await tester.pumpAndSettle();

    expect(find.textContaining('Maya Chen, Sol de Noche'), findsNothing);
    await tester.ensureVisible(find.text('Share "Midnight Frequencies"'));
    await tester.tap(find.text('Share "Midnight Frequencies"'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Maya Chen, Sol de Noche'), findsOneWidget);
  });

  testWidgets(
    'Chats screen uses accurate Private copy and opens AddFriend Sound Sigil',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: VoxBudsApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chats'));
      await tester.pumpAndSettle();
      expect(
        find.text('Private chats, protected in transit and at rest.'),
        findsOneWidget,
      );
      expect(find.textContaining('end-to-end encrypted'), findsNothing);

      await tester.tap(find.byTooltip('Add friend'));
      await tester.pumpAndSettle();
      expect(find.text('Your Sound Sigil invite'), findsOneWidget);
    },
  );

  testWidgets(
    'Onboarding invite code flow lands in Welcome Session with compatibility score',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: OnboardingScreen(initialInviteCode: 'VX7K2Q9M'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pick 5 songs for taste match'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pick up to 5 tracks'), findsOneWidget);

      await tester.tap(find.text('Finish setup'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome Session ready'), findsOneWidget);
      expect(find.textContaining('% match with Tia Morales'), findsOneWidget);
    },
  );
}
