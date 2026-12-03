import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/app_language_mode.dart';
import 'settings_segmented_row.dart';

/// Инлайн сегментный переключатель языка интерфейса.
///
/// «Система» следует за языком устройства, «Русский» и «English»
/// принудительно включают нужную локаль и сохраняются в настройках.
class SettingsLanguageSegmentedRow extends StatelessWidget {
  /// Создаёт ряд переключения языка.
  const SettingsLanguageSegmentedRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsController>();

    return SettingsSegmentedRow(
      icon: Icons.language_rounded,
      iconColor: AppColors.accentCoolAlt,
      label: l10n.settingsLanguageLabel,
      options: [
        SettingsSegmentedOption(
          label: l10n.languageSystem,
          icon: Icons.brightness_auto_outlined,
          selected: settings.language == AppLanguageMode.system,
          onTap: () => _select(settings, AppLanguageMode.system),
        ),
        SettingsSegmentedOption(
          label: l10n.languageRussian,
          icon: Icons.translate_rounded,
          selected: settings.language == AppLanguageMode.ru,
          onTap: () => _select(settings, AppLanguageMode.ru),
        ),
        SettingsSegmentedOption(
          label: l10n.languageEnglish,
          icon: Icons.translate_rounded,
          selected: settings.language == AppLanguageMode.en,
          onTap: () => _select(settings, AppLanguageMode.en),
        ),
      ],
    );
  }

  void _select(SettingsController controller, AppLanguageMode language) {
    if (controller.language == language) return;
    HapticFeedback.selectionClick();
    controller.setLanguage(language);
  }
}
