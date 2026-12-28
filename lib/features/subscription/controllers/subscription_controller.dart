/// Контроллер подписок: загрузка, парсинг, персистентность, обновление.
/// Кабинетная логика (аккаунт/объявления/карточки) читается из модели
/// [Subscription]; контроллер только управляет её жизненным циклом.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/subscription_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../connection/models/local_rule_set_ref.dart';
import '../../settings/models/subscription_auto_update_interval.dart';
import '../../split_tunnel/models/routing_pack.dart';
import '../models/subscription.dart';
import '../models/subscription_error.dart';
import '../models/subscription_node.dart';
import '../models/subscription_split_tunnel.dart';
import '../services/cabinet_api_client.dart';
import '../services/ruleset_cache_manager.dart';
import '../services/ruleset_sync_service.dart';
import '../services/subscription_fetcher.dart';
import '../services/subscription_load_pipeline.dart';
import '../services/subscription_parser.dart';
import '../services/subscription_storage_codec.dart';
import '../services/subscription_updater.dart';
import 'subscription_routing.dart';

export '../services/ruleset_sync_service.dart' show RuleSetFileWriter;

part 'subscription_controller_lifecycle.dart';
part 'subscription_controller_removal.dart';

/// Инъектируемый HTTP-загрузчик подписки (для тестов).
typedef SubscriptionFetcher = Future<String> Function(String url);

/// Контроллер подписки для UI (ChangeNotifier).
class SubscriptionController extends ChangeNotifier {
  /// Создаёт контроллер.
  SubscriptionController({
    KeyValueStorage? storage,
    SubscriptionFetcher? fetcher,
    SubscriptionHttpFetcher? httpFetcher,
    RuleSetCacheManager? ruleSetCacheManager,
    RuleSetFileWriter? ruleSetFileWriter,
    VoidCallback? onRuleSetsUpdated,
    SubscriptionUpdater? updater,
    bool enableAutoUpdate = false,
    bool Function()? canAutoUpdate,
    SubscriptionAutoUpdateInterval autoUpdatePreference =
        SubscriptionAutoUpdateInterval.auto,
    DateTime Function()? clock,
    String storageKey = SubscriptionConstants.storageKey,
  })  : _storage = storage,
        _storageKey = storageKey,
        _customFetcher = fetcher,
        _httpFetcher =
            fetcher == null ? (httpFetcher ?? SubscriptionHttpFetcher()) : null,
        _ruleSetSync = RuleSetSyncService.maybeCreate(
          ruleSetCacheManager,
          fileWriter: ruleSetFileWriter,
        ),
        _ruleSetCache = ruleSetCacheManager,
        _onRuleSetsUpdated = onRuleSetsUpdated,
        _autoUpdatePreference = autoUpdatePreference,
        _clock = clock ?? DateTime.now,
        _updater = updater ??
            (enableAutoUpdate ? SubscriptionUpdater(clock: clock) : null) {
    _updater?.bindRefreshHandler(
      _runScheduledRefresh,
      isBusy: () =>
          _isLoading ||
          (_restoreFailed && !_sessionOnly) ||
          canAutoUpdate?.call() == false,
    );
  }

  final KeyValueStorage? _storage;
  final String _storageKey;
  final SubscriptionFetcher? _customFetcher;
  final SubscriptionHttpFetcher? _httpFetcher;
  final RuleSetSyncService? _ruleSetSync;
  final RuleSetCacheManager? _ruleSetCache;
  final VoidCallback? _onRuleSetsUpdated;
  final DateTime Function() _clock;
  final SubscriptionUpdater? _updater;

  SubscriptionAutoUpdateInterval _autoUpdatePreference;

  /// Планировщик фонового автообновления (если подключён).
  SubscriptionUpdater? get updater => _updater;

  Future<void> _runScheduledRefresh() async {
    await _refresh(showStatus: false);
    if (_errorCode != null) {
      throw StateError('Scheduled refresh failed: $_errorCode');
    }
  }

  Subscription? _subscription;
  String? _subscriptionUrl;
  List<String> _fallbackUrls = const <String>[];
  DateTime? _lastUpdatedAt;
  int? _headerIntervalSeconds;
  bool _isLoading = false;
  bool _signatureVerified = false;
  bool _savedSubscriptionExpired = false;
  bool _restoreFailed = false;
  bool _sessionOnly = false;
  int _generation = 0;
  int _ruleSetGeneration = 0;
  int _ruleSetSyncToken = 0;
  bool _disposed = false;
  Future<void>? _initialLoad;
  Completer<void>? _loadCompleter;
  bool _initialized = false;
  String? _errorMessage;
  SubscriptionError? _errorCode;
  ({bool inProgress, SubscriptionError? error})? _refreshStatus;
  Timer? _refreshStatusTimer;
  RuleSetSyncOutcome _ruleSets = RuleSetSyncOutcome.empty;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Ключ записи этой подписки в хранилище.
  String get storageKey => _storageKey;

