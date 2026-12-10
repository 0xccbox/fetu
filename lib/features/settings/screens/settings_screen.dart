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
import '../widgets/settings_connection_group.dart';
import '../widgets/settings_group.dart';
import '../widgets/settings_popover_row.dart';
import '../widgets/settings_protection_group.dart';
import '../widgets/settings_routing_tile.dart';
import '../widgets/settings_row.dart';
import '../widgets/settings_value_pill.dart';
import '../widgets/shell_access_rows.dart';
import '../widgets/theme_popover.dart';
import '../widgets/tunnel_core_row.dart';

/// Экран настроек: список свёрнутых групп.
///
/// Группы по смыслу, как в большинстве VPN-приложений: внешний вид, сеть и
/// подключение, защита и приватность, маршрутизация, система, для профи,
/// о приложении. Каждая группа раскрывается независимо и при открытии экрана
/// всегда свёрнута. Быстрые значения (тема, язык, режим, маршрутизация)
/// выбираются мини-окном рядом с капсулой; подробности (DNS, приложения,
/// диагностика, «О приложении») открываются шторками.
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
    final canSwitchTunnelCore = context.select<SettingsController, bool>(
      (controller) => controller.canSwitchTunnelCore,
    );
    final themeMode =
        context.select<ThemeController, AppThemeMode>((t) => t.themeMode);
    final realDelay =
        context.select<DiagnosticsController, int?>((d) => d.realDelayMs);

    final modeLabel = switch (settingsView.mode) {
      UiExperienceMode.simple => l10n.modeSimpleShort,
      UiExperienceMode.advanced => l10n.modeAdvancedShort,
    };
    final themeLabel = themeModeLabel(l10n, themeMode);
    final languageLabel = languageModeLabel(l10n, settingsView.language);
    final diagLabel = realDelay != null
        ? l10n.realDelayValue(realDelay)
        : l10n.settingsActionOpen;
    final version = AppVersionResolver.version;
    final isAndroid = !kIsWeb && Platform.isAndroid;
    final isDesktop = !isAndroid && DesktopShellChannel.isDesktopPlatform;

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
                  // 1. Внешний вид: тема, язык, режим интерфейса.
                  SettingsGroup(
                    icon: Icons.palette_outlined,
                    title: l10n.settingsGroupAppearance,
                    summary: '$themeLabel · $languageLabel · $modeLabel',
                    autofocus: true,
                    divider: divider,
                    rows: [
                      SettingsPopoverRow(
                        icon: Icons.palette_outlined,
                        title: l10n.settingsThemeLabel,
                        valueLabel: themeLabel,
                        onOpen: showThemePopover,
                      ),
                      SettingsPopoverRow(
                        icon: Icons.language_rounded,
                        title: l10n.settingsLanguageLabel,
                        valueLabel: languageLabel,
                        onOpen: showLanguagePopover,
                      ),
                      SettingsPopoverRow(
                        icon: Icons.tune_rounded,
                        title: l10n.settingsModeLabel,
                        valueLabel: modeLabel,
                        onOpen: showModePopover,
                      ),
                    ],
                  ),

                  // 2–4. Сеть, защита и отдельный экран маршрутизации.
                  SettingsConnectionGroup(divider: divider),
                  SettingsProtectionGroup(divider: divider),
                  const SettingsRoutingTile(),

                  // 5. Система: Android — уведомления и фон; ПК — автозапуск.
                  if (isAndroid)
                    SettingsGroup(
                      icon: Icons.phone_android_rounded,
                      title: l10n.settingsGroupSystem,
                      summary: l10n.settingsGroupSystemHint,
                      divider: divider,
                      rows: [
                        ShellAccessRows(divider: divider),
                        BackgroundProtectionRows(divider: divider),
                      ],
                    )
                  else if (isDesktop)
                    SettingsGroup(
                      icon: Icons.desktop_windows_outlined,
                      title: l10n.settingsGroupSystem,
                      summary: l10n.settingsGroupSystemDesktopHint,
                      divider: divider,
                      rows: const [DesktopIntegrationRows()],
                    ),

                  // 6. Для профи: диагностика и (если нативный слой подтвердил
                  // наличие второго ядра) ядро туннеля.
                  if (settingsView.mode == UiExperienceMode.advanced)
                    SettingsGroup(
                      icon: Icons.science_outlined,
                      title: l10n.settingsSectionAdvanced,
                      summary: l10n.settingsDiagnosticsSubtitle,
                      divider: divider,
                      rows: [
                        SettingsRow(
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
                        if (canSwitchTunnelCore) const TunnelCoreRow(),
                      ],
                    ),

                  // 7. О приложении.
                  SettingsGroup(
                    icon: Icons.info_outline_rounded,
                    title: l10n.settingsSectionAbout,
                    summary: 'Fetu · v$version', // l10n:ignore: бренд и версия
                    divider: divider,
                    rows: [
                      SettingsRow(
                        leading: const SettingsIconBadge(
                          icon: Icons.info_outline_rounded,
                        ),
                        title: 'Fetu', // l10n:ignore: название бренда
                        subtitle: l10n.settingsVersion(
                          AppVersionResolver.fullVersion,
                        ),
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
                    ],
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
