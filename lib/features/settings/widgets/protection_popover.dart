import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../core/di/modules/system_lockdown_controller.dart';
import '../../../../core/platform/vpn_lockdown_state.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/connection_state.dart';
import '../controllers/settings_controller.dart';
import '../models/strict_isolation_status.dart';
import '../models/ui_experience_mode.dart';
import 'strict_isolation_status_card.dart';

/// Открывает единое мини-окно «Защита и приватность» рядом с [anchor].
///
/// Объединяет Kill Switch, системную блокировку Android (если доступна),
/// строгую изоляцию и её зависимые опции в одном месте.
Future<void> showProtectionPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  SettingsController? settings;
  try {
    settings = anchor.read<SettingsController>();
  } catch (_) {}
  SystemLockdownController? lockdown;
  try {
    lockdown = anchor.read<SystemLockdownController>();
  } catch (_) {}
  unawaited(lockdown?.refresh());

  final strictOn = settings?.strictIsolationEnabled ?? false;
  final advanced = settings?.mode == UiExperienceMode.advanced;
  var tiles = 3; // карточка статуса + Kill Switch + Строгая изоляция
  if (lockdown?.state != null) tiles += 1;
  if (strictOn) tiles += advanced ? 2 : 1;

  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsGroupProtection,
    estimatedHeight: PopoverMetrics.estimateHeight(tiles, extraHintLines: 7),
    builder: (_) => const _ProtectionOptions(),
  );
}

/// Возвращает понятное объяснение состояния Kill Switch для поповера и настроек.
String killSwitchStatusHint(
  AppLocalizations l10n, {
  required KillSwitchAvailability ksAvailability,
  required bool pending,
  required bool failed,
  required bool strictEnabled,
  required bool isAdvanced,
}) {
  if (ksAvailability != KillSwitchAvailability.supported) {
    return switch (ksAvailability) {
      KillSwitchAvailability.needsServiceInstall =>
        l10n.settingsKillSwitchNeedsService,
      KillSwitchAvailability.serviceUnavailable =>
        l10n.settingsKillSwitchServiceUnavailable,
      KillSwitchAvailability.unsupportedPlatform ||
      KillSwitchAvailability.supported =>
        l10n.settingsKillSwitchUnsupportedPlatform,
    };
  }
  if (pending) return l10n.settingsKillSwitchChangePending;
  if (strictEnabled) return l10n.settingsKillSwitchForcedHint;
  if (failed) return l10n.settingsKillSwitchChangeFailed;
  return isAdvanced
      ? l10n.settingsKillSwitchSubtitleAdvanced
      : l10n.settingsKillSwitchSubtitleSimple;
}

class _ProtectionOptions extends StatelessWidget {
  const _ProtectionOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    SettingsController? settings;
    try {
      settings = context.watch<SettingsController>();
    } catch (_) {}
    if (settings == null) return const SizedBox.shrink();
    final ctrl = settings;
    StrictIsolationCoordinator? coordinator;
    try {
      coordinator = context.watch<StrictIsolationCoordinator>();
    } catch (_) {}
    SystemLockdownController? lockdown;
    try {
      lockdown = context.watch<SystemLockdownController>();
    } catch (_) {}

    final isAdvanced = ctrl.mode == UiExperienceMode.advanced;
    final iso = ctrl.strictIsolationSettings;
    final ksSupported =
        coordinator?.isKillSwitchSupported ?? ctrl.isKillSwitchSupported;
    final ksAvailability = coordinator?.killSwitchAvailability ??
        (ksSupported
            ? KillSwitchAvailability.supported
            : KillSwitchAvailability.unsupportedPlatform);
    final ksEffective = ksSupported && ctrl.effectiveKillSwitchEnabled;
    final ksHold = coordinator?.isKillSwitchHold ?? false;

    final status = StrictIsolationStatus.resolve(
      enabled: iso.enabled,
      isTunnelConnected: coordinator?.isTunnelConnected ?? false,
      isChecking: coordinator?.isCheckingExit ?? false,
      hasMismatch: coordinator?.ipMismatch != null,
      readiness: coordinator?.readiness,
      includeEnvironmentWarnings: isAdvanced,
    );

