/// Контроллер списка серверов, измерения задержек (кэш 5 минут)
/// и умного подбора через [SmartNodeScorer].
library;

import 'package:flutter/foundation.dart';
import '../../../core/constants/server_constants.dart';
import '../../connection/models/server_node.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_auto_selection.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/server_info.dart';
import '../services/connection_outcome_recorder.dart';
import '../services/last_server_memory.dart';
import '../services/network_profile_memory.dart';
import '../services/ping_service.dart';
import '../services/protocol_selection_helper.dart';
import '../services/server_list_service.dart';
import '../services/smart_node_scorer.dart';
import '../services/smart_selection_ranking.dart';
import 'network_roaming_controller.dart';

/// Провайдер актуальной подписки (внедряется через DI).
typedef ActiveSubscriptionProvider = Subscription? Function();

/// Провайдер всех активных подписок (основной и дополнительных).
typedef ActiveSubscriptionsProvider = List<Subscription> Function();

/// Контроллер фичи `servers/`.
class ServerListController extends ChangeNotifier {
  /// Создаёт контроллер серверов.
  ServerListController({
    required PingService pingService,
    required SmartNodeScorer scorer,
    ServerListService listService = const ServerListService(),
    NetworkProfileMemory? networkMemory,
    NetworkRoamingController? roamingController,
    LastServerMemory? lastServerMemory,
    ActiveSubscriptionProvider? subscriptionProvider,
    ActiveSubscriptionsProvider? allSubscriptionsProvider,
    this.onNodeOutcome,
    @visibleForTesting ClockProvider? clock,
  })  : _pingService = pingService,
        _scorer = scorer,
        _listService = listService,
        _networkMemory = networkMemory,
        _roamingController = roamingController,
        _lastServer = lastServerMemory,
        _subscriptionProvider = subscriptionProvider,
        _allSubscriptionsProvider = allSubscriptionsProvider,
        _clock = clock ?? DateTime.now;

  final PingService _pingService;
  final SmartNodeScorer _scorer;

  /// Необязательный наблюдатель реального исхода подключения узла.
  final NodeOutcomeCallback? onNodeOutcome;
  final ServerListService _listService;
  final NetworkProfileMemory? _networkMemory;
  final NetworkRoamingController? _roamingController;
  final LastServerMemory? _lastServer;
  final ActiveSubscriptionProvider? _subscriptionProvider;
  final ActiveSubscriptionsProvider? _allSubscriptionsProvider;
  late final _outcomes = ConnectionOutcomeRecorder(
    memory: _networkMemory,
    onNodeOutcome: onNodeOutcome,
  );
  final ClockProvider _clock;
  final Map<SubscriptionNode, ServerInfo> _cachedByNode = Map.identity();
  Subscription? _subscription;
  List<ServerInfo> _baseServers = const <ServerInfo>[];
  String? _countryFilter;
  ProtocolType? _protocolFilter;
  String _searchQuery = '';
  ServerSortOrder _sortOrder = ServerSortOrder.providerDefault;
  Object? _measurement;
  SmartSelectionResult? _lastSmartResult;
  bool _disposed = false;

  /// Все серверы текущей подписки со свежими замерами.
  List<ServerInfo> get allServers {
    if (_subscription?.isExpired ?? false) return const <ServerInfo>[];
    if (_cachedByNode.isEmpty) return _baseServers;
    final now = _clock();
    return List.unmodifiable([
      for (final server in _baseServers) _freshInfo(server.node, now) ?? server,
    ]);
  }

  /// Отфильтрованный и отсортированный список серверов.
  List<ServerInfo> get filteredServers => _listService.filterAndSort(
        allServers,
        countryFilter: _countryFilter,
        protocolFilter: _protocolFilter,
        query: _searchQuery,
        sortOrder: _sortOrder,
      );

  /// Доступные страны для фильтрации.
  List<String> get availableCountries => _listService.availableCountries(
        (_subscription?.isExpired ?? false)
            ? const <ServerInfo>[]
            : _baseServers,
      );

  /// Текущий фильтр страны.
  String? get countryFilter => _countryFilter;

  /// Текущий фильтр протокола.
  ProtocolType? get protocolFilter => _protocolFilter;

  /// Поисковый запрос.
  String get searchQuery => _searchQuery;

  /// Текущая сортировка.
  ServerSortOrder get sortOrder => _sortOrder;

  /// Идёт ли замер задержек или умный подбор для текущего снимка подписки.
  bool get isMeasuring => _measurement != null;

