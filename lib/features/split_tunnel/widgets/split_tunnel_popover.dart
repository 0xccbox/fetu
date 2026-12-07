import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import 'rule_l10n.dart';
import 'split_tunnel_sheet.dart';

/// Открывает мини-окно раздельного туннелирования рядом с [anchor].
///
/// Три режима маршрутизации выбираются одним тапом (с Zero-Drop reload
/// в контроллере), а строка «Правила и сайты» открывает полную шторку.
Future<void> showSplitTunnelPopover(BuildContext anchor) async {
  final l10n = AppLocalizations.of(anchor)!;
  final openDetails = await showAnchoredPopover<bool>(
    anchor,
    title: l10n.settingsSplitTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(
      RoutingMode.values.length + 1,
      extraHintLines: 3,
    ),
    builder: (_) => const _SplitOptions(),
  );
  if (openDetails == true && anchor.mounted) {
    await showSplitTunnelSheet(anchor);
  }
}

/// Три режима маршрутизации в один тап и строка перехода к спискам и сайтам.
/// Окно закрывается с `false` при выборе режима и с `true` по ссылке на шторку.
class _SplitOptions extends StatelessWidget {
  const _SplitOptions();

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
    final controller = context.watch<SplitTunnelController>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _order.length; i++)
          PopoverTile.option(
            icon: _icon(_order[i]),
            title: _order[i].title(l10n),
            hint: _order[i].description(l10n),
            checked: controller.mode == _order[i],
            autofocus: controller.mode == _order[i],
            cascadeIndex: i,
            onTap: () {
              if (controller.mode != _order[i]) {
                controller.setRoutingMode(_order[i]);
              }
              Navigator.pop<bool>(context, false);
            },
          ),
        PopoverTile.action(
          icon: Icons.tune_rounded,
          title: l10n.popoverMoreRules,
          cascadeIndex: _order.length,
          onTap: () => Navigator.pop<bool>(context, true),
        ),
      ],
    );
  }
}
