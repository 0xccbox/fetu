/// Контракт рантайма внешних модулей-транспортов (sidecar + локальный SOCKS5).
///
/// Ядро и подписки не знают деталей конкретного модуля: супервизор поднимает
/// sidecar на loopback-порту, а `sing-box-lx` получает обычный `socks`-outbound.
library;

import 'dart:async';

import 'package:meta/meta.dart';

import 'transport_descriptor.dart';

/// Состояние жизненного цикла внешнего модуля.
enum TransportModuleState {
  /// Модуль не запущен.
  stopped,

  /// Процесс запускается.
  starting,

  /// Процесс жив, ждём готовности локального SOCKS5/прогрева.
  warming,

  /// Модуль готов принимать трафик.
  ready,

  /// Модуль работает, но health-проверка деградировала.
  degraded,

  /// Запуск или работа завершились ошибкой.
  failed,

  /// Модуль останавливается.
  stopping,
}

/// Коды ошибок запуска и работы модуля.
enum TransportModuleErrorCode {
  /// Платформа или сборка не поддерживает модуль.
  unsupported,

  /// Конфигурация отклонена allowlist/политикой безопасности.
  invalidConfig,

  /// Не удалось выделить loopback-порт.
  portUnavailable,

  /// Исполняемый файл модуля не найден.
  executableMissing,

  /// Процесс завершился до готовности или во время работы.
  processExited,

  /// Не дождались готовности за `startupBudget`.
  startupTimeout,

  /// Порт открыт, но SOCKS5/сквозная проверка не прошла.
  probeFailed,

  /// Операция отменена или модуль остановлен.
  stopped,
}

/// Ошибка рантайма модуля с машинным кодом и безопасным сообщением.
class TransportModuleException implements Exception {
  const TransportModuleException(this.code, this.message, {this.cause});

  /// Машинный код ошибки.
  final TransportModuleErrorCode code;

  /// Сообщение без секретов (можно показывать в диагностике).
  final String message;

  /// Исходная ошибка (не для UI).
  final Object? cause;

  @override
  String toString() => 'TransportModuleException(${code.name}): $message';
}

/// Локальная точка входа модуля (всегда loopback SOCKS5).
@immutable
class TransportModuleEndpoint {
  const TransportModuleEndpoint({required this.host, required this.port});

  /// Хост loopback (`127.0.0.1` или `::1`).
  final String host;

  /// Порт локального SOCKS5.
  final int port;

  /// Является ли адрес допустимым loopback-эндпоинтом.
  bool get isValid {
    if (port < 1 || port > 65535) return false;
    return host == '127.0.0.1' ||
        host == '::1' ||
        host == 'localhost' ||
        host == '0:0:0:0:0:0:0:1';
  }

  /// Адрес в формате `host:port` (IPv6 в скобках).
  String get address => host.contains(':') ? '[$host]:$port' : '$host:$port';

  @override
  bool operator ==(Object other) =>
      other is TransportModuleEndpoint &&
      other.host == host &&
      other.port == port;

  @override
  int get hashCode => Object.hash(host, port);

  @override
  String toString() => address;
}

/// Снимок состояния модуля для UI/диагностики.
@immutable
class TransportModuleStatus {
  const TransportModuleStatus({
    required this.moduleId,
    required this.state,
    this.endpoint,
    this.errorCode,
    this.errorMessage,
    this.pid,
    this.logTail,
  });

  /// Идентификатор модуля.
  final String moduleId;

  /// Текущее состояние.
  final TransportModuleState state;

  /// Выделенный loopback-эндпоинт (когда модуль запущен).
  final TransportModuleEndpoint? endpoint;

  /// Код последней ошибки.
  final TransportModuleErrorCode? errorCode;

  /// Безопасное сообщение последней ошибки.
  final String? errorMessage;

  /// PID процесса (если известен).
  final int? pid;

  /// Отредактированный хвост логов процесса.
  final String? logTail;

  /// Готов ли модуль принимать трафик.
  bool get isReady => state == TransportModuleState.ready;

  /// Идёт ли переходное состояние.
  bool get isBusy =>
      state == TransportModuleState.starting ||
      state == TransportModuleState.warming ||
      state == TransportModuleState.stopping;
}

/// Команда запуска sidecar, подготовленная адаптером модуля.
@immutable
class TransportModuleLaunchSpec {
  const TransportModuleLaunchSpec({
    required this.executable,
    this.arguments = const <String>[],
    this.environment = const <String, String>{},
    this.files = const <String, String>{},
  });

  /// Путь к исполняемому файлу модуля.
  final String executable;

  /// Аргументы командной строки.
  final List<String> arguments;

  /// Переменные окружения.
  final Map<String, String> environment;

  /// Файлы конфигурации/резолверов: имя файла → содержимое.
  final Map<String, String> files;
}

/// Контекст, передаваемый адаптеру модуля для сборки команды запуска.
@immutable
class TransportModuleContext {
  const TransportModuleContext({
    required this.moduleId,
    required this.endpoint,
    required this.workDir,
    required this.dnsServers,
    required this.config,
  });

  /// Идентификатор модуля.
  final String moduleId;

  /// Выделенный loopback-порт.
  final TransportModuleEndpoint endpoint;

  /// Приватная рабочая директория модуля.
  final String workDir;

  /// DNS-серверы физической сети/профиля.
  final List<String> dnsServers;

  /// Разрешённые параметры узла (уже прошедшие allowlist).
  final Map<String, dynamic> config;
}

/// Сборщик команды запуска для конкретного модуля.
typedef TransportModuleLaunchBuilder = TransportModuleLaunchSpec Function(
  TransportModuleContext context,
);

/// Интерфейс рантайма внешних модулей.
///
/// Реализация живёт в платформенном слое (desktop-процесс, Android
/// VpnService/foreground service); UI и ядро работают только с этим контрактом.
abstract interface class TransportModuleRuntime {
  /// Текущий статус модуля [moduleId].
  TransportModuleStatus statusOf(String moduleId);

  /// Поток изменений статуса модуля [moduleId].
  Stream<TransportModuleStatus> watch(String moduleId);

  /// Запускает модуль [descriptor] с разрешённым [config] и возвращает
  /// готовый loopback-эндпоинт.
  Future<TransportModuleEndpoint> start({
    required TransportDescriptor descriptor,
    required Map<String, dynamic> config,
    required List<String> dnsServers,
    required TransportModuleLaunchBuilder buildLaunch,
  });

  /// Останавливает модуль [moduleId] (идемпотентно).
  Future<void> stop(String moduleId);

  /// Останавливает все модули и освобождает ресурсы.
  Future<void> dispose();
}
