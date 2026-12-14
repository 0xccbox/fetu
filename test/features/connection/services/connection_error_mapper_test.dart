import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/models/config_generation_exception.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/services/connection_error_mapper.dart';
import 'package:fetu/features/connection/services/tunnel_live_switcher.dart';
import 'package:flutter_test/flutter_test.dart';

const _refusedRules = ConfigGenerationException(
  'Per-app routing is unavailable on this platform.',
  failure: ConfigGenerationFailure.unsupportedRouting,
);

void main() {
  group('ConnectionErrorMapper', () {
    test('правила, которые ядро не умеет, названы отдельной ошибкой', () {
      expect(
        ConnectionErrorMapper.codeFor(_refusedRules),
        ConnectionError.rulesUnsupported,
      );
    });

    test('прочие отказы генератора остаются общим сбоем подключения', () {
      const other = ConfigGenerationException(
        'Hysteria2 config missing required field: password',
        failure: ConfigGenerationFailure.other,
      );
      const protocol = ConfigGenerationException(
        'Mieru is not supported',
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );

      expect(
        ConnectionErrorMapper.codeFor(other),
        ConnectionError.connectFailed,
      );
      expect(
        ConnectionErrorMapper.codeFor(protocol),
        ConnectionError.connectFailed,
      );
    });

    test('DNS — отдельная ошибка, в том числе внутри смены узла', () {
      const dns = DnsConfigGenerationException('udp://dns.example.com');

      expect(
        ConnectionErrorMapper.codeFor(dns),
        ConnectionError.dnsUnsupported,
      );
      expect(
        ConnectionErrorMapper.codeFor(
          const LiveSwitchFailure(dns, rolledBack: true),
        ),
        ConnectionError.dnsUnsupported,
      );
      expect(
        ConnectionErrorMapper.codeFor(
          const LiveSwitchFailure(_refusedRules, rolledBack: true),
        ),
        ConnectionError.switchFailed,
        reason: 'смена узла не должна выглядеть ошибкой подключения',
      );
    });

    test('коды нативного слоя узнаваются, незнакомое — общий сбой', () {
      const elevated =
          VpnChannelException('admin needed', code: 'VPN_ELEVATION_REQUIRED');
      const unknown = VpnChannelException('something odd', code: 'XYZ');

      expect(
        ConnectionErrorMapper.codeFor(elevated),
        ConnectionError.elevationRequired,
      );
      expect(
        ConnectionErrorMapper.codeFor(unknown),
        ConnectionError.connectFailed,
      );
      expect(
        ConnectionErrorMapper.codeFor(StateError('odd')),
        ConnectionError.connectFailed,
      );
    });
  });
}
