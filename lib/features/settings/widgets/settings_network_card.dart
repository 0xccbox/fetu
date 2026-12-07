import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../servers/controllers/network_roaming_controller.dart';
import '../../servers/widgets/network_roaming_popover.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../split_tunnel/models/routing_mode.dart';
import '../../split_tunnel/widgets/app_picker_sheet.dart';
import '../../split_tunnel/widgets/rule_l10n.dart';
import '../../split_tunnel/widgets/split_tunnel_popover.dart';
import '../../subscription/models/subscription_dns.dart';
import '../controllers/settings_controller.dart';
import '../models/dns_settings.dart';
import '../models/subscription_auto_update_interval.dart';
import '../models/ui_experience_mode.dart';
import '../services/dns_l10n.dart';
import '../services/dns_resolution_service.dart';
import 'auto_connect_popover.dart';
import 'dns_settings_sheet.dart';
import 'kill_switch_popover.dart';
import 'settings_card.dart';
import 'settings_popover_row.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';
import 'strict_isolation_popover.dart';
import 'subscription_auto_update_popover.dart';

/// Карточка сетевых параметров в настройках: правила, приложения, LAN, DNS,
/// IPv6, Kill Switch, автоподключение, роуминг и автообновление подписок.
class SettingsNetworkCard extends StatelessWidget {
  /// Создаёт карточку сетевых настроек.
  const SettingsNetworkCard({
    super.key,
    required this.divider,
    this.showAndroidAppsRow,
  });

  /// Разделитель между строками карточки.
  final Widget divider;

  /// Тестовое переопределение видимости выбора приложений Android.
  final bool? showAndroidAppsRow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settingsCtrl = context.read<SettingsController>();
    final splitCtrl = context.read<SplitTunnelController>();

    final splitView = context.select<SplitTunnelController,
        ({RoutingMode mode, bool bypassLan, int appRuleCount})>(
      (s) => (
        mode: s.mode,
        bypassLan: s.bypassLocalNetwork,
        appRuleCount: s.appRules.length,
      ),
    );
    final netView = context.select<
        SettingsController,
        ({
          UiExperienceMode mode,
          DnsSettings dns,
          SubscriptionDnsConfig? subDns,
          bool killSwitch,
          bool effectiveKillSwitch,
          bool strictIsolation,
          bool blockLan,
          bool ipv6,
          bool autoLaunch,
          bool autoUntrusted,
          SubscriptionAutoUpdateInterval subAuto,
        })>(
      (s) => (
        mode: s.mode,
        dns: s.dnsSettings,
        subDns: s.activeSubscriptionDns,
        killSwitch: s.killSwitchEnabled,
        effectiveKillSwitch: s.effectiveKillSwitchEnabled,
        strictIsolation: s.strictIsolationEnabled,
        blockLan: s.strictIsolationSettings.blockLan,
        ipv6: s.ipv6Enabled,
        autoLaunch: s.autoConnectOnLaunch,
        autoUntrusted: s.autoConnectUntrustedWifi,
        subAuto: s.subscriptionAutoUpdate,
      ),
    );

    var roamingOn = true;
    try {
      roamingOn = context.select<NetworkRoamingController, bool>(
        (r) => r.isSmartRoamingEnabled,
      );
    } catch (_) {}

    final resolvedDns = DnsResolutionService.resolve(
      settings: netView.dns,
      subscriptionDns: netView.subDns,
    );
    final dnsLabel = DnsL10n.pillShortLabel(l10n, resolvedDns);
    final roamingLabel = roamingOn
        ? l10n.networkRoamingStatusActive
        : l10n.networkRoamingStatusOff;
    final autoConnectActive = netView.autoLaunch || netView.autoUntrusted;
    final showApps = showAndroidAppsRow ?? (!kIsWeb && Platform.isAndroid);

    final effectiveMode =
        netView.strictIsolation ? RoutingMode.global : splitView.mode;
    final effectiveBypassLan =
        splitView.bypassLan && !(netView.strictIsolation && netView.blockLan);
    final effectiveIpv6 = netView.ipv6 && !netView.strictIsolation;

