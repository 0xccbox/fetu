import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/app_reset_coordinator.dart';
import '../../../../core/platform/desktop_shell_channel.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../diagnostics/widgets/diagnostics_panel.dart';
import '../controllers/settings_controller.dart';
import '../models/app_language_mode.dart';
import '../widgets/app_lock_settings_group.dart';
import '../widgets/background_protection_rows.dart';
import '../widgets/desktop_integration_rows.dart';
import '../widgets/language_popover.dart';
import '../widgets/settings_connection_group.dart';
import '../widgets/settings_footer.dart';
import '../widgets/settings_group.dart';
import '../widgets/settings_popover_row.dart';
import '../widgets/settings_protection_group.dart';
import '../widgets/settings_reset_row.dart';
import '../widgets/settings_routing_tile.dart';
import '../widgets/settings_update_tile.dart';
import '../widgets/shell_access_rows.dart';
import '../widgets/theme_popover.dart';

/// Экран настроек: список свёрнутых групп.
///
/// Группы по смыслу, как в большинстве VPN-приложений: внешний вид, сеть и
/// подключение, защита и приватность, маршрутизация, система, помощь и
/// диагностика. Ниже — отдельная строка проверки обновлений и компактный
/// нижний колонтитул с версией, ядром, документами и техническими деталями.
/// Каждая группа раскрывается независимо и при открытии экрана всегда свёрнута.
/// Быстрые значения (тема, язык, режим, маршрутизация) выбираются мини-окном
/// рядом с капсулой; сложные редакторы (DNS, приложения, маршрутизация)
/// открываются своей рабочей областью. «Помощь и диагностика» раскрывается на
/// месте. Полный сброс живёт внутри группы «Система», а не отдельной карточкой.
class SettingsScreen extends StatelessWidget {
  /// Создаёт экран настроек.
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textPrimary = context.palette.textPrimary;

    final settingsView =
        context.select<SettingsController, ({AppLanguageMode language})>(
      (s) => (language: s.language),
    );
    final themeMode =
        context.select<ThemeController, AppThemeMode>((t) => t.themeMode);
    final themeLabel = themeModeLabel(l10n, themeMode);
    final languageLabel = languageModeLabel(l10n, settingsView.language);
    final isAndroid = !kIsWeb && Platform.isAndroid;
    final isDesktop = !isAndroid && DesktopShellChannel.isDesktopPlatform;

    AppResetCoordinator? resetCoordinator;
    try {
      resetCoordinator = context.watch<AppResetCoordinator>();
    } catch (_) {}

    final divider = Divider(
      height: 1,
      indent: 62,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.10),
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
                    themeLabel: themeLabel,
                    languageLabel: languageLabel,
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
  required ({AppLanguageMode language}) settingsView,
  required String themeLabel,
  required String languageLabel,
  required bool isAndroid,
  required bool isDesktop,
  required List<Widget> systemRows,
  required String systemSummary,
  required IconData systemIcon,
  required Divider divider,
}) {
  return [
    // 1. Внешний вид: тема и язык.
    SettingsGroup(
      icon: Icons.palette_outlined,
      title: l10n.settingsGroupAppearance,
      summary: '$themeLabel · $languageLabel',
      autofocus: true,
      divider: divider,
      rows: [
        SettingsPopoverRow(
          icon: Icons.brightness_6_outlined,
          title: l10n.settingsThemeLabel,
          subtitle: l10n.settingsThemeSubtitle,
          valueLabel: themeLabel,
          onOpen: showThemePopover,
        ),
        SettingsPopoverRow(
          icon: Icons.language_rounded,
          title: l10n.settingsLanguageLabel,
          subtitle: l10n.settingsLanguageSubtitle,
          valueLabel: languageLabel,
          onOpen: showLanguagePopover,
        ),
      ],
    ),

    // 2–4. Сеть, защита и отдельный экран маршрутизации.
    SettingsConnectionGroup(divider: divider),
    SettingsProtectionGroup(divider: divider),
    AppLockSettingsGroup(divider: divider),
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

    // 6. Помощь и диагностика: раскрывается на месте и сразу показывает
    // проверку соединения, состояние, отчёт и журнал.
    SettingsGroup(
      icon: Icons.help_outline_rounded,
      title: l10n.settingsSectionHelp,
      summary: l10n.settingsDiagnosticsSubtitle,
      divider: divider,
      rows: const [DiagnosticsPanel()],
    ),

    // 7. Проверка обновлений — отдельная строка без раскрытия.
    const SettingsUpdateTile(),

    // 8. Нижний колонтитул: версия и ядро (один раз), мелкие документы
    // и скрытые по умолчанию технические подробности.
    const SettingsFooter(),
  ];
}
