import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/network_roaming_controller.dart';

/// Открывает мини-окно «Сети и роуминг» рядом с [anchor].
///
/// Два переключателя меняются на месте, окно остаётся открытым.
Future<void> showNetworkRoamingPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.networkRoamingTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(2) + 40,
    builder: (_) => const _RoamingOptions(),
  );
}

/// Два переключателя роуминга; окно остаётся открытым, состояние живое.
class _RoamingOptions extends StatelessWidget {
  const _RoamingOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<NetworkRoamingController>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.toggle(
          icon: Icons.wifi_protected_setup_rounded,
          title: l10n.networkRoamingSmartTitle,
          hint: l10n.networkRoamingSmartDesc,
          value: controller.isSmartRoamingEnabled,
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
      ],
    );
  }
}
