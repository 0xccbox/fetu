import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/app_reset_coordinator.dart';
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
import '../widgets/settings_reset_row.dart';
import '../widgets/settings_routing_tile.dart';
import '../widgets/settings_row.dart';
import '../widgets/settings_value_pill.dart';
import '../widgets/shell_access_rows.dart';
import '../widgets/theme_popover.dart';

/// Экран настроек: список свёрнутых групп.
///
/// Группы по смыслу, как в большинстве VPN-приложений: внешний вид, сеть и
/// подключение, защита и приватность, маршрутизация, система, для профи.
/// Каждая группа раскрывается независимо и при открытии экрана всегда свёрнута.
/// Быстрые значения (тема, язык, режим, маршрутизация) выбираются мини-окном
/// рядом с капсулой; подробности (DNS, приложения, диагностика) открываются
/// шторками. «О приложении» — одна строка-переход: шторка открывается сразу,
/// без промежуточного раскрытия. Полный сброс живёт внутри группы «Система»,
/// а не отдельной карточкой внизу.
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
    final themeLabel = themeModeLabel(l10n, themeMode);
    final languageLabel = languageModeLabel(l10n, settingsView.language);
    final diagLabel = realDelay != null
        ? l10n.realDelayValue(realDelay)
        : l10n.settingsActionOpen;
    final version = AppVersionResolver.version;
    final isAndroid = !kIsWeb && Platform.isAndroid;
    final isDesktop = !isAndroid && DesktopShellChannel.isDesktopPlatform;

    AppResetCoordinator? resetCoordinator;
    try {
      resetCoordinator = context.watch<AppResetCoordinator>();
    } catch (_) {}

    final divider = Divider(
      height: 1,
      indent: 62,
      color: theme.dividerColor.withOpacity(0.3),
    );

    final systemRows = <Widget>[
      if (isAndroid) ...[
        ShellAccessRows(divider: divider),
        BackgroundProtectionRows(divider: divider),
      ] else if (isDesktop)
        const DesktopIntegrationRows(),
      if (resetCoordinator != null)
        SettingsResetRow(coordinator: resetCoordinator),
    ];
    final systemSummary = isAndroid
        ? l10n.settingsGroupSystemHint
        : isDesktop
            ? l10n.settingsGroupSystemDesktopHint
            : l10n.settingsGroupSystemResetHint;
    final systemIcon = isAndroid
        ? Icons.phone_android_rounded
        : isDesktop
            ? Icons.desktop_windows_outlined
            : Icons.phone_iphone_rounded;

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
                  for (final (index, item) in _screenSections(
                    context: context,
                    l10n: l10n,
                    settingsView: settingsView,
                    modeLabel: modeLabel,
                    themeLabel: themeLabel,
                    languageLabel: languageLabel,
                    diagLabel: diagLabel,
                    realDelay: realDelay,
                    version: version,
                    isAndroid: isAndroid,
                    isDesktop: isDesktop,
                    systemRows: systemRows,
                    systemSummary: systemSummary,
                    systemIcon: systemIcon,
                    divider: divider,
                  ).indexed)
                    AppStaggeredReveal(
                      index: index,
                      offset: const Offset(0, 0.05),
                      child: item,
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

List<Widget> _screenSections({
  required BuildContext context,
  required AppLocalizations l10n,
  required ({UiExperienceMode mode, AppLanguageMode language}) settingsView,
  required String modeLabel,
  required String themeLabel,
  required String languageLabel,
  required String diagLabel,
  required int? realDelay,
  required String version,
  required bool isAndroid,
  required bool isDesktop,
  required List<Widget> systemRows,
  required String systemSummary,
  required IconData systemIcon,
  required Divider divider,
}) {
  return [
    // 1. Внешний вид: тема, язык, режим интерфейса.
    SettingsGroup(
      icon: Icons.palette_outlined,
      title: l10n.settingsGroupAppearance,
      summary: '$themeLabel · $languageLabel · $modeLabel',
      autofocus: true,
      divider: divider,
      rows: [
        SettingsPopoverRow(
          icon: Icons.brightness_6_outlined,
          title: l10n.settingsThemeLabel,
          subtitle: l10n.settingsThemeSubtitle,
          valueLabel: themeLabel,
          active: true,
          onOpen: showThemePopover,
        ),
        SettingsPopoverRow(
          icon: Icons.language_rounded,
          title: l10n.settingsLanguageLabel,
          subtitle: l10n.settingsLanguageSubtitle,
          valueLabel: languageLabel,
          active: true,
          onOpen: showLanguagePopover,
        ),
        SettingsPopoverRow(
          icon: Icons.tune_rounded,
          title: l10n.settingsModeLabel,
          subtitle: l10n.settingsModeSubtitle,
          valueLabel: modeLabel,
          active: true,
          onOpen: showModePopover,
        ),
      ],
    ),

    // 2–4. Сеть, защита и отдельный экран маршрутизации.
    SettingsConnectionGroup(divider: divider),
    SettingsProtectionGroup(divider: divider),
    const SettingsRoutingTile(),

    // 5. Система: Android — уведомления и фон; ПК — автозапуск;
    // в конце — полный сброс (раньше висел отдельной карточкой).
    if (systemRows.isNotEmpty)
      SettingsGroup(
        icon: systemIcon,
        title: l10n.settingsGroupSystem,
        summary: systemSummary,
        divider: divider,
        rows: systemRows,
      ),

    // 6. Для профи: диагностика.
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
                  icon: realDelay == null ? Icons.chevron_right_rounded : null,
                  active: realDelay != null,
                ),
              ),
            ),
            onTap: () => showDiagnosticsSheet(context),
          ),
        ],
      ),

    // 7. О приложении: одна строка-переход, шторка открывается
    // сразу по тапу — без промежуточного раскрытия группы.
    SettingsCard(
      child: SettingsRow(
        leading: const SettingsIconBadge(
          icon: Icons.info_outline_rounded,
        ),
        title: l10n.settingsSectionAbout,
        subtitle: 'Fetu · v$version', // l10n:ignore: бренд и версия
        onTap: () => showAboutAppSheet(context),
      ),
    ),
  ];
}
