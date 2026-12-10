import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../connection/models/tunnel_core.dart';
import '../controllers/settings_controller.dart';
import 'settings_card.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';
import 'tunnel_core_popover.dart';

/// Строка «Ядро туннеля» в группе «Для профи».
///
/// Видна только там, где нативный слой подтвердил, что второе ядро есть.
/// Значение-капсула открывает мини-окно выбора; при смене ядра показываем
/// подсказку, что применится оно при следующем подключении.
class TunnelCoreRow extends StatelessWidget {
  /// Создаёт строку выбора ядра.
  const TunnelCoreRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SettingsController>();
    final core = controller.effectiveTunnelCore;
    final label = core == TunnelCore.shoes
        ? l10n.settingsTunnelCoreShoes
        : l10n.settingsTunnelCoreSingBox;

    return SettingsRow(
      leading: const SettingsIconBadge(icon: Icons.memory_outlined),
      title: l10n.settingsTunnelCoreTitle,
      subtitle: l10n.settingsTunnelCoreSubtitle,
      trailing: ExcludeFocus(
        child: ExcludeSemantics(
          child: SettingsValuePill(
            label: label,
            icon: Icons.expand_more_rounded,
          ),
        ),
      ),
      onTap: () => showTunnelCorePopover(context),
    );
  }
}
