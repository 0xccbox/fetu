/// Парсер JSON-подписок с валидацией и фоновым исполнением в Isolate.
///
/// Изоляция защищает UI-тред от тяжёлого jsonDecode больших подписок
/// (AGENTS.md, правило 23).
library;

import 'dart:convert';
import 'dart:isolate';

import '../../../core/constants/subscription_constants.dart';
import '../models/subscription.dart';
import '../models/subscription_node.dart';
import 'panel_json_subscription_parser.dart';
import 'panel_yaml_subscription_parser.dart';
import 'uri_parse_utils.dart';
import 'uri_subscription_parser.dart';

/// Классификация ошибки парсинга (для маппинга в UI-код).
enum SubscriptionParseErrorKind {
  /// Структурно некорректные данные.
  invalid,

  /// Устаревшая версия формата.
  outdatedVersion,

  /// Подписка истекла.
  expired,

  /// Нет доступных серверов.
  noNodes,
}

/// Исключение парсинга/валидации подписки.
class SubscriptionParseException implements Exception {
  /// Причина отказа (debug-текст, не для UI).
  final String message;

  /// Классификация для локализуемых сообщений UI.
  final SubscriptionParseErrorKind kind;

  const SubscriptionParseException(
    this.message, [
    this.kind = SubscriptionParseErrorKind.invalid,
  ]);

  @override
  String toString() => 'SubscriptionParseException: $message';
}

/// Парсер подписок контракта v2.
class SubscriptionParser {
  const SubscriptionParser();

  /// Парсит и валидирует JSON-подписку в фоновом Isolate.
  ///
  /// Returns: готовая [Subscription].
  /// Throws: [SubscriptionParseException] при некорректных данных.
  static Future<Subscription> parse(String rawJson) {
    return Isolate.run(() => _parseSync(rawJson));
  }

  /// Синхронный парсинг (выполняется внутри Isolate).
  static Subscription _parseSync(String rawJson) {
    final raw = rawJson.trim();
    if (raw.isEmpty) {
      throw const SubscriptionParseException('Пустая подписка');
    }

    if (!raw.startsWith('{') && !raw.startsWith('[')) {
      final yamlSubscription = PanelYamlSubscriptionParser.tryParse(raw);
      if (yamlSubscription != null) {
        return _requirePanelNodes(yamlSubscription);
      }
      final uriSubscription = UriSubscriptionParser.tryParse(raw);
      if (uriSubscription != null) {
        return _validateNodeCaps(uriSubscription);
      }
      final decodedText = UriParseUtils.tryDecodeBase64Text(raw);
      if (decodedText != null) {
        final inner = decodedText.trim();
        if (inner.startsWith('{') || inner.startsWith('[')) {
          return _parseJsonText(inner);
        }
        final decodedYaml = PanelYamlSubscriptionParser.tryParse(inner);
        if (decodedYaml != null) {
          return _requirePanelNodes(decodedYaml);
        }
      }
    }

    return _parseJsonText(raw);
  }

