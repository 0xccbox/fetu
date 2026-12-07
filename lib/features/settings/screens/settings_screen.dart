import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/platform/desktop_shell_channel.dart';
import '../../../../core/utils/app_version.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../diagnostics/controllers/diagnostics_controller.dart';
import '../../diagnostics/widgets/diagnostics_sheet.dart';
import '../controllers/settings_controller.dart';
import '../models/app_language_mode.dart';
import '../models/ui_experience_mode.dart';
import '../widgets/about_app_sheet.dart';
import '../widgets/background_protection_rows.dart';
import '../widgets/desktop_integration_rows.dart';
import '../widgets/language_popover.dart';
import '../widgets/mode_popover.dart';
import '../widgets/settings_card.dart';
import '../widgets/settings_network_card.dart';
import '../widgets/settings_popover_row.dart';
import '../widgets/settings_row.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_value_pill.dart';
import '../widgets/shell_access_rows.dart';
import '../widgets/theme_popover.dart';

/// Систематизированный экран настроек в архитектуре иерархического минимализма:
/// - Быстрые настройки раскрываются компактным мини-окном рядом с капсулой;
/// - Тумблеры сети (LAN, IPv6) переключаются в один тап;
/// - Подробности (DNS, приложения, диагностика, О приложении) —
///   полноразмерные шторки.
class SettingsScreen extends StatelessWidget {
  /// Создаёт экран настроек.
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textPrimary = context.palette.textPrimary;

    final settingsView = context.select<SettingsController,
        ({UiExperienceMode mode, AppLanguageMode language})>(
      (s) => (mode: s.mode, language: s.language),
    );
    final themeMode =
        context.select<ThemeController, AppThemeMode>((t) => t.themeMode);
    final realDelay =
        context.select<DiagnosticsController, int?>((d) => d.realDelayMs);

    final modeLabel = switch (settingsView.mode) {
      UiExperienceMode.simple => l10n.modeSimpleShort,
      UiExperienceMode.advanced => l10n.modeAdvancedShort,
    };
    final diagLabel = realDelay != null
        ? l10n.realDelayValue(realDelay)
        : l10n.settingsActionOpen;
    final version = AppVersionResolver.version;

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
                  // 1. ВНЕШНИЙ ВИД И ИНТЕРФЕЙС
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

                  // 2. СЕТЬ И ПРАВИЛА
                  SettingsSection(title: l10n.settingsSectionNetwork),
                  SettingsNetworkCard(divider: divider),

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
                      subtitle:
                          l10n.settingsVersion(AppVersionResolver.fullVersion),
                      trailing: ExcludeFocus(
                        child: ExcludeSemantics(
                          child: SettingsValuePill(
                            label: 'v$version',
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
}