  /// Последний результат умного подбора для текущего снимка подписки.
  ///
  /// Для актуального замера используйте [latencyForNodeInstance].
  SmartSelectionResult? get lastSmartResult =>
      (_subscription?.isExpired ?? false) ? null : _lastSmartResult;

  /// ID последнего запускавшегося пользователем сервера (если сохранён).
  String? get lastServerNodeId => _lastServer?.nodeId;

  /// Возвращает свежий пинг (мс) для уникального [nodeId] в подписке.
  ///
  /// Если ID повторяется, используйте [latencyForNodeInstance].
  int? latencyForNode(String nodeId) {
    SubscriptionNode? node;
    for (final server in _baseServers) {
      if (server.id != nodeId) continue;
      if (node != null) return null;
      node = server.node;
    }
    return node == null ? null : latencyForNodeInstance(node);
  }

  /// Возвращает свежий пинг (мс) для конкретного объекта [node] текущей подписки.
  int? latencyForNodeInstance(SubscriptionNode node) =>
      (_subscription?.isExpired ?? false)
          ? null
          : _freshInfo(node, _clock())?.latencyMs;

  /// Синхронизирует список серверов при изменении снимка подписки.
  ///
  /// Если подключён DI-провайдер, именно он задаёт актуальную подписку.
  void syncWithSubscription([Subscription? subscription]) {
    if (_disposed) return;
    final provider = _subscriptionProvider;
    final sub = provider == null ? subscription : provider();
    if (_replaceSubscription(sub)) notifyListeners();
  }

  /// Измеряет задержку и рассчитывает рейтинг для узлов текущей подписки.
  ///
  /// При [forceRefresh] = false использует 5-минутный кэш (правило 22).
  Future<void> refreshLatencies({
    Subscription? subscription,
    bool forceRefresh = false,
  }) =>
      _measure<void>(subscription, (sub, measurement) async {
        if (forceRefresh) _pingService.clearCache();
        final scored = await _scorer.scoreNodes(
          sub.selectableNodes,
          cascade: sub.cascade,
          forceRefresh: forceRefresh,
          shouldContinue: () => _ownsMeasurement(sub, measurement),
          networkFingerprint: _roamingController?.currentSnapshot.fingerprint,
        );
        if (_ownsMeasurement(sub, measurement)) _cacheInfos(scored);
      });

  /// Запускает умный подбор и возвращает узел, если подписка всё ещё актуальна.
  Future<SubscriptionNode?> selectSmartServer([Subscription? subscription]) =>
      selectSmartServerWithContext(subscription: subscription);

  /// Запускает умный подбор с контекстом текущей сессии.
  Future<SubscriptionNode?> selectSmartServerWithContext({
    Subscription? subscription,
    bool forceRefresh = false,
    String? currentServerId,
    ProtocolType? currentProtocol,
    String? currentRelayId,
  }) =>
      _measure<SubscriptionNode>(subscription, (sub, measurement) async {
        final snapshot = _roamingController?.currentSnapshot;
        final cellularStealth = (snapshot?.kind.isCellular ?? false) &&
            (_roamingController?.forceCellularStealth ?? true);
        final result = await _scorer.selectBestNode(
          sub.selectableNodes,
          smartSelectionUrl: sub.smartSelectionUrl,
          cascade: sub.cascade,
          forceRefresh: forceRefresh,
          shouldContinue: () => _ownsMeasurement(sub, measurement),
          networkFingerprint: snapshot?.fingerprint,
          networkKind: SmartSelectionRanking.networkKindName(snapshot),
          currentServerId: currentServerId,
          currentProtocol: currentProtocol,
          currentRelayId: currentRelayId,
          smartSelectionTimeout: sub.smartSelectionTimeout,
          smartSelectionCacheTtl: sub.smartSelectionCacheTtl,
          bypassApiCache: forceRefresh,
          preferTcpTransport: cellularStealth,
        );
        if (!_ownsMeasurement(sub, measurement)) return null;
        _lastSmartResult = result;
        if (result == null) {
          // Без подходящего узла скорер не возвращает новые оценки.
          _cachedByNode.clear();
          return null;
        }
        _cacheInfos(result.scoredServers);
        _cachedByNode[result.server.node] = result.server;
        return result.server.node;
      });

  bool _replaceSubscription(Subscription? subscription) {
    final active = (subscription?.isExpired ?? false) ? null : subscription;
    // Модель сравнивает не все поля; равная подписка может иметь новые узлы.
    if (identical(_subscription, active)) return false;
    _subscription = active;
    _measurement = null;
    _lastSmartResult = null;
    _cachedByNode.clear();
    _baseServers = active == null
        ? const <ServerInfo>[]
        : _listService.buildServerList(active.selectableNodes);
    return true;
  }

