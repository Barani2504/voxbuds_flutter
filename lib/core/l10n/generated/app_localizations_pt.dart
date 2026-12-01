// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => 'Ouça com a sua galera, ao vivo e em sincronia.';

  @override
  String get navHome => 'Início';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navLive => 'Ao vivo';

  @override
  String get navChats => 'Conversas';

  @override
  String get navLibrary => 'Biblioteca';

  @override
  String get actionSendSong => 'Enviar música';

  @override
  String get actionStartSession => 'Iniciar sessão';

  @override
  String get actionJoin => 'Entrar';

  @override
  String get calmFull => 'Completo';

  @override
  String get calmGentle => 'Suave';

  @override
  String get calmStill => 'Parado';

  @override
  String get privacyNote =>
      'Mensagens privadas protegidas em trânsito e em repouso.';
}
