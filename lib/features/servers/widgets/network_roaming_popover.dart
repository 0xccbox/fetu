import 'dart:async';

import 'package:flutter/material.dart';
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
/// Переключатели меняются на месте, окно остаётся открытым.
Future<void> showNetworkRoamingPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.networkRoamingTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(6, extraHintLines: 6),
    builder: (_) => const _RoamingOptions(),
  );
}

/// Переключатели роуминга, доверенной сети и MTU; состояние обновляется на месте.
class _RoamingOptions extends StatelessWidget {
  const _RoamingOptions();

  static const List<int> _mtuPresets = [1280, 1360, 1420, 1500];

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

  Future<void> _pickMtu(
    BuildContext context,
    NetworkRoamingController controller,
    String fingerprint,
    int? currentMtu,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showAnchoredPopover<({int? mtu})>(
      context,
      title: l10n.networkRoamingMtuTitle,
      estimatedHeight: PopoverMetrics.estimateHeight(5),
      builder: (popoverContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PopoverTile.option(
            icon: Icons.auto_awesome_outlined,
            title: l10n.networkRoamingMtuAuto,
            checked: currentMtu == null,
            autofocus: currentMtu == null,
            cascadeIndex: 0,
            onTap: () => Navigator.of(popoverContext).pop((mtu: null)),
          ),
          for (var i = 0; i < _mtuPresets.length; i++)
            PopoverTile.option(
              icon: Icons.tune_rounded,
              title: l10n.networkRoamingMtuValue(_mtuPresets[i]),
              checked: currentMtu == _mtuPresets[i],
              autofocus: currentMtu == _mtuPresets[i],
              cascadeIndex: i + 1,
              onTap: () =>
                  Navigator.of(popoverContext).pop((mtu: _mtuPresets[i])),
            ),
        ],
      ),
    );
    if (picked != null && picked.mtu != currentMtu) {
      unawaited(controller.setCustomMtu(fingerprint, picked.mtu));
    }
  }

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
    final customMtu =
        hasNetwork ? controller.customMtuFor(snapshot.fingerprint) : null;
    final mtuLabel = customMtu == null
        ? l10n.networkRoamingMtuAuto
        : l10n.networkRoamingMtuValue(customMtu);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.toggle(
          icon: Icons.wifi_protected_setup_rounded,
          title: l10n.networkRoamingSmartTitle,
          hint: l10n.networkRoamingSmartDesc,
          value: controller.isSmartRoamingEnabled,
          autofocus: true,
          cascadeIndex: 0,
          onChanged: controller.setSmartRoamingEnabled,
        ),
        PopoverTile.toggle(
          icon: Icons.security_rounded,
          title: l10n.networkRoamingCellularStealthTitle,
          hint: l10n.networkRoamingCellularStealthDesc,
          value: controller.forceCellularStealth,
          cascadeIndex: 1,
          onChanged: controller.setForceCellularStealth,
        ),
        if (settings != null)
          PopoverTile.toggle(
            icon: Icons.login_rounded,
            title: l10n.networkRoamingCaptiveAutoPauseTitle,
            hint: l10n.networkRoamingCaptiveAutoPauseDesc,
            value: settings.captiveAutoPauseEnabled,
            cascadeIndex: 2,
            onChanged: settings.setCaptiveAutoPause,
          ),
        if (split != null)
          PopoverTile.toggle(
            icon: Icons.router_outlined,
            title: l10n.routingBypassLanTitle,
            hint: strict
                ? l10n.routingBypassLanStrictHint
                : l10n.routingBypassLanDesc,
            value: strict ? !strictBlockLan : split.bypassLocalNetwork,
            cascadeIndex: 3,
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
          cascadeIndex: 4,
          onChanged: hasNetwork
              ? (v) => controller.setTrusted(snapshot.fingerprint, v)
              : null,
        ),
        PopoverTile.action(
          icon: Icons.settings_ethernet_rounded,
          title: '${l10n.networkRoamingMtuTitle}: $mtuLabel',
          hint: l10n.networkRoamingMtuHint,
          cascadeIndex: 5,
          onTap: hasNetwork
              ? () => _pickMtu(
                    context,
                    controller,
                    snapshot.fingerprint,
                    customMtu,
                  )
              : null,
        ),
      ],
    );
  }
}
