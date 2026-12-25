import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/server_name.dart';
import '../../servers/models/network_kind.dart';
import '../../servers/models/network_snapshot.dart';
import '../../split_tunnel/models/routing_mode.dart';
import '../../subscription/widgets/server_location.dart' show CountryFlag;
import '../models/exit_network_identity.dart';
import '../models/server_node.dart';

part 'protection_route_timeline_steps.dart';

/// Данные живого маршрута трафика для [ProtectionRouteTimeline].
@immutable
class ProtectionRouteTimelineModel {
  /// Создаёт снимок маршрута.
  const ProtectionRouteTimelineModel({
    required this.active,
    required this.hasDirectTraffic,
    required this.exitCheckBlocked,
    required this.network,
    required this.protocolName,
    required this.killSwitchOn,
    required this.routingMode,
    required this.server,
    required this.latencyMs,
    required this.exit,
    required this.exitChecking,
    required this.exitFailed,
    required this.exitCheckedAt,
    required this.onCheckExit,
  });

  /// Туннель работает.
  final bool active;

  /// Часть трафика может идти напрямую (режим или пользовательские исключения).
  final bool hasDirectTraffic;

  /// HTTP-зонд выхода нельзя запускать: контрольные адреса могут идти напрямую.
  final bool exitCheckBlocked;

  /// Текущая физическая сеть устройства.
  final NetworkSnapshot? network;

  /// Название активного протокола/канала.
  final String? protocolName;

  /// Включён ли Kill Switch.
  final bool killSwitchOn;

  /// Текущий режим маршрутизации.
  final RoutingMode? routingMode;

  /// Активный сервер.
  final ServerNode? server;

  /// Известная задержка сервера (мс).
  final int? latencyMs;

  /// Проверенный выходной адрес.
  final ExitNetworkIdentity? exit;

  /// Идёт проверка выходного адреса.
  final bool exitChecking;

  /// Последняя проверка выхода завершилась ошибкой.
  final bool exitFailed;

  /// Время последней проверки выхода.
  final DateTime? exitCheckedAt;

  /// Запуск повторной проверки выхода.
  final VoidCallback? onCheckExit;
}

/// Вертикальная лента «устройство → туннель → сервер → сайты».
class ProtectionRouteTimeline extends StatelessWidget {
  /// Создаёт ленту по снимку [model].
  const ProtectionRouteTimeline({super.key, required this.model});

  /// Данные маршрута.
  final ProtectionRouteTimelineModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final active = model.active;
    final current = model.server;

