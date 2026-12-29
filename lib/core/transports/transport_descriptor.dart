/// Паспорт транспорта: возможности, платформы, жизненный цикл и ограничения.
///
/// Единое описание для встроенных протоколов `sing-box-lx` и будущих внешних
/// модулей. Позволяет UI, failover и супервизору модулей принимать решения по
/// возможностям, не смешивая их с флагами конкретного ядра.
library;

import 'package:meta/meta.dart';

import '../platform/platform_capabilities.dart';

/// Откуда берётся транспорт.
enum TransportBackend {
  /// Встроенный протокол `sing-box-lx`.
  core,

  /// Изолированный внешний модуль (sidecar с локальным SOCKS5).
  module,
}

/// Возможности транспорта по сетям и требованиям к окружению.
@immutable
class TransportCapabilities {
  const TransportCapabilities({
    required this.tcp,
    required this.udp,
    this.ipv6 = true,
    this.requiresDirectUpstream = false,
    this.requiresPhysicalDns = false,
  });

  /// Умеет нести TCP.
  final bool tcp;

  /// Умеет нести UDP.
  final bool udp;

  /// Умеет нести IPv6.
  final bool ipv6;

  /// Исходящее соединение модуля должно идти мимо TUN (видеосервис, DNS, S3).
  final bool requiresDirectUpstream;

  /// Модулю нужны DNS-серверы физической сети.
  final bool requiresPhysicalDns;
}

/// Класс производительности/задержки транспорта для UI и эвристик выбора.
enum TransportPerformanceClass {
  /// Обычный быстрый канал (TCP/UDP-протоколы ядра).
  fast,

  /// Умеренная задержка (DNS-туннели, часть модулей).
  medium,

  /// Высокая задержка/низкая скорость (медленные модули).
  slow,
}

/// Политика безопасности для конфигурации транспорта (особенно модулей).
@immutable
class TransportSafetyPolicy {
  const TransportSafetyPolicy({
    this.allowedConfigFields,
    this.forbidLocalListeners = true,
    this.redactKeys = const <String>{},
  });

  /// Allowlist полей конфига; `null` — ограничение не задано (встроенный
  /// протокол, поля валидирует собственный builder).
  final Set<String>? allowedConfigFields;

  /// Запрещать модулю задавать listen-адрес/порт (Fetu выделяет loopback).
  final bool forbidLocalListeners;

  /// Ключи, значения которых нельзя писать в логи/диагностику.
  final Set<String> redactKeys;

  /// Разрешено ли поле конфига с именем [key].
  bool allowsField(String key) =>
      allowedConfigFields == null || allowedConfigFields!.contains(key);
}

/// UI-метаданные транспорта.
@immutable
class TransportUiMetadata {
  const TransportUiMetadata({
    this.experimental = false,
    this.whitelistFriendly = false,
    this.performance = TransportPerformanceClass.fast,
  });

  /// Экспериментальный транспорт (показывать предупреждение).
  final bool experimental;

  /// Полезен ли в режиме белых списков оператора.
  final bool whitelistFriendly;

  /// Класс задержки/скорости для UI и выбора кандидатов.
  final TransportPerformanceClass performance;
}

/// Бюджеты времени для запуска, проверки и здоровья транспорта.
@immutable
class TransportLifecycleProfile {
  const TransportLifecycleProfile({
    required this.startupBudget,
    this.readyProbeTimeout = const Duration(seconds: 8),
    this.healthInterval = const Duration(seconds: 5),
    this.healthProbeTimeout = const Duration(seconds: 4),
    this.deadEndWindow = const Duration(seconds: 15),
    this.failureThreshold = 3,
    this.autoSelectable = true,
  });

  /// Сколько ждём готовности транспорта до честной ошибки.
  final Duration startupBudget;

  /// Таймаут одной проверки готовности/зонда.
  final Duration readyProbeTimeout;

  /// Интервал фоновой проверки здоровья.
  final Duration healthInterval;

  /// Таймаут одного health-зонда.
  final Duration healthProbeTimeout;

  /// Окно подтверждения «канал тихо умер».
  final Duration deadEndWindow;

  /// Сколько неудач подряд до переключения.
  final int failureThreshold;

  /// Можно ли выбирать транспорт в автоматическом режиме без явного приоритета.
  final bool autoSelectable;
}

/// Описание транспорта для реестра и интерфейса.
@immutable
class TransportDescriptor {
  const TransportDescriptor({
    required this.id,
    required this.displayName,
    required this.backend,
    required this.capabilities,
    required this.lifecycle,
    this.defaultPriority = 20,
    this.platforms = const {
      PlatformKind.android,
      PlatformKind.ios,
      PlatformKind.macos,
      PlatformKind.windows,
      PlatformKind.linux,
    },
    this.androidAbis = const {'arm64-v8a', 'x86_64'},
    this.safety = const TransportSafetyPolicy(),
    this.ui = const TransportUiMetadata(),
    this.moduleId,
    this.supported = true,
    this.uriSchemes = const <String>[],
    this.licenseNotice,
  });

  /// Стабильный идентификатор (совпадает с именем протокола/модуля).
  final String id;

  /// Отображаемое имя.
  final String displayName;

  /// Встроенный протокол или внешний модуль.
  final TransportBackend backend;

  /// Возможности транспорта.
  final TransportCapabilities capabilities;

  /// Профиль жизненного цикла и таймаутов.
  final TransportLifecycleProfile lifecycle;

  /// Приоритет по умолчанию (меньше = выше); модули получают 20+.
  final int defaultPriority;

  /// Платформы, на которых доступен транспорт.
  final Set<PlatformKind> platforms;

  /// Поддерживаемые Android ABI (для модулей и нативной упаковки).
  final Set<String> androidAbis;

  /// Политика безопасности конфигурации.
  final TransportSafetyPolicy safety;

  /// UI-метаданные.
  final TransportUiMetadata ui;

  /// Идентификатор модуля для [TransportBackend.module].
  final String? moduleId;

  /// Поддерживается ли транспорт текущей сборкой.
  final bool supported;

  /// Экспериментальный статус (показывать предупреждение).
  bool get experimental => ui.experimental;

  /// Полезен ли в режиме белых списков оператора.
  bool get whitelistFriendly => ui.whitelistFriendly;

  /// Поддерживаемые схемы ссылок (например, `tt`, `masque`).
  final List<String> uriSchemes;

  /// Уведомление о лицензии стороннего компонента.
  final String? licenseNotice;

  /// Доступен ли транспорт на [platform] и (для Android) [androidAbi].
  bool isAvailableOn(PlatformKind platform, {String? androidAbi}) {
    if (!platforms.contains(platform)) return false;
    if (platform == PlatformKind.android &&
        androidAbi != null &&
        androidAbis.isNotEmpty &&
        !androidAbis.contains(androidAbi)) {
      return false;
    }
    return true;
  }
}
