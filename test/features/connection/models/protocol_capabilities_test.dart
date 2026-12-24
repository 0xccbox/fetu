import 'package:fetu/core/constants/protocol_constants.dart';
import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

void main() {
  test('флаги ProtocolType синхронизированы со списком поддерживаемых', () {
    final registered =
        ProtocolType.values.where((protocol) => protocol.coreSupported).toSet();
    expect(ProtocolConstants.supportedProtocols.toSet(), registered);
    expect(
      ProtocolConstants.supportedProtocols.length,
      ProtocolConstants.supportedProtocols.toSet().length,
    );
    expect(ProtocolType.mieru.coreSupported, isFalse);
    expect(ProtocolType.mieru.unsupportedReason, isNotNull);
    expect(ProtocolType.wireguard.isEndpoint, isTrue);
    expect(ProtocolType.amneziaWg.isEndpoint, isTrue);
    for (final protocol in ProtocolType.values) {
      if (protocol.isEndpoint) {
        expect(ProtocolConstants.supportedProtocols, contains(protocol));
      }
    }
  });

  test('неподдерживаемый протокол отклоняется генератором с причиной', () {
    const node = ServerNode(
      id: 'mieru-unsupported',
      name: 'Mieru',
      countryCode: 'FI',
      address: '1.2.3.4',
      protocol: ProtocolType.mieru,
      config: {'port': 8964},
    );
    expect(
      () => SingBoxConfigGenerator.generate(node),
      throwsA(
        isA<ConfigGenerationException>().having(
          (error) => error.toString(),
          'message',
          contains(ProtocolType.mieru.unsupportedReason!),
        ),
      ),
    );
    expect(SingBoxConfigGenerator.canGenerate(node), isFalse);
  });

  group('Предупреждение об ослабленном TLS', () {
    test('hasInsecureTlsFlag понимает bool/число/строку и игнорирует naive',
        () {
      expect(ServerNode.hasInsecureTlsFlag({'tls_insecure': true}), isTrue);
      expect(ServerNode.hasInsecureTlsFlag({'insecure': true}), isTrue);
      expect(ServerNode.hasInsecureTlsFlag({'tls_insecure': 1}), isTrue);
      expect(ServerNode.hasInsecureTlsFlag({'tls_insecure': 'true'}), isTrue);
      expect(ServerNode.hasInsecureTlsFlag({'insecure': '1'}), isTrue);
      expect(ServerNode.hasInsecureTlsFlag({'tls_insecure': false}), isFalse);
      expect(ServerNode.hasInsecureTlsFlag({'tls_insecure': 'false'}), isFalse);
      expect(ServerNode.hasInsecureTlsFlag(const {}), isFalse);
      expect(
        ServerNode.hasInsecureTlsFlag(
          {'tls_insecure': true},
          ProtocolType.naive,
        ),
        isFalse,
        reason: 'NaiveProxy управляет TLS через Cronet',
      );
    });

    test('ServerNode.usesInsecureTls и SubscriptionNode.usesInsecureTls', () {
      const secure = ServerNode(
        id: 'secure',
        name: 'Secure',
        countryCode: 'DE',
        address: 'example.com',
        protocol: ProtocolType.vless,
        config: {'port': 443, 'uuid': 'u', 'tls_insecure': false},
      );
      const insecure = ServerNode(
        id: 'insecure',
        name: 'Insecure',
        countryCode: 'DE',
        address: 'example.com',
        protocol: ProtocolType.vless,
        config: {'port': 443, 'uuid': 'u', 'tls_insecure': true},
      );
      expect(secure.usesInsecureTls, isFalse);
      expect(insecure.usesInsecureTls, isTrue);

      final node = validNode();
      final protocols = node['protocols'] as List<Map<String, dynamic>>;
      protocols.first['tls_insecure'] = true;
      final subscriptionNode = SubscriptionNode.fromJson(node);
      expect(subscriptionNode.usesInsecureTls, isTrue);
      expect(
        SubscriptionNode.fromJson(validNode()).usesInsecureTls,
        isFalse,
      );
    });
  });
}
