/// Модели блокировки приложения PIN-кодом.
library;

import 'dart:convert';

import 'package:meta/meta.dart';

import '../../../core/constants/app_lock_constants.dart';

/// Через сколько времени после возврата в приложение спрашивать PIN.
enum AppLockReturnDelay {
  /// Сразу при возврате.
  immediate(Duration.zero),

  /// Через минуту.
  oneMinute(Duration(minutes: 1)),

  /// Через пять минут.
  fiveMinutes(Duration(minutes: 5)),

  /// Через пятнадцать минут.
  fifteenMinutes(Duration(minutes: 15));

  const AppLockReturnDelay(this.duration);

  /// Порог, после которого приложение закрывается PIN-кодом.
  final Duration duration;

  /// Разбирает имя значения; неизвестное — значение по умолчанию.
  static AppLockReturnDelay fromName(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return oneMinute;
  }
}

/// Настройки блокировки (без секретов, можно хранить в обычном Hive).
@immutable
class AppLockSettings {
  /// Создаёт настройки.
  const AppLockSettings({
    this.enabled = false,
    this.returnDelay = AppLockReturnDelay.oneMinute,
    this.hideInRecents = false,
  });

  /// Включён ли PIN.
  final bool enabled;

  /// Через сколько спрашивать PIN после возврата в приложение.
  final AppLockReturnDelay returnDelay;

  /// Скрывать ли содержимое в списке недавних (Android).
  final bool hideInRecents;

  /// Копия с изменёнными полями.
  AppLockSettings copyWith({
    bool? enabled,
    AppLockReturnDelay? returnDelay,
    bool? hideInRecents,
  }) =>
      AppLockSettings(
        enabled: enabled ?? this.enabled,
        returnDelay: returnDelay ?? this.returnDelay,
        hideInRecents: hideInRecents ?? this.hideInRecents,
      );

  /// Сериализует настройки.
  String toJsonString() => jsonEncode({
        'enabled': enabled,
        'return_delay': returnDelay.name,
        'hide_in_recents': hideInRecents,
      });

  /// Разбирает настройки; при ошибке возвращает значения по умолчанию.
  static AppLockSettings fromJsonString(String? raw) =>
      tryFromJsonString(raw) ?? const AppLockSettings();

  /// Разбирает настройки; `null` — запись отсутствует или повреждена.
  static AppLockSettings? tryFromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      final enabledRaw = map['enabled'];
      if (enabledRaw != null && enabledRaw is! bool) return null;
      final delayRaw = map['return_delay'];
      return AppLockSettings(
        enabled: enabledRaw == true,
        returnDelay: AppLockReturnDelay.fromName(
          delayRaw is String ? delayRaw : null,
        ),
        hideInRecents: map['hide_in_recents'] == true,
      );
    } on Object {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is AppLockSettings &&
      other.enabled == enabled &&
      other.returnDelay == returnDelay &&
      other.hideInRecents == hideInRecents;

  @override
  int get hashCode => Object.hash(enabled, returnDelay, hideInRecents);
}

/// Итог операции с PIN.
enum AppLockResult {
  /// Успех.
  success,

  /// Неверный текущий PIN (или попытка открыть с неверным PIN).
  wrongPin,

  /// PIN не из 4–8 цифр.
  invalidPin,

  /// Слишком много ошибок — нужно подождать.
  blocked,

  /// PIN уже задан; для смены нужен текущий.
  alreadyConfigured,

  /// PIN ещё не задан.
  notConfigured,

  /// Сбой защищённого хранилища.
  storageError,
}

/// Проверяет формат PIN: только цифры, длина 4–8.
bool isValidPin(String pin) {
  if (pin.length < AppLockConstants.minPinLength ||
      pin.length > AppLockConstants.maxPinLength) {
    return false;
  }
  for (final unit in pin.codeUnits) {
    if (unit < 0x30 || unit > 0x39) return false;
  }
  return true;
}
