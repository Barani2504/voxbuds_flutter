/// Build-time environment flavors for VoxBuds Android builds.
enum AppFlavor {
  dev(
    label: 'VoxBuds Dev',
    applicationId: 'com.voxbuds.app.dev',
    useMockRepositories: true,
  ),
  staging(
    label: 'VoxBuds Staging',
    applicationId: 'com.voxbuds.app.staging',
    useMockRepositories: false,
  ),
  prod(
    label: 'VoxBuds',
    applicationId: 'com.voxbuds.app',
    useMockRepositories: false,
  );

  new({
    required this.label,
    required this.applicationId,
    required this.useMockRepositories,
  });

  /// Human-readable app name shown for this flavor.
  final String label;

  /// Android `applicationId` configured in `build.gradle.kts`.
  final String applicationId;

  /// Whether mocked seed repositories are active by default.
  final bool useMockRepositories;
}
