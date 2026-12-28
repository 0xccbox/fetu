/// Модели блокировки приложения PIN-кодом.
library;

import 'dart:convert';

import 'package:meta/meta.dart';

import '../../../core/constants/app_lock_constants.dart';

/// Способ защиты входа в приложение.
enum AppLockMode {
  /// Собственный PIN-код Fetu (с необязательным отпечатком поверх него).
  pin,

  /// Системный отпечаток / блокировка экрана телефона без отдельного PIN.
  deviceAuth;

  /// Разбирает имя режима; неизвестное — безопасный режим по умолчанию [pin].
  static AppLockMode fromName(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return pin;
  }
}

/// Через сколько времени после возврата в приложение спрашивать защиту.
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

  /// Порог, после которого приложение снова закрывается.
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
    this.mode = AppLockMode.pin,
    this.biometricWithPin = false,
    this.returnDelay = AppLockReturnDelay.oneMinute,
    this.hideInRecents = false,
  });

  /// Включена ли защита входа.
  final bool enabled;

  /// Активный режим защиты (обратно совместимо со старыми записями без `mode`).
  final AppLockMode mode;

  /// Разрешать ли сильную биометрию поверх собственного PIN Fetu.
  final bool biometricWithPin;

  /// Через сколько спрашивать защиту после возврата в приложение.
  final AppLockReturnDelay returnDelay;

  /// Скрывать ли содержимое в списке недавних (Android).
  final bool hideInRecents;

  /// Копия с изменёнными полями.
  AppLockSettings copyWith({
    bool? enabled,
    AppLockMode? mode,
    bool? biometricWithPin,
    AppLockReturnDelay? returnDelay,
    bool? hideInRecents,
  }) =>
      AppLockSettings(
        enabled: enabled ?? this.enabled,
        mode: mode ?? this.mode,
        biometricWithPin: biometricWithPin ?? this.biometricWithPin,
        returnDelay: returnDelay ?? this.returnDelay,
        hideInRecents: hideInRecents ?? this.hideInRecents,
      );

  /// Сериализует настройки.
  String toJsonString() => jsonEncode({
        'enabled': enabled,
        'mode': mode.name,
        'biometric_with_pin': biometricWithPin,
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
      final modeRaw = map['mode'];
      final bioRaw = map['biometric_with_pin'];
      if (bioRaw != null && bioRaw is! bool) return null;
      return AppLockSettings(
        enabled: enabledRaw == true,
        mode: AppLockMode.fromName(modeRaw is String ? modeRaw : null),
        biometricWithPin: bioRaw == true,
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
      other.mode == mode &&
      other.biometricWithPin == biometricWithPin &&
      other.returnDelay == returnDelay &&
      other.hideInRecents == hideInRecents;

  @override
  int get hashCode => Object.hash(
        enabled,
        mode,
        biometricWithPin,
        returnDelay,
        hideInRecents,
      );
}

/// Итог операции с защитой входа.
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

  /// Режим PIN включён, но валидной записи PIN нет — нужен сброс приложения.
  pinRecoveryRequired,

  /// Пользователь отменил системную проверку отпечатка / кода телефона.
  cancelled,

  /// ОС временно заблокировала датчик после слишком большого числа попыток.
  biometricLockout,

  /// На устройстве нет доступного отпечатка или блокировки экрана.
  biometricUnavailable,

  /// Сбой защищённого хранилища или системного запроса.
  storageError,
}

/// Локализованные тексты системного диалога отпечатка / блокировки телефона.
@immutable
class DeviceAuthPrompt {
  /// Создаёт параметры текста для системного окна ОС.
  const DeviceAuthPrompt({
    required this.title,
    this.subtitle,
    required this.negativeButton,
  });

  /// Заголовок окна ОС.
  final String title;

  /// Короткое пояснение под заголовком.
  final String? subtitle;

  /// Подпись кнопки отмены / перехода к запасному способу.
  final String negativeButton;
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
