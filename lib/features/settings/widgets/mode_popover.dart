import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';

/// Открывает компактное мини-окно выбора режима интерфейса рядом с [anchor].
///
/// Один тап по варианту применяет режим и закрывает окно.
Future<void> showModePopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsModeLabel,
    estimatedHeight:
        PopoverMetrics.estimateHeight(UiExperienceMode.values.length),
    builder: (_) => const _ModeOptions(),
  );
}

/// Два варианта режима интерфейса; выбор применяется сразу и закрывает окно.
class _ModeOptions extends StatelessWidget {
  const _ModeOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SettingsController>();

    void select(UiExperienceMode mode) {
      if (controller.mode != mode) controller.setMode(mode);
      Navigator.pop(context);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.option(
          icon: Icons.sentiment_satisfied_outlined,
          title: l10n.modeSimpleTitle,
          hint: l10n.modeSimpleHint,
          checked: controller.mode == UiExperienceMode.simple,
          autofocus: controller.mode == UiExperienceMode.simple,
          cascadeIndex: 0,
          onTap: () => select(UiExperienceMode.simple),
        ),
        PopoverTile.option(
          icon: Icons.engineering_outlined,
          title: l10n.modeAdvancedTitle,
          hint: l10n.modeAdvancedHint,
          checked: controller.mode == UiExperienceMode.advanced,
          autofocus: controller.mode == UiExperienceMode.advanced,
          cascadeIndex: 1,
          onTap: () => select(UiExperienceMode.advanced),
        ),
      ],
    );
  }
}
