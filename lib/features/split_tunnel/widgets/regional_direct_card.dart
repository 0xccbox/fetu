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
/// Управляет и региональным прямым списком (сайты/банки), и на Android для
/// России — исключением российских приложений из туннеля. Полные списки
/// докачиваются сами после подключения VPN, а под переключателем видно, какие
/// именно файлы и из каких репозиториев скачиваются.
class RegionalDirectCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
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
    final hint = <String>[
      statusHint,
      if (enabled) desc,
      if (enabled && bypassedApps > 0)
        l10n.routingRegionalDirectAppsCount(bypassedApps),
      if (enabled && bypassedApps > 0) l10n.routingRegionalDirectVpnVisible,
    ].join('\n');

    return RoutingSurfaceCard(
      borderColor: enabled ? brand.withValues(alpha: 0.35) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PopoverTile.toggle(
              icon: Icons.account_balance_outlined,
              title: l10n.routingRegionalDirectTitle(
                pack.regionCode.regionLabel(l10n),
              ),
              hint: hint,
              value: enabled,
              onChanged: strictIsolation
                  ? null
                  : (value) => applyRoutingChange(
                        context,
                        controller,
                        () => controller.setPackEnabled(pack.id, value),
                      ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
              child: PackSourcesSummary(
                sources: pack.effectiveRuleSetSources,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
