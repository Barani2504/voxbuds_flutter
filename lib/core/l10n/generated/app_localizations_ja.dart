// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => '仲間と一緒に、ライブでシンクロして聴こう。';

  @override
  String get navHome => 'ホーム';

  @override
  String get navSearch => '検索';

  @override
  String get navLive => 'ライブ';

  @override
  String get navChats => 'チャット';

  @override
  String get navLibrary => 'ライブラリ';

  @override
  String get actionSendSong => '曲を送る';

  @override
  String get actionStartSession => 'セッションを開始';

  @override
  String get actionJoin => '参加';

  @override
  String get calmFull => 'フル';

  @override
  String get calmGentle => 'ジェントル';

  @override
  String get calmStill => 'スティル';

  @override
  String get privacyNote => 'プライベートメッセージは通信中および保存時に保護されます。';
}
