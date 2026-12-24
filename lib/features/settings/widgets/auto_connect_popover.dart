import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';

/// Короткая подпись режима автоподключения для капсулы на экране настроек.
String autoConnectValueLabel(
  AppLocalizations l10n,
  SettingsController settings,
) =>
    switch ((settings.autoConnectOnLaunch, settings.autoConnectUntrustedWifi)) {
      (true, true) => l10n.settingsAutoConnectBothLabel,
      (true, false) => l10n.settingsAutoConnectOnLaunchLabel,
      (false, true) => l10n.settingsAutoConnectUntrustedLabel,
      (false, false) => l10n.settingsAutoConnectOff,
    };

/// Открывает мини-окно настройки автоподключения рядом с [anchor].
Future<void> showAutoConnectPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsAutoConnectTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(2, extraHintLines: 4),
    builder: (_) => const _AutoConnectOptions(),
  );
}

class _AutoConnectOptions extends StatelessWidget {
  const _AutoConnectOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsController>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.toggle(
          icon: Icons.bolt_rounded,
          title: l10n.settingsAutoConnectLaunchTitle,
          hint: l10n.settingsAutoConnectLaunchHint,
          value: settings.autoConnectOnLaunch,
          autofocus: true,
          cascadeIndex: 0,
          onChanged: settings.setAutoConnectOnLaunch,
        ),
        PopoverTile.toggle(
          icon: Icons.wifi_lock_rounded,
          title: l10n.settingsAutoConnectUntrustedTitle,
          hint: l10n.settingsAutoConnectUntrustedHint,
          value: settings.autoConnectUntrustedWifi,
          cascadeIndex: 1,
          onChanged: settings.setAutoConnectUntrustedWifi,
        ),
      ],
    );
  }
}
