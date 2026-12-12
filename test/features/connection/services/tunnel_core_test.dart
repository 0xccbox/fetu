import 'dart:async';

import 'package:fetu/core/app/shoes_license_notice.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/models/tunnel_core_choice.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/connection/services/tunnel_config_composer.dart';
import 'package:fetu/features/connection/services/tunnel_config_router.dart';
import 'package:fetu/features/connection/services/tunnel_core_journal.dart';
import 'package:fetu/features/connection/services/tunnel_core_selector.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/split_tunnel_error.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

const _anytlsNode = ServerNode(
  id: 'a',
  name: 'A',
  countryCode: 'NL',
  address: 'edge.example.com',
  protocol: ProtocolType.anytls,
  config: {'port': 443, 'password': 'pw'},
);

const _realityNode = ServerNode(
  id: 'r',
  name: 'R',
  countryCode: 'NL',
  address: 'reality.example.com',
  protocol: ProtocolType.vlessReality,
  config: {
    'port': 443,
    'uuid': 'fixture-uuid',
    'public_key': 'fixture-public-key',
    'short_id': 'ab',
    'server_name': 'www.example.com',
  },
);

const _awgNode = ServerNode(
  id: 'w',
  name: 'W',
  countryCode: 'NL',
  address: 'awg.example.com',
  protocol: ProtocolType.amneziaWg,
  config: {'port': 51820, 'private_key': 'k', 'peer_public_key': 'p'},
);

