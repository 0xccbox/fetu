import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';

/// Открывает мини-окно настройки Kill Switch рядом с [anchor].
///
/// Переключатель меняется на месте с живым обновлением статуса на экране
/// настроек, а объяснение работы показано прямо внутри карточки.
Future<void> showKillSwitchPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsKillSwitchTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(1, extraHintLines: 5),
    builder: (_) => const _KillSwitchOptions(),
  );
}

/// Переключатель защиты от утечек; окно остаётся открытым для наглядности.
class _KillSwitchOptions extends StatelessWidget {
  const _KillSwitchOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsController>();
    StrictIsolationCoordinator? strict;
    try {
      strict = context.watch<StrictIsolationCoordinator>();
    } catch (_) {}
    final ksSupported = strict?.isKillSwitchSupported ?? true;
    final hint = settings.mode == UiExperienceMode.advanced
        ? l10n.settingsKillSwitchToggleHintAdvanced
        : l10n.settingsKillSwitchToggleHintSimple;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.toggle(
          icon: Icons.gpp_good_outlined,
          title: l10n.settingsKillSwitchToggleTitle,
          hint: hint,
          value: settings.killSwitchEnabled,
          autofocus: true,
          cascadeIndex: 0,
          onChanged: settings.setKillSwitch,
        ),
        if (settings.strictIsolationEnabled)
          PopoverTile.info(
            icon: Icons.verified_user_outlined,
            title: l10n.settingsKillSwitchForcedTitle,
            value: l10n.settingsKillSwitchForcedValue,
            highlighted: true,
            cascadeIndex: 1,
          ),
        if (!ksSupported)
          PopoverTile.info(
            icon: Icons.gpp_maybe_outlined,
            title: l10n.strictIsolationNoKillSwitchTitle,
            value: l10n.strictIsolationNoKillSwitchValue,
            highlighted: false,
            cascadeIndex: settings.strictIsolationEnabled ? 2 : 1,
          ),
      ],
    );
  }
}
