/// Построитель секций `dns` и `route` конфигурации sing-box 1.12+.
///
/// - 3-слойный приоритет: пользователь → сеть → пакеты/.srs → `route.final`;
/// - Split-DNS: `direct` — локальный `bootstrap-dns`, `proxy` — DoH `remote-dns`.
library;

import 'dart:io' show Platform;

import 'package:meta/meta.dart';

import '../../../core/constants/strict_isolation_constants.dart';
import '../../split_tunnel/models/routing_mode.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/rule_action.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../../split_tunnel/services/rule_engine.dart';
import '../models/local_rule_set_ref.dart';
import '../models/pinned_exit.dart';
import 'singbox_bootstrap_resolver.dart';
import 'singbox_dns_rules_builder.dart';
import 'singbox_layer_order.dart';
import 'singbox_routing_rules.dart';

/// Чистый построитель DNS и Route секций sing-box 1.12+.
class SingBoxRoutingBuilder {
  const SingBoxRoutingBuilder._();

  /// Подмена флага Android только для кросс-платформенных тестов правил `package_name`.
  @visibleForTesting
  static bool? isAndroidOverrideForTesting;

  /// Подмена флага desktop только для кросс-платформенных тестов правил процессов.
  @visibleForTesting
  static bool? isDesktopOverrideForTesting;

  static bool get _isAndroid =>
      isAndroidOverrideForTesting ?? Platform.isAndroid;

  static bool get _isDesktop {
    final override = isDesktopOverrideForTesting;
    if (override != null) return override;
    if (isAndroidOverrideForTesting == true) return false;
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }

  /// Системные правила маршрутизации (инвариант, нельзя менять порядок).
  static const List<Map<String, dynamic>> _baseRouteRules = [
    {'action': 'sniff'},
    {'protocol': 'dns', 'action': 'hijack-dns'},
    {
      'ip_cidr': ['224.0.0.0/4', 'ff00::/8'],
      'action': 'reject',
    },
  ];

  /// Блокировка STUN там, где маршрут по умолчанию уходит мимо VPN.
  static const Map<String, dynamic> _stunRejectRule = {
    'protocol': 'stun',
    'action': 'reject',
  };

  /// Усиленная блокировка стандартных UDP-портов STUN/TURN в строгой изоляции.
  static const List<Map<String, dynamic>> _stunPortRejectRules = [
    {
      'network': 'udp',
      'port': StrictIsolationConstants.stunTurnPorts,
      'action': 'reject',
    },
    {
      'network': 'udp',
      'port_range': StrictIsolationConstants.stunTurnPortRanges,
      'action': 'reject',
    },
  ];

  /// Строит секцию `dns` с основным и резервным резолвером и Split-DNS.
  ///
  /// На Android [RuleType.app] (`package_name`) также учитывается на этапе DNS
  /// (работает для приложений с собственными сокетами; приложения на системном
  /// `netd` на ряде сборок ОС атрибутируются UID 0).
  static Map<String, dynamic> buildDnsConfig({
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    List<PinnedExit> pinnedExits = const <PinnedExit>[],
    String? mainNodeId,
  }) =>
      SingBoxDnsRulesBuilder.buildDnsConfig(
        routing: routing,
        splitRules: splitRules,
        ruleSets: ruleSets,
        pinnedExits: pinnedExits,
        mainNodeId: mainNodeId,
        android: _isAndroid,
        desktop: _isDesktop,
      );

