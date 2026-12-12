/// Отказ собрать конфигурацию туннеля — общий для всех ядер.
///
/// sing-box и shoes отказываются от узла или правила одним и тем же типом,
/// поэтому failover, выбор ядра и понятные ошибки в UI не зависят от того,
/// какое ядро собирает конфиг.
library;

import 'server_node.dart';

/// Что именно ядро не смогло выразить.
///
/// Нужен выбору ядра для сессии: по нему журнал объясняет, *почему*
/// подключение ушло на другое ядро, не разбирая текст ошибки.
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
