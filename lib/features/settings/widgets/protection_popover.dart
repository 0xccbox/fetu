import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../core/di/modules/system_lockdown_controller.dart';
import '../../../../core/platform/vpn_lockdown_state.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/strict_isolation_status.dart';
import '../models/ui_experience_mode.dart';
import '../services/ux_terminology_translator.dart';
import 'protection_state.dart';
import 'strict_isolation_status_card.dart';

/// Открывает единое мини-окно «Защита и приватность» рядом с [anchor].
///
/// В простом режиме это быстрый доступ к двум понятным вещам: «Защита от
/// утечек» и «Полная защита». Технические строки (системная защита Android,
/// IPv6, слежение за адресом) показываются только в расширенном режиме.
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
  var tiles = advanced ? 5 : 2; // в простом — только 2 главные строки
  if (advanced && lockdown?.state != null) tiles += 1;
  if (strictOn) tiles += advanced ? 2 : 1;

  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsGroupProtection,
    estimatedHeight: PopoverMetrics.estimateHeight(tiles, extraHintLines: 4),
    builder: (_) => const _ProtectionOptions(),
  );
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

    final state = ProtectionState.resolve(
      settings: ctrl,
      strict: coordinator,
      lockdown: lockdown,
    );
    final iso = state.iso;
    final system = state.system;

    final status = StrictIsolationStatus.resolve(
      enabled: iso.enabled,
      isTunnelConnected: coordinator?.isTunnelConnected ?? false,
      isChecking: coordinator?.isCheckingExit ?? false,
      hasMismatch: coordinator?.ipMismatch != null,
      readiness: coordinator?.readiness,
      includeEnvironmentWarnings: state.isAdvanced,
    );

    // В простом режиме спокойная карточка «Обычная защита» только занимает
    // место. Оставляем её для расширенного режима и реальных тревожных
    // состояний (полная защита, удержание Kill Switch, смена выхода).
    final showStatusCard = state.isAdvanced ||
        iso.enabled ||
        (coordinator?.isKillSwitchHold ?? false) ||
        coordinator?.ipMismatch != null;

    var cascade = showStatusCard ? 1 : 0;
    final ksCascade = cascade++;
    final lockdownCascade = cascade++;
    final strictCascade = cascade++;
    final blockLanCascade = cascade++;
    final pinIpCascade = cascade++;
    final ipv6Cascade = cascade++;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showStatusCard)
          StrictIsolationStatusCard(
            status: status,
            killSwitchActive: state.killSwitchOn,
            killSwitchHold: coordinator?.isKillSwitchHold ?? false,
            readiness: coordinator?.readiness,
            showEnvironmentChips: state.isAdvanced &&
                iso.enabled &&
                (coordinator?.isTunnelConnected ?? false),
            cascadeIndex: 0,
            onVerify: coordinator == null
                ? null
                : () => unawaited(coordinator!.verifyExitIp()),
          ),
        PopoverTile.toggle(
          icon: Icons.gpp_good_outlined,
          title: UxTerminologyTranslator.killSwitchTitle(l10n, ctrl.mode),
          hint: state.killSwitchHint(l10n),
          value: state.killSwitchOn,
          autofocus: true,
          cascadeIndex: ksCascade,
          onChanged: state.canToggleKillSwitch ? ctrl.setKillSwitch : null,
        ),
        if (state.isAdvanced)
          AnimatedSize(
            duration: AppMotion.medium,
            curve: AppMotion.emphasizedCurve,
            alignment: Alignment.topCenter,
            child: lockdown != null && system != null
                ? _androidLockdownTile(
                    l10n,
                    lockdown,
                    state,
                    system,
                    cascade: lockdownCascade,
                  )
                : const SizedBox.shrink(),
          ),
        PopoverTile.toggle(
          icon: Icons.verified_user_outlined,
          title: l10n.settingsStrictIsolationTitle,
          hint: state.isAdvanced
              ? l10n.settingsStrictIsolationSubtitleAdvanced
              : l10n.settingsStrictIsolationSubtitleSimple,
          value: iso.enabled,
          cascadeIndex: strictCascade,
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
                        cascadeIndex: blockLanCascade,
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
                      if (state.isAdvanced)
                        PopoverTile.toggle(
                          icon: Icons.push_pin_outlined,
                          title: l10n.strictIsolationPinIpTitle,
                          hint: l10n.strictIsolationPinIpHint,
                          value: iso.pinExitIp,
                          cascadeIndex: pinIpCascade,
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
        if (state.isAdvanced)
          PopoverTile.toggle(
            icon: Icons.hub_outlined,
            title: l10n.settingsIpv6Title,
            hint: state.ipv6Hint(l10n),
            value: state.effectiveIpv6,
            cascadeIndex: ipv6Cascade,
            onChanged: state.ipv6Locked ? null : ctrl.setIpv6Enabled,
          ),
      ],
    );
  }

  static Widget _androidLockdownTile(
    AppLocalizations l10n,
    SystemLockdownController lockdown,
    ProtectionState state,
    VpnLockdownState system, {
    required int cascade,
  }) =>
      PopoverTile.action(
        icon: system.lockdown
            ? Icons.admin_panel_settings_outlined
            : Icons.phone_android_outlined,
        title: l10n.settingsKillSwitchSystemTitle,
        hint: state.lockdownHint(l10n, system),
        cascadeIndex: cascade,
        onTap: () => unawaited(lockdown.openSettings()),
      );
}
