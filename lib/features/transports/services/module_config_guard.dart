/// Проверка безопасности конфигурации внешнего модуля и редактирование логов.
library;

import '../../../core/transports/transport_descriptor.dart';
import '../../../core/transports/transport_module_runtime.dart';

/// Валидирует параметры модуля по паспорту транспорта и вычищает секреты.
class ModuleConfigGuard {
  const ModuleConfigGuard._();

  static const Set<String> _listenerKeys = {
    'listen',
    'listen_ip',
    'listen_address',
    'listen_port',
    'listen_addr',
    'socks5_address',
    'socks5_port',
    'socks5_listen',
    'local_address',
    'local_port',
    'bind',
    'bind_address',
    'bind_port',
  };

  static final RegExp _listenerPattern = RegExp(
    r'(^|_)(listen|bind)(_|$)',
    caseSensitive: false,
  );

  /// Проверяет [config] по allowlist и запрету listen-полей.
  ///
  /// Бросает [TransportModuleException] с кодом `invalidConfig`.
  static void validate(
    TransportDescriptor descriptor,
    Map<String, dynamic> config,
  ) {
    final safety = descriptor.safety;
    for (final entry in config.entries) {
      final key = entry.key;
      final normalized = key.trim().toLowerCase();
      if (safety.forbidLocalListeners &&
          (_listenerKeys.contains(normalized) ||
              _listenerPattern.hasMatch(normalized))) {
        throw TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'Module config must not set local listener field "$key"',
        );
      }
      if (!safety.allowsField(key)) {
        throw TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'Module config field "$key" is not allowed',
        );
      }
    }
  }

  /// Возвращает [config] только с разрешёнными полями (без исключений).
  ///
  /// Нужен, чтобы адаптер модуля не увидел запрещённые провайдером поля.
  static Map<String, dynamic> sanitize(
    TransportDescriptor descriptor,
    Map<String, dynamic> config,
  ) {
    validate(descriptor, config);
    final allowed = descriptor.safety.allowedConfigFields;
    if (allowed == null) return Map<String, dynamic>.unmodifiable(config);
    return Map<String, dynamic>.unmodifiable({
      for (final entry in config.entries)
        if (allowed.contains(entry.key)) entry.key: entry.value,
    });
  }

  /// Значения секретных ключей из [config] (для потокового редактора логов).
  static List<String> secretValues(
    TransportDescriptor descriptor,
    Map<String, dynamic> config,
  ) {
    final values = <String>[];
    for (final key in descriptor.safety.redactKeys) {
      final value = config[key];
      if (value is String && value.isNotEmpty) {
        values.add(value);
      } else if (value is List) {
        for (final item in value) {
          if (item is String && item.isNotEmpty) values.add(item);
        }
      }
    }
    return values;
  }

  /// Вырезает значения секретных ключей из текста логов/ошибок.
  static String redact(
    TransportDescriptor descriptor,
    Map<String, dynamic> config,
    String text,
  ) {
    var result = text;
    final secrets = secretValues(descriptor, config)
      ..sort((a, b) => b.length.compareTo(a.length));
    if (secrets.isEmpty || result.isEmpty) return result;
    for (final secret in secrets) {
      result = result.replaceAll(secret, '***');
    }
    return result;
  }
}
