import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../settings/widgets/settings_card.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../services/regional_pack_catalog.dart';
import '../services/routing_snapshot_builder.dart';
import 'region_picker_row.dart';
import 'routing_feedback.dart';
import 'routing_pack_tile.dart';
import 'routing_section_parts.dart';

/// Вкладка «Списки»: готовые наборы сайтов провайдера и встроенные Fetu.
///
/// Показываются только списки, которые реально действуют в текущем режиме;
/// списки провайдера не пропадают, а приглушаются с пояснением.
class RoutingListsTab extends StatelessWidget {
  /// Создаёт вкладку.
  const RoutingListsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SplitTunnelController>();
    final providerPacks = controller.providerPacks;
    final catalogPacks = [
      for (final pack
          in RegionalPackCatalog.packsForRegion(controller.regionCode))
        if (_isShown(pack, controller.mode)) pack,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoutingHint(_listsHint(l10n, controller.mode)),
        if (controller.mode == RoutingMode.smart)
          RegionPickerRow(
            regionCode: controller.regionCode,
            onChanged: (code) => applyRoutingChange(
              context,
              controller,
              () => controller.setRegionCode(code),
            ),
          ),
        if (providerPacks.isNotEmpty) ...[
          RoutingSectionHeader(
            controller.providerName == null
                ? l10n.routingSectionProviderPacks
                : l10n.routingSectionProviderNamed(controller.providerName!),
          ),
          SettingsCard(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  for (final pack in providerPacks)
                    _packTile(context, controller, pack),
                ],
              ),
            ),
          ),
        ] else
          RoutingHint(l10n.routingNoProviderLists),
        if (catalogPacks.isNotEmpty) ...[
          RoutingSectionHeader(l10n.routingSectionLists),
          SettingsCard(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  for (final pack in catalogPacks)
                    _packTile(context, controller, pack),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Строка-переключатель списка с применением и показом ошибок.
  Widget _packTile(
    BuildContext context,
    SplitTunnelController controller,
    RoutingPack pack,
  ) =>
      RoutingPackTile(
        pack: pack,
        enabled: controller.isPackEnabled(pack),
        effectiveInMode: RoutingSnapshotBuilder.isActionEffectiveInMode(
          pack.action,
          controller.mode,
        ),
        onChanged: (v) => applyRoutingChange(
          context,
          controller,
          () => controller.setPackEnabled(pack.id, v),
        ),
      );

  /// Показывать ли список в режиме: только если он реально что-то делает.
  ///
  /// Встроенные списки «через VPN» (AI, видео и соцсети) нужны лишь в режиме
  /// «Только выбранное»: в остальных режимах через VPN и так идёт всё.
  static bool _isShown(RoutingPack pack, RoutingMode mode) {
    if (!RoutingSnapshotBuilder.isActionEffectiveInMode(pack.action, mode)) {
      return false;
    }
    final catalogProxy = pack.source == RoutingPackSource.catalog &&
        pack.action == RuleAction.proxy;
    return !catalogProxy || mode == RoutingMode.selective;
  }

  static String _listsHint(AppLocalizations l10n, RoutingMode mode) =>
      switch (mode) {
        RoutingMode.global => l10n.routingListsHintGlobal,
        RoutingMode.smart => l10n.routingListsHintSmart,
        RoutingMode.selective => l10n.routingListsHintSelective,
      };
}