  /// Текущая подписка (null — не добавлена).
  Subscription? get subscription => _subscription;

  /// URL активной подписки.
  String? get subscriptionUrl => _subscriptionUrl;

  /// Резервные URL обновления подписки.
  List<String> get fallbackUrls => List.unmodifiable(_fallbackUrls);

  /// Время последнего успешного обновления/загрузки подписки.
  DateTime? get lastUpdatedAt => _lastUpdatedAt;

  /// Активная настройка автообновления.
  SubscriptionAutoUpdateInterval get autoUpdatePreference =>
      _autoUpdatePreference;

  /// Применяет настройку интервала автообновления из общих настроек.
  void setAutoUpdatePreference(SubscriptionAutoUpdateInterval preference) {
    if (_autoUpdatePreference == preference) return;
    _autoUpdatePreference = preference;
    _configureUpdater();
  }

  /// Проверяет, не наступил ли срок обновления (при возврате в приложение).
  Future<bool> checkAutoUpdateIfDue() async =>
      _updater?.checkDueIfNeeded() ?? Future<bool>.value(false);

  void _configureUpdater() {
    _updater?.configure(
      _subscription,
      subscriptionUrl: _subscriptionUrl,
      preference: _autoUpdatePreference,
      headerIntervalSeconds: _headerIntervalSeconds,
      lastUpdatedAt: _lastUpdatedAt,
    );
  }

  /// Домены серверов подписки (основной + резервные) для прямого обхода туннеля.
  List<String> get subscriptionHosts => SubscriptionStorageCodec.extractHosts(
        [_subscriptionUrl, ..._fallbackUrls],
      );

  /// Домены, чьим ссылкам кабинета доверяют без вопросов: только адреса,
  /// по которым пользователь сам получил подписку (основной и резервные).
  List<String> get trustedLinkHosts => CabinetApiClient.trustedHostsOf(
        [if (_subscriptionUrl != null) _subscriptionUrl!, ..._fallbackUrls],
      );

  /// Идёт ли загрузка/обновление.
  bool get isLoading => _isLoading;

  /// Завершение текущей загрузки/обновления (если оно идёт).
  Future<void> get whenLoaded => _loadCompleter?.future ?? Future<void>.value();

  /// Ход и результат ручного обновления, если оно запускалось.
  /// Завершённая операция без ошибки означает успешное обновление.
  ({bool inProgress, SubscriptionError? error})? get refreshStatus =>
      _refreshStatus;

  /// Ошибка последней операции: debug-текст (не для UI).
  String? get errorMessage => _errorMessage;

  /// Код ошибки последней операции (для локализации в UI).
  SubscriptionError? get errorCode => _errorCode;

  /// Срок сохранённой подписки истёк. Не зависит от последней ошибки импорта.
  bool get isExpired => _subscription?.isExpired ?? _savedSubscriptionExpired;

  /// Не удалось прочитать защищённое хранилище; запись не удалялась.
  bool get restoreFailed => _restoreFailed;

  /// Данные текущей подписки находятся только в памяти.
  bool get sessionOnly => _sessionOnly;

  /// Узлы подписки для ручного выбора (без скрытых заглушек умного выбора).
  List<SubscriptionNode> get nodes => _nodesFor(this);

  /// Завершение первичной загрузки сохранённой подписки.
  ///
  /// Пока запись читается из защищённого хранилища и разбирается в фоне,
  /// экран уже показан; автоподключение и быстрые действия ждут этот Future.
  Future<void> get ready => _initialLoad ?? Future<void>.value();

  /// Первичная загрузка подписки из хранилища уже завершилась.
  bool get isInitialized => _initialized;

  /// Загружает сохранённую подписку (повторный вызов — попытка после сбоя).
  ///
  /// Повторный вызов во время идущей загрузки возвращает тот же Future, а
  /// после её завершения (успеха или сбоя) начинает новую попытку и
  /// обновляет [ready], чтобы ожидающие видели актуальный результат (B76).
  Future<void> initialize() => _initializeController(this);

  /// Активные локальные `.srs`-наборы текущей подписки.
  List<LocalRuleSetRef> get activeRuleSets => _ruleSets.ruleSets;

  /// Статусы загрузки `.srs`-наборов провайдера (ключ `provider:<id>`).
  Map<String, PackSyncStatus> get ruleSetStatuses => _ruleSets.statuses;

