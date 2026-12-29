/// Схема, валидация и генератор TOML/списка резолверов для StormDNS.
///
/// StormDNS — внешний DNS-туннель с локальным SOCKS5. Fetu сама выделяет
/// loopback-порт, запрещает небезопасные методы шифрования (none/XOR) и
/// проверяет резолверы до запуска sidecar-процесса.
library;

import 'dart:io';

import 'transport_module_runtime.dart';

/// Нормализация, проверка и сборка конфигурации StormDNS.
abstract final class StormDnsConfig {
  const StormDnsConfig._();

  /// Разрешённые поля конфига модуля (allowlist).
  static const Set<String> allowedFields = {
    'domains',
    'encryption_method',
    'key',
    'resolvers',
    'query_type',
    'startup_mode',
    'resolver_balancing_strategy',
  };

  /// Секретные поля, которые нельзя писать в логи/диагностику.
  static const Set<String> redactFields = {'key'};

  static const Set<String> _queryTypes = {
    'TXT',
    'NS',
    'CNAME',
    'SRV',
    'RANDOM',
    'AUTO',
  };

  static const Set<String> _startupModes = {'resolvers', 'logs'};

  static const int _maxDomains = 16;
  static const int _maxResolvers = 4096;
  static const int _maxCidrAddresses = 65536;

  static const Map<String, String> _aliases = {
    'domain': 'domains',
    'data_encryption_method': 'encryption_method',
    'method': 'encryption_method',
    'encryption_key': 'key',
    'dns_servers': 'resolvers',
    'dns': 'resolvers',
    'dns_query_type': 'query_type',
    'resolver_balancing_strategy': 'resolver_balancing_strategy',
    'balancing_strategy': 'resolver_balancing_strategy',
  };

  /// Разрешено ли сырое поле конфига (каноническое имя или алиас).
  static bool isAllowedField(String key) =>
      allowedFields.contains(key) || _aliases.containsKey(key);

  static final RegExp _domainPattern = RegExp(
    r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?'
    r'(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$',
  );

