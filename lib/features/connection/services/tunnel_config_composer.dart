/// Снимок правил маршрутизации для генерации конфигурации туннеля.
///
/// Держит актуальные Split Tunneling / `.srs` / routing-данные и освобождает
/// [VpnConnectionService] от повторяющейся сборки конфига (AGENTS.md №1).
library;

import 'package:flutter/foundation.dart';

import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/rule_action.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import '../models/tun_app_filters.dart';
import '../models/tunnel_core.dart';
import '../models/tunnel_core_choice.dart';
import 'tunnel_config_router.dart';
import 'tunnel_core_selector.dart';

/// Провайдер текущих правил раздельного туннелирования.
typedef SplitRulesProvider = List<SplitRule> Function();

/// Провайдер текущих кэшированных `.srs`-наборов правил.
typedef RuleSetsProvider = List<LocalRuleSetRef> Function();

/// Провайдер полного 3-слойного снимка маршрутизации (режим, Split-DNS, пакеты).
typedef RoutingSnapshotProvider = RoutingSnapshot Function();

/// Получатель решения «какое ядро везёт новую сессию и почему».
typedef SessionCoreChosenCallback = void Function(TunnelCoreChoice choice);

/// Собирает и кэширует актуальный снимок правил для генератора.
class TunnelConfigComposer {
  /// Создаёт композер из провайдеров правил и маршрутизации.
  ///
  /// До подключения ядро выбирает [selectCore]. Во время сессии используется
  /// ядро, зафиксированное при подключении или восстановленное из Android.
  /// Каждое решение о ядре новой сессии уходит в [onSessionCoreChosen].
  TunnelConfigComposer({
    List<SplitRule> Function()? splitRulesProvider,
    List<LocalRuleSetRef> Function()? ruleSetsProvider,
    RoutingSnapshot? Function()? routingSnapshotProvider,
    TunnelCore? core,
    TunnelCore Function()? selectCore,
    SessionCoreChosenCallback? onSessionCoreChosen,
  })  : _splitRulesProvider = splitRulesProvider,
        _ruleSetsProvider = ruleSetsProvider,
        _routingSnapshotProvider = routingSnapshotProvider,
        _selectCore = selectCore ?? (() => core ?? TunnelCoreSelector.current),
        _onSessionCoreChosen = onSessionCoreChosen;

  final List<SplitRule> Function()? _splitRulesProvider;
  final List<LocalRuleSetRef> Function()? _ruleSetsProvider;
  final RoutingSnapshot? Function()? _routingSnapshotProvider;
  final TunnelCore Function() _selectCore;
  final SessionCoreChosenCallback? _onSessionCoreChosen;
  TunnelCore? _sessionCore;

  /// Ядро активной сессии или выбор для следующего подключения.
  TunnelCore get core => _sessionCore ?? _selectCore();

  /// Ядро активной сессии (null — сессии нет, выбор ещё не сделан).
  TunnelCore? get sessionCore => _sessionCore;

  /// Фиксирует ядро сессии по набору каналов узла до отправки первого конфига.
  ///
  /// Сессия не может сменить ядро на лету, поэтому shoes достаётся только тот
  /// набор каналов и правил, который он умеет целиком; иначе — sing-box.
  void beginSession(
    ServerNode node,
    List<ServerNode> candidates,
    List<ServerNode> relayCandidates,
  ) {
    final choice = TunnelConfigRouter.chooseSessionCore(
      preferred: _selectCore(),
      candidates: [
        node,
        for (final candidate in candidates)
          if (candidate.protocol != node.protocol) candidate,
      ],
      relays: relayCandidates,
      splitRules: splitRules,
      ruleSets: ruleSets,
      routing: routing,
    );
    _sessionCore = choice.core;
    // Получатель решения (журнал диагностики) — вспомогательный потребитель:
    // его сбой не должен ронять подключение, у которого узел и ядро уже
    // проставлены. В лог — только тип ошибки.
    try {
      _onSessionCoreChosen?.call(choice);
    } on Object catch (error) {
      debugPrint(
        '[TunnelConfigComposer] core choice listener failed: '
        '${error.runtimeType}',
      );
    }
  }