    final system = lockdown?.state;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StrictIsolationStatusCard(
          status: status,
          killSwitchActive: ksEffective,
          killSwitchHold: ksHold,
          readiness: coordinator?.readiness,
          showEnvironmentChips: isAdvanced &&
              iso.enabled &&
              (coordinator?.isTunnelConnected ?? false),
          cascadeIndex: 0,
          onVerify: coordinator == null
              ? null
              : () => unawaited(coordinator!.verifyExitIp()),
        ),
        PopoverTile.toggle(
          icon: Icons.gpp_good_outlined,
          title: l10n.settingsKillSwitchTitle,
          hint: killSwitchStatusHint(
            l10n,
            ksAvailability: ksAvailability,
            pending: ctrl.killSwitchChangeInProgress,
            failed: ctrl.killSwitchChangeFailed,
            strictEnabled: iso.enabled,
            isAdvanced: isAdvanced,
          ),
          value: ksEffective,
          autofocus: true,
          cascadeIndex: 1,
          onChanged:
              !ksSupported || iso.enabled || ctrl.killSwitchChangeInProgress
                  ? null
                  : ctrl.setKillSwitch,
        ),
        AnimatedSize(
          duration: AppMotion.medium,
          curve: AppMotion.emphasizedCurve,
          alignment: Alignment.topCenter,
          child: lockdown != null && system != null
              ? _androidLockdownTile(l10n, lockdown, system, cascade: 2)
              : const SizedBox.shrink(),
        ),
        PopoverTile.toggle(
          icon: Icons.verified_user_outlined,
          title: l10n.settingsStrictIsolationTitle,
          hint: isAdvanced
              ? l10n.settingsStrictIsolationSubtitleAdvanced
              : l10n.settingsStrictIsolationSubtitleSimple,
          value: iso.enabled,
          cascadeIndex: system != null ? 3 : 2,
          onChanged: (value) {
            if (coordinator != null) {
              unawaited(coordinator.setEnabled(value));
            } else {
              unawaited(ctrl.setStrictIsolationEnabled(value));
            }
          },
        ),
        AnimatedSize(
          duration: AppMotion.medium,
          curve: AppMotion.emphasizedCurve,
          alignment: Alignment.topCenter,
          child: iso.enabled
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(start: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PopoverTile.toggle(
                        icon: Icons.router_outlined,
                        title: l10n.strictIsolationBlockLanTitle,
                        hint: l10n.strictIsolationBlockLanHint,
                        value: iso.blockLan,
                        cascadeIndex: system != null ? 4 : 3,
                        onChanged: (value) {
                          if (coordinator != null) {
                            unawaited(coordinator.setBlockLan(value));
                          } else {
                            unawaited(
                              ctrl.setStrictIsolationSettings(
                                iso.copyWith(blockLan: value),
                              ),
                            );
                          }
                        },
                      ),
                      if (isAdvanced)
                        PopoverTile.toggle(
                          icon: Icons.push_pin_outlined,
                          title: l10n.strictIsolationPinIpTitle,
                          hint: l10n.strictIsolationPinIpHint,
                          value: iso.pinExitIp,
                          cascadeIndex: system != null ? 5 : 4,
                          onChanged: (value) {
                            if (coordinator != null) {
                              unawaited(coordinator.setPinExitIp(value));
                            } else {
                              unawaited(
                                ctrl.setStrictIsolationSettings(
                                  iso.copyWith(pinExitIp: value),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  static Widget _androidLockdownTile(
    AppLocalizations l10n,
    SystemLockdownController lockdown,
    VpnLockdownState system, {
    required int cascade,
  }) =>
      PopoverTile.action(
        icon: system.lockdown
            ? Icons.admin_panel_settings_outlined
            : Icons.phone_android_outlined,
        title: l10n.settingsKillSwitchSystemTitle,
        hint: system.lockdown
            ? l10n.settingsKillSwitchSystemHintLocked
            : system.alwaysOn
                ? l10n.settingsKillSwitchSystemHintAlwaysOn
                : l10n.settingsKillSwitchSystemHintOff,
        cascadeIndex: cascade,
        onTap: () => unawaited(lockdown.openSettings()),
      );
}
