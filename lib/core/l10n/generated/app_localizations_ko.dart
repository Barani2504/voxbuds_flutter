// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => '내 사람들과 함께 라이브로 맞춰 들으세요.';

  @override
  String get navHome => '홈';

  @override
  String get navSearch => '검색';

  @override
  String get navLive => '라이브';

  @override
  String get navChats => '채팅';

  @override
  String get navLibrary => '라이브러리';

  @override
  String get actionSendSong => '노래 보내기';

  @override
  String get actionStartSession => '세션 시작';

  @override
  String get actionJoin => '참여';

  @override
  String get calmFull => '전체';

  @override
  String get calmGentle => '부드럽게';

  @override
  String get calmStill => '정지';

  @override
  String get privacyNote => '비공개 메시지는 전송 및 저장 시 보호됩니다.';
}