const _hysteriaNode = ServerNode(
  id: 'h',
  name: 'H',
  countryCode: 'NL',
  address: 'hy.example.com',
  protocol: ProtocolType.hysteria2,
  config: {'port': 443, 'password': 'pw'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('TunnelCore', () {
    test('sing-box is the default with an empty profile', () {
      expect(TunnelCoreSelector.current, TunnelCore.singBox);
    });

    test('unknown flag value falls back to sing-box', () {
      expect(TunnelCore.fromName('openvpn'), isNull);
      expect(TunnelCore.fromName(null), isNull);
      expect(TunnelCore.fromName('  '), isNull);
    });

    test('flag value is case-insensitive and tolerates -/_', () {
      expect(TunnelCore.fromName('shoes'), TunnelCore.shoes);
      expect(TunnelCore.fromName('SHOES'), TunnelCore.shoes);
      expect(TunnelCore.fromName('sing-box'), TunnelCore.singBox);
      expect(TunnelCore.fromName('sing_box'), TunnelCore.singBox);
      expect(TunnelCore.fromName('SingBox'), TunnelCore.singBox);
    });
  });

  group('TunnelCoreCapabilities', () {
    test('shoes: no FFI reload/uTLS/fragmentation; stats and app rules via OS',
        () {
      final c = TunnelCore.shoes.capabilities;
      expect(c.supportsHotReload, isFalse);
      // Счётчики — через TrafficStats UID, правила по приложениям — через
      // VpnService.Builder (блокировка одного приложения невозможна).
      expect(c.supportsTrafficStats, isTrue);
      expect(c.supportsPerAppRules, isTrue);
      expect(c.supportsBrowserFingerprint, isFalse);
      expect(c.supportsTlsFragmentation, isFalse);
    });

    test('shoes excludes AmneziaWG and Mieru, keeps the owner stack', () {
      final p = TunnelCore.shoes.capabilities.protocols;
      expect(p, isNot(contains(ProtocolType.amneziaWg)));
      expect(p, isNot(contains(ProtocolType.mieru)));
      expect(p, isNot(contains(ProtocolType.wireguard)));
      expect(
        p,
        containsAll(<ProtocolType>[
          ProtocolType.hysteria2,
          ProtocolType.vlessReality,
          ProtocolType.anytls,
          ProtocolType.tuic,
          ProtocolType.vless,
        ]),
      );
    });

    test('sing-box excludes only Mieru', () {
      final p = TunnelCore.singBox.capabilities.protocols;
      expect(p, isNot(contains(ProtocolType.mieru)));
      expect(
        p,
        containsAll(
          ProtocolType.values.where(
            (x) => x != ProtocolType.mieru,
          ),
        ),
      );
    });

    test('DNS schemes: shoes takes https/tls/h3 only, sing-box takes all', () {
      final shoes = TunnelCore.shoes.capabilities;
      expect(shoes.supportsDnsScheme('https'), isTrue);
      expect(shoes.supportsDnsScheme('tls'), isTrue);
      expect(shoes.supportsDnsScheme('h3'), isTrue);
      expect(shoes.supportsDnsScheme('HTTPS'), isTrue);
      expect(shoes.supportsDnsScheme('quic'), isFalse);
      expect(shoes.supportsDnsScheme('udp'), isFalse);
      expect(shoes.supportsDnsScheme('tcp'), isFalse);
      final singBox = TunnelCore.singBox.capabilities;
      for (final scheme in ['https', 'tls', 'quic', 'h3', 'udp', 'tcp']) {
        expect(singBox.supportsDnsScheme(scheme), isTrue, reason: scheme);
      }
    });
  });

  group('TunnelConfigRouter', () {
    const anytls = ServerNode(
      id: 'a',
      name: 'A',
      countryCode: 'NL',
      address: 'edge.example.com',
      protocol: ProtocolType.anytls,
      config: {'port': 443, 'password': 'pw', 'tls_sni': 'edge.example.com'},
    );
    const mieru = ServerNode(
      id: 'm',
      name: 'M',
      countryCode: 'NL',
      address: 'edge.example.com',
      protocol: ProtocolType.mieru,
      config: {'port': 443},
    );
    const awg = ServerNode(
      id: 'w',
      name: 'W',
      countryCode: 'NL',
      address: 'edge.example.com',
      protocol: ProtocolType.amneziaWg,
      config: {
        'port': 51820,
        'private_key': 'k',
        'peer_public_key': 'p',
      },
    );

    test('sing-box routing is byte-identical to the direct generator', () {
      expect(
        TunnelConfigRouter.generate(anytls, core: TunnelCore.singBox),
        SingBoxConfigGenerator.generate(anytls),
      );
      expect(
        TunnelConfigRouter.generate(
          anytls,
          core: TunnelCore.singBox,
          tunMtu: 1360,
        ),
        SingBoxConfigGenerator.generate(anytls, tunMtu: 1360),
      );
    });

    test('default core is sing-box (same string as explicit singBox)', () {
      expect(
        TunnelConfigRouter.generate(anytls),
        TunnelConfigRouter.generate(anytls, core: TunnelCore.singBox),
      );
      expect(
        TunnelConfigRouter.canGenerate(anytls),
        TunnelConfigRouter.canGenerate(anytls, core: TunnelCore.singBox),
      );
    });

    test('a supported exit does not make an invalid relay usable', () {
      expect(
        TunnelConfigRouter.canGenerate(
          anytls,
          core: TunnelCore.singBox,
          relayNode: awg,
        ),
        isFalse,
      );
    });

    test('unsupported protocol is excluded by capabilities before generator',
        () {
      expect(
        TunnelConfigRouter.canGenerate(mieru, core: TunnelCore.singBox),
        isFalse,
      );
      expect(
        TunnelConfigRouter.canGenerate(mieru, core: TunnelCore.shoes),
        isFalse,
      );
      expect(
        TunnelConfigRouter.canGenerate(awg, core: TunnelCore.singBox),
        isTrue,
      );
      expect(
        TunnelConfigRouter.canGenerate(awg, core: TunnelCore.shoes),
        isFalse,
      );
    });
  });

  group('TunnelConfigComposer', () {
    test('core defaults to the selector and can be pinned explicitly', () {
      expect(TunnelConfigComposer().core, TunnelCoreSelector.current);
      expect(TunnelConfigComposer().core, TunnelCore.singBox);
      expect(
        TunnelConfigComposer(core: TunnelCore.shoes).core,
        TunnelCore.shoes,
      );
    });

    test('selection changes only take effect in the next session', () {
      var selected = TunnelCore.singBox;
      final composer = TunnelConfigComposer(selectCore: () => selected);
      composer.beginSession(
        _anytlsNode,
        const <ServerNode>[],
        const <ServerNode>[],
      );
      selected = TunnelCore.shoes;
      expect(composer.core, TunnelCore.singBox);
      expect(composer.generate(_anytlsNode), startsWith('{'));
      composer.endSession();
      composer.beginSession(
        _anytlsNode,
        const <ServerNode>[],
        const <ServerNode>[],
      );
      expect(composer.core, TunnelCore.shoes);
      expect(composer.generate(_anytlsNode), startsWith('- device_fd:'));
    });

    test('sing-box composer output is byte-identical to the generator', () {
      const node = ServerNode(
        id: 'a',
        name: 'A',
        countryCode: 'NL',
        address: 'edge.example.com',
        protocol: ProtocolType.anytls,
        config: {'port': 443, 'password': 'pw'},
      );
      final composer = TunnelConfigComposer(core: TunnelCore.singBox);
      final json = composer.generate(node, tunMtu: 1400);
      expect(json, SingBoxConfigGenerator.generate(node, tunMtu: 1400));
      expect(composer.isUnchanged(json), isFalse);
      composer.markApplied(json);
      expect(composer.isUnchanged(json), isTrue);
      composer.resetApplied();
      expect(composer.isUnchanged(json), isFalse);
    });

    test('session exposes the core chosen at connect', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final composer = TunnelConfigComposer(
        selectCore: () => TunnelCore.shoes,
      );
      expect(composer.sessionCore, isNull);

      composer.beginSession(
        _realityNode,
        const <ServerNode>[],
        const <ServerNode>[],
      );
      expect(composer.core, TunnelCore.singBox);
      expect(composer.sessionCore, TunnelCore.singBox);

      composer.endSession();
      expect(composer.sessionCore, isNull);
    });

    test('a service-level listener receives every session choice', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final channel = MockVpnMethodChannel();
      final choices = <TunnelCoreChoice>[];
      final service = VpnConnectionService(
        channel: channel,
        selectCore: () => TunnelCore.shoes,
        onSessionCoreChosen: choices.add,
      );
      addTearDown(channel.dispose);
      addTearDown(service.dispose);
      await service.ensureInitialStateSynced();

      await service.connect(
        _anytlsNode,
        fallbackNodes: const [_anytlsNode, _realityNode],
      );

      expect(choices, [
        const TunnelCoreChoice.fallback(
          TunnelCoreChoiceReason.realityCamouflage,
        ),
      ]);
    });

    test('a failing listener does not break the session start', () {
      // Журнал диагностики — вспомогательный потребитель: его сбой не должен
      // ронять подключение, у которого узел и ядро уже проставлены.
      final composer = TunnelConfigComposer(
        core: TunnelCore.shoes,
        onSessionCoreChosen: (_) => throw StateError('journal is closed'),
      );

      composer.beginSession(_anytlsNode, const [_anytlsNode], const []);

      expect(composer.sessionCore, TunnelCore.shoes);
    });

    test('the journal counts a session only once it is connected', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final journal = TunnelCoreJournal(storage: TestStorage());
      final channel = MockVpnMethodChannel();
      final service = VpnConnectionService(
        channel: channel,
        selectCore: () => TunnelCore.shoes,
        onSessionCoreChosen: journal.sessionStarted,
      );
      // Так журнал подключён в DI (tunnel_module): подтверждение — из потока
      // состояний, а не из начала сессии.
      final confirmations = service.stateStream.listen((state) {
        if (state == ConnectionState.connected) {
          unawaited(journal.sessionConnected());
        }
      });
      addTearDown(confirmations.cancel);
      addTearDown(channel.dispose);
      addTearDown(service.dispose);
      addTearDown(journal.dispose);
      await service.ensureInitialStateSynced();

      await service.connect(_anytlsNode);
      // Ядро уже известно, а нативный слой ещё не ответил: попытка — не подключение.
      expect(journal.lastChoice?.core, TunnelCore.shoes);
      expect(journal.total, 0);

      for (var i = 0;
          i < 50 && service.currentState != ConnectionState.connected;
          i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await pumpEventQueue();

      const started = TunnelCoreChoice(
        TunnelCore.shoes,
        TunnelCoreChoiceReason.preferred,
      );
      expect(journal.count(started), 1);
    });

    test('a core restored from the native layer is the session core', () {
      final composer = TunnelConfigComposer(core: TunnelCore.singBox);
      composer.restoreCore('shoes');
      expect(composer.sessionCore, TunnelCore.shoes);
    });
  });

  group('TunnelCoreSelector override', () {
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TunnelCoreSelector.overrideProvider = null;
      TunnelCoreSelector.availabilityProvider = null;
    });

    test('shoes requires Android and an available library', () {
      var libraryAvailable = false;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      TunnelCoreSelector.availabilityProvider = () => libraryAvailable;
      expect(TunnelCoreSelector.current, TunnelCore.singBox);
      libraryAvailable = true;
      expect(TunnelCoreSelector.current, TunnelCore.shoes);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(TunnelCoreSelector.current, TunnelCore.singBox);
    });

    test('second core is selectable on Android and supported desktop platforms',
        () {
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      TunnelCoreSelector.availabilityProvider = () => true;
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        final desktop = platform == TargetPlatform.windows ||
            platform == TargetPlatform.linux;
        final supported = desktop || platform == TargetPlatform.android;
        expect(TunnelCore.isShoesDesktopPlatform, desktop);
        expect(TunnelCore.isSupportedPlatform, supported, reason: '$platform');
        expect(isShoesBuild, platform == TargetPlatform.android);
        expect(TunnelCore.shoes.capabilities.supportsDnsScheme('h3'), !desktop);
        expect(TunnelCore.shoes.capabilities.supportsPerAppRules, !desktop);
        expect(
          TunnelCoreSelector.current,
          supported ? TunnelCore.shoes : TunnelCore.singBox,
        );
      }
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      TunnelCoreSelector.availabilityProvider = () => false;
      expect(TunnelCoreSelector.current, TunnelCore.singBox);
    });

    test('pinned composer ignores selector override (tests only)', () {
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      final composer = TunnelConfigComposer(core: TunnelCore.singBox);
      expect(composer.core, TunnelCore.singBox);
    });

    test('only a hand-picked, available shoes keeps rules from working later',
        () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      TunnelCoreSelector.availabilityProvider = () => true;
      // Без явного выбора переподключение уйдёт на sing-box — правила заработают.
      expect(TunnelCoreSelector.pinsShoes, isFalse);

      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      expect(TunnelCoreSelector.pinsShoes, isTrue);

      TunnelCoreSelector.overrideProvider = () => TunnelCore.singBox;
      expect(TunnelCoreSelector.pinsShoes, isFalse, reason: 'выбран sing-box');

      // Выбрано вручную, но недоступно: следующая сессия всё равно на sing-box.
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      TunnelCoreSelector.availabilityProvider = () => false;
      expect(TunnelCoreSelector.pinsShoes, isFalse);
    });
  });

  group('Windows: shoes by default, sing-box as fallback', () {
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TunnelCoreSelector.overrideProvider = null;
      TunnelCoreSelector.availabilityProvider = null;
    });

    test('platform default is shoes on Windows only', () {
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        expect(
          TunnelCore.platformDefault,
          platform == TargetPlatform.windows
              ? TunnelCore.shoes
              : TunnelCore.singBox,
          reason: '$platform',
        );
      }
    });

    test('selector uses shoes until the user picks a core', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      TunnelCoreSelector.availabilityProvider = () => true;
      expect(TunnelCoreSelector.current, TunnelCore.shoes);
      expect(TunnelCoreSelector.hasExplicitChoice, isFalse);
      TunnelCoreSelector.overrideProvider = () => TunnelCore.singBox;
      expect(TunnelCoreSelector.current, TunnelCore.singBox);
      expect(TunnelCoreSelector.hasExplicitChoice, isTrue);
    });

    test('session keeps shoes only when it can build every channel', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      TunnelCoreChoice choose(List<ServerNode> candidates) =>
          TunnelConfigRouter.chooseSessionCore(
            preferred: TunnelCore.shoes,
            candidates: candidates,
          );
      expect(choose(const [_anytlsNode]).core, TunnelCore.shoes);
      // Reality без поведения браузера и дробления TLS теряет незаметность.
      expect(
        choose(const [_anytlsNode, _realityNode]).core,
        TunnelCore.singBox,
      );
      // AmneziaWG shoes не умеет вовсе.
      expect(choose(const [_awgNode]).core, TunnelCore.singBox);
      // Запасное ядро не подменяет sing-box.
      expect(
        TunnelConfigRouter.chooseSessionCore(
          preferred: TunnelCore.singBox,
          candidates: const [_realityNode],
        ).core,
        TunnelCore.singBox,
      );
    });

    test('each fallback names the gap that sent the session to sing-box', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      TunnelCoreChoiceReason reasonFor(
        ServerNode node, {
        List<ServerNode> relays = const <ServerNode>[],
        RoutingSnapshot? routing,
      }) =>
          TunnelConfigRouter.chooseSessionCore(
            preferred: TunnelCore.shoes,
            candidates: [node],
            relays: relays,
            routing: routing,
          ).reason;

      expect(reasonFor(_realityNode), TunnelCoreChoiceReason.realityCamouflage);
      // Reality на входе каскада так же лишает shoes незаметности.
      expect(
        reasonFor(_anytlsNode, relays: const [_realityNode]),
        TunnelCoreChoiceReason.realityCamouflage,
      );
      expect(reasonFor(_awgNode), TunnelCoreChoiceReason.unsupportedProtocol);
      // Hysteria 2 бывает только входом каскада, но не выходом.
      expect(
        reasonFor(_hysteriaNode, relays: const [_anytlsNode]),
        TunnelCoreChoiceReason.unsupportedProtocol,
      );
      // «Умный» режим — то, с чего начинается свежая установка Windows.
      expect(
        reasonFor(
          _anytlsNode,
          routing: const RoutingSnapshot(mode: RoutingMode.smart),
        ),
        TunnelCoreChoiceReason.unsupportedRouting,
      );
      expect(
        reasonFor(
          _anytlsNode,
          routing: const RoutingSnapshot(
            primaryDns: DnsEndpoint(rawAddress: 'h3://192.0.2.53/dns-query'),
          ),
        ),
        TunnelCoreChoiceReason.unsupportedDns,
      );
      // Протокол shoes знает, а конфиг узла собрать не смог (нет пароля).
      expect(
        reasonFor(
          const ServerNode(
            id: 'broken',
            name: 'Broken',
            countryCode: 'NL',
            address: 'broken.example.com',
            protocol: ProtocolType.anytls,
            config: {'port': 443},
          ),
        ),
        TunnelCoreChoiceReason.other,
      );
    });

    test('reason separates the norm, the user choice and the default', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(
        TunnelConfigRouter.chooseSessionCore(
          preferred: TunnelCore.shoes,
          candidates: const [_anytlsNode],
        ),
        const TunnelCoreChoice(
          TunnelCore.shoes,
          TunnelCoreChoiceReason.preferred,
        ),
      );
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      // Явный shoes не заменяется, даже если узел ему не по силам.
      expect(
        TunnelConfigRouter.chooseSessionCore(
          preferred: TunnelCore.shoes,
          candidates: const [_awgNode],
        ),
        const TunnelCoreChoice(
          TunnelCore.shoes,
          TunnelCoreChoiceReason.userChoice,
        ),
      );
      TunnelCoreSelector.overrideProvider = () => TunnelCore.singBox;
      expect(
        TunnelConfigRouter.chooseSessionCore(
          preferred: TunnelCore.singBox,
          candidates: const [_anytlsNode],
        ).reason,
        TunnelCoreChoiceReason.userChoice,
      );
    });

    test('platform default is named where sing-box stays the default', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(
        TunnelConfigRouter.chooseSessionCore(
          preferred: TunnelCoreSelector.current,
          candidates: const [_anytlsNode],
        ).reason,
        TunnelCoreChoiceReason.platformDefault,
      );
    });

    test('shoes wanted but missing on the device reads as unavailable', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      TunnelCoreSelector.availabilityProvider = () => false;
      // Селектор уже отдал sing-box; журнал должен видеть, что хотели shoes.
      expect(TunnelCoreSelector.requestedCore, TunnelCore.shoes);
      expect(TunnelCoreSelector.current, TunnelCore.singBox);
      expect(
        TunnelConfigRouter.chooseSessionCore(
          preferred: TunnelCoreSelector.current,
          candidates: const [_anytlsNode],
        ).reason,
        TunnelCoreChoiceReason.shoesUnavailable,
      );
    });

    test('hand-picked shoes that is missing is still "unavailable"', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      // Выбор сохранён, но служба его не подтвердила: пользователь выбрал
      // не sing-box, и журнал не должен писать «выбран вручную».
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      TunnelCoreSelector.availabilityProvider = () => false;

      final choice = TunnelConfigRouter.chooseSessionCore(
        preferred: TunnelCoreSelector.current,
        candidates: const [_anytlsNode],
      );

      expect(choice.core, TunnelCore.singBox);
      expect(choice.reason, TunnelCoreChoiceReason.shoesUnavailable);
    });

    test('explicit shoes choice turns the config fallback off', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      expect(
        () => TunnelConfigRouter.generateWithFallback(
          _awgNode,
          core: TunnelCore.shoes,
        ),
        throwsA(isA<ConfigGenerationException>()),
      );
    });

    test('fallback builds the config on sing-box when shoes cannot', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final fallback = TunnelConfigRouter.generateWithFallback(
        _awgNode,
        core: TunnelCore.shoes,
      );
      expect(fallback.core, TunnelCore.singBox);
      expect(fallback.configJson, SingBoxConfigGenerator.generate(_awgNode));

      final shoes = TunnelConfigRouter.generateWithFallback(
        _anytlsNode,
        core: TunnelCore.shoes,
      );
      expect(shoes.core, TunnelCore.shoes);
      expect(shoes.configJson, contains('"chain"'));
    });

    test('connect keeps the fallback core for the whole session', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final channel = MockVpnMethodChannel();
      final service = VpnConnectionService(
        channel: channel,
        selectCore: () => TunnelCore.shoes,
      );
      addTearDown(channel.dispose);
      addTearDown(service.dispose);
      await service.ensureInitialStateSynced();
      await service.connect(
        _anytlsNode,
        fallbackNodes: const [
          _anytlsNode,
          _realityNode,
        ],
      );
      expect(channel.currentCore, 'singBox');
      expect(channel.currentConfig, startsWith('{'));

      await service.applySplitRules(forceReload: true);
      expect(channel.currentCore, 'singBox');
      expect(channel.reloadCalls, 1);
    });

    test('connect uses shoes when the node needs no fallback', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final channel = MockVpnMethodChannel();
      final service = VpnConnectionService(
        channel: channel,
        selectCore: () => TunnelCore.shoes,
      );
      addTearDown(channel.dispose);
      addTearDown(service.dispose);
      await service.ensureInitialStateSynced();
      await service.connect(_anytlsNode);
      expect(channel.currentCore, 'shoes');
      expect(channel.currentConfig, contains('"chain"'));
    });

    test('rules the session core cannot take ask to reconnect, not to fail',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      var routing = const RoutingSnapshot(mode: RoutingMode.global);
      final channel = MockVpnMethodChannel();
      final service = VpnConnectionService(
        channel: channel,
        selectCore: () => TunnelCore.shoes,
        routingSnapshotProvider: () => routing,
      );
      final rules = SplitTunnelController(
        onRulesChanged: () => service.applySplitRules(),
      );
      addTearDown(channel.dispose);
      addTearDown(service.dispose);
      addTearDown(rules.dispose);
      await service.ensureInitialStateSynced();
      await service.connect(_anytlsNode);
      expect(channel.currentCore, 'shoes');
      // «Подключено» приходит от нативного слоя отдельным событием.
      for (var i = 0;
          i < 50 && service.currentState != ConnectionState.connected;
          i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(service.currentState, ConnectionState.connected);

      // «Умный» режим shoes на компьютере не умеет: раньше это выглядело
      // как «reload не удался», хотя туннель цел и правило просто ждёт
      // переподключения.
      routing = const RoutingSnapshot(mode: RoutingMode.smart);
      await rules.setRoutingMode(RoutingMode.smart);

      expect(channel.currentCore, 'shoes');
      expect(channel.reloadCalls, 0);
      expect(service.currentState, ConnectionState.connected);
      expect(rules.mode, RoutingMode.smart);
      expect(rules.errorCode, SplitTunnelError.rulesAfterReconnect);
    });

    test('hand-picked core: the rules screen does not promise a reconnect',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      TunnelCoreSelector.availabilityProvider = () => true;
      var routing = const RoutingSnapshot(mode: RoutingMode.global);
      final channel = MockVpnMethodChannel();
      final service = VpnConnectionService(
        channel: channel,
        selectCore: () => TunnelCore.shoes,
        routingSnapshotProvider: () => routing,
      );
      final rules = SplitTunnelController(
        corePinnedByUser: () => TunnelCoreSelector.pinsShoes,
        onRulesChanged: () => service.applySplitRules(),
      );
      addTearDown(channel.dispose);
      addTearDown(service.dispose);
      addTearDown(rules.dispose);
      await service.ensureInitialStateSynced();
      await service.connect(_anytlsNode);
      for (var i = 0;
          i < 50 && service.currentState != ConnectionState.connected;
          i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(channel.currentCore, 'shoes');

      // Ядро выбрано вручную: после переподключения оно останется тем же, и
      // «заработает после переподключения» было бы ложью.
      routing = const RoutingSnapshot(mode: RoutingMode.smart);
      await rules.setRoutingMode(RoutingMode.smart);

      expect(rules.mode, RoutingMode.smart, reason: 'настройка сохранена');
      expect(rules.errorCode, SplitTunnelError.rulesUnsupportedByCore);
      // Туннель цел: отказ правил не роняет активное подключение.
      expect(channel.reloadCalls, 0);
      expect(service.currentState, ConnectionState.connected);
    });

    test(
        'hand-picked core: a refused connect names the rules, not a generic failure',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      // Пользователь сам закрепил shoes и включил «умный» режим. Запасного ядра
      // нет, конфиг не соберётся — и «не удалось подключиться» не говорит, что делать.
      TunnelCoreSelector.overrideProvider = () => TunnelCore.shoes;
      final channel = MockVpnMethodChannel();
      final service = VpnConnectionService(
        channel: channel,
        selectCore: () => TunnelCore.shoes,
        routingSnapshotProvider: () =>
            const RoutingSnapshot(mode: RoutingMode.smart),
      );
      final controller = ConnectionController(service);
      addTearDown(channel.dispose);
      addTearDown(service.dispose);
      addTearDown(controller.dispose);

      // Контроллер запоминает ошибку и пробрасывает её экрану.
      await expectLater(
        controller.connect(_anytlsNode),
        throwsA(isA<ConfigGenerationException>()),
      );

      expect(controller.state, ConnectionState.error);
      expect(controller.errorCode, ConnectionError.rulesUnsupported);
      // Отказ случился до туннеля: ядро даже не запускалось.
      expect(channel.currentCore, isNull);
    });
  });

  group('SettingsController.tunnelCore', () {
    test('persisted and read back through storage', () async {
      final storage = TestStorage();
      addTearDown(storage.close);
      final controller = SettingsController(
        service: SettingsService(storage: storage),
        checkTunnelCoreAvailability: () async => true,
      );
      await controller.initialize();
      expect(controller.tunnelCore, isNull);
      expect(controller.canSwitchTunnelCore, isTrue);
      expect(controller.effectiveTunnelCore, TunnelCore.singBox);
      await controller.setTunnelCore(TunnelCore.shoes);
      expect(controller.tunnelCore, TunnelCore.shoes);
      expect(controller.effectiveTunnelCore, TunnelCore.shoes);
      final reread =
          SettingsController(service: SettingsService(storage: storage));
      await reread.initialize();
      expect(reread.tunnelCore, TunnelCore.shoes);
      expect(reread.canSwitchTunnelCore, isFalse);
      expect(reread.effectiveTunnelCore, TunnelCore.singBox);
      await reread.setTunnelCore(null);
      expect(reread.tunnelCore, isNull);
    });

    test('unknown availability keeps the saved choice and recovers later',
        () async {
      final storage = TestStorage();
      addTearDown(storage.close);
      final service = SettingsService(storage: storage);
      bool? answer;
      final controller = SettingsController(
        service: service,
        checkTunnelCoreAvailability: () async => answer,
      );
      answer = true;
      await controller.initialize();
      await controller.setTunnelCore(TunnelCore.shoes);

      // Нативный слой не ответил: выбор не откатываем, пункт лишь скрыт.
      answer = null;
      await controller.refreshTunnelCoreAvailability();
      expect(controller.canSwitchTunnelCore, isTrue);
      expect(controller.tunnelCoreAvailabilityUnknown, isTrue);
      expect(controller.tunnelCore, TunnelCore.shoes);
      expect(controller.effectiveTunnelCore, TunnelCore.shoes);

      // Сбой проверки — то же самое, что «не знаем».
      final failing = SettingsController(
        service: service,
        checkTunnelCoreAvailability: () async => throw StateError('no native'),
      );
      await failing.initialize();
      expect(failing.canSwitchTunnelCore, isFalse);
      expect(failing.tunnelCoreAvailabilityUnknown, isTrue);
      expect(failing.tunnelCore, TunnelCore.shoes);

      // Ответ пришёл при возврате в приложение — выбор снова виден.
      answer = true;
      await controller.refreshTunnelCoreAvailability();
      expect(controller.canSwitchTunnelCore, isTrue);
      expect(controller.tunnelCoreAvailabilityUnknown, isFalse);
    });

    test('library really absent hides the choice and keeps it saved', () async {
      final storage = TestStorage();
      addTearDown(storage.close);
      final controller = SettingsController(
        service: SettingsService(storage: storage),
        checkTunnelCoreAvailability: () async => false,
      );
      await controller.initialize();
      await controller.setTunnelCore(TunnelCore.shoes);
      expect(controller.canSwitchTunnelCore, isFalse);
      expect(controller.tunnelCoreAvailabilityUnknown, isFalse);
      expect(controller.tunnelCore, TunnelCore.shoes);
      expect(controller.effectiveTunnelCore, TunnelCore.singBox);
    });
  });

  test('channel sends the matching core and config for connect and reload',
      () async {
    const methodChannel = MethodChannel('com.fetu.app/method_channel');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(methodChannel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(methodChannel, null));
    final channel = VpnMethodChannel.instance;
    const yaml = '- device_fd: __FETU_DEVICE_FD__';
    await channel.connect('{}');
    await channel.reloadConfig(yaml, coreName: TunnelCore.shoes.name);
    expect(calls.map((call) => call.method), ['connect', 'reloadConfig']);
    expect(calls.map((call) => call.arguments), [
      {'config': '{}', 'core': 'singBox'},
      {'config': yaml, 'core': 'shoes'},
    ]);
    await expectLater(
      channel.connect(yaml),
      throwsA(isA<VpnChannelException>()),
    );
    expect(calls, hasLength(2));
  });

  test('active tunnel reload keeps its core when the next choice changes',
      () async {
    var selected = TunnelCore.singBox;
    final channel = MockVpnMethodChannel();
    final service =
        VpnConnectionService(channel: channel, selectCore: () => selected);
    addTearDown(channel.dispose);
    addTearDown(service.dispose);
    await service.ensureInitialStateSynced();
    await service.connect(_anytlsNode);
    selected = TunnelCore.shoes;
    await service.applySplitRules(forceReload: true);
    expect(await channel.getActiveTunnelCore(), 'singBox');
    expect(channel.currentConfig, startsWith('{'));
    expect(channel.reloadCalls, 1);

    await service.disconnect();
    await service.connect(_anytlsNode);
    expect(await channel.getActiveTunnelCore(), 'shoes');
    expect(channel.currentConfig, startsWith('- device_fd:'));

    selected = TunnelCore.singBox;
    await service.applySplitRules(forceReload: true);
    expect(await channel.getActiveTunnelCore(), 'shoes');
    expect(channel.currentConfig, startsWith('- device_fd:'));
    expect(channel.reloadCalls, 2);
  });

  test('restores native core when a connected event arrives during startup',
      () async {
    final storage = TestStorage();
    final memory = TunnelSessionMemory(storage: storage);
    final channel = _RestoringShoesChannel();
    addTearDown(storage.close);
    addTearDown(channel.dispose);
    await memory.save(
      const TunnelSessionRecord(node: _anytlsNode, candidates: [_anytlsNode]),
    );
    await channel.connect('- old shoes config', coreName: 'shoes');

    final service = VpnConnectionService(
      channel: channel,
      sessionMemory: memory,
      selectCore: () => TunnelCore.singBox,
    );
    addTearDown(service.dispose);
    await service.ensureInitialStateSynced();
    await service.applySplitRules(forceReload: true);
    expect(await channel.getActiveTunnelCore(), 'shoes');
    expect(channel.currentConfig, startsWith('- device_fd:'));
    expect(channel.reloadCalls, 1);
  });
}

class _RestoringShoesChannel extends MockVpnMethodChannel {
  final _notifications = StreamController<NativeVpnStatus>.broadcast();
  bool _firstRead = true;

  @override
  Stream<NativeVpnStatus> get statusStream => _notifications.stream;

  @override
  Future<String?> getActiveTunnelCore() async {
    if (_firstRead) {
      _firstRead = false;
      _notifications.add(NativeVpnStatus.connected);
      await Future<void>.delayed(Duration.zero);
    }
    return super.getActiveTunnelCore();
  }

  @override
  void dispose() {
    unawaited(_notifications.close());
    super.dispose();
  }
}
