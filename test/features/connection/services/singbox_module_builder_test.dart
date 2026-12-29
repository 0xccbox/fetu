import 'dart:async';
import 'dart:convert';

import 'package:fetu/core/transports/transport_descriptor.dart';
import 'package:fetu/core/transports/transport_module_controller.dart';
import 'package:fetu/core/transports/transport_module_runtime.dart';
import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/connection/services/singbox_module_builder.dart';
import 'package:fetu/features/connection/services/tunnel_module_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

const _olcrtcKey =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

ServerNode _olcrtcNode([Map<String, dynamic> extra = const {}]) => ServerNode(
      id: 'olcrtc-node',
      name: 'OlcRTC',
      countryCode: 'DE',
      address: 'https://meet.jit.si/fetu-room',
      protocol: ProtocolType.olcrtc,
      config: {
        'provider': 'jitsi',
        'room_id': 'https://meet.jit.si/fetu-room',
        'key': _olcrtcKey,
        ...extra,
      },
    );

ServerNode _stormNode([Map<String, dynamic> extra = const {}]) => ServerNode(
      id: 'storm-node',
      name: 'StormDNS',
      countryCode: 'DE',
      address: 'v.example.com',
      protocol: ProtocolType.stormdns,
      config: {
        'domains': const ['v.example.com'],
        'encryption_method': 5,
        'key': 'storm-secret',
        'resolvers': const ['1.1.1.1'],
        ...extra,
      },
    );

ServerNode _regularExit() => const ServerNode(
      id: 'vless-node',
      name: 'VLESS',
      countryCode: 'DE',
      address: 'example.com',
      protocol: ProtocolType.vless,
      config: {'port': 443, 'uuid': '550e8400-e29b-41d4-a716-446655440000'},
    );

class _FakeController implements TransportModuleController {
  final Map<String, TransportModuleEndpoint> endpoints = {};
  final List<Map<String, dynamic>> starts = [];
  final List<String> stopped = [];
  final List<String> stoppedAll = [];
  final StreamController<TransportModuleStatus> _statuses =
      StreamController<TransportModuleStatus>.broadcast();
  bool failNext = false;
  Completer<void>? gate;

  @override
  TransportModuleEndpoint? endpointFor(String moduleId) => endpoints[moduleId];

  @override
  TransportModuleStatus statusOf(String moduleId) => TransportModuleStatus(
        moduleId: moduleId,
        state: endpoints.containsKey(moduleId)
            ? TransportModuleState.ready
            : TransportModuleState.stopped,
        endpoint: endpoints[moduleId],
      );

  @override
  Stream<TransportModuleStatus> get statuses => _statuses.stream;

  @override
  Future<TransportModuleEndpoint> ensureStarted({
    required TransportDescriptor descriptor,
    required Map<String, dynamic> config,
    required List<String> dnsServers,
  }) async {
    starts.add({
      'module': descriptor.id,
      'config': Map<String, dynamic>.from(config),
      'dns': List<String>.from(dnsServers),
    });
    final gate = this.gate;
    if (gate != null) await gate.future;
    if (failNext) {
      throw const TransportModuleException(
        TransportModuleErrorCode.processExited,
        'module crashed',
      );
    }
    final endpoint = TransportModuleEndpoint(
      host: '127.0.0.1',
      port: 21000 + starts.length,
    );
    endpoints[descriptor.id] = endpoint;
    return endpoint;
  }

  @override
  Future<void> stop(String moduleId) async {
    stopped.add(moduleId);
    endpoints.remove(moduleId);
  }

  @override
  Future<void> stopAll() async {
    stoppedAll.add('all');
    endpoints.clear();
  }

  @override
  Future<void> dispose() async {
    await _statuses.close();
  }
}

