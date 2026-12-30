import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/custom_rule_set.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../services/routing_snapshot_builder.dart';
import 'custom_ruleset_sheet.dart';
import 'routing_action_widgets.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';
import 'rule_l10n.dart';

/// Блок «Свои списки (.srs)»: пользовательские HTTPS-ссылки на геофайлы.
class CustomRuleSetsSection extends StatelessWidget {
  /// Создаёт секцию пользовательских `.srs`-ссылок.
  const CustomRuleSetsSection({
    super.key,
    required this.controller,
    required this.strictIsolation,
  });

  /// Контроллер маршрутизации.
  final SplitTunnelController controller;

  /// Активна ли строгая изоляция (работают только block-правила).
  final bool strictIsolation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final items = controller.customRuleSets;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoutingSectionHeader(l10n.routingSectionCustomLists),
        RoutingSurfaceCard(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (final (index, item) in items.indexed)
                  AppStaggeredReveal(
                    index: index,
                    offset: const Offset(0, 0.05),
                    child: _CustomRuleSetTile(
                      controller: controller,
                      item: item,
                      strictIsolation: strictIsolation,
                    ),
                  ),
                FocusHighlightBox(
                  borderRadius: BorderRadius.circular(12),
                  child: Semantics(
                    button: true,
                    label: l10n.routingCustomAddBtn,
                    excludeSemantics: true,
                    onTap: () => showAddCustomRuleSetSheet(context, controller),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          showAddCustomRuleSetSheet(context, controller),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              RoutingIconBadge(
                                icon: Icons.add_link_rounded,
                                active: items.isNotEmpty,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  l10n.routingCustomAddBtn,
                                  style: AppTypography.labelMedium.copyWith(
                                    color: brand,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: context.palette.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CustomRuleSetTile extends StatelessWidget {
  const _CustomRuleSetTile({
    required this.controller,
    required this.item,
    required this.strictIsolation,
  });

  final SplitTunnelController controller;
  final CustomRuleSet item;
  final bool strictIsolation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pack = item.toRoutingPack();
    final strictBlocked = strictIsolation && item.action != RuleAction.block;
    final effective = !strictBlocked &&
        ((!strictIsolation &&
                RoutingSnapshotBuilder.isActionEffectiveInMode(
                  item.action,
                  controller.mode,
                )) ||
            (strictIsolation && item.action == RuleAction.block));
    final status = controller.syncStatusFor(pack);
    final sizeKb = controller.customRuleSetSizeKb(item);
    final isRefreshing = controller.refreshingCustomRuleSetId == item.id;

    final statusLabel = switch (status) {
      PackSyncStatus.ready => sizeKb != null
          ? '${l10n.routingGeoStatusReady} · ${l10n.routingCustomSizeKb(sizeKb)}'
          : l10n.routingGeoStatusReady,
      PackSyncStatus.lkgFallback => l10n.routingGeoStatusLkg,
      PackSyncStatus.failed => l10n.routingCustomStatusPending,
      PackSyncStatus.pending => l10n.routingCustomStatusPending,
      PackSyncStatus.inlineOnly => l10n.routingCustomStatusPending,
    };

    final subtitleText = effective
        ? '${item.action.label(l10n)} · $statusLabel'
        : l10n.routingPackInactive;

    final icon = switch (item.action) {
      RuleAction.proxy => Icons.vpn_lock_rounded,
      RuleAction.direct => Icons.bolt_rounded,
      RuleAction.block => Icons.gpp_good_rounded,
      RuleAction.server => Icons.dns_rounded,
    };

    void toggle(bool value) => applyRoutingChange(
          context,
          controller,
          () => controller.toggleCustomRuleSet(item.id, value),
        );

    return Opacity(
      opacity: effective ? 1.0 : 0.50,
      child: ExcludeFocus(
        excluding: strictBlocked,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
          child: Row(
            children: [
              Expanded(
                child: ExcludeFocus(
                  excluding: !effective,
                  child: FocusHighlightBox(
                    borderRadius: BorderRadius.circular(12),
                    child: Semantics(
                      button: true,
                      toggled: item.enabled,
                      enabled: effective,
                      label: '${item.name}. $subtitleText',
                      excludeSemantics: true,
                      onTap: effective ? () => toggle(!item.enabled) : null,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        focusColor: AppColors.transparent,
                        onTap: effective ? () => toggle(!item.enabled) : null,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
                            child: Row(
                              children: [
                                RoutingIconBadge(
                                  icon: icon,
                                  active: effective && item.enabled,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            AppTypography.labelMedium.copyWith(
                                          color: context.palette.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        subtitleText,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.caption.copyWith(
                                          color: context.palette.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              ExcludeFocus(
                child: ExcludeSemantics(
                  child: AppSwitch(
                    value: item.enabled,
                    enabled: effective,
                    onChanged: effective ? toggle : null,
                  ),
                ),
              ),
              RoutingCardActionsMenu(
                busy: isRefreshing,
                enabled: !strictBlocked,
                actionsTooltip: l10n.routingPackActionsTooltip,
                refreshLabel: l10n.routingCustomRefreshTooltip,
                deleteLabel: l10n.routingCustomDeleteTooltip,
                onRefresh: () =>
                    unawaited(controller.refreshCustomRuleSet(item.id)),
                onDelete: () => applyRoutingChange(
                  context,
                  controller,
                  () => controller.removeCustomRuleSet(item.id),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
