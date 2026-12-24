/// Шифрованный bootstrap-резолвер для доменов прокси-узлов.
///
/// До поднятия туннеля домен узла нельзя резолвить через `remote-dns`
/// (он идёт через proxy) и небезопасно резолвить через DNS оператора: в
/// Иране и Китае он отравляется, в РФ подменяется. Отдельный DoH/DoT-сервер
/// с IP-адресом и `detour: direct` резолвит имена узлов до установки
/// туннеля и не зависит от локального DNS.
library;

import 'dart:io' show InternetAddress;

import '../../settings/models/dns_settings.dart';
import '../../split_tunnel/models/routing_snapshot.dart';

/// Выбирает и собирает прямой шифрованный bootstrap-DNS для текущего снимка.
class SingBoxBootstrapResolver {
  const SingBoxBootstrapResolver._();

  /// Тег сервера в `dns.servers[]`.
  static const String tag = 'bootstrap-doh';

  static const Set<String> _encryptedSchemes = {'https', 'tls', 'quic', 'h3'};

  /// Подходящий зашифрованный резолвер с известным IP подключения.
  static DnsEndpoint? endpointFor(RoutingSnapshot? routing) {
    for (final candidate in <DnsEndpoint?>[
      routing?.primaryDns,
      routing?.fallbackDns,
      DnsEndpoint.defaultPrimary,
      DnsEndpoint.defaultFallback,
    ]) {
      if (candidate != null && _isUsable(candidate)) return candidate;
    }
    return null;
  }

  static bool _isUsable(DnsEndpoint endpoint) {
    if (!_encryptedSchemes.contains(endpoint.scheme)) return false;
    if (endpoint.bootstrapIp != null) return true;
    final host = Uri.tryParse(endpoint.rawAddress)?.host ?? '';
    return host.isNotEmpty && InternetAddress.tryParse(host) != null;
  }

  /// Сервер `dns.servers[]` с прямым выходом (без proxy-туннеля).
  static Map<String, dynamic>? buildServer(RoutingSnapshot? routing) {
    final endpoint = endpointFor(routing);
    if (endpoint == null) return null;
    return endpoint.toSingBoxServer(tag: tag, detour: 'direct');
  }

  /// Тег для `route.default_domain_resolver`.
  static String resolverTag(RoutingSnapshot? routing) =>
      endpointFor(routing) == null ? 'bootstrap-dns' : tag;
}
