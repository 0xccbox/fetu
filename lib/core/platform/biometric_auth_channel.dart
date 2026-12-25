/// Системная проверка отпечатка (только сильная биометрия) и блокировки экрана.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../constants/app_lock_constants.dart';
import 'platform_capabilities.dart';

/// Доступные на устройстве способы системной проверки личности.
@immutable
class BiometricCapability {
  /// Создаёт снимок возможностей.
  const BiometricCapability({
    this.statusKnown = true,
    this.biometricAvailable = false,
    this.deviceCredentialAvailable = false,
    this.deviceAuthAvailable = false,
  });

  /// Недоступно на платформе или подтверждено ОС как отключённое.
  static const BiometricCapability unavailable = BiometricCapability();

  /// Не удалось достоверно узнать состояние у ОС (fail-closed при сбое).
  static const BiometricCapability unknown =
      BiometricCapability(statusKnown: false);

  /// Подтверждён ли ответ ОС без ошибок (отличает «нет замка» от сбоя канала).
  final bool statusKnown;

  /// Доступна ли сильная биометрия (`BIOMETRIC_STRONG` / Class 3).
  final bool biometricAvailable;

  /// Задан ли на устройстве системный PIN, пароль или графический ключ.
  final bool deviceCredentialAvailable;

  /// Можно ли использовать режим «Отпечаток / блокировка телефона».
  final bool deviceAuthAvailable;

  @override
  bool operator ==(Object other) =>
      other is BiometricCapability &&
      other.statusKnown == statusKnown &&
      other.biometricAvailable == biometricAvailable &&
      other.deviceCredentialAvailable == deviceCredentialAvailable &&
      other.deviceAuthAvailable == deviceAuthAvailable;

  @override
  int get hashCode => Object.hash(
        statusKnown,
        biometricAvailable,
        deviceCredentialAvailable,
        deviceAuthAvailable,
      );
}

/// Итог системного запроса биометрии или блокировки устройства.
enum BiometricAuthOutcome {
  /// Проверка пройдена.
  success,

  /// Пользователь отменил или закрыл окно.
  cancelled,

  /// Слишком много попыток — ОС временно заблокировала датчик.
  lockout,

  /// Биометрия или блокировка экрана сейчас недоступны.
  unavailable,

  /// Другой запрос проверки уже открыт.
  busy,

  /// Непредвиденная ошибка нативного слоя.
  error,
}

/// Контракт системной проверки биометрии (подменяется в тестах).
abstract class DeviceAuthClient {
  /// Возвращает возможности текущего устройства.
  Future<BiometricCapability> getCapabilities();

  /// Показывает системный запрос проверки.
  ///
  /// При [allowDeviceCredential] разрешается запасной код экрана телефона;
  /// иначе требуется строго сильная биометрия (для входа поверх PIN Fetu).
  Future<BiometricAuthOutcome> authenticate({
    required bool allowDeviceCredential,
    required String title,
    String? subtitle,
    required String negativeButton,
  });
}

/// Тонкая обёртка над MethodChannel `com.fetu.app/biometric`.
class BiometricAuthChannel implements DeviceAuthClient {
  /// Создаёт обёртку. На платформах без нативной реализации безопасно
  /// возвращает [BiometricCapability.unavailable].
  BiometricAuthChannel({@visibleForTesting MethodChannel? channel})
      : _channel = channel ?? _defaultChannel();

  final MethodChannel? _channel;

  static MethodChannel? _defaultChannel() {
    if (!PlatformCapabilities.current().supportsDeviceAuth) return null;
    return const MethodChannel(AppLockConstants.biometricChannelName);
  }

  @override
  Future<BiometricCapability> getCapabilities() async {
    final channel = _channel;
    if (channel == null) return BiometricCapability.unavailable;
    try {
      final raw = await channel.invokeMapMethod<String, dynamic>(
        'getCapabilities',
      );
      if (raw == null) return BiometricCapability.unknown;
      return BiometricCapability(
        statusKnown: raw['statusKnown'] == true,
        biometricAvailable: raw['biometricAvailable'] == true,
        deviceCredentialAvailable: raw['deviceCredentialAvailable'] == true,
        deviceAuthAvailable: raw['deviceAuthAvailable'] == true,
      );
    } on PlatformException {
      return BiometricCapability.unknown;
    } on MissingPluginException {
      return BiometricCapability.unknown;
    }
  }

  @override
  Future<BiometricAuthOutcome> authenticate({
    required bool allowDeviceCredential,
    required String title,
    String? subtitle,
    required String negativeButton,
  }) async {
    final channel = _channel;
    if (channel == null) return BiometricAuthOutcome.unavailable;
    try {
      final raw = await channel.invokeMethod<String>(
        'authenticate',
        {
          'allowDeviceCredential': allowDeviceCredential,
          'title': title,
          'subtitle': subtitle,
          'negativeButton': negativeButton,
        },
      );
      return switch (raw) {
        'success' => BiometricAuthOutcome.success,
        'cancelled' => BiometricAuthOutcome.cancelled,
        'lockout' => BiometricAuthOutcome.lockout,
        'unavailable' => BiometricAuthOutcome.unavailable,
        'busy' => BiometricAuthOutcome.busy,
        _ => BiometricAuthOutcome.error,
      };
    } on PlatformException {
      return BiometricAuthOutcome.error;
    } on MissingPluginException {
      return BiometricAuthOutcome.unavailable;
    }
  }
}
