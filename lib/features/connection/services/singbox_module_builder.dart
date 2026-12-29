/// Построитель `socks`-outbound и bypass-правил для внешних модулей.
///
/// Ядро не знает про OlcRTC/StormDNS: для него это локальный SOCKS5. Правила
/// маршрута отправляют исходящий трафик самого модуля (DNS провайдера,
/// WebRTC/STUN) через `direct`, чтобы избежать петли «модуль → TUN → модуль».
library;

import 'dart:io';

import 'package:meta/meta.dart';

import '../../../core/transports/olcrtc_config.dart';
import '../../../core/transports/stormdns_config.dart';
import '../../../core/transports/transport_module_runtime.dart';
import '../models/config_generation_exception.dart';
import '../models/server_node.dart';

/// Собирает outbound и bypass-правила модульных транспортов.
abstract final class SingBoxModuleBuilder {
  const SingBoxModuleBuilder._();

  static const List<String> _defaultDns = ['1.1.1.1', '8.8.8.8', '9.9.9.9'];
  static const List<String> _androidPackageNames = ['com.fetu.app'];

  /// Подмена платформы в тестах правил обхода TUN.
  @visibleForTesting
  static bool? isAndroidOverrideForTesting;

  /// Проверяет параметры модульного узла до выбора кандидата.
  static void validateNode(ServerNode node) {
    if (!node.protocol.transportDescriptor.supported) {
      throw ConfigGenerationException(
        '${node.protocol.displayName} module is not supported',
        protocol: node.protocol,
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );
    }
    try {
      if (node.protocol == ProtocolType.olcrtc) {
        OlcRtcConfig.validate(node.config);
      } else {
        StormDnsConfig.validate(
          node.config,
          fallbackDnsServers: const ['1.1.1.1'],
        );
      }
    } on TransportModuleException catch (error) {
      throw ConfigGenerationException(
        error.message,
        protocol: node.protocol,
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );
    }
  }

  /// Outbound `socks` для узла [node] по подготовленному эндпоинту.
  static Map<String, dynamic> buildOutboundForNode(
    ServerNode node,
    String tag,
    Map<String, TransportModuleEndpoint> moduleEndpoints, {
    String? detour,
  }) {
    final descriptor = node.protocol.transportDescriptor;
    final moduleId = descriptor.moduleId ?? descriptor.id;
    final endpoint = moduleEndpoints[moduleId];
    if (endpoint == null) {
      throw ConfigGenerationException(
        '${node.protocol.displayName} module endpoint is not prepared',
        protocol: node.protocol,
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );
    }
    return buildOutbound(node, tag, endpoint, detour: detour);
  }

  /// Outbound `socks` на loopback-эндпоинт запущенного модуля.
  static Map<String, dynamic> buildOutbound(
    ServerNode node,
    String tag,
    TransportModuleEndpoint endpoint, {
    String? detour,
  }) {
    if (!endpoint.isValid) {
      throw ConfigGenerationException(
        'Module ${node.protocol.displayName} endpoint is not loopback',
        protocol: node.protocol,
        failure: ConfigGenerationFailure.unsupportedProtocol,
      );
    }
    return {
      'type': 'socks',
      'tag': tag,
      'server': endpoint.host,
      'server_port': endpoint.port,
      'version': '5',
      if (detour != null) 'detour': detour,
    };
  }

  /// Правила `route.rules`, пускающие upstream модулей мимо TUN.
  ///
  /// Обход получает только процесс запущенного sidecar: на desktop это
  /// `process_name`, на Android — одновременно `package_name` приложения и
  /// `process_name` извлечённого `lib<module>.so`. Без второго условия правило
  /// открывало бы прямую дорогу собственным запросам Fetu с тем же пакетом.
  static List<Map<String, dynamic>> buildRouteBypassRules({
    ServerNode? exitNode,
    ServerNode? relayNode,
    Map<String, List<String>> dnsServersByModule = const {},
  }) {
    final isAndroid = isAndroidOverrideForTesting ?? Platform.isAndroid;
    final dnsByModule = <String, List<String>>{};
    final domainsByModule = <String, Set<String>>{};
    for (final node in [exitNode, relayNode]) {
      if (node == null || !node.isModuleTransport) continue;
      final descriptor = node.protocol.transportDescriptor;
      final moduleId = descriptor.moduleId ?? descriptor.id;
      final dns = dnsServersByModule[moduleId] ?? _dnsFor(node);
      dnsByModule.putIfAbsent(moduleId, () => <String>[]).addAll(dns);
      if (node.protocol == ProtocolType.stormdns) continue;
      domainsByModule.putIfAbsent(moduleId, () => <String>{}).addAll(
            _providerDomains(node),
          );
    }

    final rules = <Map<String, dynamic>>[];
    for (final entry in dnsByModule.entries) {
      final moduleId = entry.key;
      final cidrs = _cidrs(entry.value);
      if (cidrs.isNotEmpty) {
        rules.add(_bypassRule(moduleId, isAndroid, 'ip_cidr', cidrs));
      }
      final domains = domainsByModule[moduleId]?.toList()?..sort();
      if (domains != null && domains.isNotEmpty) {
        rules.add(_bypassRule(moduleId, isAndroid, 'domain_suffix', domains));
      }
    }
    return rules;
  }

