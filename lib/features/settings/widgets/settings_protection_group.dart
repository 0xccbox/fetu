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
import 'protection_mode_feedback.dart';
import 'protection_popover.dart';
import 'protection_state.dart';
import 'settings_card.dart';
import 'settings_expandable_tile.dart';
import 'settings_group.dart';
import 'settings_popover_row.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';

/// Группа «Защита и приватность»: две главные строки — «Защита от утечек» и
/// «Полная защита» (с блокировкой домашней сети). Технические строки —
/// системная защита Android, закрепление выходного IP и IPv6 — живут в
/// раскрывающемся блоке «Дополнительно».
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

    final summary = _groupSummary(
      l10n,
      strictOn: strictOn,
      killSwitchOn: state.killSwitchOn,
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
            active: state.killSwitchOn,
          ),
          title: UxTerminologyTranslator.killSwitchTitle(l10n),
          subtitle: state.killSwitchHint(l10n),
          toggled: state.killSwitchOn,
          enabled: state.canToggleKillSwitch,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: AppSwitch(
                value: state.killSwitchOn,
                enabled: state.canToggleKillSwitch,
              ),
            ),
          ),
          onTap: state.canToggleKillSwitch
              ? () => unawaited(
                    settingsCtrl.setKillSwitch(!settingsCtrl.killSwitchEnabled),
                  )
              : null,
        ),
        SettingsRow(
          leading: SettingsIconBadge(
            icon: Icons.verified_user_outlined,
            active: strictOn,
          ),
          title: l10n.settingsStrictIsolationTitle,
          subtitle: l10n.settingsStrictIsolationSubtitle,
          toggled: strictOn,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: AppSwitch(value: strictOn),
            ),
          ),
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
        if (strictOn) ...[
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 16),
            child: SettingsRow(
              leading: SettingsIconBadge(
                icon: Icons.router_outlined,
                active: iso.blockLan,
              ),
              title: l10n.strictIsolationBlockLanTitle,
              subtitle: l10n.strictIsolationBlockLanHint,
              toggled: iso.blockLan,
              trailing: ExcludeFocus(
                child: ExcludeSemantics(
                  child: AppSwitch(value: iso.blockLan),
                ),
              ),
              onTap: () {
                final next = !iso.blockLan;
                if (strict != null) {
                  unawaited(strict.setBlockLan(next));
                } else {
                  unawaited(
                    settingsCtrl.setStrictIsolationSettings(
                      iso.copyWith(blockLan: next),
                    ),
                  );
                }
              },
            ),
          ),
        ],
        // Технические строки — в локальном «Дополнительно», а не отдельным
        // режимом интерфейса: не мешают, но всегда доступны в один тап.
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 16),
          child: SettingsExpandableTile(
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
              if (strictOn) ...[
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16),
                  child: SettingsRow(
                    leading: SettingsIconBadge(
                      icon: Icons.push_pin_outlined,
                      active: iso.pinExitIp,
                    ),
                    title: l10n.strictIsolationPinIpTitle,
                    subtitle: l10n.strictIsolationPinIpHint,
                    toggled: iso.pinExitIp,
                    trailing: ExcludeFocus(
                      child: ExcludeSemantics(
                        child: AppSwitch(value: iso.pinExitIp),
                      ),
                    ),
                    onTap: () {
                      final next = !iso.pinExitIp;
                      if (strict != null) {
                        unawaited(strict.setPinExitIp(next));
                      } else {
                        unawaited(
                          settingsCtrl.setStrictIsolationSettings(
                            iso.copyWith(pinExitIp: next),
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
              SettingsRow(
                leading: SettingsIconBadge(
                  icon: Icons.hub_outlined,
                  active: effectiveIpv6,
                ),
                title: l10n.settingsIpv6Title,
                subtitle: state.ipv6Hint(l10n),
                toggled: effectiveIpv6,
                enabled: !state.ipv6Locked,
                trailing: ExcludeFocus(
                  child: ExcludeSemantics(
                    child: AppSwitch(
                      value: effectiveIpv6,
                      enabled: !state.ipv6Locked,
                    ),
                  ),
                ),
                onTap: state.ipv6Locked
                    ? null
                    : () => unawaited(
                          settingsCtrl.setIpv6Enabled(
                            !settingsCtrl.ipv6Enabled,
                          ),
                        ),
              ),
            ],
          ),
        ),
      ],
    );
  }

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

  static String _groupSummary(
    AppLocalizations l10n, {
    required bool strictOn,
    required bool killSwitchOn,
  }) {
    // Полная защита уже включает блокировку сети — не дублируем её в сводке.
    if (strictOn) return l10n.protectionSummaryStrict;
    if (killSwitchOn) return UxTerminologyTranslator.killSwitchTitle(l10n);
    return l10n.protectionSummaryNormal;
  }
}
