import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/exit_network_identity.dart';
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';

/// Открывает мини-окно настроек режима «Строгая изоляция» рядом с [anchor].
///
/// Доступно как с кнопки-щита на главном экране, так и из карточки сетевых
/// настроек (SRP, AGENTS.md №1).
Future<void> showStrictIsolationPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsStrictIsolationTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(6, extraHintLines: 6),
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
    final isConnected = coordinator?.isTunnelConnected ?? false;

    final iso = settings.strictIsolationSettings;
    final hint = settings.mode == UiExperienceMode.advanced
        ? l10n.strictIsolationToggleHintAdvanced
        : l10n.strictIsolationToggleHintSimple;
    final readiness = coordinator?.readiness;
    final exit = readiness?.exitIdentity;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.toggle(
          icon: Icons.verified_user_outlined,
          title: l10n.strictIsolationToggleTitle,
          hint: hint,
          value: iso.enabled,
          autofocus: true,
          cascadeIndex: 0,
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
          cascadeIndex: 1,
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
          cascadeIndex: 2,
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
        PopoverTile.info(
          icon: Icons.public_rounded,
          title: l10n.strictIsolationExitLabel,
          value: _formatExitValue(
            l10n: l10n,
            checking: coordinator?.isCheckingExit ?? false,
            isConnected: isConnected,
            exit: exit,
          ),
          highlighted: iso.enabled && exit != null,
          cascadeIndex: 3,
        ),
        if (readiness != null)
          PopoverTile.info(
            icon: Icons.schedule_rounded,
            title: l10n.strictIsolationEnvLabel,
            value: _formatReadinessValue(l10n, readiness),
            highlighted: readiness.isFullyReady,
            cascadeIndex: 4,
          ),
        if (coordinator != null && !coordinator.isKillSwitchSupported)
          PopoverTile.info(
            icon: Icons.gpp_maybe_outlined,
            title: l10n.strictIsolationNoKillSwitchTitle,
            value: l10n.strictIsolationNoKillSwitchValue,
            highlighted: false,
            cascadeIndex: 5,
          ),
        if (isConnected && coordinator != null)
          PopoverTile.action(
            icon: Icons.refresh_rounded,
            title: l10n.strictIsolationVerifyNow,
            busy: coordinator.isCheckingExit,
            cascadeIndex: 6,
            onTap: coordinator.isCheckingExit
                ? null
                : () => unawaited(coordinator!.verifyExitIp()),
          ),
      ],
    );
  }

  static String _formatExitValue({
    required AppLocalizations l10n,
    required bool checking,
    required bool isConnected,
    required ExitNetworkIdentity? exit,
  }) {
    if (checking) return l10n.strictIsolationExitChecking;
    if (exit != null) return '${exit.countryCode} · ${exit.maskedIp}';
    return isConnected
        ? l10n.strictIsolationExitUnavailable
        : l10n.strictIsolationExitConnectHint;
  }

  static String _formatReadinessValue(
    AppLocalizations l10n,
    EnvironmentReadiness readiness,
  ) {
    final warnings = <String>[
      if (readiness.timezoneMatches == false)
        l10n.strictIsolationEnvTzMismatch(readiness.formattedUtcOffset),
      if (readiness.nodeIpKind == NodeIpKind.datacenter)
        l10n.strictIsolationEnvDatacenter,
      if (readiness.languageMatches == false)
        l10n.strictIsolationEnvLangMismatch,
    ];
    if (warnings.isNotEmpty) return warnings.join(' · ');
    if (readiness.nodeIpKind == NodeIpKind.residential ||
        readiness.nodeIpKind == NodeIpKind.isp) {
      return l10n.strictIsolationEnvResidential;
    }
    if (readiness.timezoneMatches == true) {
      return l10n.strictIsolationEnvMatches(readiness.formattedUtcOffset);
    }
    return readiness.formattedUtcOffset;
  }
}