  ServerInfo? _freshInfo(SubscriptionNode node, DateTime now) {
    final info = _cachedByNode[node];
    return (info?.isFreshAt(now, ServerConstants.pingCacheTtl) ?? false)
        ? info
        : null;
  }

  void _cacheInfos(Iterable<ServerInfo> infos) {
    for (final info in infos) {
      _cachedByNode[info.node] = info;
    }
  }

  Future<T?> _measure<T>(
    Subscription? requested,
    Future<T?> Function(Subscription, Object) action,
  ) async {
    if (_disposed) return null;
    final provider = _subscriptionProvider;
    final allProvider = _allSubscriptionsProvider;
    final isKnownRequested = requested != null &&
        allProvider != null &&
        allProvider().any((sub) => identical(sub, requested));
    final candidate = isKnownRequested
        ? requested
        : (provider == null ? requested ?? _subscription : provider());
    final changed = _replaceSubscription(candidate);
    final current = _subscription;
    if (current == null ||
        current.nodes.isEmpty ||
        (requested != null && !identical(requested, current)) ||
        isMeasuring) {
      if (changed) notifyListeners();
      return null;
    }

    final measurement = Object();
    _measurement = measurement;
    notifyListeners();
    T? result;
    try {
      if (_ownsMeasurement(current, measurement)) {
        final value = await action(current, measurement);
        if (_ownsMeasurement(current, measurement)) result = value;
      }
    } finally {
      if (identical(_measurement, measurement)) {
        // DI может уже читать новую подписку, даже если её listener ещё не вызван.
        final next = isKnownRequested
            ? (allProvider().any((s) => identical(s, current))
                ? current
                : provider?.call())
            : (provider == null ? current : provider());
        _replaceSubscription(next);
        _measurement = null;
        notifyListeners();
      }
    }
    return _isCurrentSubscription(current) ? result : null;
  }

  bool _ownsMeasurement(Subscription subscription, Object measurement) =>
      identical(_measurement, measurement) &&
      _isCurrentSubscription(subscription);

  bool _isCurrentSubscription(Subscription subscription) {
    if (subscription.isExpired) return false;
    final allProvider = _allSubscriptionsProvider;
    if (allProvider != null) {
      return identical(_subscription, subscription) &&
          allProvider().any((sub) => identical(sub, subscription));
    }
    final provider = _subscriptionProvider;
    return identical(_subscription, subscription) &&
        (provider == null || identical(provider(), subscription));
  }

  /// Сервер по умолчанию: последний запущенный, иначе первый в подписке.
  ///
  /// Возвращает null для пустой или истёкшей подписки.
  SubscriptionNode? defaultNode(Subscription? subscription) {
    if (subscription == null || subscription.isExpired) return null;
    final nodes = subscription.selectableNodes;
    if (nodes.isEmpty) return null;
    final id = _lastServer?.nodeId;
    if (id != null) {
      for (final node in nodes) {
        if (node.id == id) return node;
      }
    }
    return nodes.first;
  }

