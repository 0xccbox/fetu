import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/failover_strategy.dart';
import 'package:fetu/features/failover/services/failover_channel_selector.dart';
import 'package:flutter_test/flutter_test.dart';

ServerNode _node(ProtocolType protocol) => ServerNode(
      id: 'node-${protocol.name}',
      name: protocol.displayName,
      countryCode: 'NL',
      address: '203.0.113.10',
      protocol: protocol,
      config: const {'port': 443},
    );

void main() {
  final reality = _node(ProtocolType.vlessReality);
  final anytls = _node(ProtocolType.anytls);
  final olcrtc = _node(ProtocolType.olcrtc);
  final stormdns = _node(ProtocolType.stormdns);
  final modules = [olcrtc, stormdns];

  group('autoSelectable=false не выбирается автоматически', () {
    test('модули помечены как недоступные для автовыбора', () {
      expect(olcrtc.isAutoSelectable, isFalse);
      expect(stormdns.isAutoSelectable, isFalse);
      expect(ProtocolType.mieru.isAutoSelectable, isFalse);
      expect(reality.isAutoSelectable, isTrue);
      expect(anytls.isAutoSelectable, isTrue);
    });

    test('selectNext по кандидатам пропускает OlcRTC и StormDNS', () {
      final next = FailoverChannelSelector.selectNext(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: reality.candidateKey,
        availableCandidates: [reality, ...modules, anytls],
        availableProtocols: null,
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
      );
      expect(next?.protocol, ProtocolType.anytls);
      expect(next?.key, anytls.candidateKey);
    });

    test('selectNext по протоколам пропускает OlcRTC и StormDNS', () {
      final next = FailoverChannelSelector.selectNext(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: null,
        availableCandidates: null,
        availableProtocols: const [
          ProtocolType.vlessReality,
          ProtocolType.olcrtc,
          ProtocolType.stormdns,
          ProtocolType.anytls,
        ],
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
      );
      expect(next?.protocol, ProtocolType.anytls);
    });

    test('если доступны только модули, автоматического кандидата нет', () {
      final byCandidates = FailoverChannelSelector.selectNext(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: reality.candidateKey,
        availableCandidates: modules,
        availableProtocols: null,
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
      );
      final byProtocols = FailoverChannelSelector.selectNext(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: null,
        availableCandidates: null,
        availableProtocols: const [
          ProtocolType.vlessReality,
          ProtocolType.olcrtc,
          ProtocolType.stormdns,
        ],
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
      );
      expect(byCandidates, isNull);
      expect(byProtocols, isNull);
    });

    test('с ручного модуля failover уходит на обычный, но не на другой модуль',
        () {
      final toRegular = FailoverChannelSelector.selectNext(
        fromProtocol: ProtocolType.olcrtc,
        currentChannelKey: olcrtc.candidateKey,
        availableCandidates: [olcrtc, stormdns, anytls],
        availableProtocols: null,
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
      );
      final toAnotherModule = FailoverChannelSelector.selectNext(
        fromProtocol: ProtocolType.olcrtc,
        currentChannelKey: olcrtc.candidateKey,
        availableCandidates: [olcrtc, stormdns],
        availableProtocols: null,
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
      );
      expect(toRegular?.protocol, ProtocolType.anytls);
      expect(toAnotherModule, isNull);
    });

    test('switchFirstAlive не вызывает переключение на тяжёлый модуль',
        () async {
      final switched = <String>[];
      final switchedAny = await FailoverChannelSelector.switchFirstAlive(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: reality.candidateKey,
        availableCandidates: [reality, ...modules, anytls],
        availableProtocols: null,
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
        isAborted: () => false,
        onApplied: (_, __) {},
        onSwitchChannel: (key) async => switched.add(key),
      );
      final switchedModules = await FailoverChannelSelector.switchFirstAlive(
        fromProtocol: ProtocolType.vlessReality,
        currentChannelKey: reality.candidateKey,
        availableCandidates: [reality, ...modules],
        availableProtocols: null,
        failedChannelKeys: <String>{},
        failedProtocols: <ProtocolType>{},
        strategy: FailoverStrategy.defaultStrategy,
        canWrapAfterRelaySwitch: false,
        forceTcp: false,
        isAborted: () => false,
        onApplied: (_, __) {},
        onSwitchChannel: (key) async => switched.add(key),
      );
      expect(switchedAny, isTrue);
      expect(switched, [anytls.candidateKey]);
      expect(switchedModules, isFalse);
    });

    test('смена сети не переключает автоматически на модуль', () {
      final target = FailoverChannelSelector.resolveNetworkTarget(
        currentProtocol: ProtocolType.vlessReality,
        currentChannelKey: reality.candidateKey,
        availableCandidates: [reality, ...modules, anytls],
        availableProtocols: const [
          ProtocolType.vlessReality,
          ProtocolType.olcrtc,
          ProtocolType.stormdns,
          ProtocolType.anytls,
        ],
        preferredProtocol: ProtocolType.olcrtc,
        preferredChannelKey: olcrtc.candidateKey,
      );
      expect(target, isNull);
    });

    test('смена сети сохраняет вручную выбранный модуль', () {
      final target = FailoverChannelSelector.resolveNetworkTarget(
        currentProtocol: ProtocolType.olcrtc,
        currentChannelKey: olcrtc.candidateKey,
        availableCandidates: [olcrtc, anytls],
        availableProtocols: const [
          ProtocolType.olcrtc,
          ProtocolType.anytls,
        ],
        preferredProtocol: ProtocolType.anytls,
      );
      expect(target, isNull);
    });

    test('FailoverStrategy пропускает модули в порядке и TCP-fallback', () {
      const strategy = FailoverStrategy(
        protocolOrder: [
          ProtocolType.hysteria2,
          ProtocolType.olcrtc,
          ProtocolType.stormdns,
          ProtocolType.vlessReality,
        ],
      );
      expect(
        strategy.getNextProtocol(ProtocolType.hysteria2),
        ProtocolType.vlessReality,
      );
      expect(
        strategy.getNextProtocol(ProtocolType.olcrtc),
        ProtocolType.vlessReality,
      );
      expect(strategy.firstTcpProtocol, ProtocolType.vlessReality);
    });

    test('ProtocolType.nextProtocol и tcpFallbacks не предлагают модули', () {
      expect(ProtocolType.masque.nextProtocol, isNull);
      expect(
        ProtocolType.tcpFallbacks,
        isNot(
          anyOf(
            contains(ProtocolType.olcrtc),
            contains(ProtocolType.stormdns),
          ),
        ),
      );
      expect(ProtocolType.tcpFallbacks, isNot(contains(ProtocolType.mieru)));
      expect(
        ProtocolType.tcpFallbacks,
        contains(ProtocolType.vlessReality),
      );
    });
  });
}
