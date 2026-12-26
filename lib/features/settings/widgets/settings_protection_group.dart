import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../core/di/modules/system_lockdown_controller.dart';
import '../../../../core/platform/vpn_lockdown_state.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../services/ux_terminology_translator.dart';
import 'protection_environment_popover.dart';
import 'protection_mode_feedback.dart';
import 'protection_state.dart';
import 'settings_card.dart';
import 'settings_expandable_tile.dart';
import 'settings_group.dart';
import 'settings_popover_row.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';

/// Группа «Защита и приватность»: тот же порядок и формулировки, что и в
/// окне щита на главной — три независимые защиты, переключатель режима
/// «Полная защита» и локальный блок «Дополнительно» (Android, IPv6, проверка
/// адреса и окружения).
class SettingsProtectionGroup extends StatefulWidget {
  /// Создаёт группу; [divider] разделяет строки внутри.
  const SettingsProtectionGroup({super.key, required this.divider});

  /// Разделитель между строками.
  final Widget divider;

  @override
  State<SettingsProtectionGroup> createState() =>
      _SettingsProtectionGroupState();
}

class _SettingsProtectionGroupState extends State<SettingsProtectionGroup>
    with WidgetsBindingObserver {
  SystemLockdownController? _lockdown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    SystemLockdownController? next;
    try {
      next = context.read<SystemLockdownController>();
    } catch (_) {}
    if (!identical(_lockdown, next)) {
      _lockdown = next;
      unawaited(_lockdown?.refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_lockdown?.refresh());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settingsCtrl = context.watch<SettingsController>();

    StrictIsolationCoordinator? strict;
    try {
      strict = context.watch<StrictIsolationCoordinator>();
    } catch (_) {}
    SystemLockdownController? lockdown;
    try {
      lockdown = context.watch<SystemLockdownController>();
    } catch (_) {}

    final state = ProtectionState.resolve(
      settings: settingsCtrl,
      strict: strict,
      lockdown: lockdown,
    );
    final strictOn = state.strictOn;
    final iso = state.iso;
    final systemLockdown = state.system;
    final effectiveIpv6 = state.effectiveIpv6;
    final showEnvCheck = strictOn || state.pinExitIpOn;

    final exitIdentity = strict?.lastExit ?? strict?.pinnedExit;
    final envPillLabel = exitIdentity != null
        ? '${exitIdentity.countryCode} · ${exitIdentity.maskedIp}'
        : l10n.protectionEnvExitCheck;

    final lockColor = Theme.of(context).colorScheme.onSurfaceVariant;
    return SettingsGroup(
      icon: Icons.shield_outlined,
      title: l10n.settingsGroupProtection,
      summary: _groupSummary(l10n, state),
      divider: widget.divider,
      rows: [
        _toggleRow(
          icon: state.killSwitchLocked
              ? Icons.verified_user_rounded
              : Icons.gpp_good_outlined,
          title: UxTerminologyTranslator.killSwitchTitle(l10n),
          subtitle: state.killSwitchHint(l10n),
          value: state.killSwitchOn,
          enabled: state.canToggleKillSwitch,
          locked: state.killSwitchLocked,
          lockColor: lockColor,
          onTap: state.canToggleKillSwitch
              ? () => unawaited(
                    settingsCtrl.setKillSwitch(!settingsCtrl.killSwitchEnabled),
                  )
              : null,
        ),
        _toggleRow(
          icon: Icons.push_pin_outlined,
          title: l10n.strictIsolationPinIpTitle,
          subtitle: l10n.strictIsolationPinIpHint,
          value: state.pinExitIpOn,
          onTap: () {
            final next = !state.pinExitIpOn;
            if (strict != null) {
              unawaited(strict.setPinExitIp(next));
            } else {
              unawaited(
                settingsCtrl.setStrictIsolationSettings(
                  iso.withEffectivePinExitIp(next),
                ),
              );
            }
          },
        ),
        _toggleRow(
          icon: Icons.router_outlined,
          title: l10n.strictIsolationBlockLanTitle,
          subtitle: l10n.strictIsolationBlockLanHint,
          value: state.blockLanOn,
          onTap: () {
            final next = !state.blockLanOn;
            if (strict != null) {
              unawaited(strict.setBlockLan(next));
            } else {
              unawaited(
                settingsCtrl.setStrictIsolationSettings(
                  iso.withEffectiveBlockLan(next),
                ),
              );
            }
          },
        ),
        _toggleRow(
          icon: Icons.verified_user_outlined,
          title: l10n.settingsStrictIsolationTitle,
          subtitle: l10n.settingsStrictIsolationSubtitle,
          value: strictOn,
          onTap: () {
            final next = !strictOn;
            unawaited(
              applyStrictIsolationWithNotice(
                context,
                settingsCtrl,
                enabled: next,
                tunnelActive: strict?.isTunnelConnected ?? false,
                change: () async {
                  if (strict != null) {
                    await strict.setEnabled(next);
                  } else {
                    await settingsCtrl.setStrictIsolationEnabled(next);
                  }
                },
              ),
            );
          },
        ),
        SettingsExpandableTile(
          leading: const SettingsIconBadge(icon: Icons.tune_rounded),
          title: l10n.settingsAdvancedDisclosure,
          subtitle: l10n.settingsAdvancedDisclosureSubtitle,
          children: [
            if (lockdown != null && systemLockdown != null)
              _androidLockdownRow(
                l10n,
                lockdown,
                state,
                systemLockdown,
              ),
            _toggleRow(
              icon: Icons.hub_outlined,
              title: l10n.settingsIpv6Title,
              subtitle: state.ipv6Hint(l10n),
              value: effectiveIpv6,
              enabled: !state.ipv6Locked,
              onTap: state.ipv6Locked
                  ? null
                  : () => unawaited(
                        settingsCtrl.setIpv6Enabled(
                          !settingsCtrl.ipv6Enabled,
                        ),
                      ),
            ),
            if (showEnvCheck)
              SettingsPopoverRow(
                icon: Icons.public_rounded,
                title: l10n.protectionEnvExitTitle,
                subtitle: strict?.isTunnelConnected != true
                    ? l10n.protectionEnvDisconnectedHint
                    : (exitIdentity != null
                        ? l10n.protectionEnvConnectedHint
                        : l10n.strictIsolationStatusUnverifiedHint),
                valueLabel: envPillLabel,
                active: exitIdentity != null,
                onOpen: showProtectionEnvironmentPopover,
              ),
          ],
        ),
      ],
    );
  }

  static Widget _toggleRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    bool enabled = true,
    bool locked = false,
    Color? lockColor,
    required VoidCallback? onTap,
  }) =>
      SettingsRow(
        leading: SettingsIconBadge(icon: icon, active: value),
        title: title,
        subtitle: subtitle,
        toggled: value,
        enabled: enabled || locked,
        semanticEnabled: locked ? false : null,
        trailing: ExcludeFocus(
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (locked) ...[
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: lockColor,
                  ),
                  const SizedBox(width: 6),
                ],
                AppSwitch(value: value, enabled: enabled, locked: locked),
              ],
            ),
          ),
        ),
        onTap: onTap,
      );

  static Widget _androidLockdownRow(
    AppLocalizations l10n,
    SystemLockdownController lockdown,
    ProtectionState state,
    VpnLockdownState system,
  ) {
    final pillLabel = system.lockdown
        ? l10n.settingsKillSwitchSystemShortLocked
        : system.alwaysOn
            ? l10n.settingsKillSwitchSystemShortPartial
            : l10n.settingsKillSwitchSystemShortOff;

    return SettingsRow(
      leading: SettingsIconBadge(
        icon: system.lockdown
            ? Icons.admin_panel_settings_outlined
            : Icons.phone_android_outlined,
        active: system.lockdown,
      ),
      title: l10n.settingsKillSwitchSystemTitle,
      subtitle: state.lockdownHint(l10n, system),
      trailing: ExcludeFocus(
        child: ExcludeSemantics(
          child: SettingsValuePill(
            label: pillLabel,
            icon: Icons.chevron_right_rounded,
            active: system.lockdown,
          ),
        ),
      ),
      onTap: () => unawaited(lockdown.openSettings()),
    );
  }

  static String _groupSummary(AppLocalizations l10n, ProtectionState state) {
    if (state.strictOn) return l10n.protectionSummaryStrict;
    if (state.pinExitIpOn || state.blockLanOn) {
      return l10n.protectionSummaryCustom;
    }
    if (state.killSwitchOn) {
      return UxTerminologyTranslator.killSwitchTitle(l10n);
    }
    return l10n.protectionSummaryNormal;
  }
}
