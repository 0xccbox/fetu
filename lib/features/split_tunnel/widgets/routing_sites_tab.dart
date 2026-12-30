import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/split_tunnel_controller.dart';
import '../models/route_check_result.dart';
import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import '../models/split_rule.dart';
import '../services/domain_matcher.dart';
import '../services/ip_matcher.dart';
import '../services/smart_search_matcher.dart';
import '../services/smart_service_catalog.dart';
import 'quick_site_action_card.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';
import 'site_rule_tile.dart';

/// Вкладка «Сайты»: единый умный поиск по 300+ популярным сайтам и ввод
/// любых доменов без `https://`, с выбором «По режиму / Напрямую / Через VPN / Блок».
class RoutingSitesTab extends StatefulWidget {
  /// Создаёт вкладку сайтов.
  const RoutingSitesTab({super.key, this.strictIsolation});

  /// Активна ли строгая изоляция (работают только `block`-правила).
  final bool? strictIsolation;

  @override
  State<RoutingSitesTab> createState() => _RoutingSitesTabState();
}

class _RoutingSitesTabState extends State<RoutingSitesTab> {
  String _query = '';

  Future<void> _setServiceAction(
    SplitTunnelController controller,
    SmartService service,
    RuleAction? action,
  ) async {
    final ok = await controller.setServiceGroupAction(service, action);
    if (!mounted) return;
    if (ok) {
      if (action != null) showRoutingAdded(context, service.name);
    } else {
      showRoutingErrorIfAny(context, controller);
    }
  }

  Future<void> _setSingleSiteAction(
    SplitTunnelController controller,
    SplitRule rule,
    RuleAction? action,
  ) async {
    final ok = await controller.setSiteAction(rule, action);
    if (!mounted) return;
    if (!ok) showRoutingErrorIfAny(context, controller);
  }