    return SettingsCard(
      child: Column(
        children: [
          SettingsPopoverRow(
            icon: Icons.alt_route_rounded,
            title: l10n.settingsSplitTitle,
            subtitle: l10n.settingsSplitSubtitle,
            valueLabel: effectiveMode.shortLabel(l10n),
            active:
                netView.strictIsolation || effectiveMode != RoutingMode.global,
            onOpen: showSplitTunnelPopover,
          ),
          divider,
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
          divider,
          SettingsPopoverRow(
            icon: Icons.gpp_good_outlined,
            title: l10n.settingsKillSwitchTitle,
            subtitle: netView.mode == UiExperienceMode.advanced
                ? l10n.settingsKillSwitchSubtitleAdvanced
                : l10n.settingsKillSwitchSubtitleSimple,
            valueLabel: netView.effectiveKillSwitch
                ? l10n.networkRoamingStatusActive
                : l10n.networkRoamingStatusOff,
            active: netView.effectiveKillSwitch,
            onOpen: showKillSwitchPopover,
          ),
          divider,
          SettingsPopoverRow(
            icon: Icons.verified_user_outlined,
            title: l10n.settingsStrictIsolationTitle,
            subtitle: netView.mode == UiExperienceMode.advanced
                ? l10n.settingsStrictIsolationSubtitleAdvanced
                : l10n.settingsStrictIsolationSubtitleSimple,
            valueLabel: netView.strictIsolation
                ? l10n.strictIsolationStatusActive
                : l10n.strictIsolationStatusOff,
            active: netView.strictIsolation,
            onOpen: showStrictIsolationPopover,
          ),
          divider,
          SettingsPopoverRow(
            icon: Icons.bolt_rounded,
            title: l10n.settingsAutoConnectTitle,
            subtitle: l10n.settingsAutoConnectSubtitle,
            valueLabel: autoConnectValueLabel(l10n, settingsCtrl),
            active: autoConnectActive,
            onOpen: showAutoConnectPopover,
          ),
          divider,
          SettingsRow(
            leading: SettingsIconBadge(
              icon: Icons.router_outlined,
              active: effectiveBypassLan,
            ),
            title: l10n.settingsLanBypassTitle,
            subtitle: l10n.settingsLanBypassSubtitle,
            toggled: effectiveBypassLan,
            trailing: ExcludeFocus(
              child: ExcludeSemantics(
                child: AppSwitch(value: effectiveBypassLan),
              ),
            ),
            onTap: () => splitCtrl.setBypassLocalNetwork(!splitView.bypassLan),
          ),
          divider,
          SettingsRow(
            leading: SettingsIconBadge(
              icon: Icons.hub_outlined,
              active: effectiveIpv6,
            ),
            title: l10n.settingsIpv6Title,
            subtitle: netView.mode == UiExperienceMode.advanced
                ? l10n.settingsIpv6SubtitleAdvanced
                : l10n.settingsIpv6SubtitleSimple,
            toggled: effectiveIpv6,
            trailing: ExcludeFocus(
              child: ExcludeSemantics(
                child: AppSwitch(value: effectiveIpv6),
              ),
            ),
            onTap: () => settingsCtrl.setIpv6Enabled(!netView.ipv6),
          ),
          if (showApps) ...[
            divider,
            SettingsRow(
              leading: SettingsIconBadge(
                icon: Icons.apps_rounded,
                active: splitView.appRuleCount > 0,
              ),
              title: l10n.settingsAppsSplitTitle,
              subtitle: l10n.settingsAppsSplitSubtitle,
              onTap: () => showAppPickerSheet(context),
            ),
          ],
          divider,
          SettingsPopoverRow(
            icon: Icons.wifi_protected_setup_rounded,
            title: l10n.networkRoamingTitle,
            subtitle: l10n.networkRoamingSubtitle,
            valueLabel: roamingLabel,
            active: roamingOn,
            onOpen: showNetworkRoamingPopover,
          ),
          divider,
          SettingsPopoverRow(
            icon: Icons.sync_rounded,
            title: l10n.settingsSubAutoUpdateTitle,
            subtitle: l10n.settingsSubAutoUpdateSubtitle,
            valueLabel: subscriptionAutoUpdateShortLabel(l10n, netView.subAuto),
            active: netView.subAuto.isEnabled,
            onOpen: showSubscriptionAutoUpdatePopover,
          ),
        ],
      ),
    );
  }
}
