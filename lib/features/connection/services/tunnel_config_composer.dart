/// Снимок правил маршрутизации для генерации конфигурации туннеля.
///
/// Держит актуальные Split Tunneling / `.srs` / routing-данные и освобождает
/// [VpnConnectionService] от повторяющейся сборки конфига (AGENTS.md №1).
library;

import '../../../core/transports/transport_module_runtime.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../../subscription/models/subscription_network_hints.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import '../models/stealth_profile.dart';
import 'singbox_config_generator.dart';
import 'tunnel_module_coordinator.dart';

/// Провайдер текущих правил раздельного туннелирования.
typedef SplitRulesProvider = List<SplitRule> Function();

/// Провайдер текущих кэшированных `.srs`-наборов правил.
typedef RuleSetsProvider = List<LocalRuleSetRef> Function();

/// Провайдер полного 3-слойного снимка маршрутизации (режим, Split-DNS, пакеты).
typedef RoutingSnapshotProvider = RoutingSnapshot Function();

/// Собирает и кэширует актуальный снимок правил для генератора `sing-box`.
class TunnelConfigComposer {
  /// Создаёт композер из провайдеров правил и маршрутизации.
  TunnelConfigComposer({
    List<SplitRule> Function()? splitRulesProvider,
    List<LocalRuleSetRef> Function()? ruleSetsProvider,
    RoutingSnapshot? Function()? routingSnapshotProvider,
    this.moduleCoordinator,
  })  : _splitRulesProvider = splitRulesProvider,
        _ruleSetsProvider = ruleSetsProvider,
        _routingSnapshotProvider = routingSnapshotProvider;

  final List<SplitRule> Function()? _splitRulesProvider;
  final List<LocalRuleSetRef> Function()? _ruleSetsProvider;
  final RoutingSnapshot? Function()? _routingSnapshotProvider;

  /// Координатор внешних модулей OlcRTC/StormDNS (если зарегистрирован).
  final TunnelModuleCoordinator? moduleCoordinator;

  /// Актуальные инлайн-правила (если routing-снимок недоступен).
  List<SplitRule> splitRules = const <SplitRule>[];

  /// Активные локальные `.srs`-наборы.
  List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[];

  /// Полный 3-слойный снимок маршрутизации (приоритетнее инлайн-правил).
  RoutingSnapshot? routing;

  /// Узел, для которого идёт сборка правил (только во время [sync]).
  ServerNode? syncTarget;

  /// Подсказка провайдера для текущей сети (порт, фрагментация, отпечаток).
  NetworkHintRule? networkHint;

  /// Текущий уровень автоматического стелса (0 — выключен).
  int stealthLevel = 0;

  String? _lastAppliedConfigJson;

  /// Совпадает ли [configJson] с последней применённой в ядре конфигурацией.
  bool isUnchanged(String configJson) => _lastAppliedConfigJson == configJson;

  /// Фиксирует [configJson] как применённый в активном туннеле.
  void markApplied(String configJson) {
    _lastAppliedConfigJson = configJson;
  }

  /// Генерирует и запоминает снимок конфигурации для [node] (без броска).
  void markNodeApplied(
    ServerNode? node, {
    ServerNode? relayNode,
    int? tunMtu,
  }) {
    if (node == null) return;
    try {
      _lastAppliedConfigJson = generate(
        node,
        relayNode: relayNode,
        tunMtu: tunMtu,
      );
    } on Object {
      // Игнорируем ошибку сборки снимка; следующий reload выполнится штатно.
    }
  }

  /// Сбрасывает снимок применённой конфигурации (при отключении/сбое).
  void resetApplied() {
    _lastAppliedConfigJson = null;
  }

  /// Проверяет, поддерживается ли конфигурация [node] генератором `sing-box`.
  static bool canGenerate(ServerNode node) =>
      SingBoxConfigGenerator.canGenerate(node);

