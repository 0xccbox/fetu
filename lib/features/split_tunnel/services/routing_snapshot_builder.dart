/// Построитель 3-слойного снимка маршрутизации [RoutingSnapshot].
///
/// Выделен из [SplitTunnelController] для соблюдения SRP (AGENTS.md #1).
library;

import '../../../core/constants/split_tunnel_constants.dart';
import '../../connection/models/local_rule_set_ref.dart';
import '../../settings/models/dns_settings.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/routing_snapshot.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import 'smart_service_catalog.dart';

/// Чистая сборка [RoutingSnapshot] и обновление пользовательского слоя правил.
class RoutingSnapshotBuilder {
  const RoutingSnapshotBuilder._();

  /// Проверяет, действует ли [action] в выбранном [mode].
  static bool isActionEffectiveInMode(RuleAction action, RoutingMode mode) =>
      switch (mode) {
        RoutingMode.global => action == RuleAction.block,
        RoutingMode.smart => true,
        RoutingMode.selective => action != RuleAction.direct,
      };

  /// Добавляет или обновляет все CDN-домены [service] в пользовательском слое.
  ///
  /// Возвращает `null`, если добавление превышает лимит инлайн-правил.
  static List<SplitRule>? upsertServiceGroup(
    List<SplitRule> current,
    SmartService service,
    RuleAction action,
  ) {
    final updated = List<SplitRule>.from(current);
    var additions = 0;
    for (final domain in service.domains) {
      final idx = updated.indexWhere(
        (r) =>
            !r.builtin &&
            r.type == RuleType.domainSuffix &&
            r.pattern == domain,
      );
      if (idx != -1) {
        updated[idx] = updated[idx].copyWith(action: action, enabled: true);
      } else {
        additions++;
        updated.insert(
          0,
          SplitRule(
            id: 'user:svc:${service.id}:$domain',
            type: RuleType.domainSuffix,
            pattern: domain,
            action: action,
          ),
        );
      }
    }
    if (additions > 0 &&
        updated.where((r) => r.enabled).length >
            SplitTunnelConstants.maxInlineRules) {
      return null;
    }
    return updated;
  }

  /// Вставляет или обновляет одиночное пользовательское доменное правило (Слой 1).
  static List<SplitRule> upsertSingleDomain(
    List<SplitRule> current,
    String domain,
    RuleAction action,
  ) {
    final idx = current.indexWhere(
      (r) =>
          !r.builtin && r.type == RuleType.domainSuffix && r.pattern == domain,
    );
    if (idx != -1) {
      return [
        for (var i = 0; i < current.length; i++)
          if (i == idx)
            current[i].copyWith(action: action, enabled: true)
          else
            current[i],
      ];
    }
    return [
      SplitRule(
        id: 'user:${DateTime.now().microsecondsSinceEpoch}',
        type: RuleType.domainSuffix,
        pattern: domain,
        action: action,
      ),
      ...current,
    ];
  }

  /// Собирает [RoutingSnapshot] из личных правил, активных пакетов и `.srs`.
  static RoutingSnapshot build({
    required RoutingMode mode,
    required bool bypassLocalNetwork,
    required bool splitDnsEnabled,
    required List<SplitRule> rules,
    required List<RoutingPack> activePacks,
    required Map<String, LocalRuleSetRef> syncedRuleSets,
    required Set<String> disabledPackIds,
    List<LocalRuleSetRef> fallbackRuleSets = const <LocalRuleSetRef>[],
    List<String> bypassDomains = const <String>[],
    List<String> captiveBypassDomains = const <String>[],
    DnsEndpoint? primaryDns,
    DnsEndpoint? fallbackDns,
    bool blockStun = true,
    bool ipv6Enabled = false,
  }) {
    final userActive = rules.where((r) => r.enabled).toList();
    final packInline = <SplitRule>[];
    final activeRefs = <LocalRuleSetRef>[];
    final seenTags = <String>{};

    final budget = SplitTunnelConstants.maxInlineRules - userActive.length;
    for (final pack in activePacks) {
      if (pack.hasRemoteRuleSet) {
        final ref = syncedRuleSets[pack.id];
        if (ref != null && seenTags.add(ref.tag)) activeRefs.add(ref);
      }
      for (final rule in pack.inlineRules) {
        if (!rule.enabled) continue;
        if (packInline.length >= budget) break;
        packInline.add(rule);
      }
    }

    for (final ref in fallbackRuleSets) {
      if (disabledPackIds.contains('provider:${ref.tag}')) continue;
      if (!isActionEffectiveInMode(ref.action, mode)) continue;
      if (seenTags.add(ref.tag)) activeRefs.add(ref);
    }

    return RoutingSnapshot(
      mode: mode,
      bypassLocalNetwork: bypassLocalNetwork,
      splitDnsEnabled: splitDnsEnabled,
      userRules: List.unmodifiable(userActive),
      packRules: List.unmodifiable(packInline),
      ruleSets: List.unmodifiable(activeRefs),
      bypassDomains: List.unmodifiable([
        for (final domain in bypassDomains)
          if (domain.trim().isNotEmpty) domain.trim().toLowerCase(),
      ]),
      captiveBypassDomains: List.unmodifiable([
        for (final domain in captiveBypassDomains)
          if (domain.trim().isNotEmpty) domain.trim().toLowerCase(),
      ]),
      primaryDns: primaryDns,
      fallbackDns: fallbackDns,
      blockStun: blockStun,
      ipv6Enabled: ipv6Enabled,
    );
  }
}
