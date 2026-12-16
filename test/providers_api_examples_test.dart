import 'dart:convert';
import 'dart:io';

import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Проверяет, что JSON-примеры из `PROVIDERS_API.md` — валидный JSON,
/// а полные примеры и собранная из фрагментов подписка проходят парсер Fetu.
void main() {
  List<Map<String, dynamic>> jsonBlocks() {
    final doc = File('PROVIDERS_API.md').readAsStringSync();
    final matches = RegExp(
      r'```json\s*\n(.*?)```',
      dotAll: true,
    ).allMatches(doc);
    final blocks = <Map<String, dynamic>>[];
    var index = 0;
    for (final match in matches) {
      final text = match.group(1)!;
      final dynamic decoded;
      try {
        decoded = jsonDecode(text);
      } on FormatException catch (error) {
        fail('JSON-блок №$index в PROVIDERS_API.md невалиден: $error');
      }
      expect(decoded, isA<Map<String, dynamic>>(), reason: 'блок №$index');
      blocks.add(decoded as Map<String, dynamic>);
      index++;
    }
    expect(blocks, isNotEmpty);
    return blocks;
  }

  Map<String, dynamic> firstBlock(
    List<Map<String, dynamic>> blocks,
    bool Function(Map<String, dynamic>) test,
  ) {
    for (final block in blocks) {
      if (test(block)) return block;
    }
    fail('В PROVIDERS_API.md не найден нужный пример');
  }

  Map<String, dynamic> root({
    required List<Map<String, dynamic>> nodes,
    Map<String, dynamic>? features,
    Map<String, dynamic>? branding,
    Map<String, dynamic>? cabinet,
  }) =>
      {
        'version': 2,
        'name': 'DocCheck',
        'nodes': nodes,
        if (features != null) 'features': features,
        if (branding != null) 'branding': branding,
        if (cabinet != null) 'cabinet': cabinet,
      };

  test('все JSON-примеры документа — валидный JSON', () {
    expect(jsonBlocks().length, greaterThanOrEqualTo(15));
  });

  test('примеры узлов, функций и протоколов проходят парсер подписки',
      () async {
    final blocks = jsonBlocks();

    final minimal = firstBlock(
      blocks,
      (b) => b['version'] == 2 && b['nodes'] is List,
    );
    final minimalNode =
        (minimal['nodes'] as List).cast<Map<String, dynamic>>().first;

    final nodeExamples = blocks
        .where((b) => b['id'] is String && b['protocols'] is List)
        .toList();
    expect(nodeExamples.length, greaterThanOrEqualTo(2));

    final protocolExamples = blocks
        .where(
          (b) =>
              b['type'] is String &&
              b['port'] is int &&
              b['credentials'] is Map &&
              b['id'] == null,
        )
        .toList();
    expect(protocolExamples.length, greaterThanOrEqualTo(2));

    final domainsBlock = firstBlock(blocks, (b) => b['domains'] is List);
    final entriesBlock = firstBlock(blocks, (b) => b['entries'] is List);

    final nodes = <Map<String, dynamic>>[
      minimalNode,
      ...nodeExamples,
      {
        'id': 'doors-fragment',
        'name': 'Фрагмент входов',
        'domains': domainsBlock['domains'],
        'entries': entriesBlock['entries'],
        'protocols': [protocolExamples.first],
      },
      for (var i = 1; i < protocolExamples.length; i++)
        {
          'id': 'protocol-$i',
          'name': 'Протокол $i',
          'protocols': [protocolExamples[i]],
        },
    ];

    final features = <String, dynamic>{};
    for (final block in blocks) {
      final value = block['features'];
      if (value is Map<String, dynamic>) {
        features.addAll(value);
      }
    }

    final branding = firstBlock(
      blocks,
      (b) =>
          b['branding'] is Map &&
          (b['branding'] as Map).containsKey('app_name'),
    )['branding'] as Map<String, dynamic>;
    final cabinetBlock = firstBlock(
      blocks,
      (b) =>
          b['cabinet'] is Map && (b['cabinet'] as Map).containsKey('metrics'),
    );

    final subscription = await SubscriptionParser.parse(
      jsonEncode(
        root(
          nodes: nodes,
          features: features,
          branding: branding,
          cabinet: cabinetBlock['cabinet'] as Map<String, dynamic>,
        ),
      ),
    );

    expect(subscription.version, 2);
    expect(subscription.nodes, hasLength(nodes.length));
    expect(subscription.cascade?.enabled, isTrue);
    expect(subscription.cascade?.relays, hasLength(2));
    expect(
      subscription.cascade?.relays.first.backupRelayIds,
      contains('entry-nl'),
    );
    expect(subscription.splitTunnel?.ruleSets, hasLength(1));
    expect(subscription.splitTunnel?.rules, hasLength(1));
    expect(subscription.networkHints?.rules, hasLength(3));
    expect(subscription.dns?.primary, startsWith('https://'));
    expect(subscription.healthCheckUrls, hasLength(1));
    expect(subscription.heavyCheckUrls, hasLength(1));
    expect(subscription.branding?.appName, 'MyVPN');
    expect(subscription.branding?.customLinks, isNotEmpty);
    expect(subscription.isSmartSelectionEnabled, isTrue);
    expect(subscription.cabinet?.dashboard?.metrics, hasLength(2));
    expect(subscription.cabinet?.dashboard?.links, hasLength(1));

    final doors = subscription.nodes.firstWhere(
      (n) => n.id == 'doors-fragment',
    );
    expect(doors.domains, hasLength(2));
    expect(doors.entries, hasLength(2));
    expect(doors.entries.last.ports['anytls'], 8443);
  });

  test('пример Cabinet API проходит парсер подписки', () async {
    final blocks = jsonBlocks();
    final minimal = firstBlock(
      blocks,
      (b) => b['version'] == 2 && b['nodes'] is List,
    );
    final minimalNode =
        (minimal['nodes'] as List).cast<Map<String, dynamic>>().first;
    final cabinetBlock = firstBlock(
      blocks,
      (b) => b['cabinet'] is Map && (b['cabinet'] as Map).containsKey('api'),
    );

    final subscription = await SubscriptionParser.parse(
      jsonEncode(
        root(
          nodes: [minimalNode],
          cabinet: cabinetBlock['cabinet'] as Map<String, dynamic>,
        ),
      ),
    );

    final api = subscription.cabinet?.dashboard?.api;
    expect(api, isNotNull);
    expect(
      api!.capabilities,
      containsAll(<String>[
        'devices.list',
        'devices.rename',
        'devices.remove',
        'devices.issue',
      ]),
    );
    expect(subscription.cabinet?.dashboard?.actions, hasLength(1));
  });

  test('пример ответа API умного выбора разбирается моделью', () {
    final blocks = jsonBlocks();
    final responseBlock = firstBlock(
      blocks,
      (b) => b['server_id'] is String && b['node_loads'] is Map,
    );
    final response = SmartSelectApiResponse.fromJson(responseBlock);
    expect(response.serverId, 'de-1');
    expect(response.protocol, 'vlessReality');
    expect(response.relayId, 'entry-se');
    expect(response.nodeLoads['de-1'], 35.0);
    expect(response.nodeLoads['nl-1'], 80.0);
    expect(response.ttl, const Duration(seconds: 120));
  });
}
