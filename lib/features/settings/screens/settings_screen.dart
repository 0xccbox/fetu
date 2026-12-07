import 'dart:async';

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/platform/desktop_shell_channel.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../diagnostics/controllers/diagnostics_controller.dart';
import '../../diagnostics/widgets/diagnostics_sheet.dart';
import '../../servers/controllers/network_roaming_controller.dart';
import '../../servers/widgets/network_roaming_popover.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../split_tunnel/models/routing_mode.dart';
import '../../split_tunnel/widgets/rule_l10n.dart';
import '../../split_tunnel/widgets/split_tunnel_popover.dart';
import '../../subscription/models/subscription_dns.dart';
import '../controllers/settings_controller.dart';
import '../models/app_language_mode.dart';
import '../models/dns_settings.dart';
import '../models/subscription_auto_update_interval.dart';
import '../models/ui_experience_mode.dart';
import '../services/dns_l10n.dart';
import '../services/dns_resolution_service.dart';
import '../widgets/about_app_sheet.dart';
import '../widgets/background_protection_rows.dart';
import '../widgets/desktop_integration_rows.dart';
import '../widgets/dns_settings_sheet.dart';
import '../widgets/language_popover.dart';
import '../widgets/mode_popover.dart';
import '../widgets/settings_card.dart';
import '../widgets/settings_popover_row.dart';
import '../widgets/settings_row.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_value_pill.dart';
import '../widgets/shell_access_rows.dart';
import '../widgets/subscription_auto_update_popover.dart';
import '../widgets/theme_popover.dart';

/// Систематизированный экран настроек в архитектуре иерархического минимализма:
/// - Инлайн сегментные переключатели темы и языка на месте;
/// - Быстрые настройки (Режим, Сплит-туннель, Роуминг, Диагностика) открываются\n///   компактным мини-окном рядом с капсулой — как выбор канала на главном экране;\n/// - Подробности (правила, история сетей, отчёт, ключи, О приложении) —\n///   полноразмерные шторки без Navigator.push;\n/// - Единый язык: серый в покое, зелёный — когда настройка включена.
class SettingsScreen extends StatelessWidget {
  /// Создаёт экран настроек.
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textPrimary = context.palette.textPrimary;

    final settingsView = context.select<
        SettingsController,
        ({
          UiExperienceMode mode,
          AppLanguageMode language,
          DnsSettings dns,
          SubscriptionDnsConfig? subDns,
          bool killSwitch,
          SubscriptionAutoUpdateInterval subAuto,
        })>(
      (s) => (
        mode: s.mode,
        language: s.language,
        dns: s.dnsSettings,
        subDns: s.activeSubscriptionDns,
        killSwitch: s.killSwitchEnabled,
        subAuto: s.subscriptionAutoUpdate,
      ),
    );
    final settings = context.read<SettingsController>();
    final themeMode =
        context.select<ThemeController, AppThemeMode>((t) => t.themeMode);
    final splitMode =
        context.select<SplitTunnelController, RoutingMode>((s) => s.mode);
    final realDelay =
        context.select<DiagnosticsController, int?>((d) => d.realDelayMs);
    var roamingOn = true;
    try {
      roamingOn = context.select<NetworkRoamingController, bool>(
        (r) => r.isSmartRoamingEnabled,
      );
    } catch (_) {}

    final modeLabel = switch (settingsView.mode) {
      UiExperienceMode.simple => l10n.modeSimpleShort,
      UiExperienceMode.advanced => l10n.modeAdvancedShort,
    };

    final splitLabel = splitMode.shortLabel(l10n);
    final resolvedDns = DnsResolutionService.resolve(
      settings: settingsView.dns,
      subscriptionDns: settingsView.subDns,
    );
    final dnsLabel = DnsL10n.activeShortLabel(l10n, resolvedDns);
    final dnsCustomized =
        settingsView.dns.presetId != DnsSettings.defaultPresetId ||
            resolvedDns.source == DnsEffectiveSource.userCustom ||
            resolvedDns.source == DnsEffectiveSource.userNextDns;
    final roamingLabel = roamingOn
        ? l10n.networkRoamingStatusActive
        : l10n.networkRoamingStatusOff;

    final diagLabel = realDelay != null
        ? l10n.realDelayValue(realDelay)
        : l10n.settingsActionOpen;

    final divider = Divider(
      height: 1,
      indent: 62,
      color: theme.dividerColor.withOpacity(0.3),
    );