  Future<void> _addCustomSite(
    SplitTunnelController controller,
    String domainOrInput,
    RuleAction? action,
  ) async {
    if (action == null) return;
    final ok = await controller.addQuickSite(domainOrInput, action);
    if (!mounted) return;
    if (ok) {
      final clean = SmartServiceCatalog.extractCleanDomain(domainOrInput) ??
          domainOrInput;
      showRoutingAdded(context, clean);
    } else {
      showRoutingErrorIfAny(context, controller);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SplitTunnelController>();
    final strict = widget.strictIsolation ?? false;
    final effectiveMode = strict ? RoutingMode.global : controller.mode;
    final onlySelected = effectiveMode == RoutingMode.selective;

    final prepared = SmartSearchMatcher.prepare(_query);
    final grouped = _groupConfiguredSites(controller.siteRules);
    final configuredServiceIds = <String>{
      for (final item in grouped)
        if (item.service != null) item.service!.id,
    };

    final rawQuery = _query.trim();
    final customCheck =
        rawQuery.isNotEmpty ? controller.checkRoute(rawQuery) : null;
    final ipRuleInput = rawQuery.isNotEmpty && customCheck == null
        ? IpMatcher.normalizeRuleValue(rawQuery)
        : null;
    var customPreview = customCheck;
    var customTarget = customCheck?.domain;
    if (customCheck == null && ipRuleInput != null) {
      final preview = controller.checkRoute(ipRuleInput.split('/').first);
      customTarget = ipRuleInput;
      if (preview != null) {
        customPreview = RouteCheckResult(
          domain: ipRuleInput,
          action: preview.action,
          source: preview.source,
          matchedRule: preview.matchedRule,
          matchedPackId: preview.matchedPackId,
          matchedPackTitle: preview.matchedPackTitle,
        );
      }
    }
    final recognizedId = customCheck?.recognizedServiceId;

    final filteredConfigured = [
      for (final item in grouped)
        if (prepared.isEmpty ||
            _matchesConfigured(
              item,
              prepared,
              recognizedServiceId: recognizedId,
              customDomain: customCheck?.domain,
            ))
          item,
    ];

    var catalogServices = SmartServiceCatalog.search(_query, limit: 20)
        .where((s) => !configuredServiceIds.contains(s.id))
        .toList();

    if (recognizedId != null &&
        !configuredServiceIds.contains(recognizedId) &&
        !catalogServices.any((s) => s.id == recognizedId)) {
      final svc = SmartServiceCatalog.byId(recognizedId);
      if (svc != null) catalogServices = [svc, ...catalogServices];
    }

    final showCustomDomain = customPreview != null &&
        customTarget != null &&
        recognizedId == null &&
        !_alreadyConfiguredDomain(grouped, customTarget);

    final remainingCount =
        SmartServiceCatalog.all.length - SmartServiceCatalog.featured.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoutingHint(
          onlySelected
              ? l10n.routingSitesHintOnly
              : l10n.routingSitesHintExcept,
        ),
        QuickSiteActionCard(
          enabled: !strict,
          onQueryChanged: (q) => setState(() => _query = q),
        ),
        const SizedBox(height: 6),
        if (showCustomDomain) ...[
          RoutingSectionHeader(l10n.routingSitesCustomSection),
          SiteRuleList(
            children: [
              _buildCustomRuleTile(
                l10n: l10n,
                controller: controller,
                target: customTarget,
                preview: customPreview,
                effectiveMode: effectiveMode,
                strict: strict,
              ),
            ],
          ),
        ],
        if (filteredConfigured.isNotEmpty) ...[
          RoutingSectionHeader(l10n.routingAppsConfiguredSection),
          SiteRuleList(
            children: [
              for (final item in filteredConfigured)
                _buildConfiguredTile(
                  l10n: l10n,
                  controller: controller,
                  item: item,
                  mode: effectiveMode,
                  strict: strict,
                ),
            ],
          ),
        ],
        if (catalogServices.isNotEmpty) ...[
          RoutingSectionHeader(l10n.routingSitesCatalogSection),
          SiteRuleList(
            children: [
              for (final service in catalogServices)
                SiteActionTile(
                  key: ValueKey<String>('catalog:${service.id}'),
                  title: service.name,
                  subtitle: service.domains.length > 1
                      ? l10n.routingSiteGroupSub(
                          service.domains.first,
                          service.domains.length,
                        )
                      : service.domains.first,
                  action: null,
                  routingMode: effectiveMode,
                  strictIsolation: strict,
                  enabled: !strict,
                  onSelected: (action) =>
                      _setServiceAction(controller, service, action),
                ),
            ],
          ),
          if (prepared.isEmpty && remainingCount > 0)
            RoutingHint(l10n.routingSitesCatalogFooter(remainingCount)),
        ] else if (!showCustomDomain && filteredConfigured.isEmpty)
          RoutingEmptyHint(
            message: prepared.isEmpty
                ? l10n.routingEmptyExceptions
                : l10n.routingSiteNoCatalogMatch,
          ),
      ],
    );
  }

  Widget _buildCustomRuleTile({
    required AppLocalizations l10n,
    required SplitTunnelController controller,
    required String target,
    required RouteCheckResult preview,
    required RoutingMode effectiveMode,
    required bool strict,
  }) =>
      SiteActionTile(
        key: ValueKey<String>('custom:$target'),
        title: target,
        subtitle: _customCheckSubtitle(l10n, preview),
        icon: Icons.add_link_rounded,
        action: null,
        routingMode: effectiveMode,
        strictIsolation: strict,
        enabled: !strict,
        onSelected: (action) => _addCustomSite(controller, target, action),
      );

  Widget _buildConfiguredTile({
    required AppLocalizations l10n,
    required SplitTunnelController controller,
    required _ConfiguredSiteEntry item,
    required RoutingMode mode,
    required bool strict,
  }) {
    final service = item.service;
    if (service != null) {
      final editable = !strict || item.effectiveAction == RuleAction.block;
      return SiteActionTile(
        key: ValueKey<String>('svc:${service.id}'),
        title: service.name,
        subtitle: service.domains.length > 1
            ? l10n.routingSiteGroupSub(
                service.domains.first,
                service.domains.length,
              )
            : service.domains.first,
        action: item.effectiveAction,
        routingMode: mode,
        strictIsolation: strict,
        enabled: editable,
        hasConfiguredRule: true,
        onSelected: (action) => _setServiceAction(controller, service, action),
      );
    }

    final rule = item.singleRule!;
    final effectiveAction = rule.enabled ? rule.action : null;
    final editable = !strict || effectiveAction == RuleAction.block;
    return SiteActionTile(
      key: ValueKey<String>('rule:${rule.id}'),
      title: rule.pattern,
      action: effectiveAction,
      routingMode: mode,
      strictIsolation: strict,
      enabled: editable,
      hasConfiguredRule: true,
      onSelected: (action) => _setSingleSiteAction(controller, rule, action),
    );
  }

  static List<_ConfiguredSiteEntry> _groupConfiguredSites(
    List<SplitRule> rules,
  ) {
    final entries = <_ConfiguredSiteEntry>[];
    final byServiceId = <String, List<SplitRule>>{};
    final seenOrder = <String>[];

    for (final rule in rules) {
      final svcId = _serviceIdFromRule(rule);
      if (svcId != null) {
        if (!byServiceId.containsKey(svcId)) {
          byServiceId[svcId] = <SplitRule>[];
          seenOrder.add('svc:$svcId');
        }
        byServiceId[svcId]!.add(rule);
      } else {
        seenOrder.add('rule:${rule.id}');
        entries.add(_ConfiguredSiteEntry.single(rule));
      }
    }

    final serviceEntries = <String, _ConfiguredSiteEntry>{
      for (final e in byServiceId.entries)
        e.key: _ConfiguredSiteEntry.grouped(
          SmartServiceCatalog.byId(e.key)!,
          e.value,
        ),
    };

    final ordered = <_ConfiguredSiteEntry>[];
    var singleIdx = 0;
    for (final marker in seenOrder) {
      if (marker.startsWith('svc:')) {
        ordered.add(serviceEntries[marker.substring(4)]!);
      } else {
        ordered.add(entries[singleIdx++]);
      }
    }
    return ordered;
  }

  static String? _serviceIdFromRule(SplitRule rule) {
    const prefix = 'user:svc:';
    if (!rule.id.startsWith(prefix)) return null;
    final rest = rule.id.substring(prefix.length);
    final sep = rest.indexOf(':');
    if (sep <= 0) return null;
    final serviceId = rest.substring(0, sep);
    return SmartServiceCatalog.byId(serviceId) != null ? serviceId : null;
  }

  static bool _matchesConfigured(
    _ConfiguredSiteEntry item,
    PreparedSearchQuery query, {
    String? recognizedServiceId,
    String? customDomain,
  }) {
    final service = item.service;
    if (service != null) {
      if (recognizedServiceId != null && service.id == recognizedServiceId) {
        return true;
      }
      return SmartSearchMatcher.score(
            query,
            primaryTexts: [service.name, service.id, ...service.aliases],
            secondaryTexts: service.domains,
          ) >
          0;
    }
    final rule = item.singleRule!;
    if (customDomain != null &&
        DomainMatcher.matches(customDomain, rule.type, rule.pattern)) {
      return true;
    }
    return SmartSearchMatcher.score(
          query,
          primaryTexts: [rule.pattern],
        ) >
        0;
  }

  static bool _alreadyConfiguredDomain(
    List<_ConfiguredSiteEntry> items,
    String domain,
  ) {
    final target = domain.toLowerCase();
    for (final item in items) {
      final rule = item.singleRule;
      if (rule != null && rule.pattern.toLowerCase() == target) return true;
    }
    return false;
  }

  static String _customCheckSubtitle(
    AppLocalizations l10n,
    RouteCheckResult result,
  ) =>
      switch (result.action) {
        RuleAction.proxy => l10n.routingCheckResultProxy(result.domain),
        RuleAction.direct => l10n.routingCheckResultDirect(result.domain),
        RuleAction.block => l10n.routingCheckResultBlock(result.domain),
        // Для сайтов закреплённый сервер не действует — ядро блокирует запрос.
        RuleAction.server => l10n.routingCheckResultBlock(result.domain),
      };
}

class _ConfiguredSiteEntry {
  const _ConfiguredSiteEntry.grouped(this.service, this.groupRules)
      : singleRule = null;

  const _ConfiguredSiteEntry.single(this.singleRule)
      : service = null,
        groupRules = const <SplitRule>[];

  final SmartService? service;
  final List<SplitRule> groupRules;
  final SplitRule? singleRule;

  RuleAction? get effectiveAction {
    for (final r in groupRules) {
      if (r.enabled) return r.action;
    }
    return null;
  }
}
