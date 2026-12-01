// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'VoxBuds';

  @override
  String get tagline => '与你的好友实时同步一起听。';

  @override
  String get navHome => '主页';

  @override
  String get navSearch => '搜索';

  @override
  String get navLive => '直播';

  @override
  String get navChats => '聊天';

  @override
  String get navLibrary => '音乐库';

  @override
  String get actionSendSong => '发送歌曲';

  @override
  String get actionStartSession => '开始房间';

  @override
  String get actionJoin => '加入';

  @override
  String get calmFull => '完整';

  @override
  String get calmGentle => '轻柔';

  @override
  String get calmStill => '静止';

  @override
  String get privacyNote => '私人消息在传输和存储中均受保护。';
}