  /// Собирает JSON-конфигурацию `sing-box` из готовых списков правил.
  static String generateConfig(
    ServerNode node, {
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    RoutingSnapshot? routing,
    ServerNode? relayNode,
    int? tunMtu,
    Map<String, TransportModuleEndpoint> moduleEndpoints = const {},
    Map<String, List<String>> moduleDnsServers = const {},
  }) =>
      SingBoxConfigGenerator.generate(
        node,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        relayNode: relayNode,
        tunMtu: tunMtu,
        moduleEndpoints: moduleEndpoints,
        moduleDnsServers: moduleDnsServers,
      );

  /// Готовит модули для [node] и опционального [relayNode].
  Future<TunnelModulePreparation> prepareModulesFor(
    ServerNode node, {
    ServerNode? relayNode,
  }) {
    final coordinator = moduleCoordinator;
    if (coordinator == null) {
      return Future.value(const TunnelModulePreparation());
    }
    return coordinator.preparePair(
      decorateNode(node),
      relayNode == null ? null : decorateNode(relayNode),
    );
  }

  /// Генерирует конфигурацию, предварительно запустив нужные модули.
  Future<String> generateAsync(
    ServerNode node, {
    ServerNode? relayNode,
    int? tunMtu,
  }) async {
    final decorated = decorateNode(node);
    final decoratedRelay = relayNode == null ? null : decorateNode(relayNode);
    final preparation = await prepareModulesFor(node, relayNode: relayNode);
    return SingBoxConfigGenerator.generate(
      decorated,
      splitRules: splitRules,
      ruleSets: ruleSets,
      routing: routing,
      relayNode: decoratedRelay,
      tunMtu: tunMtu,
      moduleEndpoints: preparation.endpoints,
      moduleDnsServers: preparation.dnsServersByModule,
    );
  }

  /// Асинхронно фиксирует снимок применённой конфигурации.
  Future<void> markNodeAppliedAsync(
    ServerNode? node, {
    ServerNode? relayNode,
    int? tunMtu,
  }) async {
    if (node == null) return;
    try {
      _lastAppliedConfigJson = await generateAsync(
        node,
        relayNode: relayNode,
        tunMtu: tunMtu,
      );
    } on Object {
      // Снимок не критичен для следующего reload.
    }
  }

  /// Останавливает модули, не используемые активной парой узлов.
  Future<void> stopUnusedModules(Iterable<ServerNode?> nodes) async {
    await moduleCoordinator?.stopUnused(nodes);
  }

  /// Останавливает все внешние модули.
  Future<void> stopAllModules() async {
    await moduleCoordinator?.stopAll();
  }

  /// Максимальный бюджет старта модулей среди [nodes] (или `null`).
  Duration? maxModuleStartupBudget(Iterable<ServerNode?> nodes) =>
      moduleCoordinator?.maxStartupBudget(nodes);

  /// Обновляет снимок из провайдеров перед генерацией конфига.
  ///
  /// [target] — узел, к которому переключаются: по нему провайдер правил
  /// выбирает список провайдера (текущий узел ещё прежний).
  void sync({ServerNode? target}) {
    syncTarget = target;
    try {
      routing = _routingSnapshotProvider?.call();
    } finally {
      syncTarget = null;
    }
    splitRules = routing == null
        ? (_splitRulesProvider?.call() ?? const <SplitRule>[])
        : const <SplitRule>[];
    ruleSets = routing == null
        ? (_ruleSetsProvider?.call() ?? const <LocalRuleSetRef>[])
        : const <LocalRuleSetRef>[];
  }

  /// Применяет к узлу подсказку провайдера и текущий уровень стелса.
  ServerNode decorateNode(ServerNode node) {
    final hinted = networkHint?.applyToNode(node) ?? node;
    return StealthProfile.apply(hinted, stealthLevel);
  }

  /// Генерирует JSON-конфигурацию `sing-box` для [node].
  String generate(
    ServerNode node, {
    ServerNode? relayNode,
    int? tunMtu,
    Map<String, TransportModuleEndpoint> moduleEndpoints = const {},
    Map<String, List<String>> moduleDnsServers = const {},
  }) =>
      SingBoxConfigGenerator.generate(
        decorateNode(node),
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        relayNode: relayNode == null ? null : decorateNode(relayNode),
        tunMtu: tunMtu,
        moduleEndpoints: moduleEndpoints,
        moduleDnsServers: moduleDnsServers,
      );
}