  /// Есть ли `.srs`-наборы, которые не удалось скачать (кандидаты на докачку через VPN).
  bool get hasPendingRuleSetRetries => _ruleSets.hasPendingRetries;

  /// Добавляет подписку по URL (`https://`).
  Future<void> addFromUrl(String url) => _addFromUrl(url, persist: true);

  /// Импортирует подписку на текущий сеанс, не меняя сохранённую запись.
  Future<void> addForSession(String url) => _addFromUrl(url, persist: false);

  Future<void> _addFromUrl(String url, {required bool persist}) async {
    final trimmed = SubscriptionStorageCodec.sanitizeUpdateUrl(url);
    if (trimmed.isEmpty) {
      return _setError('Введите URL подписки', SubscriptionError.enterUrl);
    }

    await _load(
      url: trimmed,
      rawProvider: () => SubscriptionLoadPipeline.fetchRaw(
        primaryUrl: trimmed,
        customFetcher: _customFetcher,
        httpFetcher: _httpFetcher,
      ),
      persist: persist,
    );
  }

  /// Читает сохранённую подписку или готовит загрузку по URL.
  Future<void> addFromRaw(String rawJson) => _load(
        url: null,
        rawProvider: () async => SubscriptionLoadPipeline.rawResult(rawJson),
      );

  /// Обновляет подписку по сохранённому URL и публикует статус для UI.
  Future<void> refresh() => _refresh(showStatus: true);

