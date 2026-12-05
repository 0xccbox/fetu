import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../../settings/widgets/settings_card.dart';
import '../models/routing_mode.dart';
import 'rule_l10n.dart';

/// 1-тап выбор режима маршрутизации (Умный / Всё через VPN / Выборочный).
///
/// Те же строки, что в мини-окне настроек: единый вид и поведение.
class RoutingModeSelector extends StatelessWidget {
  /// Создаёт селектор режима.
  const RoutingModeSelector({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  /// Текущий выбранный режим.
  final RoutingMode selected;

  /// Обработчик выбора режима.
  final ValueChanged<RoutingMode> onSelected;

  static const List<RoutingMode> _order = <RoutingMode>[
    RoutingMode.smart,
    RoutingMode.global,
    RoutingMode.selective,
  ];

  /// Иконка режима маршрутизации.
  static IconData _icon(RoutingMode mode) => switch (mode) {
        RoutingMode.smart => Icons.auto_awesome_rounded,
        RoutingMode.global => Icons.shield_rounded,
        RoutingMode.selective => Icons.checklist_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SettingsCard(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            for (final mode in _order)
              PopoverTile.option(
                icon: _icon(mode),
                title: mode.title(l10n),
                hint: mode.description(l10n),
                checked: mode == selected,
                onTap: () => onSelected(mode),
              ),
          ],
        ),
      ),
    );
  }
}
