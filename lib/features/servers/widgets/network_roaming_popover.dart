import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../controllers/network_roaming_controller.dart';
import '../models/network_kind.dart';
import '../models/network_snapshot.dart';

/// Открывает мини-окно «Сети и роуминг» рядом с [anchor].
///
/// Здесь только то, что решает пользователь: домашняя сеть напрямую и
/// доверенная текущая сеть. Смену сети, канал и MTU Fetu подбирает сам.
Future<void> showNetworkRoamingPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.networkRoamingTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(3, extraHintLines: 6),
    builder: (_) => const _RoamingOptions(),
  );
}

/// Тумблеры домашней сети и доверенной сети; состояние обновляется на месте.
class _RoamingOptions extends StatelessWidget {
  const _RoamingOptions();

  static String _networkLabel(
    AppLocalizations l10n,
    NetworkSnapshot snapshot,
  ) =>
      switch (snapshot.kind) {
        NetworkKind.wifi => (snapshot.ssid?.trim().isNotEmpty ?? false)
            ? snapshot.ssid!.trim()
            : l10n.networkKindWifi,
        NetworkKind.cellular => (snapshot.carrier?.trim().isNotEmpty ?? false)
            ? '${l10n.networkKindCellular} (${snapshot.carrier!.trim()})'
            : l10n.networkKindCellular,
        NetworkKind.ethernet => l10n.networkKindEthernet,
        NetworkKind.other => l10n.networkKindOther,
        NetworkKind.none => l10n.networkKindNone,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<NetworkRoamingController>();
    SettingsController? settings;
    try {
      settings = context.watch<SettingsController>();
    } catch (_) {}
    SplitTunnelController? split;
    try {
      split = context.watch<SplitTunnelController>();
    } catch (_) {}
    final strict = settings?.strictIsolationEnabled ?? false;
    final strictBlockLan =
        strict && (settings?.strictIsolationSettings.blockLan ?? true);

    final snapshot = controller.currentSnapshot;
    final hasNetwork =
        snapshot.kind != NetworkKind.none && snapshot.fingerprint.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (split != null)
          PopoverTile.toggle(
            icon: Icons.router_outlined,
            title: l10n.routingBypassLanTitle,
            hint: strict
                ? l10n.routingBypassLanStrictHint
                : l10n.routingBypassLanDesc,
            value: strict ? !strictBlockLan : split.bypassLocalNetwork,
            autofocus: true,
            cascadeIndex: 0,
            onChanged: strict
                ? null
                : (v) => unawaited(split!.setBypassLocalNetwork(v)),
          ),
        PopoverTile.toggle(
          icon: Icons.verified_user_outlined,
          title: l10n.networkRoamingTrustedTitle,
          hint: hasNetwork
              ? l10n.networkRoamingTrustedHint(_networkLabel(l10n, snapshot))
              : l10n.networkRoamingNoNetwork,
          value: hasNetwork && controller.isCurrentNetworkTrusted,
          cascadeIndex: split != null ? 1 : 0,
          onChanged: hasNetwork
              ? (v) => controller.setTrusted(snapshot.fingerprint, v)
              : null,
        ),
        if (settings != null)
          PopoverTile.toggle(
            icon: Icons.swap_horiz_rounded,
            title: l10n.networkRoamingCellularStealthTitle,
            hint: l10n.networkRoamingCellularStealthDesc,
            value: settings.cellularStealthOnly,
            cascadeIndex: (split != null ? 1 : 0) + 1,
            onChanged: (v) => unawaited(settings!.setCellularStealthOnly(v)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
          child: Text(
            l10n.networkRoamingAutoNote,
            style: AppTypography.caption.copyWith(
              color: context.palette.textSecondary,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}