  /// Строит секцию `route` с 3-слойным приоритетом и `.srs` rule_set.
  static Map<String, dynamic> buildRouteConfig({
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    List<PinnedExit> pinnedExits = const <PinnedExit>[],
    String? mainNodeId,
    List<Map<String, dynamic>> moduleBypassRules = const [],
  }) {
    final mode = routing?.mode ?? RoutingMode.global;
    final bypassLocal = routing?.bypassLocalNetwork ?? false;
    final strictIsolation = routing?.strictIsolation ?? false;
    final usableExits = strictIsolation
        ? const <PinnedExit>[]
        : PinnedExit.supported(pinnedExits);
    final exitTags = PinnedExit.tags(
      mainNodeId: strictIsolation ? null : mainNodeId,
      exits: usableExits,
    );
    final userRules = SingBoxRoutingRules.effectiveRules(
      SingBoxRoutingRules.platformSupportedRules(
        routing != null ? routing.userRules : splitRules,
        android: _isAndroid,
        desktop: _isDesktop,
      ),
      strictIsolation: strictIsolation,
    );
    final packRules = SingBoxRoutingRules.platformSupportedRules(
      routing != null ? routing.packRules : const <SplitRule>[],
      android: _isAndroid,
      desktop: _isDesktop,
    );
    final allRuleSets = SingBoxRoutingRules.mergeRuleSets(routing, ruleSets);
    final effectiveExtra = SingBoxRoutingRules.extraUserRules(
      routing: routing,
      splitRules: splitRules,
      userRules: userRules,
      packRules: packRules,
      strictIsolation: strictIsolation,
      android: _isAndroid,
      desktop: _isDesktop,
    );

    final bypassDomains = RuleEngine.normalizedBypassDomains(routing);
    final blockStun = routing?.blockStun ?? true;
    final blockStunPorts = routing?.blockStunPorts ?? false;
    final ipv6Enabled = routing?.ipv6Enabled ?? false;
    // STUN отсекаем только в selective и строгой изоляции: в global/smart
    // он идёт через туннель и нужен звонкам Telegram (tgcalls v2).
    final rejectStun =
        blockStun && (strictIsolation || mode == RoutingMode.selective);
    // Слой 2: инлайн-правила и .srs сортируются вместе block → proxy → direct.
    final layer2Inline = SingBoxLayerOrder.byAction(
      [...packRules, ...effectiveExtra],
      (rule) => rule.action,
    );
    final inline = RuleEngine.buildInlineLayers(
      userRules,
      layer2Inline,
      exitTags: exitTags,
    );
    final layer1InlineJson = inline.layer1;
    final layer2InlineJson = inline.layer2;
    final orderedRefs = SingBoxLayerOrder.byAction(
      allRuleSets,
      (ref) => ref.action,
    );
    final layer2Rules = <Map<String, dynamic>>[];
    for (final rank in const [0, 1, 2]) {
      layer2Rules.addAll(
        layer2InlineJson
            .where((rule) => SingBoxLayerOrder.jsonRuleRank(rule) == rank),
      );
      for (final ref in orderedRefs) {
        if (SingBoxLayerOrder.actionRank(ref.action) != rank) continue;
        // Для сайтов и `.srs` «Через сервер…» не поддерживается: такой
        // набор не должен попасть в конфиг как невалидный outbound.
        if (ref.action == RuleAction.server) continue;
        layer2Rules.add({
          'rule_set': ref.tag,
          if (ref.action == RuleAction.block)
            'action': 'reject'
          else
            'outbound': ref.action.outboundTag,
        });
      }
    }
    final rules = <Map<String, dynamic>>[
      // Sniff → bypass только процессов модулей → hijack-dns/multicast:
      // DNS sidecar идёт напрямую, но DNS и запросы самого Fetu перехватывает VPN.
      _baseRouteRules.first,
      ...moduleBypassRules,
      ..._baseRouteRules.skip(1),
      if (rejectStun) _stunRejectRule,
      if (blockStunPorts) ..._stunPortRejectRules,
      if (strictIsolation && !ipv6Enabled)
        const {
          'ip_cidr': ['::/0'],
          'action': 'reject',
        },
      // Домены подписки идут напрямую, чтобы обновление не ломалось через туннель.
      if (bypassDomains.isNotEmpty)
        {'domain_suffix': bypassDomains, 'outbound': 'direct'},
      if (!bypassLocal &&
          (strictIsolation || (routing?.blockLocalNetwork ?? false)))
        const {'ip_is_private': true, 'action': 'reject'},
      // Слой 1 (высший приоритет): личные правила пользователя.
      ...layer1InlineJson,
      if (bypassLocal) const {'ip_is_private': true, 'outbound': 'direct'},
      ...layer2Rules,
    ];
    return {
      'rules': rules,
      if (orderedRefs.isNotEmpty)
        'rule_set': [
          for (final ref in orderedRefs)
            {
              'type': 'local',
              'tag': ref.tag,
              'format': 'binary',
              'path': ref.path,
            },
        ],
      // Слой 3: действие по умолчанию зависит от выбранного RoutingMode.
      'final': mode.finalOutboundTag,
      'auto_detect_interface': true,
      'default_domain_resolver': SingBoxBootstrapResolver.resolverTag(routing),
    };
  }
}
