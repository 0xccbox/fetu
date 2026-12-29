/// Общие хелперы маппинга параметров сторонних VPN-панелей в [Subscription].
library;

import '../../../core/constants/subscription_constants.dart';
import '../../../core/utils/protocol_value_normalizer.dart';
import '../../connection/models/node_channel.dart';
import '../models/subscription.dart';
import '../models/subscription_node.dart';
import 'subscription_parser.dart' show SubscriptionParseException;
import 'uri_node_merger.dart';

/// Утилиты нормализации протоколов, портов и сборки списка узлов для парсеров панелей.
abstract final class PanelProtocolHelpers {
  const PanelProtocolHelpers._();

  /// Приоритет протоколов, согласованный с [UriSubscriptionParser] и
  /// [FailoverStrategy.defaultStrategy].
  ///
  /// `vless` с Reality получает приоритет выше обычного `vless` (TLS), чтобы
  /// канал Reality и его прямой домен становились основным адресом узла.
  static int priorityForType(String type, {bool hasReality = false}) =>
      switch (type) {
        'hysteria2' || 'amneziawg' => 1,
        'anytls' || 'wireguard' => 2,
        'vless' => hasReality ? 3 : 5,
        'naive' => 4,
        'shadowsocks' || 'vmess' || 'shadowtls' || 'trojan' => 6,
        'tuic' => 7,
        'trusttunnel' => 8,
        'masque' => 9,
        'olcrtc' => 16,
        'stormdns' => 17,
        _ => 10,
      };

  /// Нормализует транспорт панели к ключу sing-box (`null` для обычного TCP).
  static String? normalizeTransport(Object? raw) {
    final normalized = NodeChannelKey.normalizeTransport(
      ProtocolValueNormalizer.nonEmptyString(raw),
    );
    return normalized == 'tcp' ? null : normalized;
  }

  /// Приводит диапазон портов Hy2 к формату sing-box (`20000:20010`).
  static List<String>? normalizeServerPorts(Object? raw) {
    final values = ProtocolValueNormalizer.stringList(raw);
    if (values.isEmpty) return null;
    final result = <String>[];
    for (final item in values) {
      for (final part in item.split(',')) {
        final trimmed = part.trim().replaceAll('-', ':');
        if (trimmed.isNotEmpty) result.add(trimmed);
      }
    }
    return result.isEmpty ? null : List.unmodifiable(result);
  }

  /// Достаёт целое число из числа или строки вроде `"100 mbps"`.
  static int? parseMbps(Object? raw) {
    if (raw is num) return raw.toInt() > 0 ? raw.toInt() : null;
    if (raw is String) {
      final match = RegExp(r'\d+').firstMatch(raw);
      if (match != null) {
        final parsed = int.tryParse(match.group(0)!);
        return parsed != null && parsed > 0 ? parsed : null;
      }
    }
    return null;
  }

