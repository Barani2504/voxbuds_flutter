// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => 'Escucha con tu gente, en vivo y en sincronía.';

  @override
  String get navHome => 'Inicio';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navLive => 'En vivo';

  @override
  String get navChats => 'Chats';

  @override
  String get navLibrary => 'Biblioteca';

  @override
  String get actionSendSong => 'Enviar canción';

  @override
  String get actionStartSession => 'Iniciar sesión';

  @override
  String get actionJoin => 'Unirse';

  @override
  String get calmFull => 'Completo';

  @override
  String get calmGentle => 'Suave';

  @override
  String get calmStill => 'Quieto';

  @override
  String get privacyNote =>
      'Mensajes privados protegidos en tránsito y en reposo.';
}