  /// Принимает фактическое ядро от сервиса Android после запуска приложения.
  void restoreCore(String? coreName) {
    _sessionCore =
        TunnelCore.fromName(coreName) ?? _sessionCore ?? TunnelCore.singBox;
  }

  /// Освобождает выбор завершённой сессии и снимок её конфига.
  void endSession() {
    _sessionCore = null;
    resetApplied();
  }

  /// Актуальные инлайн-правила (если routing-снимок недоступен).
  List<SplitRule> splitRules = const <SplitRule>[];

  /// Активные локальные `.srs`-наборы.
  List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[];

  /// Полный 3-слойный снимок маршрутизации (приоритетнее инлайн-правил).
  RoutingSnapshot? routing;

  /// Узел, для которого идёт сборка правил (только во время [sync]).
  ServerNode? syncTarget;

  String? _lastAppliedConfigJson;

  /// Фильтры приложений последнего применённого конфига.
  ///
  /// Правила «по приложениям» не меняют YAML shoes (их применяет ОС),
  /// поэтому смену правил отслеживаем рядом с конфигом, иначе live-reload
  /// посчитает конфиг «неизменным» и фильтры не дойдут до ядра.
  TunAppFilters? _lastAppliedFilters;

  /// Совпадает ли [configJson] с последней применённой в ядре конфигурацией.
  bool isUnchanged(String configJson) =>
      _lastAppliedConfigJson == configJson &&
      (_lastAppliedFilters == null || _lastAppliedFilters == appFilters);

  /// Фиксирует [configJson] как применённый в активном туннеле.
  void markApplied(String configJson) {
    _lastAppliedConfigJson = configJson;
    _lastAppliedFilters = appFilters;
  }

  /// Генерирует и запоминает снимок конфигурации для [node] (без броска).
  ///
  /// Принимает ядро, которое реально собрало конфиг: подключение могло уйти
  /// на запасной sing-box, и живое переключение обязано знать об этом.
  void markNodeApplied(
    ServerNode? node, {
    ServerNode? relayNode,
    int? tunMtu,
  }) {
    if (node == null) return;
    try {
      final generated = TunnelConfigRouter.generateWithFallback(
        node,
        core: core,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        relayNode: relayNode,
        tunMtu: tunMtu,
      );
      _sessionCore = generated.core;
      _lastAppliedConfigJson = generated.configJson;
      _lastAppliedFilters = appFilters;
    } on Object {
      // Игнорируем ошибку сборки снимка; следующий reload выполнится штатно.
    }
  }

  /// Сбрасывает снимок применённой конфигурации (при отключении/сбое).
  void resetApplied() {
    _lastAppliedConfigJson = null;
    _lastAppliedFilters = null;
  }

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
    final rawRuleSets = _ruleSetsProvider?.call() ?? const <LocalRuleSetRef>[];
    ruleSets = routing != null && routing!.strictIsolation
        ? List<LocalRuleSetRef>.unmodifiable([
            for (final ref in rawRuleSets)
              if (ref.action == RuleAction.block) ref,
          ])
        : rawRuleSets;
  }

  /// Генерирует конфигурацию туннеля для [node] на ядре [core].
  String generate(
    ServerNode node, {
    ServerNode? relayNode,
    int? tunMtu,
  }) =>
      TunnelConfigRouter.generate(
        node,
        core: core,
        splitRules: splitRules,
        ruleSets: ruleSets,
        routing: routing,
        relayNode: relayNode,
        tunMtu: tunMtu,
      );

  /// Фильтры приложений Android для текущего снимка правил.
  ///
  /// Правила «по приложениям» не входят в YAML shoes — их применяет ОС,
  /// поэтому нативный слой получает их вместе с конфигом.
  TunAppFilters get appFilters => TunnelConfigRouter.appFilters(
        core: core,
        routing: routing,
        splitRules: splitRules,
      );
}
