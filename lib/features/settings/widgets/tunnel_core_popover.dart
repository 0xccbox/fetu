import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/tunnel_core.dart';
import '../controllers/settings_controller.dart';

/// Открывает мини-окно выбора ядра туннеля рядом с [anchor].
///
/// Один тап по варианту применяет ядро и закрывает окно; само ядро меняется
/// при следующем подключении — текущий туннель не рвём.
Future<void> showTunnelCorePopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsTunnelCoreTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(TunnelCore.values.length),
    builder: (_) => const _TunnelCoreOptions(),
  );
}

/// Варианты ядра; sing-box — основной, shoes — эксперимент с честными ограничениями.
class _TunnelCoreOptions extends StatelessWidget {
  const _TunnelCoreOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SettingsController>();
    final current = controller.effectiveTunnelCore;

    void select(TunnelCore core) {
      if (current != core) controller.setTunnelCore(core);
      Navigator.pop(context);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.option(
          icon: Icons.shield_outlined,
          title: l10n.settingsTunnelCoreSingBox,
          hint: l10n.settingsTunnelCoreRestartNeeded,
          checked: current == TunnelCore.singBox,
          autofocus: current == TunnelCore.singBox,
          cascadeIndex: 0,
          onTap: () => select(TunnelCore.singBox),
        ),
        PopoverTile.option(
          icon: Icons.science_outlined,
          title: l10n.settingsTunnelCoreShoes,
          hint: TunnelCore.isShoesDesktopPlatform
              ? l10n.settingsTunnelCoreShoesDesktopHint
              : l10n.settingsTunnelCoreShoesHint,
          checked: current == TunnelCore.shoes,
          autofocus: current == TunnelCore.shoes,
          cascadeIndex: 1,
          onTap: () => select(TunnelCore.shoes),
        ),
      ],
    );
  }
}
