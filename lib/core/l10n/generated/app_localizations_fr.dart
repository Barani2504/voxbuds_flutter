// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => 'Écoutez avec vos proches, en direct et en synchro.';

  @override
  String get navHome => 'Accueil';

  @override
  String get navSearch => 'Rechercher';

  @override
  String get navLive => 'En direct';

  @override
  String get navChats => 'Messages';

  @override
  String get navLibrary => 'Bibliothèque';

  @override
  String get actionSendSong => 'Envoyer un titre';

  @override
  String get actionStartSession => 'Lancer une session';

  @override
  String get actionJoin => 'Rejoindre';

  @override
  String get calmFull => 'Complet';

  @override
  String get calmGentle => 'Doux';

  @override
  String get calmStill => 'Immobile';

  @override
  String get privacyNote => 'Messages privés protégés en transit et au repos.';
}
