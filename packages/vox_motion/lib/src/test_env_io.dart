import 'dart:io' show Platform;

/// VM/IO implementation reporting whether execution runs inside `flutter test`.
bool get isFlutterTestEnv => Platform.environment.containsKey('FLUTTER_TEST');