  static Map<String, dynamic> _bypassRule(
    String moduleId,
    bool isAndroid,
    String destinationField,
    List<String> destinations,
  ) =>
      {
        if (isAndroid) 'package_name': _androidPackageNames,
        'process_name': _processNames(moduleId, isAndroid: isAndroid),
        destinationField: destinations,
        'outbound': 'direct',
      };

  static List<String> _processNames(
    String moduleId, {
    required bool isAndroid,
  }) {
    if (isAndroid) return ['lib$moduleId.so'];
    if (moduleId == 'stormdns') {
      return const ['stormdns', 'stormdns.exe', 'StormDNS'];
    }
    if (moduleId == 'olcrtc') return const ['olcrtc', 'olcrtc.exe'];
    return [moduleId, '$moduleId.exe'];
  }

  static List<String> _dnsFor(ServerNode node) {
    final config = node.config;
    if (node.protocol == ProtocolType.stormdns) {
      final normalized = StormDnsConfig.normalize(config);
      final list = normalized['resolvers'];
      if (list is List && list.isNotEmpty) {
        return [for (final item in list) '$item'];
      }
      return _defaultDns;
    }
    final single = config['dns_server'];
    if (single is String && single.trim().isNotEmpty) return [single.trim()];
    final list = config['dns_servers'];
    if (list is List && list.isNotEmpty) {
      return [for (final item in list) '$item'];
    }
    return _defaultDns;
  }

  static List<String> _cidrs(List<String> raw) {
    final result = <String>[];
    final seen = <String>{};
    for (final entry in raw) {
      var value = entry.trim();
      if (value.isEmpty) continue;
      if (value.contains('/')) {
        final slash = value.indexOf('/');
        final addr = InternetAddress.tryParse(value.substring(0, slash));
        final prefix = int.tryParse(value.substring(slash + 1));
        if (addr != null && prefix != null) {
          final cidr = '${addr.address}/$prefix';
          if (seen.add(cidr)) result.add(cidr);
        }
        continue;
      }
      if (value.startsWith('[')) {
        final end = value.indexOf(']');
        if (end <= 1) continue;
        value = value.substring(1, end);
      } else if (':'.allMatches(value).length == 1) {
        value = value.substring(0, value.indexOf(':'));
      }
      final addr = InternetAddress.tryParse(value);
      if (addr == null) continue;
      final suffix = addr.type == InternetAddressType.IPv4 ? '/32' : '/128';
      final cidr = '${addr.address}$suffix';
      if (seen.add(cidr)) result.add(cidr);
    }
    return result;
  }

  static List<String> _providerDomains(ServerNode node) {
    final config = OlcRtcConfig.normalize(node.config);
    final provider = '${config['provider'] ?? ''}'.toLowerCase();
    final domains = <String>{
      ...?_providerDomainMap[provider],
    };
    final room = '${config['room_id'] ?? ''}';
    final uri = Uri.tryParse(room);
    final roomHost = uri?.host.toLowerCase() ?? '';
    if (roomHost.isNotEmpty) domains.add(roomHost);
    final engineUrl = config['engine_url'];
    if (engineUrl is String) {
      final host = Uri.tryParse(engineUrl)?.host.toLowerCase();
      if (host != null && host.isNotEmpty) domains.add(host);
    }
    return domains.toList()..sort();
  }

  static const Map<String, List<String>> _providerDomainMap = {
    'jitsi': ['jitsi.org', 'meet.jit.si'],
    'telemost': ['telemost.yandex.ru', 'telemost.yandex.net', 'yandex.net'],
    'wbstream': ['wbstream.ru', 'wb.ru', 'wbbasket.ru'],
    'salutejazz': ['salutejazz.ru', 'sberbank.ru', 'sber.ru', 'sberbank.com'],
    'vkcalls': [
      'vk.com',
      'vk.ru',
      'vk-calls.ru',
      'userapi.com',
      'vkuseraudio.net',
      'vkuservideo.net',
      'mycdn.me',
    ],
    'mtslink': ['mts-link.ru', 'mtslink.ru', 'mts.ru', 'stream.mts.ru'],
    'dion': ['dion.vc', 'dion.ru', 'vk.com'],
    'ktalk': ['ktalk.ru', 'kontur.ru', 'kontur.io', 'skbkontur.ru'],
    'bitrix24': ['bitrix24.ru', 'bitrix24.com', 'bitrix.info'],
    'vkteams': [
      'vk.com',
      'vk.ru',
      'vk.me',
      'userapi.com',
      'vkuseraudio.net',
      'vkuservideo.net',
      'mycdn.me',
      'mail.ru',
      'ok.ru',
    ],
    'max': ['max.ru', 'oneme.ru', 'vk.com', 'vk.ru'],
  };
}
