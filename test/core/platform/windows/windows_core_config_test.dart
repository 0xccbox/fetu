import 'dart:convert';

import 'package:fetu/core/constants/windows_core_constants.dart';
import 'package:fetu/core/platform/windows/windows_core_config.dart';
import 'package:fetu/core/platform/windows/windows_core_locator.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const node = ServerNode(
    id: 'n1',
    name: 'test',
    countryCode: 'EU',
    address: 'example.org',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'p'},
  );

  group('WindowsCoreConfig.adapt', () {
    late Map<String, dynamic> adapted;

    setUp(() {
      final base = SingBoxConfigGenerator.generate(node);
      adapted = jsonDecode(
        WindowsCoreConfig.adapt(base, clashPort: 19090, secret: 's3cret'),
      ) as Map<String, dynamic>;
    });

    test('настраивает Clash API на loopback с секретом', () {
      final clash = (adapted['experimental'] as Map)['clash_api'] as Map;
      expect(clash['external_controller'], '127.0.0.1:19090');
      expect(clash['secret'], 's3cret');
    });

    test('задаёт имя, MTU и подсеть Wintun', () {
      final tun = (adapted['inbounds'] as List).single as Map;
      expect(tun['interface_name'], WindowsCoreConstants.tunInterfaceName);
      expect(tun['mtu'], WindowsCoreConstants.tunMtu);
      expect(tun['address'], contains(WindowsCoreConstants.tunAddressV4));
      expect(tun['auto_route'], isTrue);
      expect(tun['strict_route'], WindowsCoreConstants.tunStrictRoute);
      expect(tun['route_address'], contains('0.0.0.0/1'));
      expect(tun['route_address'], contains('128.0.0.0/1'));
      expect(tun['route_address'], contains('::/1'));
    });

    test('не меняет DNS, маршрутизацию и исходящие (инварианты ядра)', () {
      final base = jsonDecode(SingBoxConfigGenerator.generate(node)) as Map;
      expect(adapted['dns'], base['dns']);
      expect(adapted['route'], base['route']);
      expect(adapted['outbounds'], base['outbounds']);
      final servers = ((adapted['dns'] as Map)['servers'] as List)
          .cast<Map<String, dynamic>>();
      expect(
        servers.any(
          (s) => s['detour'] == 'direct' && s['tag'] != 'bootstrap-doh',
        ),
        isFalse,
      );
    });

    test('понижает уровень журнала до warn', () {
      expect((adapted['log'] as Map)['level'], 'warn');
    });

    test('отклоняет не-объект', () {
      expect(
        () => WindowsCoreConfig.adapt('[]', clashPort: 1, secret: 's'),
        throwsFormatException,
      );
    });

    test('сохраняет динамический MTU, если передан в конфиге', () {
      final baseWithMtu = SingBoxConfigGenerator.generate(node, tunMtu: 1360);
      final result = jsonDecode(
        WindowsCoreConfig.adapt(baseWithMtu),
      ) as Map<String, dynamic>;
      final tun = (result['inbounds'] as List).single as Map;
      expect(tun['mtu'], 1360);
    });

    test(
        'убирает interface_name на macOS при пустом tunInterfaceName и задаёт strict_route',
        () {
      final base = SingBoxConfigGenerator.generate(node);
      final result = jsonDecode(
        WindowsCoreConfig.adapt(
          base,
          tunInterfaceName: '',
          strictRoute: true,
        ),
      ) as Map<String, dynamic>;
      final tun = (result['inbounds'] as List).single as Map;
      expect(tun.containsKey('interface_name'), isFalse);
      expect(tun['strict_route'], isTrue);
    });
  });

  group('locateWindowsCore', () {
    test('предпочитает переменную окружения', () {
      final found = locateWindowsCore(
        overridePath: r'C:\dev\sing-box.exe',
        appDirectory: r'C:\app',
        exists: (_) => true,
      );
      expect(found, r'C:\dev\sing-box.exe');
    });

    test('ищет в core/ рядом с приложением, затем в каталоге приложения', () {
      expect(
        locateWindowsCore(
          overridePath: '',
          appDirectory: r'C:\app',
          exists: (p) => p == r'C:\app\core\sing-box.exe',
        ),
        r'C:\app\core\sing-box.exe',
      );
      expect(
        locateWindowsCore(
          overridePath: '',
          appDirectory: r'C:\app',
          exists: (p) => p == r'C:\app\sing-box.exe',
        ),
        r'C:\app\sing-box.exe',
      );
    });

    test('возвращает null, если ядра нет', () {
      expect(
        locateWindowsCore(
          overridePath: '',
          appDirectory: r'C:\app',
          exists: (_) => false,
        ),
        isNull,
      );
    });
  });
}