    return Column(
      children: [
        _TimelineStep(
          icon: Icons.devices_rounded,
          tone: _RouteTone.neutral,
          title: l10n.routeStepDevice,
          value: _networkLabel(l10n, model.network),
          caption: l10n.routeStepDeviceCaption,
        ),
        _TimelineStep(
          icon: active ? Icons.lock_rounded : Icons.lock_open_rounded,
          tone: active ? _RouteTone.active : _RouteTone.neutral,
          title: l10n.routeStepTunnel,
          value: active
              ? l10n.routeTunnelActiveValue
              : l10n.routeTunnelInactiveValue,
          caption: active
              ? l10n.routeTunnelCaption
              : l10n.routeTunnelInactiveCaption,
          chips: active ? _tunnelChips(l10n) : const <_ChipData>[],
        ),
        _TimelineStep(
          icon: Icons.public_rounded,
          flagCountry: active
              ? (model.exit?.countryCode ?? current?.countryCode)
              : current?.countryCode,
          tone: active ? _RouteTone.active : _RouteTone.neutral,
          title: l10n.routeStepServer,
          value: current == null ? l10n.routeServerNone : _serverName(current),
          caption: active
              ? (model.hasDirectTraffic
                  ? l10n.routeServerCaptionSplit
                  : l10n.routeServerCaption)
              : l10n.routeServerOffCaption,
          details: active && current != null ? _serverDetails(l10n) : const [],
          footer: _buildServerFooter(l10n, active, current),
        ),
        _TimelineStep(
          icon: Icons.language_rounded,
          tone: active ? _RouteTone.active : _RouteTone.warning,
          title: l10n.routeStepInternet,
          value: active
              ? (model.hasDirectTraffic
                  ? l10n.routeInternetProtectedValueSplit
                  : l10n.routeInternetProtectedValue)
              : l10n.routeInternetExposedValue,
          caption: active
              ? (model.hasDirectTraffic
                  ? l10n.routeInternetProtectedCaptionSplit
                  : l10n.routeInternetProtectedCaption)
              : l10n.routeInternetExposedCaption,
          isLast: true,
        ),
      ],
    );
  }

  List<_ChipData> _tunnelChips(AppLocalizations l10n) {
    final protocol = model.protocolName?.trim();
    final mode = model.routingMode;
    return [
      if (protocol != null && protocol.isNotEmpty)
        _ChipData(
          icon: Icons.alt_route_rounded,
          label: protocol,
          highlighted: true,
        ),
      _ChipData(
        icon: Icons.dns_outlined,
        label: l10n.routeChipDns,
        highlighted: true,
      ),
      _ChipData(
        icon: Icons.shield_outlined,
        label: model.killSwitchOn
            ? l10n.routeChipKillSwitchOn
            : l10n.routeChipKillSwitchOff,
        highlighted: model.killSwitchOn,
      ),
      if (mode != null)
        _ChipData(
          icon: Icons.call_split_rounded,
          label: l10n.routeChipRouting(_routingModeLabel(l10n, mode)),
          highlighted: false,
        ),
    ];
  }

  Widget? _buildServerFooter(
    AppLocalizations l10n,
    bool active,
    ServerNode? current,
  ) {
    if (!active || current == null) return null;
    if (model.exitCheckBlocked) {
      return _RoutingNotice(message: l10n.routeExitCheckRequiresGlobal);
    }
    final check = model.onCheckExit;
    if (check == null) return null;
    return _ExitFooter(
      checking: model.exitChecking,
      failed: model.exitFailed,
      checkedAt: model.exitCheckedAt,
      onCheck: check,
    );
  }

  List<_DetailData> _serverDetails(AppLocalizations l10n) {
    final exit = model.exit;
    final server = model.server;
    final exitValue = exit != null
        ? exit.ip
        : model.exitChecking
            ? l10n.routeCheckingExit
            : model.exitFailed
                ? l10n.routeExitUnavailable
                : l10n.telemetryNoValue;
    final countryCode = exit?.countryCode ?? server?.countryCode;
    final latency = model.latencyMs;
    return [
      if (!model.exitCheckBlocked)
        _DetailData(
          label: l10n.routeExitIpLabel,
          value: exitValue,
          mono: exit != null,
          warning: model.exitFailed,
        ),
      _DetailData(
        label: l10n.routeExitCountryLabel,
        value: _countryName(l10n, countryCode),
      ),
      _DetailData(
        label: l10n.routePingLabel,
        value: latency == null
            ? l10n.telemetryNoValue
            : l10n.telemetryLatencyValue(latency),
      ),
    ];
  }
}

String _networkLabel(AppLocalizations l10n, NetworkSnapshot? snapshot) {
  if (snapshot == null) return l10n.routeNetworkUnknown;
  switch (snapshot.kind) {
    case NetworkKind.wifi:
      final ssid = snapshot.ssid?.trim();
      if (ssid != null && ssid.isNotEmpty) {
        return l10n.networkKindWifiNamed(ssid);
      }
      return l10n.networkKindWifi;
    case NetworkKind.cellular:
      final carrier = snapshot.carrier?.trim();
      if (carrier != null && carrier.isNotEmpty) {
        return '${l10n.networkKindCellular} ($carrier)';
      }
      return l10n.networkKindCellular;
    case NetworkKind.ethernet:
      return l10n.networkKindEthernet;
    case NetworkKind.other:
      return l10n.networkKindOther;
    case NetworkKind.none:
      return l10n.networkKindNone;
  }
}

String _serverName(ServerNode node) {
  final cleared = stripLeadingFlags(node.name);
  if (cleared.isNotEmpty) return cleared;
  if (node.countryCode.isNotEmpty) return node.countryCode;
  return node.id;
}

String _routingModeLabel(AppLocalizations l10n, RoutingMode mode) =>
    switch (mode) {
      RoutingMode.global => l10n.routingModeGlobalShort,
      RoutingMode.smart => l10n.routingModeSmartShort,
      RoutingMode.selective => l10n.routingModeSelectiveShort,
    };

String _countryName(AppLocalizations l10n, String? code) {
  final normalized = code?.trim().toUpperCase();
  if (normalized == null || normalized.isEmpty) return l10n.telemetryNoValue;
  return switch (normalized) {
    'DE' => l10n.serverCountryGermany,
    'LV' => l10n.serverCountryLatvia,
    'NL' => l10n.serverCountryNetherlands,
    'JP' => l10n.serverCountryJapan,
    'US' => l10n.serverCountryUS,
    'RU' => l10n.serverCountryRussia,
    'FR' => l10n.serverCountryFrance,
    'FI' => l10n.serverCountryFinland,
    'GB' => l10n.serverCountryUK,
    'KZ' => l10n.serverCountryKazakhstan,
    'SG' => l10n.serverCountrySingapore,
    _ => normalized,
  };
}
