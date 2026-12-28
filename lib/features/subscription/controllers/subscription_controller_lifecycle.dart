part of 'subscription_controller.dart';

/// Первичная загрузка сохранённой подписки из хранилища (тело [initialize]).
///
/// Вынесена из [SubscriptionController] отдельным файлом (лимит строк SRP):
/// загрузка идёт в фоне после первого кадра и не блокирует показ окна.
Future<void> _initializeSubscription(SubscriptionController controller) async {
  final storage = controller._storage;
  if (storage == null || controller._isLoading || controller._disposed) return;
  final loadCompleter = Completer<void>();
  controller._loadCompleter = loadCompleter;
  controller._isLoading = true;
  controller._refreshStatusTimer?.cancel();
  controller._refreshStatus = null;
  controller._notify();
  var loadedFromStorage = false;
  try {
    final String? raw;
    try {
      raw = await SubscriptionStorageCodec.readRawWithRetry(
        storage,
        key: controller._storageKey,
      );
    } catch (_) {
      controller._restoreFailed = true;
      controller._errorMessage = 'Не удалось прочитать подписку';
      controller._errorCode = SubscriptionError.loadFailed;
      return;
    }
    controller._restoreFailed = false;
    controller._errorMessage = null;
    controller._errorCode = null;
    if (controller._disposed) return;
    StoredSubscriptionRecord? record;
    try {
      record = SubscriptionStorageCodec.decodeRecord(raw);
    } on FormatException {
      // Повреждена только оболочка записи — восстановить её нельзя, удаляем
      // именно этот случай. Ошибки разбора самого тела подписки ниже
      // запись сохраняют, чтобы её можно было прочитать после исправления.
      controller._errorMessage = 'Сохранённая подписка повреждена';
      controller._errorCode = SubscriptionError.broken;
      await SubscriptionStorageCodec.deleteSafe(
        controller._storage,
        key: controller._storageKey,
      );
      return;
    }
    if (record == null) return;

    controller._subscriptionUrl = record.url;
    controller._fallbackUrls = record.fallbackUrls;
    final detailed = await SubscriptionParser.parseDetailed(record.raw);
    if (controller._disposed) return;
    var subscription = detailed.subscription;
    final storedKey = record.signaturePublicKey;
    if (record.signatureVerified &&
        storedKey != null &&
        subscription.update?.signaturePublicKey == null) {
      subscription = SubscriptionLoadPipeline.withSignaturePublicKey(
        subscription,
        storedKey,
      );
    }
    final parsed = SubscriptionLoadPipeline.applyPanelHeaders(
      subscription,
      record.panelHeaders,
      preExtractedBodyHeaders: detailed.bodyHeaders,
    );
    controller._applyLoadedSubscription(
      parsed,
      subscriptionUrl: record.url,
      fallbackUrls: SubscriptionStorageCodec.sanitizeUrls(
        [...record.fallbackUrls, ...?parsed.update?.fallbackUrls],
        subscriptionUrl: record.url,
        allowCrossOrigin: record.signatureVerified,
      ),
      lastUpdatedAt: record.lastUpdatedAt,
      headerIntervalSeconds: record.headerIntervalSeconds,
      sessionOnly: false,
      signatureVerified: record.signatureVerified,
    );
    loadedFromStorage = true;
  } on SubscriptionParseException catch (e) {
    controller._errorMessage = e.message;
    controller._errorCode = SubscriptionStorageCodec.mapParseError(e.kind);
    controller._savedSubscriptionExpired =
        e.kind == SubscriptionParseErrorKind.expired;
  } catch (e) {
    // Любая другая ошибка (нехватка памяти, сбой применения) — временная:
    // запись сохраняем, чтобы следующая попытка запуска могла её прочитать.
    controller._errorMessage = 'Не удалось применить сохранённую подписку';
    controller._errorCode = SubscriptionError.loadFailed;
    if (kDebugMode) {
      debugPrint('[SubscriptionController] restore failed: ${e.runtimeType}');
    }
  } finally {
    controller._isLoading = false;
    if (loadedFromStorage) {
      controller._configureUpdater();
    }
    controller._notify();
    if (identical(controller._loadCompleter, loadCompleter)) {
      controller._loadCompleter = null;
    }
    if (!loadCompleter.isCompleted) loadCompleter.complete();
  }
}

/// Удаляет из кэша наборы правил, которые исчезли или сменили URL после
/// применения новой подписки (B31).
///
/// Уборка идёт только по паре «id + адрес» из прежнего снимка этой подписки:
/// одинаковые теги чужих источников не затрагиваются.
Future<void> dropStaleRuleSetCache(
  SubscriptionController controller,
  List<SubscriptionRuleSet> previous,
) async {
  final cache = controller._ruleSetCache;
  if (cache == null || previous.isEmpty) return;
  final keep = {
    for (final set in controller.routingRuleSets) '${set.id}\u0000${set.url}',
  };
  final generation = controller._generation;
  for (final set in previous) {
    if (keep.contains('${set.id}\u0000${set.url}')) continue;
    if (controller._disposed || controller._generation != generation) return;
    try {
      await cache.invalidate(set.id, url: set.url);
    } catch (_) {
      // Уборка кэша не должна срывать применение подписки.
    }
  }
}

final Expando<({Subscription? source, List<SubscriptionNode> nodes})>
    _nodesCache = Expando('subscriptionNodes');

/// Запускает или повторяет первичную загрузку контроллера (B76).
///
/// Повторный вызов во время идущей загрузки возвращает тот же Future, а после
/// её завершения начинает новую попытку и обновляет [ready].
Future<void> _initializeController(SubscriptionController controller) {
  final pending = controller._initialLoad;
  if (pending != null && !controller._initialized) return pending;
  final load = _initializeSubscription(controller).whenComplete(() {
    controller._initialized = true;
  });
  controller._initialLoad = load;
  return load;
}

/// Ручное обновление во время фонового не запускает второй запрос, но
/// дожидается текущего и показывает его итог (B39).
Future<void> _awaitRunningRefresh(SubscriptionController controller) async {
  if (controller._refreshStatus?.inProgress != true) {
    controller._refreshStatus = (inProgress: true, error: null);
    controller._notify();
  }
  await controller.whenLoaded;
  if (controller._disposed) return;
  controller._refreshStatus = (
    inProgress: false,
    error: controller._errorCode,
  );
  controller._scheduleRefreshStatusReset();
  controller._notify();
}

/// Узлы подписки с кэшем по идентичности текущего снимка.
List<SubscriptionNode> _nodesFor(SubscriptionController controller) {
  final subscription = controller._subscription;
  final cached = _nodesCache[controller];
  if (cached != null && identical(cached.source, subscription)) {
    return cached.nodes;
  }
  final nodes = subscription?.selectableNodes ?? const <SubscriptionNode>[];
  _nodesCache[controller] = (source: subscription, nodes: nodes);
  return nodes;
}
