import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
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
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';
import '../widgets/about_app_sheet.dart';
import '../widgets/background_protection_rows.dart';
import '../widgets/language_popover.dart';
import '../widgets/mode_popover.dart';
import '../widgets/settings_card.dart';
import '../widgets/settings_popover_row.dart';
import '../widgets/settings_row.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_value_pill.dart';
import '../widgets/shell_access_rows.dart';
import '../widgets/subscription_auto_update_popover.dart';
import '../widgets/subscription_keys_sheet.dart';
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

    final settings = context.watch<SettingsController>();
    final themeCtrl = context.watch<ThemeController>();
    final split = context.watch<SplitTunnelController>();
    final diag = context.watch<DiagnosticsController>();
    NetworkRoamingController? roaming;
    try {
      roaming = context.watch<NetworkRoamingController>();
    } catch (_) {}

    final modeLabel = switch (settings.mode) {
      UiExperienceMode.simple => l10n.modeSimpleShort,
      UiExperienceMode.advanced => l10n.modeAdvancedShort,
    };

    final splitLabel = split.mode.shortLabel(l10n);
    final roamingOn = roaming?.isSmartRoamingEnabled ?? true;
    final roamingLabel = roamingOn
        ? l10n.networkRoamingStatusActive
        : l10n.networkRoamingStatusOff;

    final realDelay = diag.realDelayMs;
    final diagLabel = realDelay != null
        ? l10n.realDelayValue(realDelay)
        : l10n.settingsActionOpen;

    final divider = Divider(
      height: 1,
      indent: 70,
      color: theme.dividerColor.withOpacity(0.3),
    );

    return Scaffold(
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
                      valueLabel: themeModeLabel(l10n, themeCtrl.themeMode),
                      onOpen: showThemePopover,
                    ),
                    divider,
                    SettingsPopoverRow(
                      icon: Icons.language_rounded,
                      title: l10n.settingsLanguageLabel,
                      valueLabel: languageModeLabel(l10n, settings.language),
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
                      active: split.mode != RoutingMode.global,
                      onOpen: showSplitTunnelPopover,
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
                        settings.subscriptionAutoUpdate,
                      ),
                      active: settings.subscriptionAutoUpdate.isEnabled,
                      onOpen: showSubscriptionAutoUpdatePopover,
                    ),
                  ],
                ),
              ),

              if (!kIsWeb && Platform.isAndroid) ...[
                // 3. УВЕДОМЛЕНИЯ И БЫСТРЫЙ ДОСТУП (шторка VPN и плитка)
                SettingsSection(
                  title: l10n.settingsSectionNotificationsAndQuickAccess,
                ),
                SettingsCard(
                  child: ShellAccessRows(divider: divider),
                ),

                // 4. ФОНОВАЯ РАБОТА (энергосбережение и автозапуск)
                SettingsSection(title: l10n.settingsSectionBackground),
                SettingsCard(
                  child: BackgroundProtectionRows(divider: divider),
                ),
              ],

              // 3. ДЛЯ ПРОФИ (Диагностика и ключи доступа — только в расширенном режиме)
              if (settings.mode == UiExperienceMode.advanced) ...[
                SettingsSection(title: l10n.settingsSectionAdvanced),
                SettingsCard(
                  child: Column(
                    children: [
                      SettingsRow(
                        leading: SettingsIconBadge(
                          icon: Icons.monitor_heart_outlined,
                          active: realDelay != null,
                        ),
                        title: l10n.settingsDiagnosticsTitle,
                        subtitle: l10n.settingsDiagnosticsSubtitle,
                        trailing: SettingsValuePill(
                          label: diagLabel,
                          icon: realDelay == null
                              ? Icons.chevron_right_rounded
                              : null,
                          active: realDelay != null,
                          onTap: () => showDiagnosticsSheet(context),
                        ),
                        onTap: () => showDiagnosticsSheet(context),
                      ),
                      divider,
                      SettingsRow(
                        leading:
                            const SettingsIconBadge(icon: Icons.key_rounded),
                        title: l10n.settingsSectionSubscriptionKeys,
                        subtitle: l10n.settingsKeysRowSubtitle,
                        trailing: SettingsValuePill(
                          label: l10n.settingsActionConfigure,
                          icon: Icons.chevron_right_rounded,
                          onTap: () => showSubscriptionKeysSheet(context),
                        ),
                        onTap: () => showSubscriptionKeysSheet(context),
                      ),
                    ],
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
                  trailing: SettingsValuePill(
                    label: 'v${AppConstants.appVersion}',
                    icon: Icons.chevron_right_rounded,
                    onTap: () => showAboutAppSheet(context),
                  ),
                  onTap: () => showAboutAppSheet(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
