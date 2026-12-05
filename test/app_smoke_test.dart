import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/app.dart';
import 'package:voxbuds/core/error/vox_error.dart';
import 'package:voxbuds/core/flavors/app_flavor.dart';
import 'package:voxbuds/core/l10n/generated/app_localizations.dart';
import 'package:voxbuds/core/l10n/supported_locales.dart';

import 'helpers/test_fixtures.dart';

void main() {
  test(
    'AppFlavor exposes distinct applicationIds for dev, staging, and prod',
    () {
      expect(AppFlavor.dev.applicationId, 'com.voxbuds.app.dev');
      expect(AppFlavor.staging.applicationId, 'com.voxbuds.app.staging');
      expect(AppFlavor.prod.applicationId, 'com.voxbuds.app');
      expect(AppFlavor.dev.useMockRepositories, isTrue);
      expect(AppFlavor.prod.useMockRepositories, isFalse);
    },
  );

  test('Result sealed hierarchy models Ok and Err outcomes', () {
    const Result<int> ok = Ok<int>(42);
    const Result<int> err = Err<int>(
      ValidationVoxError(
        'Invite code expired',
        recoveryHint: 'Ask your Bud for a fresh code.',
      ),
    );

    expect(ok, isA<Ok<int>>());
    expect((ok as Ok<int>).value, 42);
    expect(err, isA<Err<int>>());
    expect((err as Err<int>).error.recoveryHint, isNotNull);
  });

  test(
    'VoxLocales includes English, world languages, and Indian languages',
    () {
      final codes = AppLocalizations.supportedLocales
          .map((l) => l.languageCode)
          .toSet();
      expect(
        codes,
        containsAll(<String>[
          'en',
          'hi',
          'ta',
          'te',
          'kn',
          'ml',
          'bn',
          'mr',
          'gu',
          'pa',
          'es',
          'fr',
          'de',
          'pt',
          'ja',
          'ko',
          'zh',
          'ar',
        ]),
      );
      expect(VoxLocales.options.length, codes.length);
    },
  );

  testWidgets('VoxBudsApp renders localized title and tagline cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...voxTestOverrides(),
          appFlavorProvider.overrideWithValue(AppFlavor.dev),
        ],
        child: const VoxBudsApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 450));

    expect(
      find.text('Listen with your people, live and in sync.'),
      findsOneWidget,
    );
    expect(find.textContaining('com.voxbuds.app'), findsNothing);
  });

  testWidgets('VoxBudsApp switches to Hindi locale cleanly', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: voxTestOverrides(),
        child: const VoxBudsApp(locale: Locale('hi')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 450));

    expect(
      find.text('अपने लोगों के साथ सुनें, लाइव और एक साथ।'),
      findsOneWidget,
    );
  });
}
