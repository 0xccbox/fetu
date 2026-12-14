/// Отказ собрать конфигурацию туннеля.
///
/// Используется генератором sing-box, чтобы failover и понятные ошибки в UI
/// различали несовместимый протокол, правила маршрутизации и DNS по классу отказа.
library;

import 'server_node.dart';

/// Что именно не удалось выразить в конфигурации туннеля.
enum ConfigGenerationFailure {
  /// Протокол узла, его транспорт или их сочетание в каскаде.
  unsupportedProtocol,

  /// Режим маршрутизации, правила, наборы `.srs` или обход портала авторизации.
  unsupportedRouting,

  /// Схема адреса DNS.
  unsupportedDns,

  /// Всё остальное: неполные или некорректные параметры узла, сбой кодирования.
  other,
}

/// Исключение генерации конфигурации.
class ConfigGenerationException implements Exception {
  /// Создаёт исключение; [message] адресован журналу разработчика, не пользователю.
  const ConfigGenerationException(
    this.message, {
    this.protocol,
    this.failure = ConfigGenerationFailure.other,
  });

  /// Что именно не удалось.
  final String message;

  /// Протокол, на котором споткнулся генератор (если известен).
  final ProtocolType? protocol;

  /// Класс причины: по нему выбор ядра объясняет отказ.
  final ConfigGenerationFailure failure;

  @override
  String toString() => 'ConfigGenerationException: $message'
      '${protocol != null ? ' (protocol: $protocol)' : ''}';
}

/// Ядро не принимает выбранный пользователем DNS-адрес.
///
/// Отдельный тип, чтобы UI показал понятный шаг (сменить адрес DNS),
/// а не общее «не удалось подключиться».
class DnsConfigGenerationException extends ConfigGenerationException {
  /// Создаёт исключение: причина всегда [ConfigGenerationFailure.unsupportedDns].
  const DnsConfigGenerationException(super.message)
      : super(failure: ConfigGenerationFailure.unsupportedDns);
}
