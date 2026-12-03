import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../diagnostics/controllers/diagnostics_controller.dart';
import '../../diagnostics/widgets/diagnostics_sheet.dart';
import '../../servers/controllers/network_roaming_controller.dart';
import '../../servers/widgets/network_roaming_sheet.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../split_tunnel/widgets/rule_l10n.dart';
import '../../split_tunnel/widgets/split_tunnel_sheet.dart';
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';
import '../widgets/about_app_sheet.dart';
import '../widgets/mode_selection_sheet.dart';
import '../widgets/settings_card.dart';
import '../widgets/settings_language_segmented_row.dart';
import '../widgets/settings_row.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_theme_segmented_row.dart';
import '../widgets/settings_value_pill.dart';
import '../widgets/subscription_keys_sheet.dart';

/// Систематизированный экран настроек в архитектуре иерархического минимализма:
/// - Инлайн сегментные переключатели темы и языка на месте;
/// - Все детальные экраны (Режим, Сплит-туннель, Диагностика, Ключи, О приложении)
///   раскрываются снизу в виде чистых полноразмерных шторок без Navigator.push;
/// - Семиотика: капсулы-значения (Value Pill) вместо ложных стрелок перехода `›`.
class SettingsScreen extends StatelessWidget {
  /// Создаёт экран настроек.
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final settings = context.watch<SettingsController>();
    final split = context.watch<SplitTunnelController>();
    final diag = context.watch<DiagnosticsController>();
    NetworkRoamingController? roaming;
    try {
      roaming = context.watch<NetworkRoamingController>();
    } catch (_) {}

    final modeLabel = switch (settings.mode) {
      UiExperienceMode.simple => l10n.modeSimpleTitle,
      UiExperienceMode.advanced => l10n.modeAdvancedTitle,
    };

    final splitLabel = split.mode.shortLabel(l10n);
    final roamingLabel = roaming?.isSmartRoamingEnabled ?? true
        ? l10n.networkRoamingStatusActive
        : l10n.networkRoamingStatusOff;

    final realDelay = diag.realDelayMs;
    final diagLabel = realDelay != null
        ? l10n.realDelayValue(realDelay)
        : l10n.diagnosticsTitle;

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
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 32),
          children: [
            // 1. ВНЕШНИЙ ВИД И ИНТЕРФЕЙС (Инлайн-тема + Режим работы)
            SettingsSection(title: l10n.settingsSectionInterfaceAndTheme),
            SettingsCard(
              child: Column(
                children: [
                  const SettingsThemeSegmentedRow(),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: theme.dividerColor.withOpacity(0.3),
                  ),
                  const SettingsLanguageSegmentedRow(),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: theme.dividerColor.withOpacity(0.3),
                  ),
                  SettingsRow(
                    leading: const SettingsIconBadge(
                      icon: Icons.tune_rounded,
                      color: AppColors.accentWarm,
                    ),
                    title: l10n.settingsModeLabel,
                    trailing: SettingsValuePill(
                      label: modeLabel,
                      onTap: () => showModeSelectionSheet(context),
                    ),
                    onTap: () => showModeSelectionSheet(context),
                  ),
                ],
              ),
            ),

            // 2. СЕТЬ И ПРАВИЛА (Сплит-туннель и Роуминг)
            SettingsSection(title: l10n.settingsSectionNetwork),
            SettingsCard(
              child: Column(
                children: [
                  SettingsRow(
                    leading: const SettingsIconBadge(
                      icon: Icons.alt_route_rounded,
                      color: AppColors.accentWarm,
                    ),
                    title: l10n.splitTitle,
                    subtitle: l10n.settingsSplitSubtitle,
                    trailing: SettingsValuePill(
                      label: splitLabel,
                      onTap: () => showSplitTunnelSheet(context),
                    ),
                    onTap: () => showSplitTunnelSheet(context),
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: theme.dividerColor.withOpacity(0.3),
                  ),
                  SettingsRow(
                    leading: const SettingsIconBadge(
                      icon: Icons.wifi_protected_setup_rounded,
                      color: AppColors.accentCool,
                    ),
                    title: l10n.networkRoamingTitle,
                    subtitle: l10n.networkRoamingSubtitle,
                    trailing: SettingsValuePill(
                      label: roamingLabel,
                      onTap: () => showNetworkRoamingSheet(context),
                    ),
                    onTap: () => showNetworkRoamingSheet(context),
                  ),
                ],
              ),
            ),

            // 3. ДЛЯ ПРОФИ (Диагностика и ваучеры — только в расширенном режиме)
            if (settings.mode == UiExperienceMode.advanced) ...[
              SettingsSection(title: l10n.settingsSectionAdvanced),
              SettingsCard(
                child: Column(
                  children: [
                    SettingsRow(
                      leading: const SettingsIconBadge(
                        icon: Icons.monitor_heart_outlined,
                        color: AppColors.accentCoolAlt,
                      ),
                      title: l10n.settingsDiagnosticsTitle,
                      subtitle: l10n.settingsDiagnosticsSubtitle,
                      trailing: SettingsValuePill(
                        label: diagLabel,
                        onTap: () => showDiagnosticsSheet(context),
                      ),
                      onTap: () => showDiagnosticsSheet(context),
                    ),
                    Divider(
                      height: 1,
                      indent: 56,
                      color: theme.dividerColor.withOpacity(0.3),
                    ),
                    SettingsRow(
                      leading: const SettingsIconBadge(
                        icon: Icons.key_rounded,
                        color: AppColors.protocolNaive,
                      ),
                      title: l10n.settingsSectionSubscriptionKeys,
                      subtitle: l10n.settingsKeyVerifyLabel,
                      trailing: SettingsValuePill(
                        label: 'Base64',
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
                leading: SettingsIconBadge(
                  icon: Icons.info_outline_rounded,
                  color: textSecondary,
                ),
                title: 'Fetu',
                subtitle: l10n.settingsVersion(AppConstants.appVersion),
                trailing: SettingsValuePill(
                  label: 'v${AppConstants.appVersion}',
                  onTap: () => showAboutAppSheet(context),
                ),
                onTap: () => showAboutAppSheet(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
