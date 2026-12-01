// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => 'Listen with your people, live and in sync.';

  @override
  String get navHome => 'Home';

  @override
  String get navSearch => 'Search';

  @override
  String get navLive => 'Live';

  @override
  String get navChats => 'Chats';

  @override
  String get navLibrary => 'Library';

  @override
  String get actionSendSong => 'Send song';

  @override
  String get actionStartSession => 'Start session';

  @override
  String get actionJoin => 'Join';

  @override
  String get calmFull => 'Full';

  @override
  String get calmGentle => 'Gentle';

  @override
  String get calmStill => 'Still';

  @override
  String get privacyNote =>
      'Private messages protected in transit and at rest.';
}
