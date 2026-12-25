import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../core/di/modules/system_lockdown_controller.dart';
import '../../../../core/platform/vpn_lockdown_state.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/screens/protection_route_screen.dart';
import '../controllers/settings_controller.dart';
import '../models/strict_isolation_status.dart';
import '../services/ux_terminology_translator.dart';
import 'protection_mode_feedback.dart';
import 'protection_state.dart';
import 'strict_isolation_status_card.dart';

/// Открывает единое мини-окно «Защита и приватность» рядом с [anchor].
///
/// Сверху — две понятные вещи: «Защита от утечек» и «Полная защита».
/// Технические строки (системная защита Android, IPv6, закрепление выходного
/// IP) спрятаны в раскрывающийся блок «Дополнительно» — не мешают, но всегда
/// доступны в один тап без смены режима.
Future<void> showProtectionPopover(
  BuildContext anchor, {
  VoidCallback? onOpenScenarios,
}) {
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
  // Две главные строки + «Маршрут защиты» + «Дополнительно» + опциональные строки.
  var tiles = 4;
  if (strictOn) tiles += 1;
  if (onOpenScenarios != null) tiles += 1;

  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsGroupProtection,
    estimatedHeight: PopoverMetrics.estimateHeight(tiles, extraHintLines: 4),
    builder: (_) => _ProtectionOptions(onOpenScenarios: onOpenScenarios),
  );
}

class _ProtectionOptions extends StatefulWidget {
  const _ProtectionOptions({this.onOpenScenarios});

  /// Открывает шторку сценариев в контексте главного экрана (владельца выбора).
  final VoidCallback? onOpenScenarios;

  @override
  State<_ProtectionOptions> createState() => _ProtectionOptionsState();
}

class _ProtectionOptionsState extends State<_ProtectionOptions> {
  bool _showMore = false;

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
    );

    // Спокойная карточка «Обычная защита» не занимает место: показываем её
    // только при полной защите или реальных тревожных состояниях.
    final showStatusCard = iso.enabled ||
        (coordinator?.isKillSwitchHold ?? false) ||
        coordinator?.ipMismatch != null;

    final scenariosCallback = widget.onOpenScenarios;
    var cascade = showStatusCard ? 1 : 0;
    final ksCascade = cascade++;
    final strictCascade = cascade++;
    final blockLanCascade = cascade++;
    final routeCascade = cascade++;
    final scenariosCascade = cascade++;
    final moreCascade = cascade++;
    final lockdownCascade = cascade++;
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
            showEnvironmentChips:
                iso.enabled && (coordinator?.isTunnelConnected ?? false),
            cascadeIndex: 0,
            onVerify: coordinator == null
                ? null
                : () => unawaited(coordinator!.verifyExitIp()),
          ),
        PopoverTile.toggle(
          icon: Icons.gpp_good_outlined,
          title: UxTerminologyTranslator.killSwitchTitle(l10n),
          hint: state.killSwitchHint(l10n),
          value: state.killSwitchOn,
          autofocus: true,
          cascadeIndex: ksCascade,
          onChanged: state.canToggleKillSwitch ? ctrl.setKillSwitch : null,
        ),
        PopoverTile.toggle(
          icon: Icons.verified_user_outlined,
          title: l10n.settingsStrictIsolationTitle,
          hint: l10n.settingsStrictIsolationSubtitle,
          value: iso.enabled,
          cascadeIndex: strictCascade,
          onChanged: (value) {
            unawaited(
              applyStrictIsolationWithNotice(
                context,
                ctrl,
                enabled: value,
                tunnelActive: coordinator?.isTunnelConnected ?? false,
                change: () async {
                  if (coordinator != null) {
                    await coordinator.setEnabled(value);
                  } else {
                    await ctrl.setStrictIsolationEnabled(value);
                  }
                },
              ),
            );
          },
        ),
        AppCollapse(
          expanded: iso.enabled,
          child: iso.enabled
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(start: 10),
                  child: PopoverTile.toggle(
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
                )
              : const SizedBox.shrink(),
        ),
        if (scenariosCallback != null)
          PopoverTile.action(
            icon: Icons.style_outlined,
            title: l10n.scenariosSheetTitle,
            cascadeIndex: scenariosCascade,
            onTap: () {
              Navigator.of(context).pop();
              scenariosCallback();
            },
          ),
        PopoverTile.action(
          icon: Icons.route_outlined,
          title: l10n.routeTitle,
          cascadeIndex: routeCascade,
          onTap: () {
            final navigator = Navigator.of(context);
            Navigator.of(context).pop();
            unawaited(
              navigator.push(
                MaterialPageRoute<void>(
                  builder: (_) => const ProtectionRouteScreen(),
                ),
              ),
            );
          },
        ),
        PopoverTile.action(
          icon: Icons.tune_rounded,
          title: l10n.settingsAdvancedDisclosure,
          hint: l10n.settingsAdvancedDisclosureSubtitle,
          cascadeIndex: moreCascade,
          onTap: () => setState(() => _showMore = !_showMore),
        ),
        AppCollapse(
          expanded: _showMore,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (lockdown != null && system != null)
                  _androidLockdownTile(
                    l10n,
                    lockdown,
                    state,
                    system,
                    cascade: lockdownCascade,
                  ),
                if (iso.enabled)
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
                PopoverTile.toggle(
                  icon: Icons.hub_outlined,
                  title: l10n.settingsIpv6Title,
                  hint: state.ipv6Hint(l10n),
                  value: state.effectiveIpv6,
                  cascadeIndex: ipv6Cascade,
                  onChanged: state.ipv6Locked ? null : ctrl.setIpv6Enabled,
                ),
              ],
            ),
          ),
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
