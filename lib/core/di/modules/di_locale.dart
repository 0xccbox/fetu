import 'dart:ui';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';

/// Активные переводы для подписей вне виджетов (системное уведомление).
AppLocalizations activeLocalizations() {
  final code = activeLanguageTag();
  return code == 'en' ? AppLocalizationsEn() : AppLocalizationsRu();
}

/// Язык интерфейса для форматирования чисел в уведомлении.
///
/// Ручной выбор языка в настройках приоритетнее языка системы.
String activeLanguageTag() {
  final forced = sl<SettingsController>().language.languageCode;
  final code = forced ?? PlatformDispatcher.instance.locale.languageCode;
  return code == 'en' ? 'en' : 'ru';
}
