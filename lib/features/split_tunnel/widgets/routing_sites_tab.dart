import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../services/smart_service_catalog.dart';
import 'quick_site_action_card.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';
import 'site_rule_tile.dart';

/// Вкладка «Сайты»: проверить сайт, решить как он пойдёт, и список своих сайтов.
class RoutingSitesTab extends StatelessWidget {
  /// Создаёт вкладку.
  const RoutingSitesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SplitTunnelController>();
    final mySites = controller.userRules;
    final onlySelected = controller.mode == RoutingMode.selective;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoutingHint(
          onlySelected
              ? l10n.routingSitesHintOnly
              : l10n.routingSitesHintExcept,
        ),
        QuickSiteActionCard(
          onCheckRoute: controller.checkRoute,
          onAddSite: (input, action) async {
            final ok = await controller.addQuickSite(input, action);
            if (!context.mounted) return ok;
            if (ok) {
              final clean =
                  SmartServiceCatalog.extractCleanDomain(input) ?? input;
              showRoutingAdded(context, clean);
            } else {
              showRoutingErrorIfAny(context, controller);
            }
            return ok;
          },
          onPickCatalogApp: (app, action) async {
            final ok = await controller.applyServiceGroup(app, action);
            if (!context.mounted) return ok;
            if (ok) {
              showRoutingAdded(context, app.name);
            } else {
              showRoutingErrorIfAny(context, controller);
            }
            return ok;
          },
        ),
        if (mySites.isEmpty)
          RoutingEmptyHint(message: l10n.routingEmptyExceptions)
        else
          SiteRuleList(
            children: [
              for (final rule in mySites)
                SiteRuleTile(
                  key: ValueKey(rule.id),
                  rule: rule,
                  onToggle: (value) => applyRoutingChange(
                    context,
                    controller,
                    () => controller.setRuleEnabled(rule.id, value),
                  ),
                  onDelete: () => applyRoutingChange(
                    context,
                    controller,
                    () => controller.removeRule(rule.id),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
