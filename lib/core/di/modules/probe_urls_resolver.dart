import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/models/probe_point.dart';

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
      if (_isSecureProbe(candidate) &&
          seen.add(candidate.toString()) &&
          !bypassedHosts.contains(candidate.host.toLowerCase()))
        candidate,
  ];
  if (filtered.isNotEmpty) return List.unmodifiable(filtered);
  return List.unmodifiable([Uri.parse('https://1.1.1.1/cdn-cgi/trace')]);
}

/// Точки владельца подписки для слоя 3 проверки «жив ли интернет».
///
/// Сначала `features.health_check_urls` — провайдер задал их именно как точки
/// связи; затем домены, по которым пользователь получил подписку (основной и
/// резервные). Домен, а не IP: адрес панели может смениться, а подписка
/// обновляется по нему же. Порт берётся из самого адреса: `https` → 443,
/// `http` → 80, явный порт — как указан.
List<ProbePoint> resolveProviderProbePoints() {
  if (!sl.isRegistered<VpnConnectionService>()) return const <ProbePoint>[];
  final controller =
      ProviderRouting.resolve(sl<VpnConnectionService>().routingNode);
  if (controller == null) return const <ProbePoint>[];
  final seen = <String>{};
  final points = <ProbePoint>[];
  void add(String host, int port) {
    if (host.isEmpty || port <= 0) return;
    if (seen.add('$host:$port')) points.add((host: host, port: port));
  }

  for (final url in controller.subscription?.healthCheckUrls ?? const <Uri>[]) {
    if (_isSecureProbe(url)) add(url.host.toLowerCase(), url.port);
  }
  final update = controller.subscription?.update;
  for (final raw in [
    controller.subscriptionUrl,
    ...controller.fallbackUrls,
    update?.url,
    ...?update?.fallbackUrls,
  ]) {
    final uri = raw == null ? null : Uri.tryParse(raw);
    if (uri == null) continue;
    add(uri.host.trim().toLowerCase(), uri.port);
  }
  return List.unmodifiable(
    points.take(FailoverConstants.maxProviderProbePoints),
  );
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
      if (_isSecureProbe(candidate) &&
          !bypassedHosts.contains(candidate.host.toLowerCase()))
        candidate,
  ]);
}

bool _isSecureProbe(Uri uri) =>
    uri.isScheme('https') && uri.host.isNotEmpty && uri.userInfo.isEmpty;
