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
import '../models/strict_isolation_settings.dart';
import '../models/ui_experience_mode.dart';
import 'protection_popover.dart';
import 'settings_card.dart';
import 'settings_group.dart';
import 'settings_popover_row.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';

/// Группа «Защита и приватность»: Kill Switch, системная защита Android,
/// строгая изоляция (с раскрытием подпунктов) и поддержка IPv6.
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
    final settingsCtrl = context.read<SettingsController>();
    final view = context.select<
        SettingsController,
        ({
          UiExperienceMode mode,
          bool killSwitch,
          bool effectiveKillSwitch,
          bool killSwitchPending,
          bool killSwitchFailed,
          bool killSwitchSupported,
          StrictIsolationSettings iso,
          bool ipv6,
        })>(
      (s) => (
        mode: s.mode,
        killSwitch: s.killSwitchEnabled,
        effectiveKillSwitch: s.effectiveKillSwitchEnabled,
        killSwitchPending: s.killSwitchChangeInProgress,
        killSwitchFailed: s.killSwitchChangeFailed,
        killSwitchSupported: s.isKillSwitchSupported,
        iso: s.strictIsolationSettings,
        ipv6: s.ipv6Enabled,
      ),
    );

    StrictIsolationCoordinator? strict;
    try {
      strict = context.watch<StrictIsolationCoordinator>();
    } catch (_) {}
    SystemLockdownController? lockdown;
    try {
      lockdown = context.watch<SystemLockdownController>();
    } catch (_) {}

    final advanced = view.mode == UiExperienceMode.advanced;
    final ksSupported =
        strict?.isKillSwitchSupported ?? view.killSwitchSupported;
    final ksAvailability = strict?.killSwitchAvailability ??
        (ksSupported
            ? KillSwitchAvailability.supported
            : KillSwitchAvailability.unsupportedPlatform);
    final strictOn = view.iso.enabled;
    final displayKillSwitch = ksSupported && view.effectiveKillSwitch;
    final canToggleKillSwitch =
        ksSupported && !strictOn && !view.killSwitchPending;
    final effectiveIpv6 = view.ipv6 && !strictOn;
    final systemLockdown = lockdown?.state;

    final summary = _groupSummary(
      l10n,
      strictOn: strictOn,
      killSwitchOn: displayKillSwitch,
      ipv6On: effectiveIpv6,
    );

    final exitIdentity = strict?.lastExit ?? strict?.pinnedExit;
    final envPillLabel = exitIdentity != null
        ? '${exitIdentity.countryCode} · ${exitIdentity.maskedIp}'
        : l10n.protectionEnvExitCheck;

    return SettingsGroup(
      icon: Icons.shield_outlined,
      title: l10n.settingsGroupProtection,
      summary: summary,
      divider: widget.divider,
      rows: [
        SettingsRow(
          leading: SettingsIconBadge(
            icon: Icons.gpp_good_outlined,
            active: displayKillSwitch,
          ),
          title: l10n.settingsKillSwitchTitle,
          subtitle: killSwitchStatusHint(
            l10n,
            ksAvailability: ksAvailability,
            pending: view.killSwitchPending,
            failed: view.killSwitchFailed,
            strictEnabled: strictOn,
            isAdvanced: advanced,
          ),
          toggled: displayKillSwitch,
          enabled: canToggleKillSwitch,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: AppSwitch(
                value: displayKillSwitch,
                enabled: canToggleKillSwitch,
              ),
            ),
          ),
          onTap: canToggleKillSwitch
              ? () => unawaited(settingsCtrl.setKillSwitch(!view.killSwitch))
              : null,
        ),
        if (lockdown != null && systemLockdown != null)
          _androidLockdownRow(l10n, lockdown, systemLockdown),
        SettingsRow(
          leading: SettingsIconBadge(
            icon: Icons.verified_user_outlined,
            active: strictOn,
          ),
          title: l10n.settingsStrictIsolationTitle,
          subtitle: advanced
              ? l10n.settingsStrictIsolationSubtitleAdvanced
              : l10n.settingsStrictIsolationSubtitleSimple,
          toggled: strictOn,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: AppSwitch(value: strictOn),
            ),
          ),
          onTap: () {
            if (strict != null) {
              unawaited(strict.setEnabled(!strictOn));
            } else {
              unawaited(settingsCtrl.setStrictIsolationEnabled(!strictOn));
            }
          },
        ),
        if (strictOn) ...[
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 16),
            child: SettingsRow(
              leading: SettingsIconBadge(
                icon: Icons.router_outlined,
                active: view.iso.blockLan,
              ),
              title: l10n.strictIsolationBlockLanTitle,
              subtitle: l10n.strictIsolationBlockLanHint,
              toggled: view.iso.blockLan,
              trailing: ExcludeFocus(
                child: ExcludeSemantics(
                  child: AppSwitch(value: view.iso.blockLan),
                ),
              ),
              onTap: () {
                final next = !view.iso.blockLan;
                if (strict != null) {
                  unawaited(strict.setBlockLan(next));
                } else {
                  unawaited(
                    settingsCtrl.setStrictIsolationSettings(
                      view.iso.copyWith(blockLan: next),
                    ),
                  );
                }
              },
            ),
          ),
          if (advanced) ...[
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 16),
              child: SettingsRow(
                leading: SettingsIconBadge(
                  icon: Icons.push_pin_outlined,
                  active: view.iso.pinExitIp,
                ),
                title: l10n.strictIsolationPinIpTitle,
                subtitle: l10n.strictIsolationPinIpHint,
                toggled: view.iso.pinExitIp,
                trailing: ExcludeFocus(
                  child: ExcludeSemantics(
                    child: AppSwitch(value: view.iso.pinExitIp),
                  ),
                ),
                onTap: () {
                  final next = !view.iso.pinExitIp;
                  if (strict != null) {
                    unawaited(strict.setPinExitIp(next));
                  } else {
                    unawaited(
                      settingsCtrl.setStrictIsolationSettings(
                        view.iso.copyWith(pinExitIp: next),
                      ),
                    );
                  }
                },
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 16),
              child: SettingsPopoverRow(
                icon: Icons.public_rounded,
                title: l10n.protectionEnvExitTitle,
                subtitle: strict?.isTunnelConnected != true
                    ? l10n.protectionEnvDisconnectedHint
                    : (exitIdentity != null
                        ? l10n.protectionEnvConnectedHint
                        : l10n.strictIsolationStatusUnverifiedHint),
                valueLabel: envPillLabel,
                active: exitIdentity != null,
                onOpen: showProtectionPopover,
              ),
            ),
          ],
        ],
        SettingsRow(
          leading: SettingsIconBadge(
            icon: Icons.hub_outlined,
            active: effectiveIpv6,
          ),
          title: l10n.settingsIpv6Title,
          subtitle: strictOn
              ? l10n.settingsIpv6LockedStrict
              : (advanced
                  ? l10n.settingsIpv6SubtitleAdvanced
                  : l10n.settingsIpv6SubtitleSimple),
          toggled: effectiveIpv6,
          enabled: !strictOn,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: AppSwitch(value: effectiveIpv6, enabled: !strictOn),
            ),
          ),
          onTap: strictOn
              ? null
              : () => unawaited(settingsCtrl.setIpv6Enabled(!view.ipv6)),
        ),
      ],
    );
  }

  static Widget _androidLockdownRow(
    AppLocalizations l10n,
    SystemLockdownController lockdown,
    VpnLockdownState system,
  ) {
    final pillLabel = system.lockdown
        ? l10n.settingsKillSwitchSystemShortLocked
        : system.alwaysOn
            ? l10n.settingsKillSwitchSystemShortPartial
            : l10n.settingsKillSwitchSystemShortOff;
    final subtitle = system.lockdown
        ? l10n.settingsKillSwitchSystemHintLocked
        : system.alwaysOn
            ? l10n.settingsKillSwitchSystemHintAlwaysOn
            : l10n.settingsKillSwitchSystemHintOff;

    return SettingsRow(
      leading: SettingsIconBadge(
        icon: system.lockdown
            ? Icons.admin_panel_settings_outlined
            : Icons.phone_android_outlined,
        active: system.lockdown,
      ),
      title: l10n.settingsKillSwitchSystemTitle,
      subtitle: subtitle,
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

  static String _groupSummary(
    AppLocalizations l10n, {
    required bool strictOn,
    required bool killSwitchOn,
    required bool ipv6On,
  }) {
    final ipv6Label =
        ipv6On ? l10n.protectionSummaryIpv6On : l10n.protectionSummaryIpv6Off;
    if (strictOn) {
      return killSwitchOn
          ? '${l10n.protectionSummaryStrict} · ${l10n.protectionSummaryKillSwitch}'
          : '${l10n.protectionSummaryStrict} · $ipv6Label';
    }
    if (killSwitchOn) {
      return '${l10n.protectionSummaryKillSwitch} · $ipv6Label';
    }
    return '${l10n.protectionSummaryNormal} · $ipv6Label';
  }
}
