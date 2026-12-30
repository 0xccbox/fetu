import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/rule_set_source_spec.dart';
import '../services/regional_pack_catalog.dart';
import '../services/ruleset_catalog_helper.dart';
import 'pack_sources_summary.dart';
import 'routing_action_widgets.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';
import 'rule_l10n.dart';

/// Блок «Готовые списки · GitHub»: остальные (не региональные) `.srs`-пакеты
/// с конкретными файлами, компактным скачиванием и меню действий.
///
/// Региональный прямой список не дублируется здесь: им управляет единая
/// карточка региона вверху экрана маршрутизации.
class GeoBasesSection extends StatelessWidget {
  /// Создаёт секцию готовых списков.
  const GeoBasesSection({
    super.key,
    required this.controller,
    required this.strictIsolation,
  });

  /// Контроллер маршрутизации.
  final SplitTunnelController controller;

  /// Активна ли строгая изоляция (готовые обходные базы не действуют).
  final bool strictIsolation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final effectiveMode =
        strictIsolation ? RoutingMode.global : controller.mode;
    final catalogPacks = [
      for (final pack in RegionalPackCatalog.packsForRegion(
        RuleSetCatalogHelper.effectiveCatalogRegion(controller.regionCode),
      ))
        if (pack.category != RoutingPackCategory.regionalDirect &&
            RuleSetCatalogHelper.isCatalogPackVisibleInMode(
              pack,
              effectiveMode,
            ))
          pack,
    ];
    if (catalogPacks.isEmpty) return const SizedBox.shrink();

    final summary = controller.geoBasesSummary;
    final summaryText = summary.allReady
        ? l10n.routingGeoSummaryReady(summary.readyCount, summary.totalCount)
        : l10n.routingGeoSummaryNeedDownload;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoutingSectionHeader(l10n.routingSectionGeoBases),
        RoutingHint(summaryText),
        RoutingSurfaceCard(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (var i = 0; i < catalogPacks.length; i++)
                  AppStaggeredReveal(
                    index: i,
                    offset: const Offset(0, 0.05),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: 12,
                            endIndent: 12,
                            color: Theme.of(context)
                                .dividerColor
                                .withValues(alpha: 0.25),
                          ),
                        _GeoBaseTile(
                          controller: controller,
                          pack: catalogPacks[i],
                          strictIsolation: strictIsolation,
                        ),
                      ],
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

class _GeoBaseTile extends StatelessWidget {
  const _GeoBaseTile({
    required this.controller,
    required this.pack,
    required this.strictIsolation,
  });

  final SplitTunnelController controller;
  final RoutingPack pack;
  final bool strictIsolation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final downloaded = controller.isGeoPackDownloaded(pack);
    final enabled = controller.isPackEnabled(pack);
    final status = controller.syncStatusFor(pack);
    final sizeKb = controller.geoBasePackSizeKb(pack);
    final isBusy =
        controller.isSyncingGeoBases || controller.syncingGeoPackId == pack.id;
    final title = pack.localizedTitle(l10n);
    final statusPill = _statusPill(l10n, downloaded, status, sizeKb);
    final sources = pack.effectiveRuleSetSources;

    final icon = switch (pack.action) {
      RuleAction.block => Icons.gpp_good_rounded,
      RuleAction.direct => Icons.account_balance_outlined,
      RuleAction.proxy => Icons.public_rounded,
      RuleAction.server => Icons.public_rounded,
    };

    final VoidCallback? rowTap = strictIsolation
        ? null
        : (downloaded
            ? () => applyRoutingChange(
                  context,
                  controller,
                  () => controller.setPackEnabled(pack.id, !enabled),
                )
            : (isBusy
                ? null
                : () => unawaited(controller.downloadGeoBasePack(pack.id))));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _GeoBaseRowBody(
              icon: icon,
              active: downloaded && enabled && !strictIsolation,
              title: title,
              sources: sources,
              needVpnNote: !downloaded && status == PackSyncStatus.failed
                  ? l10n.routingGeoNeedVpnNote
                  : null,
              statusPill: statusPill,
              downloaded: downloaded,
              enabled: enabled,
              onTap: rowTap,
            ),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (downloaded)
                  ExcludeFocus(
                    child: ExcludeSemantics(
                      child: AppSwitch(
                        value: enabled,
                        enabled: !strictIsolation,
                        onChanged: strictIsolation
                            ? null
                            : (v) => applyRoutingChange(
                                  context,
                                  controller,
                                  () => controller.setPackEnabled(pack.id, v),
                                ),
                      ),
                    ),
                  )
                else
                  FocusHighlightBox(
                    borderRadius: BorderRadius.circular(24),
                    child: IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      tooltip: l10n.routingPackDownloadAction,
                      icon: isBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_rounded, size: 20),
                      onPressed: isBusy
                          ? null
                          : () => unawaited(
                                controller.downloadGeoBasePack(pack.id),
                              ),
                    ),
                  ),
                if (downloaded)
                  RoutingCardActionsMenu(
                    busy: isBusy,
                    enabled: !strictIsolation,
                    actionsTooltip: l10n.routingPackActionsTooltip,
                    refreshLabel: l10n.routingPackRefreshAction,
                    deleteLabel: l10n.routingPackDeleteAction,
                    onRefresh: () =>
                        unawaited(controller.downloadGeoBasePack(pack.id)),
                    onDelete: () => applyRoutingChange(
                      context,
                      controller,
                      () => controller.removeGeoBasePack(pack.id),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget? _statusPill(
    AppLocalizations l10n,
    bool downloaded,
    PackSyncStatus status,
    int? sizeKb,
  ) {
    if (!downloaded) return null;
    if (status == PackSyncStatus.lkgFallback) {
      return RoutingStatusPill(
        icon: Icons.history_rounded,
        label: l10n.routingGeoStatusLkg,
        tone: RoutingPillTone.neutral,
      );
    }
    final sizeLabel = sizeKb != null
        ? '${l10n.routingGeoStatusReady} · ${l10n.routingCustomSizeKb(sizeKb)}'
        : l10n.routingGeoStatusReady;
    return RoutingStatusPill(
      icon: Icons.check_circle_outline_rounded,
      label: sizeLabel,
      tone: RoutingPillTone.positive,
    );
  }
}

class _GeoBaseRowBody extends StatelessWidget {
  const _GeoBaseRowBody({
    required this.icon,
    required this.active,
    required this.title,
    required this.sources,
    required this.needVpnNote,
    required this.statusPill,
    required this.downloaded,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final String title;
  final List<RuleSetSourceSpec> sources;
  final String? needVpnNote;
  final Widget? statusPill;
  final bool downloaded;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sourceLabels =
        sources.map(RuleSetCatalogHelper.sourceFileLabel).join(', ');
    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        button: true,
        toggled: downloaded ? enabled : null,
        enabled: onTap != null,
        label: '$title. $sourceLabels',
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: RoutingIconBadge(icon: icon, active: active),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelMedium.copyWith(
                            color: context.palette.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        PackSourcesSummary(sources: sources),
                        if (needVpnNote != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            needVpnNote!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              color: context.palette.textSecondary,
                            ),
                          ),
                        ] else if (statusPill != null) ...[
                          const SizedBox(height: 6),
                          statusPill!,
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
