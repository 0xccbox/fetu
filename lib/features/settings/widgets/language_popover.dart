import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/app_language_mode.dart';

/// Короткое название языка для капсулы и строк мини-окна.
String languageModeLabel(AppLocalizations l10n, AppLanguageMode mode) =>
    switch (mode) {
      AppLanguageMode.system => l10n.languageSystem,
      AppLanguageMode.ru => l10n.languageRussian,
      AppLanguageMode.en => l10n.languageEnglish,
      AppLanguageMode.ur => l10n.languageUrdu,
      AppLanguageMode.tr => l10n.languageTurkish,
      AppLanguageMode.fa => l10n.languagePersian,
      AppLanguageMode.ar => l10n.languageArabic,
      AppLanguageMode.kk => l10n.languageKazakh,
    };

/// Открывает мини-окно выбора языка интерфейса рядом с [anchor].
///
/// «Система» следует за языком устройства, остальные принудительно задают
/// локаль и сохраняются в настройках. Выбор применяется сразу.
Future<void> showLanguagePopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsLanguageLabel,
    estimatedHeight:
        PopoverMetrics.estimateHeight(AppLanguageMode.values.length),
    builder: (_) => const _LanguageOptions(),
  );
}

/// Варианты языка; выбор применяется сразу и закрывает окно.
class _LanguageOptions extends StatelessWidget {
  const _LanguageOptions();

  /// Иконка варианта языка.
  static IconData _icon(AppLanguageMode mode) => switch (mode) {
        AppLanguageMode.system => Icons.brightness_auto_outlined,
        AppLanguageMode.ru ||
        AppLanguageMode.en ||
        AppLanguageMode.ur ||
        AppLanguageMode.tr ||
        AppLanguageMode.fa ||
        AppLanguageMode.ar ||
        AppLanguageMode.kk =>
          Icons.translate_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SettingsController>();
    const order = <AppLanguageMode>[
      AppLanguageMode.system,
      AppLanguageMode.ru,
      AppLanguageMode.en,
      AppLanguageMode.ur,
      AppLanguageMode.tr,
      AppLanguageMode.fa,
      AppLanguageMode.ar,
      AppLanguageMode.kk,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < order.length; i++)
          PopoverTile.option(
            icon: _icon(order[i]),
            title: languageModeLabel(l10n, order[i]),
            checked: controller.language == order[i],
            autofocus: controller.language == order[i],
            cascadeIndex: i,
            onTap: () {
              if (controller.language != order[i]) {
                controller.setLanguage(order[i]);
              }
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
