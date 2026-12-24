import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';

/// Короткое название режима темы для капсулы и строк мини-окна.
String themeModeLabel(AppLocalizations l10n, AppThemeMode mode) =>
    switch (mode) {
      AppThemeMode.light => l10n.themeModeLight,
      AppThemeMode.dark => l10n.themeModeDark,
      AppThemeMode.system => l10n.themeModeSystem,
    };

/// Открывает мини-окно выбора темы оформления рядом с [anchor].
///
/// Один тап применяет тему сразу и закрывает окно.
Future<void> showThemePopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsThemeLabel,
    estimatedHeight: PopoverMetrics.estimateHeight(AppThemeMode.values.length),
    builder: (_) => const _ThemeOptions(),
  );
}

/// Три варианта темы; выбор применяется сразу и закрывает окно.
class _ThemeOptions extends StatelessWidget {
  const _ThemeOptions();

  /// Иконка варианта темы.
  static IconData _icon(AppThemeMode mode) => switch (mode) {
        AppThemeMode.light => Icons.light_mode_outlined,
        AppThemeMode.dark => Icons.dark_mode_outlined,
        AppThemeMode.system => Icons.brightness_auto_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<ThemeController>();
    const order = <AppThemeMode>[
      AppThemeMode.light,
      AppThemeMode.dark,
      AppThemeMode.system,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < order.length; i++)
          PopoverTile.option(
            icon: _icon(order[i]),
            title: themeModeLabel(l10n, order[i]),
            checked: controller.themeMode == order[i],
            autofocus: controller.themeMode == order[i],
            cascadeIndex: i,
            onTap: () {
              if (controller.themeMode != order[i]) {
                controller.setThemeMode(order[i]);
              }
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
