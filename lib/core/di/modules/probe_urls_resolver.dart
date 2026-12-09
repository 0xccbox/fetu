import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';

/// Возвращает актуальный список независимых URL проверки прохождения трафика.
///
/// Если активная подписка передала свои `health_check_urls`, ставит их первыми,
/// а встроенные независимые адреса добавляет резервом без дублей. Исключает
/// домены из текущего `captiveBypassDomains`, чтобы они не светили сквозь
/// прямой маршрут при активном Captive Portal.
List<Uri> resolveActiveHealthCheckUrls() {
  final bypassedHosts = {
    for (final host in ProviderRouting.captiveBypassDomainsProvider?.call() ??
        const <String>[])
      host.toLowerCase(),
  };
  final subUrls = sl.isRegistered<VpnConnectionService>()
      ? ProviderRouting.resolve(sl<VpnConnectionService>().routingNode)
          ?.subscription
          ?.healthCheckUrls
      : null;
  final defaults = [
    for (final raw in DiagnosticsConstants.connectivityProbeUrls)
      Uri.parse(raw),
  ];
  final seen = <String>{};
  final filtered = <Uri>[
    for (final candidate in [...?subUrls, ...defaults])
      if (seen.add(candidate.toString()) &&
          !bypassedHosts.contains(candidate.host.toLowerCase()))
        candidate,
  ];
  if (filtered.isNotEmpty) return List.unmodifiable(filtered);
  return List.unmodifiable([Uri.parse('https://1.1.1.1/cdn-cgi/trace')]);
}

/// Адреса тяжёлой пробы активной подписки (`features.heavy_check_urls`).
///
/// Встроенных адресов здесь нет намеренно: лёгкие точки (204, `cdn-cgi/trace`)
/// отдают сотни байт и тяжёлую пробу не проходят. Пустой список — провайдер
/// не дал адрес, тяжёлая проба не выполняется.
List<Uri> resolveActiveHeavyCheckUrls() {
  if (!sl.isRegistered<VpnConnectionService>()) return const <Uri>[];
  final bypassedHosts = {
    for (final host in ProviderRouting.captiveBypassDomainsProvider?.call() ??
        const <String>[])
      host.toLowerCase(),
  };
  final subUrls =
      ProviderRouting.resolve(sl<VpnConnectionService>().routingNode)
          ?.subscription
          ?.heavyCheckUrls;
  if (subUrls == null || subUrls.isEmpty) return const <Uri>[];
  return List.unmodifiable([
    for (final candidate in subUrls)
      if (!bypassedHosts.contains(candidate.host.toLowerCase())) candidate,
  ]);
}
