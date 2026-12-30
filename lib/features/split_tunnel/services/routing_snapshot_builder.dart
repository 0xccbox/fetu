/// Построитель 3-слойного снимка маршрутизации [RoutingSnapshot].
///
/// Выделен из [SplitTunnelController] для соблюдения SRP (AGENTS.md #1).
library;

import '../../../core/constants/split_tunnel_constants.dart';
import '../../../core/utils/unique_id.dart';
import '../../connection/models/local_rule_set_ref.dart';
import '../../connection/models/pinned_exit.dart';
import '../../settings/models/dns_settings.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/routing_snapshot.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import 'rule_engine.dart';
import 'smart_service_catalog.dart';
import 'split_rule_budget.dart';
import 'split_rule_placement.dart';

/// Чистая сборка [RoutingSnapshot] и обновление пользовательского слоя правил.
class RoutingSnapshotBuilder {
  const RoutingSnapshotBuilder._();

  /// Проверяет, действует ли [action] в выбранном [mode].
  ///
  /// В global `proxy` дублирует выход по умолчанию, а `server` задаёт
  /// отдельный выход и потому действует.
  static bool isActionEffectiveInMode(RuleAction action, RoutingMode mode) =>
      switch (mode) {
        RoutingMode.global =>
          action == RuleAction.block || action == RuleAction.server,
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
    for (final domain in service.domains) {
      final targetId = 'user:svc:${service.id}:$domain';
      final idx = updated.indexWhere(
        (r) =>
            !r.builtin &&
            r.type == RuleType.domainSuffix &&
            r.pattern == domain,
      );
      if (idx != -1) {
        updated[idx] = SplitRule(
          id: targetId,
          type: RuleType.domainSuffix,
          pattern: domain,
          action: action,
        );
      } else {
        SplitRulePlacement.insertInPlace(
          updated,
          SplitRule(
            id: targetId,
            type: RuleType.domainSuffix,
            pattern: domain,
            action: action,
          ),
        );
      }
    }
    // Бюджет — по JSON-записям пользовательских правил (A16, B44).
    if (!SplitRuleBudget.userFits(updated)) return null;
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
    final updated = List<SplitRule>.from(current);
    SplitRulePlacement.insertInPlace(
      updated,
      SplitRule(
        id: uniqueTimestampId(
          prefix: 'user:',
          existingIds: current.map((r) => r.id),
        ),
        type: RuleType.domainSuffix,
        pattern: domain,
        action: action,
      ),
    );
    return updated;
  }

