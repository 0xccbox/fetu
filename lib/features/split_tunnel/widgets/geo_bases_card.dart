import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../services/regional_pack_catalog.dart';
import '../services/ruleset_catalog_helper.dart';
import 'routing_action_widgets.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';
import 'rule_l10n.dart';

/// Блок «Готовые геобазы · GitHub»: скачивание по одной кнопке, включение
/// скачанных списков и ручное обновление / удаление без выбора стран.
class GeoBasesSection extends StatelessWidget {
  /// Создаёт секцию готовых геобаз.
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
        if (RuleSetCatalogHelper.isCatalogPackVisibleInMode(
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
    final isSyncing = controller.isSyncingGeoBases;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoutingSectionHeader(
          l10n.routingSectionGeoBases,
          trailing: RoutingActionPill(
            label: isSyncing
                ? l10n.routingGeoDownloadingBtn
                : (summary.allReady
                    ? l10n.routingGeoUpdateBtn
                    : l10n.routingGeoDownloadBtn),
            icon: summary.allReady
                ? Icons.sync_rounded
                : Icons.cloud_download_outlined,
            busy: isSyncing,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            onPressed: () => unawaited(controller.downloadGeoBases()),
          ),
        ),
        RoutingHint(summaryText),
        RoutingSurfaceCard(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (final pack in catalogPacks)
                  _GeoBaseTile(
                    controller: controller,
                    pack: pack,
                    strictIsolation: strictIsolation,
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
    final description = pack.localizedDescription(l10n);
    final statusPill = _statusPill(l10n, downloaded, status, sizeKb);

    final downloadPill = RoutingActionPill(
      label: isBusy
          ? l10n.routingGeoDownloadingBtn
          : l10n.routingGeoSingleDownloadBtn,
      icon: Icons.cloud_download_outlined,
      busy: isBusy,
      onPressed: () => unawaited(controller.downloadGeoBasePack(pack.id)),
    );

    final icon = switch (pack.action) {
      RuleAction.block => Icons.gpp_good_rounded,
      RuleAction.direct => Icons.account_balance_outlined,
      RuleAction.proxy => Icons.public_rounded,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
        final stackDownload =
            !downloaded && (largeText || constraints.maxWidth < 260);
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
                    : () =>
                        unawaited(controller.downloadGeoBasePack(pack.id))));

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _GeoBaseRowBody(
                      icon: icon,
                      active: downloaded && enabled && !strictIsolation,
                      title: title,
                      description: description,
                      needVpnNote:
                          !downloaded && status == PackSyncStatus.failed
                              ? l10n.routingGeoNeedVpnNote
                              : null,
                      statusPill: statusPill,
                      downloaded: downloaded,
                      enabled: enabled,
                      onTap: rowTap,
                    ),
                  ),
                  if (!downloaded && !stackDownload) ...[
                    const SizedBox(width: 6),
                    downloadPill,
                  ] else if (downloaded) ...[
                    const SizedBox(width: 6),
                    ExcludeFocus(
                      excluding: strictIsolation,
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
                    ),
                  ],
                ],
              ),
              if (stackDownload)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: downloadPill,
                ),
              if (downloaded)
                RoutingCardActionBar(
                  busy: isBusy,
                  enabled: !strictIsolation,
                  refreshTooltip: l10n.routingCustomRefreshTooltip,
                  onRefresh: () =>
                      unawaited(controller.downloadGeoBasePack(pack.id)),
                  deleteTooltip: l10n.routingCustomDeleteTooltip,
                  onDelete: () => applyRoutingChange(
                    context,
                    controller,
                    () => controller.removeGeoBasePack(pack.id),
                  ),
                ),
            ],
          ),
        );
      },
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
    required this.description,
    required this.needVpnNote,
    required this.statusPill,
    required this.downloaded,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final String title;
  final String description;
  final String? needVpnNote;
  final Widget? statusPill;
  final bool downloaded;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        button: !downloaded,
        toggled: downloaded ? enabled : null,
        enabled: onTap != null,
        label: '$title. $description',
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
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              color: context.palette.textSecondary,
                            ),
                          ),
                        ],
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
