/// Адаптация sing-box конфигурации для Windows-ядра.
library;

import 'dart:convert';

import '../../constants/windows_core_constants.dart';

/// Подготавливает общий конфиг [SingBoxConfigGenerator] к запуску `sing-box.exe`.
///
/// Генератор остаётся единым для всех платформ; Windows-специфика
/// (имя и подсеть Wintun, Clash API с эфемерным секретом, уровень журнала)
/// накладывается здесь, не затрагивая маршрутизацию и DNS (правило 8).
abstract final class WindowsCoreConfig {
  /// Возвращает JSON конфигурации для `sing-box.exe`.
  ///
  /// [clashPort] — свободный loopback-порт Clash API, [secret] — токен доступа.
  /// Если они не заданы, блок `experimental` не добавляется: его ставит
  /// системная служба сама.
  /// Throws: [FormatException] если [configJson] не JSON-объект.
  static String adapt(
    String configJson, {
    int? clashPort,
    String? secret,
    bool? strictRoute,
    String? tunInterfaceName,
  }) {
    final decoded = jsonDecode(configJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('sing-box config must be a JSON object');
    }
    final config = Map<String, dynamic>.of(decoded);

    config['log'] = {
      ...?_asMap(config['log']),
      'level': WindowsCoreConstants.coreLogLevel,
    };

    final inbounds = config['inbounds'];
    if (inbounds is List) {
      config['inbounds'] = [
        for (final inbound in inbounds)
          if (inbound is Map<String, dynamic> && inbound['type'] == 'tun')
            _adaptTun(
              inbound,
              strictRoute: strictRoute,
              tunInterfaceName: tunInterfaceName,
            )
          else
            inbound,
      ];
    }

    if (clashPort != null && secret != null) {
      config['experimental'] = {
        ...?_asMap(config['experimental']),
        'clash_api': {
          'external_controller': '${WindowsCoreConstants.clashHost}:$clashPort',
          'secret': secret,
        },
      };
    }
    return jsonEncode(config);
  }

  static Map<String, dynamic> _adaptTun(
    Map<String, dynamic> tun, {
    bool? strictRoute,
    String? tunInterfaceName,
  }) {
    final name = tunInterfaceName ?? WindowsCoreConstants.tunInterfaceName;
    return {
      ...tun,
      if (name.isNotEmpty) 'interface_name': name,
      if (name.isEmpty) ...const <String, dynamic>{},
      'mtu': tun['mtu'] ?? WindowsCoreConstants.tunMtu,
      'strict_route': strictRoute ?? WindowsCoreConstants.tunStrictRoute,
      'route_address': WindowsCoreConstants.tunRouteAddresses,
      'address': const [
        WindowsCoreConstants.tunAddressV4,
        WindowsCoreConstants.tunAddressV6,
      ],
    }..removeWhere((key, _) => key == 'interface_name' && name.isEmpty);
  }

  static Map<String, dynamic>? _asMap(Object? value) =>
      value is Map<String, dynamic> ? value : null;
}
