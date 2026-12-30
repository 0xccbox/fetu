/// Сборка секции `dns.servers[]` для основного и закреплённых выходов.
///
/// Вынесено из `SingBoxRoutingBuilder`, чтобы основной маршрутизатор не рос
/// выше лимита архитектуры. Здесь только описание DNS-серверов: каждый
/// удалённый резолвер идёт через свой outbound (`proxy` или `srv_...`).
library;

import 'dart:io' show InternetAddress;

import '../../settings/models/dns_settings.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../models/pinned_exit.dart';
import 'singbox_bootstrap_resolver.dart';

/// Строит `dns.servers[]` и связанные с ним теги.
abstract final class SingBoxDnsServersBuilder {
  /// Основной и резервный удалённые DNS, резолвер доменных DoH и bootstrap.
  static List<Map<String, dynamic>> build(
    RoutingSnapshot? routing, {
    List<PinnedExit> pinnedExits = const <PinnedExit>[],
    bool includePinned = true,
  }) {
    final primary = routing?.primaryDns ?? DnsEndpoint.defaultPrimary;
    final fallbackCandidate = routing?.fallbackDns ??
        (primary.rawAddress == DnsEndpoint.defaultFallback.rawAddress
            ? DnsEndpoint.defaultPrimary
            : DnsEndpoint.defaultFallback);
    final hasDistinctFallback = fallbackCandidate != primary;
    final primaryMap = primary.toSingBoxServer(tag: 'remote-dns');
    final fallbackMap = hasDistinctFallback
        ? fallbackCandidate.toSingBoxServer(tag: 'remote-dns-fallback')
        : null;
    final needsTunnelResolver =
        primaryMap['domain_resolver'] == DnsEndpoint.encryptedResolverTag ||
            fallbackMap?['domain_resolver'] == DnsEndpoint.encryptedResolverTag;
    final resolverBase = primary.displayHost.contains('cloudflare')
        ? const DnsEndpoint(
            rawAddress: 'https://dns.quad9.net/dns-query',
            bootstrapIp: '9.9.9.9',
          )
        : DnsEndpoint.defaultPrimary;
    return [
      primaryMap,
      if (fallbackMap != null) fallbackMap,
      if (needsTunnelResolver)
        resolverBase.toSingBoxServer(tag: DnsEndpoint.encryptedResolverTag),
      if (SingBoxBootstrapResolver.buildServer(routing)
          case final bootstrapDoh?)
        bootstrapDoh,
      if (includePinned)
        for (final exit in pinnedExits)
          if (exit.isSupported && _canAttachToPinnedExit(primary))
            primary.toSingBoxServer(tag: exit.dnsTag, detour: exit.tag),
      const {
        'type': 'local',
        'tag': 'bootstrap-dns',
      },
    ];
  }

  /// Можно ли строить копию [primary] для закреплённого выхода без риска
  /// разрешать имя DNS-сервера через основной `proxy`.
  ///
  /// Если адрес DoH — доменное имя без [DnsEndpoint.bootstrapIp], `sing-box`
  /// выставит `domain_resolver: tunnel-resolver`, а тот идёт через основной
  /// выход. Для закреплённого выхода такой DNS не добавляем: правило тогда
  /// закрывается NXDOMAIN, а не утекает на основной сервер.
  static bool _canAttachToPinnedExit(DnsEndpoint primary) {
    final host = Uri.tryParse(primary.rawAddress)?.host ?? '';
    if (InternetAddress.tryParse(host) != null) return true;
    final trimmed = primary.rawAddress.trim();
    if (InternetAddress.tryParse(trimmed) != null) return true;
    return primary.bootstrapIp != null;
  }
}
