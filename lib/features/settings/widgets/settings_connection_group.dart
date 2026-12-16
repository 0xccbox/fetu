import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../servers/controllers/network_roaming_controller.dart';
import '../../servers/models/network_kind.dart';
import '../../servers/widgets/network_roaming_popover.dart';
import '../../subscription/models/subscription_dns.dart';
import '../controllers/settings_controller.dart';
import '../models/dns_settings.dart';
import '../models/subscription_auto_update_interval.dart';
import '../services/dns_l10n.dart';
import '../services/dns_resolution_service.dart';
import 'auto_connect_popover.dart';
import 'dns_settings_sheet.dart';
import 'settings_card.dart';
import 'settings_group.dart';
import 'settings_popover_row.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';
import 'subscription_auto_update_popover.dart';

/// Группа «Сеть и подключение»: автоподключение, роуминг, DNS и автообновление
/// подписок.
class SettingsConnectionGroup extends StatelessWidget {
  /// Создаёт группу; [divider] разделяет строки внутри.
  const SettingsConnectionGroup({super.key, required this.divider});

  /// Разделитель между строками.
  final Widget divider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settingsCtrl = context.read<SettingsController>();
    final view = context.select<
        SettingsController,
        ({
          DnsSettings dns,
          SubscriptionDnsConfig? subDns,
          bool autoLaunch,
          bool autoUntrusted,
          SubscriptionAutoUpdateInterval subAuto,
        })>(
      (s) => (
        dns: s.dnsSettings,
        subDns: s.activeSubscriptionDns,
        autoLaunch: s.autoConnectOnLaunch,
        autoUntrusted: s.autoConnectUntrustedWifi,
        subAuto: s.subscriptionAutoUpdate,
      ),
    );

    var networkKind = NetworkKind.none;
    try {
      networkKind = context.select<NetworkRoamingController, NetworkKind>(
        (r) => r.currentSnapshot.kind,
      );
    } catch (_) {}
    final networkPillLabel = switch (networkKind) {
      NetworkKind.wifi => l10n.networkKindShortWifi,
      NetworkKind.cellular => l10n.networkKindShortCellular,
      NetworkKind.ethernet => l10n.networkKindShortEthernet,
      NetworkKind.other => l10n.networkKindShortOther,
      NetworkKind.none => l10n.networkKindShortNone,
    };

    final resolvedDns = DnsResolutionService.resolve(
      settings: view.dns,
      subscriptionDns: view.subDns,
    );
    final dnsLabel = DnsL10n.pillShortLabel(l10n, resolvedDns);

    return SettingsGroup(
      icon: Icons.language_rounded,
      title: l10n.settingsGroupConnection,
      summary: l10n.settingsGroupConnectionHint,
      divider: divider,
      rows: [
        SettingsPopoverRow(
          icon: Icons.bolt_rounded,
          title: l10n.settingsAutoConnectTitle,
          subtitle: l10n.settingsAutoConnectSubtitle,
          valueLabel: autoConnectValueLabel(l10n, settingsCtrl),
          active: view.autoLaunch || view.autoUntrusted,
          onOpen: showAutoConnectPopover,
        ),
        SettingsPopoverRow(
          icon: Icons.wifi_protected_setup_rounded,
          title: l10n.networkRoamingTitle,
          subtitle: l10n.networkRoamingSubtitle,
          valueLabel: networkPillLabel,
          active: networkKind != NetworkKind.none,
          onOpen: showNetworkRoamingPopover,
        ),
        SettingsRow(
          leading: const SettingsIconBadge(icon: Icons.dns_rounded),
          title: l10n.settingsDnsTitle,
          subtitle: l10n.settingsDnsSubtitle,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: SettingsValuePill(
                label: dnsLabel,
                icon: Icons.chevron_right_rounded,
                active: true,
              ),
            ),
          ),
          onTap: () => showDnsSettingsSheet(context),
        ),
        SettingsPopoverRow(
          icon: Icons.sync_rounded,
          title: l10n.settingsSubAutoUpdateTitle,
          subtitle: l10n.settingsSubAutoUpdateSubtitle,
          valueLabel: subscriptionAutoUpdateShortLabel(l10n, view.subAuto),
          active: view.subAuto.isEnabled,
          onOpen: showSubscriptionAutoUpdatePopover,
        ),
      ],
    );
  }
}