  /// Строковое представление скаляра YAML/JSON (числовые пароли, short_id).
  static String? scalarString(Object? raw) {
    if (raw == null) return null;
    if (raw is String) {
      final trimmed = raw.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (raw is num) return raw.toString();
    return null;
  }

  /// Булевый флаг из bool, int или строки.
  static bool truthy(Object? raw) =>
      raw == true ||
      raw == 1 ||
      (raw is String &&
          const {'1', 'true', 'yes', 'on'}.contains(raw.trim().toLowerCase()));

  /// Целое число из num или строки.
  static int? parseInt(Object? raw) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  /// Валидный порт 1..65535.
  static int? validPort(Object? raw) {
    final port = parseInt(raw);
    if (port == null || port <= 0 || port > 65535) return null;
    return port;
  }

  /// Безопасное приведение карты со строковыми ключами.
  static Map<String, dynamic>? asMap(Object? raw) {
    if (raw is! Map) return null;
    final result = <String, dynamic>{};
    raw.forEach((key, value) {
      if (key != null && value != null) result['$key'] = value;
    });
    return result;
  }

  /// Определяет, содержатся ли параметры AmneziaWG.
  static bool hasAwgParams(Map<String, dynamic> map) {
    const keys = {
      'jc',
      'jmin',
      'jmax',
      's1',
      's2',
      's3',
      's4',
      'h1',
      'h2',
      'h3',
      'h4',
      'i1',
      'i2',
      'i3',
      'i4',
      'i5',
      'header_protection_key',
    };
    for (final key in keys) {
      final value = map[key];
      if (value is num && value > 0) return true;
      if (value is String && value.trim().isNotEmpty && value.trim() != '0') {
        return true;
      }
    }
    return false;
  }

  /// Применяет стандартные поля транспорта (`ws`, `grpc`, `http`, `httpupgrade`, `xhttp`).
  static void applyTransportFields(
    Map<String, dynamic> target, {
    required String? transport,
    Map<String, dynamic>? transportMap,
    Object? path,
    Object? host,
    Object? serviceName,
    Object? mode,
    Object? headers,
    Object? extra,
  }) {
    if (transport == null) return;
    target['transport'] = transport;
    if (transport == 'xhttp' && transportMap != null) {
      target['xhttp'] = transportMap;
    }
    final resolvedPath =
        ProtocolValueNormalizer.nonEmptyString(path ?? transportMap?['path']);
    if (resolvedPath != null) target['path'] = resolvedPath;
    final resolvedHost = host ?? transportMap?['host'];
    final hostList = ProtocolValueNormalizer.stringList(resolvedHost);
    if (hostList.isNotEmpty) {
      target['host'] = hostList.length == 1 ? hostList.first : hostList;
    }
    final resolvedService = ProtocolValueNormalizer.nonEmptyString(
      serviceName ??
          transportMap?['service_name'] ??
          transportMap?['serviceName'],
    );
    if (resolvedService != null) target['service_name'] = resolvedService;
    final resolvedMode =
        ProtocolValueNormalizer.nonEmptyString(mode ?? transportMap?['mode']);
    if (resolvedMode != null) target['mode'] = resolvedMode;
    final resolvedHeaders = asMap(headers ?? transportMap?['headers']);
    if (resolvedHeaders != null && resolvedHeaders.isNotEmpty) {
      target['headers'] = resolvedHeaders;
      if (!target.containsKey('host')) {
        final headerHost = ProtocolValueNormalizer.stringList(
          resolvedHeaders['Host'] ?? resolvedHeaders['host'],
        );
        if (headerHost.isNotEmpty) target['host'] = headerHost.first;
      }
    }
    final resolvedExtra = extra ?? transportMap?['extra'];
    if (resolvedExtra != null) target['extra'] = resolvedExtra;
  }

  static const Set<String> _placeholderHosts = {
    '127.0.0.1',
    '0.0.0.0',
    '::1',
    'localhost',
  };

  static const List<String> _infoEmojiPrefixes = [
    '⏳',
    '📅',
    '📊',
    '⚠️',
    '❗',
    '👤',
    '🔄',
    '📡',
    'ℹ️',
    '📌',
  ];

  static final RegExp _infoNodeKeywordPattern = RegExp(
    r'(?:^|[^\p{L}\p{N}_])'
    r'(?:трафик|осталось|истекает|подписка|тариф|баланс|'
    r'traffic|expire[sd]?|remaining|balance|status|days?\s+left)'
    r'(?=$|[^\p{L}\p{N}_])',
    caseSensitive: false,
    unicode: true,
  );

  /// Убирает служебные «узлы-заглушки» панелей (`127.0.0.1` / `0.0.0.0` со сроком
  /// или трафиком), но только если остаётся хотя бы один реальный сервер.
  static List<SubscriptionNode> stripDummyInfoNodes(
    List<SubscriptionNode> nodes,
  ) {
    if (nodes.length < 2) return nodes;
    final filtered = <SubscriptionNode>[];
    for (final node in nodes) {
      if (_isDummyInfoNode(node)) continue;
      filtered.add(node);
    }
    return filtered.isEmpty ? nodes : filtered;
  }

  static bool _isDummyInfoNode(SubscriptionNode node) {
    final host = node.primaryAddress?.trim().toLowerCase();
    if (host == null || !_placeholderHosts.contains(host)) return false;
    if (host == '0.0.0.0') return true;
    final trimmedName = node.name.trim();
    return _infoEmojiPrefixes.any(trimmedName.startsWith) ||
        _infoNodeKeywordPattern.hasMatch(trimmedName);
  }

  /// Собирает [Subscription] из узлов панели и склеивает каналы одного сервера.
  ///
  /// При `allowEmpty: true` возвращает пустую подписку (если формат панели
  /// распознан, но поддерживаемых протоколов не осталось), чтобы вызывающий
  /// показал честную ошибку `noNodes` вместо «некорректный JSON».
  static Subscription? buildSubscription(
    List<SubscriptionNode> nodes, {
    String name = '',
    bool allowEmpty = false,
  }) {
    final realNodes = stripDummyInfoNodes(nodes);
    if (realNodes.isEmpty) {
      return allowEmpty
          ? Subscription(version: 2, name: name, nodes: const [])
          : null;
    }
    final merged = UriNodeMerger.mergeByIdentity(realNodes);
    if (merged.isEmpty) {
      return allowEmpty
          ? Subscription(version: 2, name: name, nodes: const [])
          : null;
    }
    // Лимит проверяем по итоговым узлам после слияния протоколов сервера:
    // обрезка сырых записей могла отбросить каналы одного узла (A30).
    if (merged.length > SubscriptionConstants.maxNodesPerSubscription) {
      throw SubscriptionParseException(
        'Слишком много узлов (${merged.length} > '
        '${SubscriptionConstants.maxNodesPerSubscription})',
      );
    }
    return Subscription(
      version: 2,
      name: name,
      nodes: merged,
    );
  }
}
