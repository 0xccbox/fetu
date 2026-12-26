import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/protection_template_controller.dart';
import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/strict_isolation_status.dart';
import '../services/ux_terminology_translator.dart';
import 'protection_state.dart';
import 'strict_isolation_status_card.dart';

/// Открывает компактное окно «Защита и приватность» рядом с [anchor].
///
/// Даёт единый конструктор из трёх переключателей поверх любого режима
/// дашборда («Местные напрямую», «Максимум», «Мой список»). IPv6, системная
/// защита Android и детали окружения вынесены в полные настройки.
Future<void> showProtectionPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  SettingsController? settings;
  try {
    settings = anchor.read<SettingsController>();
  } catch (_) {}
  StrictIsolationCoordinator? strict;
  try {
    strict = anchor.read<StrictIsolationCoordinator>();
  } catch (_) {}
  ProtectionTemplateController? templates;
  try {
    templates = anchor.read<ProtectionTemplateController>();
  } catch (_) {}

  final subtitle = settings == null
      ? null
      : ProtectionState.resolve(
          settings: settings,
          strict: strict,
        ).modeSubtitle(l10n, templates);
  final isUrgent =
      (strict?.isKillSwitchHold ?? false) || strict?.ipMismatch != null;
  final tiles = 3 + (isUrgent ? 1 : 0);

  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsGroupProtection,
    subtitle: subtitle,
    estimatedHeight: PopoverMetrics.estimateHeight(tiles, extraHintLines: 3),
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
    final state = ProtectionState.resolve(
      settings: ctrl,
      strict: coordinator,
    );
    final iso = state.iso;
    final isUrgent = (coordinator?.isKillSwitchHold ?? false) ||
        coordinator?.ipMismatch != null;

    var cascade = isUrgent ? 1 : 0;
    final ksCascade = cascade++;
    final pinIpCascade = cascade++;
    final blockLanCascade = cascade++;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isUrgent)
          StrictIsolationStatusCard(
            status: StrictIsolationStatus.resolve(
              enabled: state.strictOn || state.pinExitIpOn,
              isTunnelConnected: coordinator?.isTunnelConnected ?? false,
              isChecking: coordinator?.isCheckingExit ?? false,
              hasMismatch: coordinator?.ipMismatch != null,
              readiness: coordinator?.readiness,
              includeEnvironmentWarnings: false,
            ),
            killSwitchActive: state.killSwitchOn,
            killSwitchHold: coordinator?.isKillSwitchHold ?? false,
            readiness: coordinator?.readiness,
            showEnvironmentChips: false,
            cascadeIndex: 0,
            onVerify: coordinator == null
                ? null
                : () => unawaited(coordinator!.verifyExitIp()),
          ),
        PopoverTile.toggle(
          icon: state.killSwitchLocked
              ? Icons.verified_user_rounded
              : Icons.gpp_good_outlined,
          title: UxTerminologyTranslator.killSwitchTitle(l10n),
          hint: state.killSwitchHint(l10n),
          value: state.killSwitchOn,
          locked: state.killSwitchLocked,
          autofocus: state.canToggleKillSwitch,
          cascadeIndex: ksCascade,
          onChanged: state.canToggleKillSwitch ? ctrl.setKillSwitch : null,
        ),
        PopoverTile.toggle(
          icon: Icons.push_pin_outlined,
          title: l10n.strictIsolationPinIpTitle,
          hint: l10n.strictIsolationPinIpHint,
          value: state.pinExitIpOn,
          autofocus: !state.canToggleKillSwitch,
          cascadeIndex: pinIpCascade,
          onChanged: (value) {
            if (coordinator != null) {
              unawaited(coordinator.setPinExitIp(value));
            } else {
              unawaited(
                ctrl.setStrictIsolationSettings(
                  iso.withEffectivePinExitIp(value),
                ),
              );
            }
          },
        ),
        PopoverTile.toggle(
          icon: Icons.router_outlined,
          title: l10n.strictIsolationBlockLanTitle,
          hint: l10n.strictIsolationBlockLanHint,
          value: state.blockLanOn,
          cascadeIndex: blockLanCascade,
          onChanged: (value) {
            if (coordinator != null) {
              unawaited(coordinator.setBlockLan(value));
            } else {
              unawaited(
                ctrl.setStrictIsolationSettings(
                  iso.withEffectiveBlockLan(value),
                ),
              );
            }
          },
        ),
      ],
    );
  }
}