  /// Собирает [RoutingSnapshot] из личных правил, активных пакетов и `.srs`.
  ///
  /// Внутри Слоя 2 правила и `.srs` сортируются по приоритету:
  /// `block` → `proxy` → `direct`, чтобы блокировка рекламы (например `adfox.ru`)
  /// и точечные обходы не перекрывались широким региональным `direct`-набором.
  static RoutingSnapshot build({
    required RoutingMode mode,
    required bool bypassLocalNetwork,
    required bool splitDnsEnabled,
    required List<SplitRule> rules,
    required List<RoutingPack> activePacks,
    required Map<String, LocalRuleSetRef> syncedRuleSets,
    required Set<String> disabledPackIds,
    Set<String> knownPackIds = const <String>{},
    List<LocalRuleSetRef> fallbackRuleSets = const <LocalRuleSetRef>[],
    List<String> bypassDomains = const <String>[],
    List<String> captiveBypassDomains = const <String>[],
    DnsEndpoint? primaryDns,
    DnsEndpoint? fallbackDns,
    bool blockStun = true,
    bool ipv6Enabled = false,
    List<String> excludePackages = const <String>[],
    List<PinnedExit> pinnedExits = const <PinnedExit>[],
  }) {
    final userActive = rules.where((r) => r.enabled).toList();
    final orderedPacks = _orderByActionPriority(activePacks);
    final packInline = <SplitRule>[];
    final activeRefs = <LocalRuleSetRef>[];
    final seenTags = <String>{};

    // Бюджет считается по JSON-записям: process-правило с pathRegex даёт две
    // записи, поэтому счёт «по правилам» мог переполнить лимит и обрезать хвост.
    final userEntries = RuleEngine.entryCount(userActive);
    final budget = SplitTunnelConstants.maxInlineRules - userEntries;
    var packInlineEntries = 0;
    // Если старые пользовательские правила уже не помещаются (например, после
    // импорта), их хвост тоже отбрасывается при сборке конфига (A15).
    var droppedEntries = userEntries > SplitTunnelConstants.maxInlineRules
        ? userEntries - SplitTunnelConstants.maxInlineRules
        : 0;
    for (final pack in orderedPacks) {
      for (final source in pack.effectiveRuleSetSources) {
        if (!isActionEffectiveInMode(source.action, mode)) continue;
        final ref = syncedRuleSets[source.id] ?? syncedRuleSets[pack.id];
        if (ref != null &&
            isActionEffectiveInMode(ref.action, mode) &&
            seenTags.add(ref.tag)) {
          activeRefs.add(ref);
        }
      }
      for (final rule in pack.inlineRules) {
        if (!rule.enabled || !isActionEffectiveInMode(rule.action, mode)) {
          continue;
        }
        final entries = RuleEngine.entryCount([rule]);
        if (packInlineEntries + entries > budget) {
          droppedEntries += entries;
          continue;
        }
        packInline.add(rule);
        packInlineEntries += entries;
      }
    }

    for (final ref in fallbackRuleSets) {
      final packId = 'provider:${ref.tag}';
      if (disabledPackIds.contains(packId)) continue;
      if (knownPackIds.contains(packId) &&
          !orderedPacks.any((p) => p.id == packId)) {
        continue;
      }
      if (!isActionEffectiveInMode(ref.action, mode)) continue;
      if (seenTags.add(ref.tag)) activeRefs.add(ref);
    }

    return RoutingSnapshot(
      mode: mode,
      bypassLocalNetwork: bypassLocalNetwork,
      splitDnsEnabled: splitDnsEnabled,
      userRules: List.unmodifiable(userActive),
      packRules: List.unmodifiable(
        _stableSortRulesByActionPriority(packInline),
      ),
      ruleSets: List.unmodifiable(_orderRefsByActionPriority(activeRefs)),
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
      excludePackages: List.unmodifiable(excludePackages),
      pinnedExits: List.unmodifiable(pinnedExits),
      droppedInlineRules: droppedEntries,
    );
  }

  static int _actionRank(RuleAction action) => switch (action) {
        RuleAction.block => 0,
        RuleAction.proxy => 1,
        RuleAction.server => 1,
        RuleAction.direct => 2,
      };

  static List<RoutingPack> _orderByActionPriority(List<RoutingPack> packs) {
    final indexed = [for (var i = 0; i < packs.length; i++) (i, packs[i])];
    indexed.sort((a, b) {
      final rank = _actionRank(a.$2.action).compareTo(_actionRank(b.$2.action));
      return rank != 0 ? rank : a.$1.compareTo(b.$1);
    });
    return [for (final item in indexed) item.$2];
  }

  static List<LocalRuleSetRef> _orderRefsByActionPriority(
    List<LocalRuleSetRef> refs,
  ) {
    final indexed = [for (var i = 0; i < refs.length; i++) (i, refs[i])];
    indexed.sort((a, b) {
      final rank = _actionRank(a.$2.action).compareTo(_actionRank(b.$2.action));
      return rank != 0 ? rank : a.$1.compareTo(b.$1);
    });
    return [for (final item in indexed) item.$2];
  }

  static List<SplitRule> _stableSortRulesByActionPriority(
    List<SplitRule> rules,
  ) {
    final indexed = [for (var i = 0; i < rules.length; i++) (i, rules[i])];
    indexed.sort((a, b) {
      final rank = _actionRank(a.$2.action).compareTo(_actionRank(b.$2.action));
      return rank != 0 ? rank : a.$1.compareTo(b.$1);
    });
    return [for (final item in indexed) item.$2];
  }
}
