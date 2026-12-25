import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/split_tunnel_controller.dart';
import '../models/routing_pack.dart';
import '../services/regional_pack_catalog.dart';
import '../services/ruleset_catalog_helper.dart';
import '../services/russian_apps_bypass.dart';
import 'pack_sources_summary.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';
import 'rule_l10n.dart';

/// Единый переключатель «Местные сайты и приложения — без VPN» для региона.
///
/// Сверху показывает только статус и число приложений, чтобы не перекрывать
/// список правил; описание, предупреждение о видимости VPN и конкретные файлы
/// `.srs` с репозиториями раскрываются в локальном блоке «Дополнительно».
class RegionalDirectCard extends StatefulWidget {
  /// Создаёт карточку регионального прямого доступа.
  const RegionalDirectCard({
    super.key,
    required this.controller,
    this.strictIsolation = false,
  });

  /// Контроллер маршрутизации.
  final SplitTunnelController controller;

  /// Активна ли строгая изоляция (прямой обход запрещён).
  final bool strictIsolation;

  @override
  State<RegionalDirectCard> createState() => _RegionalDirectCardState();
}

class _RegionalDirectCardState extends State<RegionalDirectCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final strictIsolation = widget.strictIsolation;
    final l10n = AppLocalizations.of(context)!;
    final region = RuleSetCatalogHelper.effectiveCatalogRegion(
      controller.regionCode,
    );
    final pack = RegionalPackCatalog.regionalPackFor(region);
    if (pack == null) return const SizedBox.shrink();

    final enabled = controller.isPackEnabled(pack) && !strictIsolation;
    final syncing =
        controller.isSyncingGeoBases || controller.syncingGeoPackId == pack.id;
    final status = controller.syncStatusFor(pack);
    final brand = AppColors.brandFor(Theme.of(context).brightness);

    final String statusHint;
    if (!enabled) {
      statusHint = l10n.routingRegionalDirectOff;
    } else if (syncing) {
      statusHint = l10n.routingRegionalDirectDownloading;
    } else if (status == PackSyncStatus.failed) {
      statusHint = l10n.routingRegionalDirectFailed;
    } else if (status == PackSyncStatus.ready ||
        status == PackSyncStatus.lkgFallback ||
        status == PackSyncStatus.inlineOnly) {
      statusHint = l10n.routingRegionalDirectReady;
    } else {
      statusHint = l10n.routingRegionalDirectPending;
    }

    final bypassApps = !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        pack.regionCode == 'RU';
    final desc = bypassApps
        ? l10n.routingRegionalDirectDescApps
        : l10n.routingRegionalDirectDesc;
    final bypassedApps = bypassApps
        ? RussianAppsBypass.resolve(
            enabled: enabled,
            mode: controller.mode,
            isAndroid: true,
            rules: controller.rules,
          ).length
        : 0;
    final shortHint = enabled && bypassedApps > 0
        ? '$statusHint · ${l10n.routingRegionalDirectAppsCount(bypassedApps)}'
        : statusHint;
    final muted = context.palette.textSecondary;

    return RoutingSurfaceCard(
      borderColor: enabled ? brand.withValues(alpha: 0.35) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PopoverTile.toggle(
              icon: Icons.account_balance_outlined,
              title: l10n.routingRegionalDirectTitle(
                pack.regionCode.regionLabel(l10n),
              ),
              hint: shortHint,
              value: enabled,
              onChanged: strictIsolation
                  ? null
                  : (value) => applyRoutingChange(
                        context,
                        controller,
                        () => controller.setPackEnabled(pack.id, value),
                      ),
            ),
            Semantics(
              button: true,
              expanded: _expanded,
              label: l10n.settingsAdvancedDisclosure,
              excludeSemantics: true,
              onTap: () => setState(() => _expanded = !_expanded),
              child: FocusHighlightBox(
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => setState(() => _expanded = !_expanded),
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        12,
                        4,
                        8,
                        4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.settingsAdvancedDisclosure,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedRotation(
                            turns: _expanded ? 0.5 : 0,
                            duration:
                                AppMotion.resolve(context, AppMotion.medium),
                            curve: AppMotion.emphasizedCurve,
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            AppCollapse(
              expanded: _expanded,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 10, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (enabled) ...[
                      Text(
                        desc,
                        style: AppTypography.caption.copyWith(
                          color: muted,
                          height: 1.35,
                        ),
                      ),
                      if (bypassedApps > 0) ...[
                        const SizedBox(height: 3),
                        Text(
                          l10n.routingRegionalDirectVpnVisible,
                          style: AppTypography.caption.copyWith(
                            color: muted,
                            height: 1.35,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                    ],
                    PackSourcesSummary(sources: pack.effectiveRuleSetSources),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
