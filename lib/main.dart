import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:voxbuds/app.dart';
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

void main() => bootstrapVoxBuds(AppFlavor.prod);
