// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => 'استمع مع أصدقائك مباشرة وبالتزامن.';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navSearch => 'بحث';

  @override
  String get navLive => 'مباشر';

  @override
  String get navChats => 'الدردشات';

  @override
  String get navLibrary => 'المكتبة';

  @override
  String get actionSendSong => 'إرسال أغنية';

  @override
  String get actionStartSession => 'بدء جلسة';

  @override
  String get actionJoin => 'انضمام';

  @override
  String get calmFull => 'كامل';

  @override
  String get calmGentle => 'لطيف';

  @override
  String get calmStill => 'ساكن';

  @override
  String get privacyNote => 'الرسائل الخاصة محمية أثناء النقل والتخزين.';
}