  Future<void> _refresh({required bool showStatus}) async {
    if (_isLoading) {
      if (showStatus) await _awaitRunningRefresh(this);
      return;
    }
    if (_restoreFailed && !_sessionOnly) return;
    final rawUrl = _subscriptionUrl ?? _subscription?.update?.url;
    final url = rawUrl == null
        ? null
        : SubscriptionStorageCodec.sanitizeUpdateUrl(rawUrl);
    if (url == null || url.isEmpty) {
      _refreshStatus = showStatus
          ? (inProgress: false, error: SubscriptionError.noUpdateUrl)
          : null;
      if (showStatus) _scheduleRefreshStatusReset();
      return _setError(
        'URL обновления не задан',
        SubscriptionError.noUpdateUrl,
      );
    }
    final previousUrl = _subscriptionUrl;
    final previousFallbacks = _fallbackUrls;
    final generationBefore = _generation;
    _subscriptionUrl = url;
    final fallbacks = SubscriptionStorageCodec.sanitizeUrls(
      [..._fallbackUrls, ...?_subscription?.update?.fallbackUrls],
      subscriptionUrl: url,
      allowCrossOrigin: _signatureVerified,
    );
    _fallbackUrls = fallbacks;
    await _load(
      url: url,
      rawProvider: () => SubscriptionLoadPipeline.fetchRaw(
        primaryUrl: url,
        fallbackUrls: fallbacks,
        customFetcher: _customFetcher,
        httpFetcher: _httpFetcher,
      ),
      persist: !_sessionOnly,
      showRefreshStatus: showStatus,
      trustedSignaturePublicKey: _subscription?.update?.signaturePublicKey,
    );
    // Неудачное обновление не должно подменять адрес, по которому пользователь
    // сможет повторить загрузку: возвращаем прежний (C3).
    if (!_disposed &&
        _generation == generationBefore &&
        _errorCode != null &&
        _subscriptionUrl == url) {
      _subscriptionUrl = previousUrl;
      _fallbackUrls = previousFallbacks;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _ruleSetSyncToken++;
    _refreshStatusTimer?.cancel();
    _refreshStatusTimer = null;
    _updater?.dispose();
    super.dispose();
  }

  void _scheduleRefreshStatusReset() {
    _refreshStatusTimer?.cancel();
    _refreshStatusTimer = Timer(SubscriptionConstants.refreshStatusLinger, () {
      final status = _refreshStatus;
      if (status?.inProgress != false || status?.error != null) return;
      _refreshStatus = null;
      _notify();
    });
  }

  Future<void> _load({
    required String? url,
    required Future<SubscriptionFetchResult> Function() rawProvider,
    bool persist = true,
    bool showRefreshStatus = false,
    String? trustedSignaturePublicKey,
  }) async {
    if (_disposed || _isLoading || (persist && _restoreFailed)) return;
    final loadCompleter = Completer<void>();
    _loadCompleter = loadCompleter;
    _isLoading = true;
    _errorMessage = null;
    _errorCode = null;
    _refreshStatusTimer?.cancel();
    _refreshStatus = showRefreshStatus ? (inProgress: true, error: null) : null;
    final opGeneration = _generation;
    _notify();

    var loadSucceeded = false;
    try {
      final fetched = await rawProvider();
      final loaded = await SubscriptionLoadPipeline.parse(
        fetched,
        url: url,
        trustedSignaturePublicKey: trustedSignaturePublicKey,
      );
      if (opGeneration != _generation) return;

      _applyLoadedSubscription(
        loaded.subscription,
        subscriptionUrl: loaded.subscriptionUrl,
        fallbackUrls: loaded.fallbackUrls,
        lastUpdatedAt: _clock(),
        headerIntervalSeconds: loaded.headerIntervalSeconds,
        sessionOnly: !persist,
        signatureVerified: loaded.signatureVerified,
      );

      if (persist) {
        final saved = await _persist(loaded);
        if (opGeneration != _generation) return;
        loadSucceeded = saved;
      } else {
        loadSucceeded = true;
      }
    } catch (e) {
      if (opGeneration != _generation) return;
      final info = SubscriptionLoadPipeline.describeError(e);
      _errorMessage = info.message;
      _errorCode = info.code;
    } finally {
      _isLoading = false;
      if (loadSucceeded && opGeneration == _generation) {
        _configureUpdater();
      }
      if (showRefreshStatus && opGeneration == _generation) {
        _refreshStatus = (inProgress: false, error: _errorCode);
        _scheduleRefreshStatusReset();
      }
      _notify();
      if (identical(_loadCompleter, loadCompleter)) {
        _loadCompleter = null;
      }
      if (!loadCompleter.isCompleted) loadCompleter.complete();
    }
  }

  void _applyLoadedSubscription(
    Subscription subscription, {
    required String? subscriptionUrl,
    required List<String> fallbackUrls,
    required DateTime? lastUpdatedAt,
    required int? headerIntervalSeconds,
    required bool sessionOnly,
    bool signatureVerified = false,
  }) {
    final previousRuleSets = routingRuleSets;
    _subscription = subscription;
    _signatureVerified = signatureVerified;
    _savedSubscriptionExpired = false;
    _sessionOnly = sessionOnly;
    _subscriptionUrl = subscriptionUrl;
    _fallbackUrls = fallbackUrls;
    _lastUpdatedAt = lastUpdatedAt;
    _headerIntervalSeconds = headerIntervalSeconds;
    unawaited(dropStaleRuleSetCache(this, previousRuleSets));
    unawaited(syncRuleSets());
  }

  Future<bool> _persist(ParsedSubscriptionLoad loaded) async {
    final storage = _storage;
    if (storage == null) return true;
    try {
      await SubscriptionStorageCodec.saveSubscription(
        storage,
        key: _storageKey,
        subscription: loaded.subscription,
        url: _subscriptionUrl,
        fallbackUrls: _fallbackUrls,
        rawOverride:
            loaded.isRawUriList && loaded.canPersistRaw ? loaded.raw : null,
        lastUpdatedAt: _lastUpdatedAt,
        headerIntervalSeconds: _headerIntervalSeconds,
        panelHeaders: loaded.panelHeaders,
        signaturePublicKey: loaded.subscription.update?.signaturePublicKey,
        signatureVerified: loaded.signatureVerified,
      );
      return true;
    } catch (_) {
      _errorMessage = 'Не удалось сохранить подписку';
      _errorCode = SubscriptionError.saveFailed;
      return false;
    }
  }

  /// Удаляет подписку.
  Future<void> remove() => _removeSubscription(this);

  void _setError(String message, SubscriptionError code) {
    _errorMessage = message;
    _errorCode = code;
    _notify();
  }

  /// Сбрасывает кэш активных `.srs`-правил провайдера (после ручного удаления).
  void clearCachedRuleSets() {
    _ruleSetGeneration++;
    _ruleSetSyncToken++;
    final changed = _ruleSets.hasData;
    _ruleSets = RuleSetSyncOutcome.empty;
    if (changed && !_disposed) {
      _notify();
      _onRuleSetsUpdated?.call();
    }
  }

  /// Синхронизирует внешние `.srs`-наборы подписки через [RuleSetSyncService] (правило 32).
  Future<void> syncRuleSets() async {
    if (_disposed) return;
    final sync = _ruleSetSync;
    final descriptors = routingRuleSets;
    if (sync == null || descriptors.isEmpty) {
      clearCachedRuleSets();
      return;
    }
    final generation = _generation;
    final ruleSetGen = _ruleSetGeneration;
    final token = ++_ruleSetSyncToken;
    final outcome = await sync.syncAll(descriptors);
    if (_disposed ||
        generation != _generation ||
        ruleSetGen != _ruleSetGeneration ||
        token != _ruleSetSyncToken) {
      return;
    }
    _ruleSets = outcome;
    _notify();
    _onRuleSetsUpdated?.call();
  }
}
