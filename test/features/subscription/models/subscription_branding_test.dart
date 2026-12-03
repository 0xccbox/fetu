import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_branding.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

void main() {
  group('SubscriptionBranding — smart_selection v2.1', () {
    test('парсит объектную форму (enabled, url, hide_node_ids)', () {
      final branding = SubscriptionBranding.fromJson(const {
        'features': {
          'smart_selection': {
            'enabled': true,
            'url': 'https://api.example/smart',
            'hide_node_ids': ['autopilot', ' best '],
          },
        },
      });

      expect(branding.smartSelectionEnabled, isTrue);
      expect(branding.smartSelectionUrl, 'https://api.example/smart');
      expect(
        branding.smartSelectionHiddenNodeIds,
        ['autopilot', 'best'],
      );
    });

    test('enabled по умолчанию true в объектной форме', () {
      final branding = SubscriptionBranding.fromJson(const {
        'features': {
          'smart_selection': {'url': 'https://api.example/smart'},
        },
      });

      expect(branding.smartSelectionEnabled, isTrue);
    });

    test('старая форма (bool + smart_selection_url) продолжает работать', () {
      final branding = SubscriptionBranding.fromJson(const {
        'features': {
          'smart_selection': true,
          'smart_selection_url': 'https://api.example/smart',
        },
      });

      expect(branding.smartSelectionEnabled, isTrue);
      expect(branding.smartSelectionUrl, 'https://api.example/smart');
      expect(branding.smartSelectionHiddenNodeIds, isEmpty);
    });

    test('smart_selection: false выключает выбор', () {
      final branding = SubscriptionBranding.fromJson(const {
        'features': {'smart_selection': false},
      });

      expect(branding.smartSelectionEnabled, isFalse);
    });

    test('url объектной формы сильнее старого smart_selection_url', () {
      final branding = SubscriptionBranding.fromJson(const {
        'features': {
          'smart_selection': {'url': 'https://new.example/smart'},
          'smart_selection_url': 'https://old.example/smart',
        },
      });

      expect(branding.smartSelectionUrl, 'https://new.example/smart');
    });

    test('toJson: объектная форма при hide_node_ids, bool — без них', () {
      final objectForm = SubscriptionBranding.fromJson(const {
        'features': {
          'smart_selection': {
            'url': 'https://api.example/smart',
            'hide_node_ids': ['autopilot'],
          },
        },
      });
      final objectJson = (objectForm.toJson()['features']
          as Map<String, dynamic>)['smart_selection'] as Map<String, dynamic>;
      expect(objectJson['url'], 'https://api.example/smart');
      expect(objectJson['hide_node_ids'], ['autopilot']);
      expect(objectJson['enabled'], isTrue);

      final legacyForm = SubscriptionBranding.fromJson(const {
        'features': {
          'smart_selection': true,
          'smart_selection_url': 'https://api.example/smart',
        },
      });
      final legacyJson = legacyForm.toJson()['features'] as Map;
      expect(legacyJson['smart_selection'], isTrue);
      expect(legacyJson['smart_selection_url'], 'https://api.example/smart');
    });
  });

  group('Subscription — selectableNodes', () {
    Subscription subscriptionWith({
      required bool smartEnabled,
      List<String> hiddenIds = const ['autopilot'],
    }) =>
        Subscription.fromJson({
          'version': 2,
          'name': 'SmartVPN',
          'nodes': [
            {...validNode(id: 'autopilot'), 'name': '🇪🇺 Автопилот (Лучший)'},
            {...validNode(id: 'de-1'), 'name': '🇩🇪 Germany'},
          ],
          'branding': {
            'features': smartEnabled
                ? {
                    'smart_selection': {
                      'enabled': true,
                      'hide_node_ids': hiddenIds,
                    },
                  }
                : {
                    'smart_selection': {
                      'enabled': false,
                      'hide_node_ids': hiddenIds,
                    },
                  },
          },
        });

    test('при включённом выборе заглушка скрыта из ручного списка', () {
      final sub = subscriptionWith(smartEnabled: true);
      expect(sub.isSmartSelectionEnabled, isTrue);
      expect(sub.nodes, hasLength(2));
      expect(sub.selectableNodes.map((n) => n.id), ['de-1']);
    });

    test('при выключенном выборе узел виден (совместимость клиентов)', () {
      final sub = subscriptionWith(smartEnabled: false);
      expect(sub.isSmartSelectionEnabled, isFalse);
      expect(sub.selectableNodes, hasLength(2));
    });

    test('если скрыты все узлы — показываем все', () {
      final sub = Subscription.fromJson({
        'version': 2,
        'name': 'SmartVPN',
        'nodes': [validNode(id: 'autopilot')],
        'branding': const {
          'features': {
            'smart_selection': {
              'enabled': true,
              'hide_node_ids': ['autopilot'],
            },
          },
        },
      });
      expect(sub.selectableNodes, hasLength(1));
    });

    test('без hide_node_ids список не меняется', () {
      final sub = Subscription.fromJson({
        'version': 2,
        'name': 'SmartVPN',
        'nodes': [validNode(id: 'de-1')],
        'branding': const {
          'features': {
            'smart_selection': {'enabled': true},
          },
        },
      });
      expect(sub.selectableNodes.map((n) => n.id), ['de-1']);
    });

    test('старая подписка без hide_node_ids: «Автопилот» скрыт по имени', () {
      final sub = Subscription.fromJson({
        'version': 2,
        'name': 'SmartVPN',
        'nodes': [
          {...validNode(id: 'eu-1'), 'name': '🇪🇺 Автопилот (Лучший)'},
          {...validNode(id: 'de-1'), 'name': '🇩🇪 Германия'},
          {...validNode(id: 'fr-1'), 'name': '🇫🇷 Франция'},
        ],
        'branding': const {
          'features': {'smart_selection': true},
        },
      });

      expect(sub.isSmartSelectionEnabled, isTrue);
      expect(
        sub.selectableNodes.map((n) => n.id),
        ['de-1', 'fr-1'],
      );
    });

    test('заглушка по служебному id или бейджу', () {
      final byId = Subscription.fromJson({
        'version': 2,
        'name': 'SmartVPN',
        'nodes': [
          {...validNode(id: 'auto'), 'name': 'Лучший'},
          {...validNode(id: 'de-1'), 'name': 'Германия'},
        ],
        'branding': const {
          'features': {'smart_selection': true},
        },
      });
      expect(byId.selectableNodes.map((n) => n.id), ['de-1']);

      final byBadge = Subscription.fromJson({
        'version': 2,
        'name': 'SmartVPN',
        'nodes': [
          {
            ...validNode(id: 'eu-1'),
            'badges': const ['autopilot'],
          },
          {...validNode(id: 'de-1'), 'name': 'Германия'},
        ],
        'branding': const {
          'features': {'smart_selection': true},
        },
      });
      expect(byBadge.selectableNodes.map((n) => n.id), ['de-1']);
    });

    test('обычные серверы с «best» в названии не скрываются', () {
      final sub = Subscription.fromJson({
        'version': 2,
        'name': 'SmartVPN',
        'nodes': [
          {...validNode(id: 'de-1'), 'name': 'Best Germany'},
          {...validNode(id: 'fr-1'), 'name': 'Франция'},
        ],
        'branding': const {
          'features': {'smart_selection': true},
        },
      });
      expect(sub.selectableNodes, hasLength(2));
    });
  });
}
