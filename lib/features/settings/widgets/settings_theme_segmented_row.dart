import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import 'settings_segmented_row.dart';

/// Инлайн сегментный переключатель темы оформления.
///
/// Переключает [AppThemeMode] в 1 тап без модальных окон и гармошек,
/// предоставляя тактильный виброотклик и плавную анимацию плашки.
class SettingsThemeSegmentedRow extends StatelessWidget {
  /// Создаёт ряд переключения темы.
  const SettingsThemeSegmentedRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final themeCtrl = context.watch<ThemeController>();

    return SettingsSegmentedRow(
      icon: Icons.palette_outlined,
      iconColor: AppColors.accentCool,
      label: l10n.settingsThemeLabel,
      options: [
        SettingsSegmentedOption(
          label: l10n.themeModeLight,
          icon: Icons.light_mode_outlined,
          selected: themeCtrl.themeMode == AppThemeMode.light,
          onTap: () => _select(themeCtrl, AppThemeMode.light),
        ),
        SettingsSegmentedOption(
          label: l10n.themeModeDark,
          icon: Icons.dark_mode_outlined,
          selected: themeCtrl.themeMode == AppThemeMode.dark,
          onTap: () => _select(themeCtrl, AppThemeMode.dark),
        ),
        SettingsSegmentedOption(
          label: l10n.themeModeSystem,
          icon: Icons.brightness_auto_outlined,
          selected: themeCtrl.themeMode == AppThemeMode.system,
          onTap: () => _select(themeCtrl, AppThemeMode.system),
        ),
      ],
    );
  }

  void _select(ThemeController controller, AppThemeMode mode) {
    if (controller.themeMode == mode) return;
    HapticFeedback.selectionClick();
    controller.setThemeMode(mode);
  }
}
