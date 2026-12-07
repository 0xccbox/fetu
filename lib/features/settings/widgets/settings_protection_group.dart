import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';
import 'kill_switch_popover.dart';
import 'settings_card.dart';
import 'settings_group.dart';
import 'settings_popover_row.dart';
import 'settings_row.dart';
import 'strict_isolation_popover.dart';

/// Группа «Защита и приватность»: Kill Switch, строгая изоляция и IPv6.
class SettingsProtectionGroup extends StatelessWidget {
  /// Создаёт группу; [divider] разделяет строки внутри.
  const SettingsProtectionGroup({super.key, required this.divider});

  /// Разделитель между строками.
  final Widget divider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settingsCtrl = context.read<SettingsController>();
    final view = context.select<
        SettingsController,
        ({
          UiExperienceMode mode,
          bool effectiveKillSwitch,
          bool strictIsolation,
          bool ipv6,
        })>(
      (s) => (
        mode: s.mode,
        effectiveKillSwitch: s.effectiveKillSwitchEnabled,
        strictIsolation: s.strictIsolationEnabled,
        ipv6: s.ipv6Enabled,
      ),
    );
    final advanced = view.mode == UiExperienceMode.advanced;
    // Строгая изоляция выключает IPv6 независимо от личной настройки.
    final effectiveIpv6 = view.ipv6 && !view.strictIsolation;

    return SettingsGroup(
      icon: Icons.shield_outlined,
      title: l10n.settingsGroupProtection,
      summary: l10n.settingsGroupProtectionHint,
      divider: divider,
      rows: [
        SettingsPopoverRow(
          icon: Icons.gpp_good_outlined,
          title: l10n.settingsKillSwitchTitle,
          subtitle: advanced
              ? l10n.settingsKillSwitchSubtitleAdvanced
              : l10n.settingsKillSwitchSubtitleSimple,
          valueLabel: view.effectiveKillSwitch
              ? l10n.networkRoamingStatusActive
              : l10n.networkRoamingStatusOff,
          active: view.effectiveKillSwitch,
          onOpen: showKillSwitchPopover,
        ),
        SettingsPopoverRow(
          icon: Icons.verified_user_outlined,
          title: l10n.settingsStrictIsolationTitle,
          subtitle: advanced
              ? l10n.settingsStrictIsolationSubtitleAdvanced
              : l10n.settingsStrictIsolationSubtitleSimple,
          valueLabel: view.strictIsolation
              ? l10n.strictIsolationStatusActive
              : l10n.strictIsolationStatusOff,
          active: view.strictIsolation,
          onOpen: showStrictIsolationPopover,
        ),
        SettingsRow(
          leading: SettingsIconBadge(
            icon: Icons.hub_outlined,
            active: effectiveIpv6,
          ),
          title: l10n.settingsIpv6Title,
          subtitle: advanced
              ? l10n.settingsIpv6SubtitleAdvanced
              : l10n.settingsIpv6SubtitleSimple,
          toggled: effectiveIpv6,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(child: AppSwitch(value: effectiveIpv6)),
          ),
          onTap: () => settingsCtrl.setIpv6Enabled(!view.ipv6),
        ),
      ],
    );
  }
}
