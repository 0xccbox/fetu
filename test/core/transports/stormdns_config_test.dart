import 'package:fetu/core/transports/stormdns_config.dart';
import 'package:fetu/core/transports/transport_module_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _base([Map<String, dynamic> extra = const {}]) => {
      'domains': ['v.example.com'],
      'encryption_method': 5,
      'key': 'storm-secret-key',
      'resolvers': ['1.1.1.1'],
      ...extra,
    };

void main() {
  group('StormDnsConfig.normalize', () {
    test('приводит алиасы, домены, метод, query и startup', () {
      final result = StormDnsConfig.normalize({
        'domain': ' Example.COM., v.example.com, ',
        'method': '3',
        'encryption_key': 'key-1',
        'dns_servers': ['1.1.1.1', ' 8.8.8.8 '],
        'dns_query_type': ' ns ',
        'startup_mode': ' LOGS ',
        'balancing_strategy': '2',
        'unknown': 'ignored',
      });
      expect(result['domains'], ['example.com', 'v.example.com']);
      expect(result['encryption_method'], 3);
      expect(result['key'], 'key-1');
      expect(result['resolvers'], ['1.1.1.1', '8.8.8.8']);
      expect(result['query_type'], 'NS');
      expect(result['startup_mode'], 'logs');
      expect(result['resolver_balancing_strategy'], 2);
      expect(result.containsKey('unknown'), isFalse);
    });

    test('isAllowedField принимает алиасы и отвергает listen-поля', () {
      expect(StormDnsConfig.isAllowedField('domains'), isTrue);
      expect(StormDnsConfig.isAllowedField('domain'), isTrue);
      expect(StormDnsConfig.isAllowedField('dns_servers'), isTrue);
      expect(StormDnsConfig.isAllowedField('SOCKS5_AUTH'), isFalse);
      expect(StormDnsConfig.isAllowedField('listen_port'), isFalse);
      expect(StormDnsConfig.isAllowedField('LOG_DIR'), isFalse);
    });
  });

  group('StormDnsConfig.validate', () {
    void expectInvalid(
      Map<String, dynamic> config,
      String part, {
      List<String> fallback = const ['1.1.1.1'],
    }) {
      expect(
        () => StormDnsConfig.validate(config, fallbackDnsServers: fallback),
        throwsA(
          isA<TransportModuleException>()
              .having(
                (e) => e.code,
                'code',
                TransportModuleErrorCode.invalidConfig,
              )
              .having((e) => e.message, 'message', contains(part)),
        ),
      );
    }

    test('принимает валидный профиль и fallback DNS', () {
      expect(() => StormDnsConfig.validate(_base()), returnsNormally);
      expect(
        () => StormDnsConfig.validate(
          _base({'resolvers': null})..remove('resolvers'),
          fallbackDnsServers: const ['1.1.1.1'],
        ),
        returnsNormally,
      );
      expect(
        () => StormDnsConfig.validate(
          _base({
            'resolvers': ['1.1.1.1:5353', '[2001:db8::1]:53'],
          }),
        ),
        returnsNormally,
      );
    });

    test('отклоняет домены', () {
      expectInvalid(_base({'domains': []}), 'DOMAINS');
      expectInvalid(_base({'domains': 'bad domain'}), 'domain');
      expectInvalid(
        _base({
          'domains': ['localhost'],
        }),
        'domain',
      );
      expectInvalid(
        _base({
          'domains': ['-bad.example.com'],
        }),
        'domain',
      );
      expectInvalid(
        _base({'domains': List.generate(17, (i) => 'd$i.example.com')}),
        'too many domains',
      );
    });

    test('запрещает none/XOR и проверяет метод/ключ', () {
      for (final method in [0, 1, 6, -1]) {
        expectInvalid(_base({'encryption_method': method}), '2..5');
      }
      expectInvalid(_base({'key': ''}), 'key');
      expectInvalid(_base({'key': 'a' * 513}), 'key');
      expectInvalid(_base({'key': 'bad\x01key'}), 'key');
      expectInvalid(_base({'query_type': 'A'}), 'query_type');
      expectInvalid(_base({'startup_mode': 'ask'}), 'startup_mode');
      expectInvalid(_base({'resolver_balancing_strategy': 0}), 'strategy');
      expectInvalid(_base({'resolver_balancing_strategy': 5}), 'strategy');
    });

    test('отклоняет невалидные и пустые резолверы', () {
      expectInvalid(
        _base({'resolvers': []}),
        'no valid resolvers',
        fallback: const [],
      );
      expectInvalid(
        _base({
          'resolvers': ['https://1.1.1.1/dns'],
        }),
        'resolver',
      );
      expectInvalid(
        _base({
          'resolvers': ['1.1.1.1 8.8.8.8'],
        }),
        'resolver',
      );
      expectInvalid(
        _base({
          'resolvers': ['1.1.1.1:70000'],
        }),
        'resolver',
      );
      expectInvalid(
        _base({
          'resolvers': ['1.1.1.0/15'],
        }),
        'resolver',
      );
      expectInvalid(
        _base({
          'resolvers': ['2001:db8::/111'],
        }),
        'resolver',
      );
      expectInvalid(
        _base({
          'resolvers': ['not-an-ip'],
        }),
        'resolver',
      );
    });
  });

  group('StormDnsConfig.validateResolvers', () {
    test('нормализует IPv4/IPv6/порты/CIDR и убирает дубли', () {
      final result = StormDnsConfig.validateResolvers([
        '1.1.1.1',
        '1.1.1.1:53',
        '8.8.8.8:5353',
        '[2001:db8::1]:53',
        '2001:db8::2',
        '1.1.1.0/24',
        '10.0.0.0/16',
        '2001:db8:1::/112',
        '# comment',
        '  ',
      ]);
      expect(result, [
        '1.1.1.1',
        '8.8.8.8:5353',
        '2001:db8::1',
        '2001:db8::2',
        '1.1.1.0/24',
        '10.0.0.0/16',
        '2001:db8:1::/112',
      ]);
    });

    test('ограничивает CIDR 65536 адресами и число резолверов', () {
      expect(
        StormDnsConfig.validateResolvers(['10.0.0.0/16']),
        ['10.0.0.0/16'],
      );
      expect(
        () => StormDnsConfig.validateResolvers(['10.0.0.0/15']),
        throwsA(isA<TransportModuleException>()),
      );
      expect(
        () => StormDnsConfig.validateResolvers([
          for (var i = 0; i < 4097; i++) '10.${i >> 8}.${i & 0xff}.1',
        ]),
        throwsA(
          isA<TransportModuleException>().having(
            (e) => e.message,
            'message',
            contains('too many resolvers'),
          ),
        ),
      );
    });
  });

  group('StormDnsConfig TOML/резолверы', () {
    test('собирает TOML с loopback и безопасными флагами', () {
      final toml = StormDnsConfig.buildToml(
        config: _base({
          'domains': ['B.example.com', 'a.example.com'],
          'encryption_method': 4,
          'key': 'quote"back\\slash',
          'query_type': 'srv',
          'startup_mode': 'resolvers',
          'resolver_balancing_strategy': 2,
          'resolvers': ['1.1.1.1'],
        }),
        listenHost: '127.0.0.1',
        listenPort: 18080,
        dnsServers: const ['9.9.9.9'],
      );
      expect(toml, contains('DOMAINS = ["a.example.com", "b.example.com"]\n'));
      expect(toml, contains('DATA_ENCRYPTION_METHOD = 4\n'));
      expect(toml, contains('ENCRYPTION_KEY = "quote\\"back\\\\slash"\n'));
      expect(toml, contains('PROTOCOL_TYPE = "SOCKS5"\n'));
      expect(toml, contains('LISTEN_IP = "127.0.0.1"\n'));
      expect(toml, contains('LISTEN_PORT = 18080\n'));
      expect(toml, contains('SOCKS5_AUTH = false\n'));
      expect(toml, contains('STARTUP_MODE = "resolvers"\n'));
      expect(toml, contains('LOCAL_DNS_ENABLED = false\n'));
      expect(toml, contains('LOG_TO_FILE = false\n'));
      expect(toml, contains('DNS_QUERY_TYPE = "SRV"\n'));
      expect(toml, contains('RESOLVER_BALANCING_STRATEGY = 2\n'));
      expect(toml, isNot(contains('SOCKS5_USER')));
      expect(toml, isNot(contains('LOCAL_DNS_PORT')));
    });

    test('строит файл резолверов из конфига или fallback', () {
      final fromConfig = StormDnsConfig.buildResolversFile(
        config: _base({
          'resolvers': ['8.8.8.8:5353', '1.1.1.1'],
        }),
        dnsServers: const ['9.9.9.9'],
      );
      expect(fromConfig, '8.8.8.8:5353\n1.1.1.1\n');
      final fromFallback = StormDnsConfig.buildResolversFile(
        config: _base()..remove('resolvers'),
        dnsServers: const ['9.9.9.9', '1.0.0.1'],
      );
      expect(fromFallback, '9.9.9.9\n1.0.0.1\n');
      expect(
        () => StormDnsConfig.buildResolversFile(
          config: _base({'resolvers': []}),
          dnsServers: const [],
        ),
        throwsA(isA<TransportModuleException>()),
      );
    });
  });
}