  /// Лучший канал узла для текущей сети в режиме «Авто».
  ///
  /// Порядок: подсказка провайдера (кроме UDP-подсказки на сотовой при
  /// стелсе) → на сотовой со стелсом всегда TCP (UDP глушат волнами) →
  /// профиль сети → порядок провайдера. null — если каналов меньше двух.
  Future<ProtocolType?> autoProtocolFor(
    SubscriptionNode node, {
    Subscription? subscription,
  }) async {
    final supported = node.autoSelectableProtocolTypes;
    if (supported.length < 2) return null;

    final memory = _networkMemory;
    if (memory == null) return null;

    final snapshot = _roamingController?.currentSnapshot;
    final stealth = _roamingController?.forceCellularStealth ?? true;
    final cellularStealth = stealth && (snapshot?.kind.isCellular ?? false);
    final hint = snapshot == null
        ? null
        : subscription?.networkHints
            ?.findBestHint(snapshot)
            ?.recommendedProtocol;
    final tcpProtocols = <ProtocolType>{
      for (final protocol in node.protocols)
        if (protocol.supportsTcp && protocol.protocolType != null)
          protocol.protocolType!,
    };
    final tcpSupported =
        supported.where(tcpProtocols.contains).toList(growable: false);
    if (hint != null && supported.contains(hint)) {
      final cellular = snapshot!.kind.isCellular;
      final matching =
          node.protocols.where((protocol) => protocol.protocolType == hint);
      final hintUdpOnly = hint.isUdp || matching.every((p) => p.isUdpOnly);
      if (!(cellular && hintUdpOnly && stealth)) return hint;
    }
    if (cellularStealth && tcpSupported.isNotEmpty) {
      // Если TCP-канал один, зонд всё равно ничего не изменит — выбираем его
      // сразу, без задержки переключения на 0.9 секунды.
      if (tcpSupported.length == 1) return tcpSupported.first;
      final tcpRtts = await _pingService.measureProtocols(node);
      return pickBestReachableTcp(
            tcpSupported,
            tcpRtts,
            requireSignificantlyFaster: false,
          ) ??
          tcpSupported.first;
    }

    // Профиль сети уже хранит статистику протоколов; снимок сети у нас
    // уже есть, поэтому внутренний зонд NetworkProfileMemory не нужен.
    final profile = await memory.getProfile(
      fingerprint: snapshot?.fingerprint,
    );
    if (profile != null) {
      final best = profile.selectBestProtocol(supported);
      if (!tcpSupported.contains(best)) {
        return supported.contains(best) ? best : null;
      }
      // Один TCP-канал: результат зонда (успех/неудача) не меняет выбор.
      if (tcpSupported.length <= 1) {
        return supported.contains(best) ? best : null;
      }
      final tcpRtts = await _pingService.measureProtocols(node);
      if (tcpRtts.isNotEmpty && !tcpRtts.containsKey(best)) {
        return pickBestReachableTcp(
              tcpSupported,
              tcpRtts,
              requireSignificantlyFaster: false,
            ) ??
            (supported.contains(best) ? best : null);
      }
      return supported.contains(best) ? best : null;
    }
    final isCellular = snapshot?.kind.isCellular ?? false;
    final allTcp = tcpSupported.length == supported.length;
    // На Wi-Fi без истории и подсказки порядок провайдера важнее TCP-зонда:
    // его результат здесь раньше всё равно отбрасывался.
    if (!isCellular && !allTcp) return null;
    if (tcpSupported.length == 1) return tcpSupported.first;
    final tcpRtts = await _pingService.measureProtocols(node);
    if (isCellular) {
      return pickBestReachableTcp(
            tcpSupported,
            tcpRtts,
            requireSignificantlyFaster: true,
          ) ??
          tcpSupported.firstOrNull;
    }
    return pickBestReachableTcp(
      tcpSupported,
      tcpRtts,
      requireSignificantlyFaster: true,
    );
  }

  /// Запоминает [node] как последний запущенный сервер.
  Future<void> rememberServer(SubscriptionNode node) async {
    await _lastServer?.save(node.id);
  }

  /// Записывает успешное подключение для памяти сетевого профиля.
  Future<void> recordConnectionSuccess({
    required ProtocolType protocol,
    String? relayId,
    String? nodeId,
    String? nodeAddress,
  }) =>
      _outcomes.recordSuccess(
        protocol: protocol,
        relayId: relayId,
        nodeId: nodeId,
        nodeAddress: nodeAddress,
      );

  /// Фиксирует сбой проверки трафика узла/протокола для обхода при следующем автовыборе.
  Future<void> recordConnectionFailure({
    String? nodeId,
    String? nodeAddress,
    ProtocolType? protocol,
  }) =>
      _outcomes.recordFailure(
        nodeId: nodeId,
        nodeAddress: nodeAddress,
        protocol: protocol,
      );

  /// Переключает фильтр страны.
  void setCountryFilter(String? country) {
    _countryFilter = country == _countryFilter ? null : country;
    notifyListeners();
  }

  /// Переключает фильтр протокола.
  void setProtocolFilter(ProtocolType? protocol) {
    _protocolFilter = protocol == _protocolFilter ? null : protocol;
    notifyListeners();
  }

  /// Задаёт запрос для поиска серверов.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Задаёт порядок сортировки серверов.
  void setSortOrder(ServerSortOrder order) {
    if (_sortOrder == order) return;
    _sortOrder = order;
    notifyListeners();
  }

  /// Сбрасывает список серверов, фильтры и кэш задержек после полной очистки.
  Future<void> resetToDefaults() async {
    _pingService.clearCache();
    await _lastServer?.clear();
    _countryFilter = null;
    _protocolFilter = null;
    _searchQuery = '';
    _sortOrder = ServerSortOrder.providerDefault;
    _replaceSubscription(null);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _replaceSubscription(null);
    super.dispose();
  }
}
