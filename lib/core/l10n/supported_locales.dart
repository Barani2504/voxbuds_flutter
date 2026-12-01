import 'package:flutter/widgets.dart';
import 'package:voxbuds/core/l10n/generated/app_localizations.dart';

/// Metadata for each locale supported by VoxBuds (`gen_l10n`).
class SupportedLocaleOption {
  const new({
    required this.locale,
    required this.nativeName,
    required this.regionGroup,
  });

  final Locale locale;
  final String nativeName;
  final String regionGroup;
}

/// World and Indian languages linked via `gen_l10n` + `flutter_localizations`.
abstract final class VoxLocales {
  static const List<SupportedLocaleOption> options = [
    SupportedLocaleOption(
      locale: Locale('en'),
      nativeName: 'English',
      regionGroup: 'Global',
    ),
    SupportedLocaleOption(
      locale: Locale('hi'),
      nativeName: 'हिन्दी',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('ta'),
      nativeName: 'தமிழ்',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('te'),
      nativeName: 'తెలుగు',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('kn'),
      nativeName: 'ಕನ್ನಡ',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('ml'),
      nativeName: 'മലയാളം',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('bn'),
      nativeName: 'বাংলা',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('mr'),
      nativeName: 'मराठी',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('gu'),
      nativeName: 'ગુજરાતી',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('pa'),
      nativeName: 'ਪੰਜਾਬੀ',
      regionGroup: 'India',
    ),
    SupportedLocaleOption(
      locale: Locale('es'),
      nativeName: 'Español',
      regionGroup: 'Global',
    ),
    SupportedLocaleOption(
      locale: Locale('fr'),
      nativeName: 'Français',
      regionGroup: 'Global',
    ),
    SupportedLocaleOption(
      locale: Locale('de'),
      nativeName: 'Deutsch',
      regionGroup: 'Global',
    ),
    SupportedLocaleOption(
      locale: Locale('pt'),
      nativeName: 'Português',
      regionGroup: 'Global',
    ),
    SupportedLocaleOption(
      locale: Locale('ja'),
      nativeName: '日本語',
      regionGroup: 'Global',
    ),
    SupportedLocaleOption(
      locale: Locale('ko'),
      nativeName: '한국어',
      regionGroup: 'Global',
    ),
    SupportedLocaleOption(
      locale: Locale('zh'),
      nativeName: '中文',
      regionGroup: 'Global',
    ),
    SupportedLocaleOption(
      locale: Locale('ar'),
      nativeName: 'العربية',
      regionGroup: 'Global',
    ),
  ];

  static List<Locale> get supported => AppLocalizations.supportedLocales;
}