void main() {
  tearDown(() {
    SingBoxModuleBuilder.isAndroidOverrideForTesting = null;
  });

  group('SingBoxModuleBuilder.validateNode', () {
    test('принимает валидные конфиги модулей', () {
      expect(
        () => SingBoxModuleBuilder.validateNode(_olcrtcNode()),
        returnsNormally,
      );
      expect(
        () => SingBoxModuleBuilder.validateNode(_stormNode()),
        returnsNormally,
      );
    });

    test('отклоняет невалидные конфиги с unsupportedProtocol', () {
      for (final node in [
        _olcrtcNode({'key': 'bad'}),
        _stormNode({'encryption_method': 0}),
        _stormNode({'domains': []}),
      ]) {
        expect(
          () => SingBoxModuleBuilder.validateNode(node),
          throwsA(
            isA<ConfigGenerationException>().having(
              (e) => e.failure,
              'failure',
              ConfigGenerationFailure.unsupportedProtocol,
            ),
          ),
        );
      }
    });
  });

  group('SingBoxModuleBuilder.buildOutbound', () {
    test('строит socks outbound и проверяет loopback', () {
      const endpoint = TransportModuleEndpoint(host: '127.0.0.1', port: 10808);
      final outbound = SingBoxModuleBuilder.buildOutbound(
        _olcrtcNode(),
        'proxy',
        endpoint,
      );
      expect(outbound, {
        'type': 'socks',
        'tag': 'proxy',
        'server': '127.0.0.1',
        'server_port': 10808,
        'version': '5',
      });
      final relay = SingBoxModuleBuilder.buildOutbound(
        _stormNode(),
        'relay',
        endpoint,
        detour: 'relay-detour',
      );
      expect(relay['tag'], 'relay');
      expect(relay['detour'], 'relay-detour');
      expect(
        () => SingBoxModuleBuilder.buildOutbound(
          _olcrtcNode(),
          'proxy',
          const TransportModuleEndpoint(host: '0.0.0.0', port: 1080),
        ),
        throwsA(isA<ConfigGenerationException>()),
      );
    });

    test('buildOutboundForNode требует подготовленный эндпоинт', () {
      const endpoint = TransportModuleEndpoint(host: '127.0.0.1', port: 10808);
      expect(
        () => SingBoxModuleBuilder.buildOutboundForNode(
          _olcrtcNode(),
          'proxy',
          const {},
        ),
        throwsA(isA<ConfigGenerationException>()),
      );
      expect(
        SingBoxModuleBuilder.buildOutboundForNode(
          _olcrtcNode(),
          'proxy',
          const {'olcrtc': endpoint},
        )['server_port'],
        10808,
      );
    });
  });

  group('SingBoxModuleBuilder.buildRouteBypassRules', () {
    test('StormDNS на desktop пускает резолверы только своему процессу', () {
      SingBoxModuleBuilder.isAndroidOverrideForTesting = false;
      final rules = SingBoxModuleBuilder.buildRouteBypassRules(
        exitNode: _stormNode({
          'resolvers': [
            '1.1.1.1',
            '8.8.8.8:5353',
            '2001:db8::1',
            '[2001:db8::2]:53',
            '10.0.0.0/24',
          ],
        }),
      );
      expect(rules, [
        {
          'process_name': ['stormdns', 'stormdns.exe', 'StormDNS'],
          'ip_cidr': [
            '1.1.1.1/32',
            '8.8.8.8/32',
            '2001:db8::1/128',
            '2001:db8::2/128',
            '10.0.0.0/24',
          ],
          'outbound': 'direct',
        },
      ]);
    });

    test('OlcRTC на desktop привязывает IP и домены к своему процессу', () {
      SingBoxModuleBuilder.isAndroidOverrideForTesting = false;
      final rules = SingBoxModuleBuilder.buildRouteBypassRules(
        exitNode: _olcrtcNode({
          'provider': 'none',
          'engine_url': 'https://engine.example.com/ws',
          'room_id': 'https://meet.jitsi.org/room',
        }),
      );
      expect(rules, [
        {
          'process_name': ['olcrtc', 'olcrtc.exe'],
          'ip_cidr': ['1.1.1.1/32', '8.8.8.8/32', '9.9.9.9/32'],
          'outbound': 'direct',
        },
        {
          'process_name': ['olcrtc', 'olcrtc.exe'],
          'domain_suffix': ['engine.example.com', 'meet.jitsi.org'],
          'outbound': 'direct',
        },
      ]);
      for (final rule in rules) {
        expect(rule.containsKey('package_name'), isFalse);
        expect(rule['process_name'], isNot(contains('stormdns')));
      }
    });

    test('OlcRTC на Android привязан к пакету и процессу sidecar', () {
      SingBoxModuleBuilder.isAndroidOverrideForTesting = true;
      final rules = SingBoxModuleBuilder.buildRouteBypassRules(
        exitNode: _olcrtcNode(),
      );
      expect(rules, [
        {
          'package_name': ['com.fetu.app'],
          'process_name': ['libolcrtc.so'],
          'ip_cidr': ['1.1.1.1/32', '8.8.8.8/32', '9.9.9.9/32'],
          'outbound': 'direct',
        },
        {
          'package_name': ['com.fetu.app'],
          'process_name': ['libolcrtc.so'],
          'domain_suffix': ['jitsi.org', 'meet.jit.si'],
          'outbound': 'direct',
        },
      ]);
    });

    test('StormDNS на Android закрывает TCP и UDP только процессу модуля', () {
      SingBoxModuleBuilder.isAndroidOverrideForTesting = true;
      final rules = SingBoxModuleBuilder.buildRouteBypassRules(
        exitNode: _stormNode(),
      );
      expect(rules, [
        {
          'package_name': ['com.fetu.app'],
          'process_name': ['libstormdns.so'],
          'ip_cidr': ['1.1.1.1/32'],
          'outbound': 'direct',
        },
      ]);
      for (final rule in rules) {
        expect(rule['network'], isNull);
        expect(rule['process_name'], isNot(contains('libolcrtc.so')));
      }
    });

    test('ни одно правило не открывает обход всему пакету или системе', () {
      for (final android in [false, true]) {
        SingBoxModuleBuilder.isAndroidOverrideForTesting = android;
        final rules = SingBoxModuleBuilder.buildRouteBypassRules(
          exitNode: _olcrtcNode(),
          relayNode: _stormNode(),
        );
        expect(rules, isNotEmpty);
        for (final rule in rules) {
          final processNames = (rule['process_name'] as List).cast<String>();
          expect(processNames, isNotEmpty);
          expect(
            processNames.every(
              (name) =>
                  name.startsWith('lib') && name.endsWith('.so') ||
                  name == 'olcrtc' ||
                  name == 'olcrtc.exe' ||
                  name == 'stormdns' ||
                  name == 'stormdns.exe' ||
                  name == 'StormDNS',
            ),
            isTrue,
          );
          expect(rule.containsKey('network'), isFalse);
          expect(
            rule.containsKey('ip_cidr') || rule.containsKey('domain_suffix'),
            isTrue,
          );
          if (android) {
            expect(rule['package_name'], ['com.fetu.app']);
          } else {
            expect(rule.containsKey('package_name'), isFalse);
          }
        }
      }
    });

    test('поддерживает relay-модуль и дедуплицирует правила', () {
      SingBoxModuleBuilder.isAndroidOverrideForTesting = false;
      final rules = SingBoxModuleBuilder.buildRouteBypassRules(
        exitNode: _regularExit(),
        relayNode: _stormNode(),
        dnsServersByModule: const {
          'stormdns': ['9.9.9.9', '9.9.9.9:53'],
        },
      );
      expect(rules, [
        {
          'process_name': ['stormdns', 'stormdns.exe', 'StormDNS'],
          'ip_cidr': ['9.9.9.9/32'],
          'outbound': 'direct',
        },
      ]);
    });

    test('обычному узлу bypass-правила модулей не нужны', () {
      expect(
        SingBoxModuleBuilder.buildRouteBypassRules(exitNode: _regularExit()),
        isEmpty,
      );
    });
  });

  group('SingBoxConfigGenerator с модулями', () {
    const endpoint = TransportModuleEndpoint(host: '127.0.0.1', port: 10808);

    test('module exit генерирует socks outbound и bypass-правила', () {
      final config = jsonDecode(
        SingBoxConfigGenerator.generate(
          _olcrtcNode(),
          moduleEndpoints: const {'olcrtc': endpoint},
          moduleDnsServers: const {
            'olcrtc': ['9.9.9.9'],
          },
        ),
      ) as Map<String, dynamic>;
      final outbounds =
          (config['outbounds'] as List).cast<Map<String, dynamic>>();
      final proxy = outbounds.firstWhere((o) => o['tag'] == 'proxy');
      expect(proxy['type'], 'socks');
      expect(proxy['server'], '127.0.0.1');
      expect(proxy['server_port'], 10808);
      final rules = ((config['route'] as Map)['rules'] as List)
          .cast<Map<String, dynamic>>();
      final sniffIndex = rules.indexWhere((r) => r['action'] == 'sniff');
      final bypassIndex = rules.indexWhere(
        (r) =>
            r['outbound'] == 'direct' &&
            r['ip_cidr'] is List &&
            r['process_name'] is List,
      );
      final hijackIndex = rules.indexWhere((r) => r['action'] == 'hijack-dns');
      expect(sniffIndex, 0);
      expect(bypassIndex, greaterThan(sniffIndex));
      expect(hijackIndex, greaterThan(bypassIndex));
    });

    test('на desktop генератор не оставляет глобальных IP/доменных bypass', () {
      SingBoxModuleBuilder.isAndroidOverrideForTesting = false;
      final config = jsonDecode(
        SingBoxConfigGenerator.generate(
          _olcrtcNode(),
          moduleEndpoints: const {'olcrtc': endpoint},
        ),
      ) as Map<String, dynamic>;
      final rules = ((config['route'] as Map)['rules'] as List).cast<Map>();
      final directDestinationRules = rules.where(
        (rule) =>
            rule['outbound'] == 'direct' &&
            (rule.containsKey('ip_cidr') || rule.containsKey('domain_suffix')),
      );
      expect(directDestinationRules, isNotEmpty);
      for (final rule in directDestinationRules) {
        expect(rule['process_name'], ['olcrtc', 'olcrtc.exe']);
      }
    });

    test('на Android генератор привязывает bypass к модулю, а не к Fetu', () {
      SingBoxModuleBuilder.isAndroidOverrideForTesting = true;
      final config = jsonDecode(
        SingBoxConfigGenerator.generate(
          _olcrtcNode(),
          moduleEndpoints: const {'olcrtc': endpoint},
        ),
      ) as Map<String, dynamic>;
      final rules = ((config['route'] as Map)['rules'] as List).cast<Map>();
      final directDestinationRules = rules.where(
        (rule) =>
            rule['outbound'] == 'direct' &&
            (rule.containsKey('ip_cidr') || rule.containsKey('domain_suffix')),
      );
      expect(directDestinationRules, hasLength(2));
      for (final rule in directDestinationRules) {
        expect(rule['package_name'], ['com.fetu.app']);
        expect(rule['process_name'], ['libolcrtc.so']);
        expect(rule.containsKey('network'), isFalse);
      }
    });

    test('module relay передаёт detour обычному exit-outbound', () {
      final config = jsonDecode(
        SingBoxConfigGenerator.generate(
          _regularExit(),
          relayNode: _stormNode(),
          moduleEndpoints: const {'stormdns': endpoint},
        ),
      ) as Map<String, dynamic>;
      final outbounds =
          (config['outbounds'] as List).cast<Map<String, dynamic>>();
      final relay = outbounds.firstWhere((o) => o['tag'] == 'relay');
      expect(relay['type'], 'socks');
      expect(relay['server_port'], 10808);
      expect(relay.containsKey('detour'), isFalse);
      final proxy = outbounds.firstWhere((o) => o['tag'] == 'proxy');
      expect(proxy['type'], 'vless');
      expect(proxy['detour'], 'relay');
    });

    test('module exit с relay отклоняется', () {
      expect(
        () => SingBoxConfigGenerator.generate(
          _olcrtcNode(),
          relayNode: _regularExit(),
          moduleEndpoints: const {'olcrtc': endpoint},
        ),
        throwsA(
          isA<ConfigGenerationException>().having(
            (e) => e.failure,
            'failure',
            ConfigGenerationFailure.unsupportedProtocol,
          ),
        ),
      );
    });

    test('без подготовленного эндпоинта генерация падает', () {
      expect(
        () => SingBoxConfigGenerator.generate(_olcrtcNode()),
        throwsA(isA<ConfigGenerationException>()),
      );
      expect(SingBoxConfigGenerator.canGenerate(_olcrtcNode()), isTrue);
      expect(
        SingBoxConfigGenerator.canGenerate(_olcrtcNode({'key': 'bad'})),
        isFalse,
      );
      expect(
        SingBoxConfigGenerator.canGenerate(
          _olcrtcNode(),
          relayNode: _regularExit(),
        ),
        isFalse,
      );
    });

    test('canGenerate принимает relay-модуль с обычным exit', () {
      expect(
        SingBoxConfigGenerator.canGenerate(
          _regularExit(),
          relayNode: _stormNode(),
        ),
        isTrue,
      );
    });
  });

  group('TunnelModuleCoordinator', () {
    late _FakeController controller;
    late TunnelModuleCoordinator coordinator;

    setUp(() {
      controller = _FakeController();
      coordinator = TunnelModuleCoordinator(controller: controller);
    });

    tearDown(() async {
      await controller.dispose();
    });

    test('запускает модуль exit и возвращает эндпоинт и DNS', () async {
      final prep = await coordinator.preparePair(
        _olcrtcNode({
          'dns_servers': ['9.9.9.9'],
        }),
        null,
      );
      expect(prep.isEmpty, isFalse);
      expect(prep.endpoints['olcrtc']?.port, 21001);
      expect(prep.dnsServersByModule['olcrtc'], ['9.9.9.9']);
      expect(controller.starts.single['dns'], ['9.9.9.9']);
    });

    test('запускает relay-модуль и StormDNS с resolvers', () async {
      final prep = await coordinator.preparePair(
        _regularExit(),
        _stormNode({
          'resolvers': ['8.8.8.8'],
        }),
      );
      expect(prep.endpoints['stormdns']?.port, 21001);
      expect(prep.dnsServersByModule['stormdns'], ['8.8.8.8']);
      expect(controller.starts.single['module'], 'stormdns');
    });

    test('отклоняет module exit с relay', () async {
      await expectLater(
        coordinator.preparePair(_olcrtcNode(), _regularExit()),
        throwsA(
          isA<ConfigGenerationException>().having(
            (e) => e.failure,
            'failure',
            ConfigGenerationFailure.unsupportedProtocol,
          ),
        ),
      );
      expect(controller.starts, isEmpty);
    });

    test('преобразует ошибку модуля в ConfigGenerationException', () async {
      controller.failNext = true;
      await expectLater(
        coordinator.preparePair(_olcrtcNode(), null),
        throwsA(
          isA<ConfigGenerationException>().having(
            (e) => e.message,
            'message',
            contains('OlcRTC module failed'),
          ),
        ),
      );
    });

    test('пустая пара не запускает модули', () async {
      final prep = await coordinator.preparePair(_regularExit(), null);
      expect(prep.isEmpty, isTrue);
      expect(prep.endpoints, isEmpty);
      expect(controller.starts, isEmpty);
    });

    test('dnsServersForNode учитывает конфиг и дефолты', () {
      expect(
        coordinator.dnsServersForNode(_olcrtcNode({'dns_server': '8.8.8.8'})),
        ['8.8.8.8'],
      );
      expect(
        coordinator.dnsServersForNode(
          _olcrtcNode({
            'dns_servers': ['9.9.9.9', '1.0.0.1'],
          }),
        ),
        ['9.9.9.9', '1.0.0.1'],
      );
      expect(
        coordinator.dnsServersForNode(
          _stormNode({
            'resolvers': ['8.8.4.4'],
          }),
        ),
        ['8.8.4.4'],
      );
      expect(
        coordinator.dnsServersForNode(_stormNode()),
        ['1.1.1.1'],
      );
      expect(
        coordinator.dnsServersForNode(_olcrtcNode()),
        ['1.1.1.1', '8.8.8.8', '9.9.9.9'],
      );
      expect(coordinator.dnsServersForNode(_regularExit()), isEmpty);
    });

    test('maxStartupBudget выбирает максимальный бюджет модуля', () {
      expect(coordinator.maxStartupBudget([_regularExit()]), isNull);
      expect(
        coordinator.maxStartupBudget([_olcrtcNode()]),
        const Duration(seconds: 45),
      );
      expect(
        coordinator.maxStartupBudget([
          _olcrtcNode(),
          _stormNode(),
          _regularExit(),
        ]),
        const Duration(seconds: 120),
      );
    });

    test('stopUnused останавливает только неиспользуемые модули', () async {
      controller.endpoints['olcrtc'] =
          const TransportModuleEndpoint(host: '127.0.0.1', port: 1);
      controller.endpoints['stormdns'] =
          const TransportModuleEndpoint(host: '127.0.0.1', port: 2);
      await coordinator.stopUnused([_olcrtcNode(), _regularExit()]);
      expect(controller.stopped, ['stormdns']);
      expect(controller.endpoints.containsKey('olcrtc'), isTrue);
      expect(controller.endpoints.containsKey('stormdns'), isFalse);
      await coordinator.stopAll();
      expect(controller.stoppedAll, ['all']);
    });
  });
}