    return RouteEscapeScope(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: Text(
            l10n.settingsTitle,
            style: AppTypography.h3.copyWith(
              color: textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: SafeArea(
          child: AdaptiveBody(
            child: FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 32),
                children: [
                  // 1. ВНЕШНИЙ ВИД И ИНТЕРФЕЙС (Инлайн-тема + Режим работы)
                  SettingsSection(title: l10n.settingsSectionInterfaceAndTheme),
                  SettingsCard(
                    child: Column(
                      children: [
                        SettingsPopoverRow(
                          icon: Icons.palette_outlined,
                          title: l10n.settingsThemeLabel,
                          valueLabel: themeModeLabel(l10n, themeMode),
                          autofocus: true,
                          onOpen: showThemePopover,
                        ),
                        divider,
                        SettingsPopoverRow(
                          icon: Icons.language_rounded,
                          title: l10n.settingsLanguageLabel,
                          valueLabel:
                              languageModeLabel(l10n, settingsView.language),
                          onOpen: showLanguagePopover,
                        ),
                        divider,
                        SettingsPopoverRow(
                          icon: Icons.tune_rounded,
                          title: l10n.settingsModeLabel,
                          valueLabel: modeLabel,
                          onOpen: showModePopover,
                        ),
                      ],
                    ),
                  ),

                  // 2. СЕТЬ И ПРАВИЛА (только маршрутизация и роуминг)
                  SettingsSection(title: l10n.settingsSectionNetwork),
                  SettingsCard(
                    child: Column(
                      children: [
                        SettingsPopoverRow(
                          icon: Icons.alt_route_rounded,
                          title: l10n.settingsSplitTitle,
                          subtitle: l10n.settingsSplitSubtitle,
                          valueLabel: splitLabel,
                          active: splitMode != RoutingMode.global,
                          onOpen: showSplitTunnelPopover,
                        ),
                        divider,
                        SettingsRow(
                          leading: const SettingsIconBadge(
                            icon: Icons.dns_rounded,
                          ),
                          title: l10n.settingsDnsTitle,
                          subtitle: l10n.settingsDnsSubtitle,
                          trailing: ExcludeFocus(
                            child: ExcludeSemantics(
                              child: SettingsValuePill(
                                label: dnsLabel,
                                icon: Icons.chevron_right_rounded,
                                active: dnsCustomized,
                              ),
                            ),
                          ),
                          onTap: () => showDnsSettingsSheet(context),
                        ),
                        divider,
                        Row(
                          children: [
                            Expanded(
                              child: SettingsRow(
                                leading: SettingsIconBadge(
                                  icon: Icons.gpp_good_outlined,
                                  active: settingsView.killSwitch,
                                ),
                                title: l10n.settingsKillSwitchTitle,
                                subtitle: settingsView.mode ==
                                        UiExperienceMode.advanced
                                    ? l10n.settingsKillSwitchSubtitleAdvanced
                                    : l10n.settingsKillSwitchSubtitleSimple,
                                toggled: settingsView.killSwitch,
                                trailing: ExcludeFocus(
                                  child: ExcludeSemantics(
                                    child: AppSwitch(
                                      value: settingsView.killSwitch,
                                      onChanged: null,
                                    ),
                                  ),
                                ),
                                onTap: () => settings
                                    .setKillSwitch(!settingsView.killSwitch),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FocusHighlightBox(
                                borderRadius: BorderRadius.circular(24),
                                child: IconButton(
                                  focusColor: AppColors.transparent,
                                  onPressed: () =>
                                      _showKillSwitchHelp(context, l10n),
                                  tooltip: l10n.settingsKillSwitchHelpTitle,
                                  icon: Icon(
                                    Icons.help_outline_rounded,
                                    size: 20,
                                    color: context.palette.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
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
                          valueLabel: subscriptionAutoUpdateShortLabel(
                            l10n,
                            settingsView.subAuto,
                          ),
                          active: settingsView.subAuto.isEnabled,
                          onOpen: showSubscriptionAutoUpdatePopover,
                        ),
                      ],
                    ),
                  ),

                  if (!kIsWeb && Platform.isAndroid) ...[
                    SettingsSection(
                      title: l10n.settingsSectionNotificationsAndQuickAccess,
                    ),
                    SettingsCard(child: ShellAccessRows(divider: divider)),
                    SettingsSection(title: l10n.settingsSectionBackground),
                    SettingsCard(
                      child: BackgroundProtectionRows(divider: divider),
                    ),
                  ] else if (DesktopShellChannel.isDesktopPlatform) ...[
                    SettingsSection(title: l10n.settingsSectionDesktop),
                    const SettingsCard(child: DesktopIntegrationRows()),
                  ],

                  if (settingsView.mode == UiExperienceMode.advanced) ...[
                    SettingsSection(title: l10n.settingsSectionAdvanced),
                    SettingsCard(
                      child: SettingsRow(
                        leading: const SettingsIconBadge(
                          icon: Icons.monitor_heart_outlined,
                        ),
                        title: l10n.settingsDiagnosticsTitle,
                        subtitle: l10n.settingsDiagnosticsSubtitle,
                        trailing: ExcludeFocus(
                          child: ExcludeSemantics(
                            child: SettingsValuePill(
                              label: diagLabel,
                              icon: realDelay == null
                                  ? Icons.chevron_right_rounded
                                  : null,
                              active: realDelay != null,
                            ),
                          ),
                        ),
                        onTap: () => showDiagnosticsSheet(context),
                      ),
                    ),
                  ],

                  // 4. О ПРИЛОЖЕНИИ
                  SettingsSection(title: l10n.settingsSectionAbout),
                  SettingsCard(
                    child: SettingsRow(
                      leading: const SettingsIconBadge(
                        icon: Icons.info_outline_rounded,
                      ),
                      title: 'Fetu', // l10n:ignore: название бренда
                      subtitle: l10n.settingsVersion(AppConstants.appVersion),
                      trailing: const ExcludeFocus(
                        child: ExcludeSemantics(
                          child: SettingsValuePill(
                            label: 'v${AppConstants.appVersion}',
                            icon: Icons.chevron_right_rounded,
                          ),
                        ),
                      ),
                      onTap: () => showAboutAppSheet(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showKillSwitchHelp(BuildContext context, AppLocalizations l10n) {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.settingsKillSwitchHelpTitle),
          content: Text(l10n.settingsKillSwitchHelpBody),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.homeConnectHintGotIt),
            ),
          ],
        ),
      ),
    );
  }
}
