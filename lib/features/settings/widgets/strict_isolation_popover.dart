import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/strict_isolation_status.dart';
import 'strict_isolation_status_card.dart';

/// Открывает мини-окно настроек режима «Строгая изоляция» рядом с [anchor].
///
/// Доступно как с кнопки-щита на главном экране, так и из карточки сетевых
/// настроек (SRP, AGENTS.md №1).
Future<void> showStrictIsolationPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsStrictIsolationTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(4, extraHintLines: 5),
    builder: (_) => const _StrictIsolationOptions(),
  );
}

class _StrictIsolationOptions extends StatelessWidget {
  const _StrictIsolationOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsController>();
    StrictIsolationCoordinator? coordinator;
    try {
      coordinator = context.watch<StrictIsolationCoordinator>();
    } catch (_) {}

    final iso = settings.strictIsolationSettings;
    final status = StrictIsolationStatus.resolve(
      enabled: iso.enabled,
      isTunnelConnected: coordinator?.isTunnelConnected ?? false,
      isChecking: coordinator?.isCheckingExit ?? false,
      hasMismatch: coordinator?.ipMismatch != null,
      readiness: coordinator?.readiness,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StrictIsolationStatusCard(
          status: status,
          cascadeIndex: 0,
          onVerify: coordinator == null
              ? null
              : () => unawaited(coordinator!.verifyExitIp()),
        ),
        PopoverTile.toggle(
          icon: Icons.verified_user_outlined,
          title: l10n.strictIsolationToggleTitle,
          hint: l10n.strictIsolationToggleHint,
          value: iso.enabled,
          autofocus: true,
          cascadeIndex: 1,
          onChanged: (value) {
            if (coordinator != null) {
              unawaited(coordinator.setEnabled(value));
            } else {
              unawaited(settings.setStrictIsolationEnabled(value));
            }
          },
        ),
        PopoverTile.toggle(
          icon: Icons.router_outlined,
          title: l10n.strictIsolationBlockLanTitle,
          hint: l10n.strictIsolationBlockLanHint,
          value: iso.blockLan,
          cascadeIndex: 2,
          onChanged: (value) {
            if (coordinator != null) {
              unawaited(coordinator.setBlockLan(value));
            } else {
              unawaited(
                settings.setStrictIsolationSettings(
                  iso.copyWith(blockLan: value),
                ),
              );
            }
          },
        ),
        PopoverTile.toggle(
          icon: Icons.push_pin_outlined,
          title: l10n.strictIsolationPinIpTitle,
          hint: l10n.strictIsolationPinIpHint,
          value: iso.pinExitIp,
          cascadeIndex: 3,
          onChanged: (value) {
            if (coordinator != null) {
              unawaited(coordinator.setPinExitIp(value));
            } else {
              unawaited(
                settings.setStrictIsolationSettings(
                  iso.copyWith(pinExitIp: value),
                ),
              );
            }
          },
        ),
        if (coordinator != null && !coordinator.isKillSwitchSupported)
          PopoverTile.info(
            icon: Icons.gpp_maybe_outlined,
            title: l10n.strictIsolationNoKillSwitchTitle,
            value: l10n.strictIsolationNoKillSwitchValue,
            highlighted: false,
            cascadeIndex: 4,
          ),
      ],
    );
  }
}
