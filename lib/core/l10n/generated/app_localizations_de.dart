// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => 'Hör mit deinen Leuten, live und synchron.';

  @override
  String get navHome => 'Start';

  @override
  String get navSearch => 'Suche';

  @override
  String get navLive => 'Live';

  @override
  String get navChats => 'Chats';

  @override
  String get navLibrary => 'Mediathek';

  @override
  String get actionSendSong => 'Song senden';

  @override
  String get actionStartSession => 'Session starten';

  @override
  String get actionJoin => 'Beitreten';

  @override
  String get calmFull => 'Voll';

  @override
  String get calmGentle => 'Sanft';

  @override
  String get calmStill => 'Ruhig';

  @override
  String get privacyNote =>
      'Private Nachrichten sind bei Übertragung und Speicherung geschützt.';
}
