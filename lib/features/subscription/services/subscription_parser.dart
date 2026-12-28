/// Парсер JSON-подписок с валидацией и фоновым исполнением в Isolate.
///
/// Изоляция защищает UI-тред от тяжёлого jsonDecode больших подписок
/// (AGENTS.md, правило 23).
library;

import 'dart:convert';
import 'dart:isolate';

import 'package:meta/meta.dart';

import '../../../core/constants/subscription_constants.dart';
import '../models/subscription.dart';
import '../models/subscription_node.dart';
import 'panel_body_metadata.dart';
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

  /// Невалидная или отсутствующая подпись подписки.
  signature,

  /// Ключ подписи закреплён, но обновление пришло без подписи.
  signatureMissing,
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

/// Результат разбора подписки в фоновом Isolate.
///
/// Возвращается одним проходом: признак стороннего формата и `#`-директивы
/// тела считаются там же, поэтому UI-тред не декодирует большое тело повторно.
class ParsedSubscriptionPayload {
  /// Создаёт результат разбора.
  const ParsedSubscriptionPayload({
    required this.subscription,
    required this.isThirdParty,
    required this.bodyHeaders,
  });

  /// Разобранная и проверенная модель подписки.
  final Subscription subscription;

  /// Ответ является сторонним форматом (URI, YAML, sing-box/Xray JSON),
  /// который хранится в исходном виде вместе с `panel_headers`.
  final bool isThirdParty;

  /// Директивы `#key: value` из тела подписки.
  final Map<String, String> bodyHeaders;
}

/// Парсер подписок контракта v2.
class SubscriptionParser {
  const SubscriptionParser();

  /// Парсит и валидирует JSON-подписку в фоновом Isolate.
  ///
  /// Returns: готовая [Subscription].
  /// Throws: [SubscriptionParseException] при некорректных данных.
  static Future<Subscription> parse(String rawJson) async =>
      (await parseDetailed(rawJson)).subscription;

  /// Парсит подписку и метаданные тела за один проход в фоновом Isolate.
  ///
  /// Returns: модель, признак стороннего формата и директивы тела.
  /// Throws: [SubscriptionParseException] при некорректных данных.
  static Future<ParsedSubscriptionPayload> parseDetailed(String rawJson) =>
      Isolate.run(() => _parseDetailedSync(rawJson));

  /// Синхронный разбор для фаззинг-тестов.
  @visibleForTesting
  static ParsedSubscriptionPayload parseDetailedForTesting(String rawJson) =>
      _parseDetailedSync(rawJson);

  /// Синхронный разбор (выполняется внутри Isolate).
  static ParsedSubscriptionPayload _parseDetailedSync(String rawJson) {
    if (rawJson.length > SubscriptionConstants.subscriptionMaxBodyBytes) {
      throw const SubscriptionParseException('Слишком большой размер подписки');
    }
    final raw = rawJson.trim();
    if (raw.isEmpty) {
      throw const SubscriptionParseException('Пустая подписка');
    }
    final bodyHeaders = PanelBodyMetadata.extract(rawJson);
    try {
      final (subscription, isThirdParty) = _parseAndClassify(raw);
      return ParsedSubscriptionPayload(
        subscription: subscription,
        isThirdParty: isThirdParty,
        bodyHeaders: bodyHeaders,
      );
    } on SubscriptionParseException {
      rethrow;
    } on TypeError catch (error) {
      throw SubscriptionParseException(
        'Некорректная структура подписки: $error',
      );
    }
  }

  /// Возвращает модель и признак стороннего формата исходного ответа.
  ///
  /// Сторонним считается всё, что не является JSON-объектом контракта v2
  /// (`version` + `nodes`): URI-список, YAML, Base64, панельный/чужой JSON.
  static (Subscription, bool) _parseAndClassify(String raw) {
    if (!raw.startsWith('{') && !raw.startsWith('[')) {
      final yamlSubscription = PanelYamlSubscriptionParser.tryParse(raw);
      if (yamlSubscription != null) {
        return (_requirePanelNodes(yamlSubscription), true);
      }
      final uriSubscription = UriSubscriptionParser.tryParse(raw);
      if (uriSubscription != null) {
        return (_validateNodeCaps(uriSubscription), true);
      }
      final decodedText = UriParseUtils.tryDecodeBase64Text(raw);
      if (decodedText != null) {
        final inner = decodedText.trim();
        if (inner.startsWith('{') || inner.startsWith('[')) {
          return (_parseJsonTextDetailed(inner).$1, true);
        }
        final decodedYaml = PanelYamlSubscriptionParser.tryParse(inner);
        if (decodedYaml != null) {
          return (_requirePanelNodes(decodedYaml), true);
        }
        if (_looksLikeUriList(inner)) {
          throw const SubscriptionParseException(
            'Нет доступных серверов',
            SubscriptionParseErrorKind.noNodes,
          );
        }
      }
      if (_looksLikeUriList(raw)) {
        throw const SubscriptionParseException(
          'Нет доступных серверов',
          SubscriptionParseErrorKind.noNodes,
        );
      }
    }

    return _parseJsonTextDetailed(raw);
  }

  /// Похож ли текст на построчный список URI-ссылок (включая неподдерживаемые
  /// схемы вроде `ssr://`, `socks://` или строки с битым портом).
  static bool _looksLikeUriList(String raw) {
    final schemeLine = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*://');
    for (final line in raw.split(RegExp(r'\r?\n'))) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      if (trimmed.startsWith('#') || trimmed.startsWith('//')) continue;
      if (schemeLine.hasMatch(trimmed)) return true;
    }
    return false;
  }

  static (Subscription, bool) _parseJsonTextDetailed(String raw) {
    _checkJsonNestingDepth(raw);
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (e) {
      throw SubscriptionParseException('Некорректный JSON: ${e.message}');
    }
    final isThirdParty = !(decoded is Map<String, dynamic> &&
        decoded.containsKey('version') &&
        decoded.containsKey('nodes'));
    if ((decoded is Map<String, dynamic> && !decoded.containsKey('nodes')) ||
        decoded is List) {
      final panel = PanelJsonSubscriptionParser.tryParseDecoded(decoded);
      if (panel != null) return (_requirePanelNodes(panel), isThirdParty);
    }
    if (decoded is! Map<String, dynamic>) {
      throw const SubscriptionParseException('Ожидался JSON-объект');
    }

    final subscription = Subscription.fromJson(decoded);
    return (_validate(subscription), isThirdParty);
  }

  /// Отсекает экстремально вложенный JSON до `jsonDecode`, чтобы не
  /// переполнить стек на недоверенном вводе.
  static void _checkJsonNestingDepth(String raw) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (final code in raw.codeUnits) {
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (code == 0x5C) {
          escaped = true;
        } else if (code == 0x22) {
          inString = false;
        }
        continue;
      }
      if (code == 0x22) {
        inString = true;
      } else if (code == 0x7B || code == 0x5B) {
        depth++;
        if (depth > SubscriptionConstants.maxJsonNestingDepth) {
          throw const SubscriptionParseException(
            'Слишком глубокая вложенность JSON',
          );
        }
      } else if ((code == 0x7D || code == 0x5D) && depth > 0) {
        depth--;
      }
    }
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
      if (node.protocols.every(
        (protocol) => protocol.protocolType?.coreSupported != true,
      )) {
        continue;
      }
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
