import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/models/stealth_profile.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';
import 'package:flutter_test/flutter_test.dart';

ServerNode _node(ProtocolType protocol) => ServerNode(
      id: 'n1',
      name: 'NL',
      countryCode: 'NL',
      address: 'nl.example.com',
      protocol: protocol,
      config: const <String, dynamic>{
        'port': 443,
        'uuid': 'u',
        'tls_sni': 'nl.example.com',
        'utls_fingerprint': 'chrome',
      },
      channelKey: '${protocol.name}:tcp',
    );

void main() {
  group('StealthProfile', () {
    test('уровень 1 включает фрагментацию TLS и записей', () {
      final applied = StealthProfile.apply(_node(ProtocolType.vless), 1);
      expect(applied.config['tls_fragment'], isTrue);
      expect(applied.config['tls_record_fragment'], isTrue);
      expect(applied.config['utls_fingerprint'], 'chrome');
    });

    test('уровень 2 меняет отпечаток и ничего не ломает при повторе', () {
      final once = StealthProfile.apply(_node(ProtocolType.vless), 2);
      expect(once.config['utls_fingerprint'], 'firefox');
      final twice = StealthProfile.apply(once, 2);
      expect(twice.config['utls_fingerprint'], 'firefox');
    });

    test('TrustTunnel и MASQUE получают TLS-фрагментацию и отпечаток', () {
      for (final protocol in [ProtocolType.trusttunnel, ProtocolType.masque]) {
        expect(StealthProfile.supports(protocol), isTrue);
        final applied = StealthProfile.apply(_node(protocol), 2);
        expect(applied.config['tls_fragment'], isTrue);
        expect(applied.config['tls_record_fragment'], isTrue);
        expect(applied.config['utls_fingerprint'], 'firefox');
      }
    });

    test('UDP и NaiveProxy не трогает', () {
      final hysteria = _node(ProtocolType.hysteria2);
      expect(StealthProfile.supports(hysteria.protocol), isFalse);
      final naive = _node(ProtocolType.naive);
      expect(StealthProfile.apply(naive, 2).config['tls_fragment'], isNull);
    });
  });

  group('NetworkHintRule — стратегии провайдера', () {
    test('страна, порт, фрагментация и отпечаток применяются к узлу', () {
      final rule = NetworkHintRule.fromJson(const <String, dynamic>{
        'country': 'IR',
        'port': 8443,
        'tls_fragment': true,
        'record_fragment': true,
        'utls_fingerprint': 'firefox',
      });
      final snapshot = NetworkSnapshot(
        kind: NetworkKind.cellular,
        fingerprint: 'cell:43211',
        carrier: 'MCI',
        region: 'IR',
        timestamp: DateTime(2026),
      );
      expect(rule.matches(snapshot), isTrue);
      expect(
        rule.matches(snapshot.copyWith(region: 'DE')),
        isFalse,
      );

      final applied = rule.applyToNode(_node(ProtocolType.vless));
      expect(applied.config['port'], 8443);
      expect(applied.config['tls_fragment'], isTrue);
      expect(applied.config['tls_record_fragment'], isTrue);
      expect(applied.config['utls_fingerprint'], 'firefox');
      expect(applied.channelKey, 'vless:tcp');
    });

    test('равные по значению правила сравниваются равными', () {
      const first = NetworkHintRule(
        recommendedPort: 8443,
        tlsFragment: true,
        recordFragment: true,
      );
      const second = NetworkHintRule(
        recommendedPort: 8443,
        tlsFragment: true,
        recordFragment: true,
      );
      expect(first, equals(second));
      expect(first.hashCode, second.hashCode);
      expect(
        first,
        isNot(equals(const NetworkHintRule(recommendedPort: 8443))),
      );
    });

    test('NaiveProxy получает только порт без fragment/utls', () {
      const rule = NetworkHintRule(
        recommendedPort: 9443,
        tlsFragment: true,
        utlsFingerprint: 'firefox',
      );
      final applied = rule.applyToNode(_node(ProtocolType.naive));
      expect(applied.config['port'], 9443);
      expect(applied.config['tls_fragment'], isNull);
      expect(applied.config['utls_fingerprint'], 'chrome');
    });
  });
}
