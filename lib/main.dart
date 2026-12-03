import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:voxbuds/app.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/core/config/vox_env.dart';
import 'package:voxbuds/core/flavors/app_flavor.dart';

/// Launches VoxBuds bound to a specific [AppFlavor].
void bootstrapVoxBuds(AppFlavor flavor) {
  runApp(
    ProviderScope(
      overrides: [appFlavorProvider.overrideWithValue(flavor)],
      child: const VoxBudsApp(),
    ),
  );
}

AppFlavor _resolveFlavor() => switch (appFlavor) {
  'dev' => AppFlavor.dev,
  'staging' => AppFlavor.staging,
  'prod' => AppFlavor.prod,
  _ => AppFlavor.dev,
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await VoxEnv.load();
  await SupabaseBackendService.instance.initializeIfConfigured();
  bootstrapVoxBuds(_resolveFlavor());
}