  /// Определяет, является ли вход внешним форматом (URI, YAML, sing-box/Xray),
  /// который нужно хранить в исходном виде вместе с `panel_headers`.
  static bool isThirdPartyPayload(String rawJson) {
    final raw = rawJson.trim();
    if (!raw.startsWith('{')) return true;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return true;
      return !(decoded.containsKey('version') && decoded.containsKey('nodes'));
    } catch (_) {
      return true;
    }
  }

  static Subscription _parseJsonText(String raw) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (e) {
      throw SubscriptionParseException('Некорректный JSON: ${e.message}');
    }
    if ((decoded is Map<String, dynamic> && !decoded.containsKey('nodes')) ||
        decoded is List) {
      final panel = PanelJsonSubscriptionParser.tryParseDecoded(decoded);
      if (panel != null) return _requirePanelNodes(panel);
    }
    if (decoded is! Map<String, dynamic>) {
      throw const SubscriptionParseException('Ожидался JSON-объект');
    }

    final subscription = Subscription.fromJson(decoded);
    return _validate(subscription);
  }

  static Subscription _requirePanelNodes(Subscription panel) {
    if (panel.nodes.isEmpty) {
      throw const SubscriptionParseException(
        'Нет доступных серверов',
        SubscriptionParseErrorKind.noNodes,
      );
    }
    return _validateNodeCaps(panel);
  }

  static Subscription _validateNodeCaps(Subscription subscription) {
    if (subscription.nodes.length >
        SubscriptionConstants.maxNodesPerSubscription) {
      throw SubscriptionParseException(
        'Слишком много узлов (${subscription.nodes.length} > '
        '${SubscriptionConstants.maxNodesPerSubscription})',
      );
    }
    for (final node in subscription.nodes) {
      if (node.protocols.length > SubscriptionConstants.maxProtocolsPerNode) {
        throw SubscriptionParseException(
          'Слишком много протоколов у узла «${node.name}»',
        );
      }
    }
    return subscription;
  }

  /// Валидация бизнес-инвариантов подписки.
  ///
  /// Клиент универсален: состав протоколов узла определяет провайдер, поэтому
  /// наличие конкретного (например, TCP) канала не требуется. Отбрасываются
  /// только узлы без единого протокола; если пригодных узлов не осталось —
  /// подписка отклоняется.
  static Subscription _validate(Subscription subscription) {
    if (subscription.version < SubscriptionConstants.minFormatVersion) {
      throw SubscriptionParseException(
        'Устаревшая версия подписки '
        '(v${subscription.version} < v${SubscriptionConstants.minFormatVersion})',
        SubscriptionParseErrorKind.outdatedVersion,
      );
    }
    if (subscription.name.isEmpty) {
      throw const SubscriptionParseException('Подписка без названия');
    }
    if (subscription.isExpired) {
      throw const SubscriptionParseException(
        'Подписка истекла',
        SubscriptionParseErrorKind.expired,
      );
    }
    if (subscription.nodes.isEmpty) {
      throw const SubscriptionParseException(
        'Нет доступных серверов',
        SubscriptionParseErrorKind.noNodes,
      );
    }
    if (subscription.nodes.length >
        SubscriptionConstants.maxNodesPerSubscription) {
      throw SubscriptionParseException(
        'Слишком много узлов (${subscription.nodes.length} > '
        '${SubscriptionConstants.maxNodesPerSubscription})',
      );
    }

    final usableNodes = <SubscriptionNode>[];
    for (final node in subscription.nodes) {
      if (node.protocols.isEmpty) continue;
      if (node.protocols.length > SubscriptionConstants.maxProtocolsPerNode) {
        throw SubscriptionParseException(
          'Слишком много протоколов у узла «${node.name}»',
        );
      }
      usableNodes.add(node);
    }
    if (usableNodes.isEmpty) {
      throw const SubscriptionParseException(
        'Нет доступных серверов',
        SubscriptionParseErrorKind.noNodes,
      );
    }

    final cascade = subscription.cascade;
    if (cascade != null && cascade.enabled) {
      if (cascade.relays.isEmpty) {
        throw const SubscriptionParseException(
          'Каскад включён, но список relays пуст',
        );
      }
      final seenRelayIds = <String>{};
      for (final relay in cascade.relays) {
        if (relay.id.isEmpty) {
          throw const SubscriptionParseException(
            'Каскадный relay без идентификатора',
          );
        }
        if (!seenRelayIds.add(relay.id)) {
          throw SubscriptionParseException(
            'Дублирующийся идентификатор каскада «${relay.id}»',
          );
        }
        if (relay.domains.isEmpty) {
          throw SubscriptionParseException(
            'Каскадный relay «${relay.id}» не имеет адресов',
          );
        }
        if (relay.protocols.isEmpty) {
          throw SubscriptionParseException(
            'Каскадный relay «${relay.id}» не имеет протоколов',
          );
        }
      }
    }

    if (usableNodes.length == subscription.nodes.length) {
      return subscription;
    }
    return Subscription(
      version: subscription.version,
      name: subscription.name,
      nodes: List.unmodifiable(usableNodes),
      description: subscription.description,
      expireAt: subscription.expireAt,
      createdAt: subscription.createdAt,
      update: subscription.update,
      splitTunnel: subscription.splitTunnel,
      cascade: subscription.cascade,
      networkHints: subscription.networkHints,
      smartSelection: subscription.smartSelection,
      dns: subscription.dns,
      healthCheckUrls: subscription.healthCheckUrls,
      heavyCheckUrls: subscription.heavyCheckUrls,
      branding: subscription.branding,
      cabinet: subscription.cabinet,
    );
  }
}