  /// Приводит карту параметров к каноническим полям allowlist.
  static Map<String, dynamic> normalize(Map<String, dynamic> raw) {
    final result = <String, dynamic>{};
    for (final entry in raw.entries) {
      final key = _aliases[entry.key] ?? entry.key;
      if (!allowedFields.contains(key)) continue;
      if (!result.containsKey(key)) result[key] = entry.value;
    }
    if (result.containsKey('domains')) {
      result['domains'] = _stringList(result['domains'])
          .map((d) => d.toLowerCase().replaceFirst(RegExp(r'\.$'), ''))
          .where((d) => d.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
    }
    if (result.containsKey('encryption_method')) {
      final method = _int(result['encryption_method']);
      if (method != null) result['encryption_method'] = method;
    }
    if (result.containsKey('resolvers')) {
      result['resolvers'] = _stringList(result['resolvers']);
    }
    final key = result['key'];
    if (key is String) result['key'] = key.trim();
    final query = _nonEmpty(result['query_type'])?.toUpperCase();
    if (query != null) result['query_type'] = query;
    final startup = _nonEmpty(result['startup_mode'])?.toLowerCase();
    if (startup != null) result['startup_mode'] = startup;
    if (result.containsKey('resolver_balancing_strategy')) {
      final strategy = _int(result['resolver_balancing_strategy']);
      if (strategy != null) result['resolver_balancing_strategy'] = strategy;
    }
    return result;
  }

  /// Проверяет параметры модуля; ошибки имеют код `invalidConfig`.
  static void validate(
    Map<String, dynamic> config, {
    List<String> fallbackDnsServers = const <String>[],
  }) {
    final normalized = normalize(config);
    final domains = normalized['domains'];
    if (domains is! List || domains.isEmpty) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS requires at least one DOMAINS entry',
      );
    }
    if (domains.length > _maxDomains) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS has too many domains',
      );
    }
    for (final raw in domains) {
      final domain = '$raw';
      if (domain.length > 253 || !_domainPattern.hasMatch(domain)) {
        throw const TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'StormDNS domain is invalid',
        );
      }
    }
    final method = normalized['encryption_method'] ?? 5;
    if (method is! int || method < 2 || method > 5) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS encryption_method must be 2..5 (none/XOR are forbidden)',
      );
    }
    final key = normalized['key'];
    if (key is! String ||
        key.trim().isEmpty ||
        key.length > 512 ||
        key.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS key is missing or invalid',
      );
    }
    final query = normalized['query_type'];
    if (query != null && (query is! String || !_queryTypes.contains(query))) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS query_type is unsupported',
      );
    }
    final startup = normalized['startup_mode'];
    if (startup != null &&
        (startup is! String || !_startupModes.contains(startup))) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS startup_mode must be resolvers or logs',
      );
    }
    final strategy = normalized['resolver_balancing_strategy'];
    if (strategy != null &&
        (strategy is! int || strategy < 1 || strategy > 4)) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS resolver_balancing_strategy must be 1..4',
      );
    }
    final rawResolvers = normalized['resolvers'];
    final resolvers = rawResolvers is List && rawResolvers.isNotEmpty
        ? rawResolvers.whereType<String>().toList()
        : fallbackDnsServers;
    final valid = validateResolvers(resolvers);
    if (valid.isEmpty) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS has no valid resolvers',
      );
    }
  }

  /// Проверяет и нормализует список резолверов (`IP`, `IP:port`, `CIDR`).
  static List<String> validateResolvers(Iterable<String> raw) {
    final result = <String>[];
    final seen = <String>{};
    for (final item in raw) {
      final line = item.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final parsed = _parseResolver(line);
      if (parsed == null) {
        throw TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'StormDNS resolver is invalid: "$line"',
        );
      }
      final key = parsed.toLowerCase();
      if (seen.add(key)) result.add(parsed);
      if (result.length > _maxResolvers) {
        throw const TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'StormDNS has too many resolvers',
        );
      }
    }
    return result;
  }

  /// Строит TOML-конфиг клиента StormDNS.
  static String buildToml({
    required Map<String, dynamic> config,
    required String listenHost,
    required int listenPort,
    required List<String> dnsServers,
  }) {
    final normalized = normalize(config);
    validate(normalized, fallbackDnsServers: dnsServers);
    final domains = (normalized['domains'] as List).cast<String>();
    final method = normalized['encryption_method'] as int? ?? 5;
    final key = normalized['key'] as String;
    final query = normalized['query_type'] as String? ?? 'TXT';
    final startup = normalized['startup_mode'] as String? ?? 'resolvers';
    final strategy = normalized['resolver_balancing_strategy'] as int? ?? 3;
    final domainsToml = domains.map(_tomlString).join(', ');
    return '''
# Generated by Fetu. Do not edit by hand.
DOMAINS = [$domainsToml]
DATA_ENCRYPTION_METHOD = $method
ENCRYPTION_KEY = ${_tomlString(key)}
PROTOCOL_TYPE = "SOCKS5"
LISTEN_IP = ${_tomlString(listenHost)}
LISTEN_PORT = $listenPort
SOCKS5_AUTH = false
STARTUP_MODE = ${_tomlString(startup)}
LOCAL_DNS_ENABLED = false
LOG_TO_FILE = false
LOG_LEVEL = "INFO"
DNS_QUERY_TYPE = ${_tomlString(query)}
RESOLVER_BALANCING_STRATEGY = $strategy
''';
  }

  /// Строит файл `client_resolvers.txt` (по строке на резолвер).
  static String buildResolversFile({
    required Map<String, dynamic> config,
    required List<String> dnsServers,
  }) {
    final normalized = normalize(config);
    final raw = normalized['resolvers'];
    final source = raw is List && raw.isNotEmpty ? raw : dnsServers;
    final valid = validateResolvers(source.cast<String>());
    if (valid.isEmpty) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'StormDNS has no valid resolvers',
      );
    }
    return '${valid.join('\n')}\n';
  }

  static String? _parseResolver(String raw) {
    final line = raw.trim();
    if (line.contains('://') || line.contains(' ')) return null;
    if (line.contains('/')) {
      final parts = line.split('/');
      if (parts.length != 2) return null;
      final addr = InternetAddress.tryParse(parts[0]);
      final prefix = int.tryParse(parts[1]);
      if (addr == null || prefix == null) return null;
      final maxBits = addr.type == InternetAddressType.IPv4 ? 32 : 128;
      if (prefix < 0 || prefix > maxBits) return null;
      final hostBits = maxBits - prefix;
      if (hostBits > 16) return null;
      final count = 1 << hostBits;
      if (count > _maxCidrAddresses) return null;
      return '${addr.address}/$prefix';
    }
    String host;
    int port = 53;
    if (line.startsWith('[')) {
      final end = line.indexOf(']');
      if (end <= 1) return null;
      host = line.substring(1, end);
      final rest = line.substring(end + 1).trim();
      if (rest.isNotEmpty) {
        if (!rest.startsWith(':')) return null;
        final parsedPort = int.tryParse(rest.substring(1));
        if (parsedPort == null || parsedPort < 1 || parsedPort > 65535) {
          return null;
        }
        port = parsedPort;
      }
    } else {
      final firstColon = line.indexOf(':');
      final lastColon = line.lastIndexOf(':');
      if (firstColon > 0 && firstColon == lastColon) {
        host = line.substring(0, firstColon);
        final parsedPort = int.tryParse(line.substring(firstColon + 1));
        if (parsedPort == null || parsedPort < 1 || parsedPort > 65535) {
          return null;
        }
        port = parsedPort;
      } else {
        host = line;
      }
    }
    final addr = InternetAddress.tryParse(host);
    if (addr == null) return null;
    final normalized = addr.address;
    if (addr.type == InternetAddressType.IPv6 && port != 53) {
      return '[$normalized]:$port';
    }
    return port == 53 ? normalized : '$normalized:$port';
  }

  static String _tomlString(String value) {
    final escaped = value
        .replaceAll(r'\', r'\\')
        .replaceAll('"', r'\"')
        .replaceAll('\n', r'\n')
        .replaceAll('\r', r'\r')
        .replaceAll('\t', r'\t');
    return '"$escaped"';
  }

  static String? _nonEmpty(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _int(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static List<String> _stringList(Object? raw) {
    if (raw is List) {
      return [
        for (final item in raw)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
    }
    if (raw is String) {
      return [
        for (final line in raw.split(RegExp(r'[\r\n,]+')))
          if (line.trim().isNotEmpty) line.trim(),
      ];
    }
    return const <String>[];
  }
}
