import 'dart:ui';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ar.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_fa.dart';
import 'package:fetu/l10n/app_localizations_kk.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:fetu/l10n/app_localizations_tr.dart';
import 'package:fetu/l10n/app_localizations_ur.dart';

/// Активные переводы для подписей вне виджетов (системное уведомление).
AppLocalizations activeLocalizations() {
  return switch (activeLanguageTag()) {
    'en' => AppLocalizationsEn(),
    'ur' => AppLocalizationsUr(),
    'tr' => AppLocalizationsTr(),
    'fa' => AppLocalizationsFa(),
    'ar' => AppLocalizationsAr(),
    'kk' => AppLocalizationsKk(),
    _ => AppLocalizationsRu(),
  };
}

/// Язык интерфейса для форматирования чисел в уведомлении.
///
/// Ручной выбор языка в настройках приоритетнее языка системы.
String activeLanguageTag() {
  final forced = sl<SettingsController>().language.languageCode;
  final code = forced ?? PlatformDispatcher.instance.locale.languageCode;
  return switch (code) {
    'en' => 'en',
    'ur' => 'ur',
    'tr' => 'tr',
    'fa' => 'fa',
    'ar' => 'ar',
    'kk' => 'kk',
    _ => 'ru',
  };
}
