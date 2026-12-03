/// Контроллер подписок: загрузка, парсинг, персистентность, обновление.
/// Кабинетная логика (аккаунт/объявления/карточки) читается из модели
/// [Subscription]; контроллер только управляет её жизненным циклом.
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/subscription_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../connection/models/local_rule_set_ref.dart';
import '../../settings/models/subscription_keys.dart';
import '../../split_tunnel/models/routing_pack.dart';
import '../models/subscription.dart';
import '../models/subscription_error.dart';
import '../models/subscription_node.dart';
import '../models/subscription_split_tunnel.dart';
import '../services/ruleset_cache_manager.dart';
import '../services/ruleset_sync_service.dart';
import '../services/subscription_fetcher.dart';
import '../services/subscription_parser.dart';
import '../services/subscription_storage_codec.dart';
import '../services/subscription_updater.dart';
import '../services/vpn_subscription_url.dart';

export '../services/ruleset_sync_service.dart' show RuleSetFileWriter;

/// Инъектируемый HTTP-загрузчик подписки (для тестов).
///
/// Возвращает тело ответа (JSON или vpn://-ссылку).
typedef SubscriptionFetcher = Future<String> Function(String url);

/// Провайдер ключей vpn://-подписки (Base64-пара из настроек).
typedef SubscriptionKeysLoader = Future<SubscriptionKeys> Function();

/// Контроллер подписки для UI (ChangeNotifier).
class SubscriptionController extends ChangeNotifier {
  /// Создаёт контроллер.
  ///
  /// [storage] — персистентность; [fetcher] — загрузчик по URL (общий пул,
  /// AGENTS.md правило 3); [keysProvider] — ключи vpn:// из secure-storage.
  SubscriptionController({
    KeyValueStorage? storage,
    SubscriptionFetcher? fetcher,
    SubscriptionHttpFetcher? httpFetcher,
    SubscriptionKeysLoader? keysProvider,
    RuleSetCacheManager? ruleSetCacheManager,
    RuleSetFileWriter? ruleSetFileWriter,
    VoidCallback? onRuleSetsUpdated,
    SubscriptionUpdater? updater,
    bool enableAutoUpdate = false,
  })  : _storage = storage,
        _customFetcher = fetcher,
        _httpFetcher =
            fetcher == null ? (httpFetcher ?? SubscriptionHttpFetcher()) : null,
        _keysProvider = keysProvider,
        _ruleSetSync = ruleSetCacheManager == null
            ? null
            : RuleSetSyncService(
                manager: ruleSetCacheManager,
                fileWriter: ruleSetFileWriter,
              ),
        _onRuleSetsUpdated = onRuleSetsUpdated,
        _updater =
            updater ?? (enableAutoUpdate ? SubscriptionUpdater() : null) {
    _updater?.bindRefreshHandler(_runScheduledRefresh);
  }

  final KeyValueStorage? _storage;
  final SubscriptionFetcher? _customFetcher;
  final SubscriptionHttpFetcher? _httpFetcher;
  final SubscriptionKeysLoader? _keysProvider;
  final RuleSetSyncService? _ruleSetSync;
  final VoidCallback? _onRuleSetsUpdated;
  final SubscriptionUpdater? _updater;

  /// Планировщик фонового автообновления (если подключён).
  SubscriptionUpdater? get updater => _updater;

  Future<void> _runScheduledRefresh() async {
    if (_isLoading || (_restoreFailed && _sessionOnly == false)) {
      throw StateError('Refresh skipped: busy or restoreFailed');
    }
    await _refresh(showStatus: false);
    if (_errorCode != null) {
      throw StateError('Scheduled refresh failed: $_errorCode');
    }
  }

  Subscription? _subscription;
  String? _subscriptionUrl;
  List<String> _fallbackUrls = const <String>[];
  bool _isLoading = false;
  bool _savedSubscriptionExpired = false;
  bool _restoreFailed = false;
  bool _sessionOnly = false;
  int _generation = 0;
  String? _errorMessage;
  SubscriptionError? _errorCode;
  ({bool inProgress, SubscriptionError? error})? _refreshStatus;
  Timer? _refreshStatusTimer;
  List<LocalRuleSetRef> _activeRuleSets = const <LocalRuleSetRef>[];
  Map<String, PackSyncStatus> _ruleSetStatuses =
      const <String, PackSyncStatus>{};
  bool _hasPendingRuleSetRetries = false;

  /// Текущая подписка (null — не добавлена).
  Subscription? get subscription => _subscription;

  /// URL активной подписки.
  String? get subscriptionUrl => _subscriptionUrl;

  /// Резервные URL обновления подписки.
  List<String> get fallbackUrls => List.unmodifiable(_fallbackUrls);

  /// Домены серверов подписки (основной + резервные) для прямого обхода туннеля.
  List<String> get subscriptionHosts {
    final seen = <String>{};
    final hosts = <String>[];
    for (final raw in [
      _subscriptionUrl,
      ..._fallbackUrls,
      _subscription?.update?.url,
      ...?_subscription?.update?.fallbackUrls,
    ]) {
      if (raw == null || raw.isEmpty) continue;
      final host = Uri.tryParse(raw)?.host.trim().toLowerCase();
      if (host != null && host.isNotEmpty && seen.add(host)) {
        hosts.add(host);
      }
    }
    return List.unmodifiable(hosts);
  }

  /// Идёт ли загрузка/обновление.
  bool get isLoading => _isLoading;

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
  List<SubscriptionNode> get nodes =>
      _subscription?.selectableNodes ?? const <SubscriptionNode>[];

  /// Активные локальные `.srs`-наборы текущей подписки.
  List<LocalRuleSetRef> get activeRuleSets => _activeRuleSets;

  /// Статусы загрузки `.srs`-наборов провайдера (ключ `provider:<id>`).
  Map<String, PackSyncStatus> get ruleSetStatuses => _ruleSetStatuses;

  /// Есть ли `.srs`-наборы, которые не удалось скачать (кандидаты на докачку через VPN).
  bool get hasPendingRuleSetRetries => _hasPendingRuleSetRetries;

  /// Загружает сохранённую подписку из хранилища.
  Future<void> initialize() async {
    final storage = _storage;
    if (storage == null || _isLoading) return;
    _isLoading = true;
    _refreshStatusTimer?.cancel();
    _refreshStatus = null;
    notifyListeners();
    try {
      final String? raw;
      try {
        raw = await storage.read(key: SubscriptionConstants.storageKey);
      } catch (_) {
        _restoreFailed = true;
        _errorMessage = 'Не удалось прочитать подписку';
        _errorCode = SubscriptionError.loadFailed;
        return;
      }
      _restoreFailed = false;
      _errorMessage = null;
      _errorCode = null;
      final record = SubscriptionStorageCodec.decodeRecord(raw);
      if (record == null) return;

      _subscriptionUrl = record.url;
      final parsed = await SubscriptionParser.parse(record.raw);
      _subscription = parsed;
      _fallbackUrls = SubscriptionStorageCodec.sanitizeUrls(
        [...record.fallbackUrls, ...?parsed.update?.fallbackUrls],
        exclude: _subscriptionUrl,
      );
      _sessionOnly = false;
      _savedSubscriptionExpired = false;
      _updater?.configure(_subscription);
      unawaited(syncRuleSets());
    } on SubscriptionParseException catch (e) {
      _errorMessage = e.message;
      _errorCode = SubscriptionStorageCodec.mapParseError(e.kind);
      _savedSubscriptionExpired = e.kind == SubscriptionParseErrorKind.expired;
    } catch (e) {
      _errorMessage = 'Сохранённая подписка повреждена';
      _errorCode = SubscriptionError.broken;
      if (kDebugMode) {
        debugPrint('[SubscriptionController] broken record: ${e.runtimeType}');
      }
      await _clearStorage();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Добавляет подписку по URL (`https://` JSON или `vpn://` ваучер).
  Future<void> addFromUrl(String url) => _addFromUrl(url, persist: true);

  /// Импортирует подписку на текущий сеанс, не меняя сохранённую запись.
  Future<void> addForSession(String url) => _addFromUrl(url, persist: false);

  Future<void> _addFromUrl(String url, {required bool persist}) async {
    final trimmed = VpnSubscriptionUrl.sanitizeUrl(url);
    if (trimmed.isEmpty) {
      return _setError('Введите URL подписки', SubscriptionError.enterUrl);
    }

    final isVoucher = SubscriptionStorageCodec.isVpnVoucher(trimmed);
    await _load(
      url: isVoucher ? null : trimmed,
      rawProvider: isVoucher
          ? () async => SubscriptionFetchResult(body: trimmed, resolvedUrl: '')
          : () => _fetchWithFallbacks(trimmed),
      persist: persist,
    );
  }

  /// Добавляет подписку из сырого JSON или vpn://-ссылки (вставка/тесты).
  Future<void> addFromRaw(String rawJson) {
    return _load(
      url: null,
      rawProvider: () async =>
          SubscriptionFetchResult(body: rawJson, resolvedUrl: ''),
    );
  }

  /// Обновляет подписку по сохранённому URL и публикует статус для UI.
  Future<void> refresh() => _refresh(showStatus: true);

  Future<void> _refresh({required bool showStatus}) async {
    if (_isLoading || (_restoreFailed && !_sessionOnly)) return;
    final rawUrl = _subscriptionUrl ?? _subscription?.update?.url;
    final url = rawUrl == null ? null : VpnSubscriptionUrl.sanitizeUrl(rawUrl);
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
    _subscriptionUrl = url;
    final fallbacks = SubscriptionStorageCodec.sanitizeUrls(
      [..._fallbackUrls, ...?_subscription?.update?.fallbackUrls],
      exclude: url,
    );
    await _load(
      url: url,
      rawProvider: () => _fetchWithFallbacks(url, fallbackUrls: fallbacks),
      persist: !_sessionOnly,
      showRefreshStatus: showStatus,
    );
  }

  /// Удаляет подписку.
  Future<void> remove() async {
    _generation++;
    final removeSaved = !_sessionOnly && !_restoreFailed;
    _subscription = null;
    _subscriptionUrl = null;
    _fallbackUrls = const <String>[];
    _sessionOnly = false;
    _savedSubscriptionExpired = false;
    _activeRuleSets = const <LocalRuleSetRef>[];
    _errorMessage = null;
    _errorCode = null;
    _refreshStatusTimer?.cancel();
    _refreshStatus = null;
    _updater?.stop();
    if (removeSaved) await _clearStorage();
    notifyListeners();
  }

  @override
  void dispose() {
    _refreshStatusTimer?.cancel();
    _updater?.dispose();
    super.dispose();
  }

  Future<SubscriptionFetchResult> _fetchWithFallbacks(
    String primaryUrl, {
    List<String> fallbackUrls = const <String>[],
  }) async {
    final custom = _customFetcher;
    if (custom != null) {
      final body = await custom(primaryUrl);
      return SubscriptionFetchResult(body: body, resolvedUrl: primaryUrl);
    }
    return _httpFetcher!.fetch(primaryUrl, fallbackUrls: fallbackUrls);
  }

  void _scheduleRefreshStatusReset() {
    _refreshStatusTimer?.cancel();
    _refreshStatusTimer = Timer(SubscriptionConstants.refreshStatusLinger, () {
      final status = _refreshStatus;
      if (status?.inProgress != false || status?.error != null) return;
      _refreshStatus = null;
      notifyListeners();
    });
  }

  Future<void> _load({
    required String? url,
    required Future<SubscriptionFetchResult> Function() rawProvider,
    bool persist = true,
    bool showRefreshStatus = false,
  }) async {
    if (_isLoading || (persist && _restoreFailed)) return;
    _isLoading = true;
    _errorMessage = null;
    _errorCode = null;
    _refreshStatusTimer?.cancel();
    _refreshStatus = showRefreshStatus ? (inProgress: true, error: null) : null;
    final opGeneration = _generation;
    notifyListeners();

    try {
      final fetched = await rawProvider();
      final raw = fetched.body;

      final Subscription parsed;
      if (SubscriptionStorageCodec.isVpnVoucher(raw)) {
        final keysProvider = _keysProvider;
        if (keysProvider == null) {
          throw const VpnKeysException(
            SubscriptionError.noKeys,
            'Ключи vpn:// не настроены',
          );
        }
        parsed = await SubscriptionStorageCodec.parseVpnVoucher(
          raw,
          await keysProvider(),
        );
      } else {
        parsed = await SubscriptionParser.parse(raw);
      }

      if (opGeneration != _generation) return;

      _subscription = parsed;
      _savedSubscriptionExpired = false;
      _sessionOnly = !persist;

      final updateUrl = parsed.update?.url.isNotEmpty == true
          ? VpnSubscriptionUrl.sanitizeUrl(parsed.update!.url)
          : null;
      final resolvedUrl = fetched.resolvedUrl.isNotEmpty
          ? VpnSubscriptionUrl.sanitizeUrl(fetched.resolvedUrl)
          : null;
      _subscriptionUrl =
          fetched.newDomainUrl ?? updateUrl ?? url ?? resolvedUrl;
      _fallbackUrls = SubscriptionStorageCodec.sanitizeUrls(
        [
          ...fetched.fallbackUrls,
          ...?parsed.update?.fallbackUrls,
          if (url != null &&
              _subscriptionUrl != null &&
              url != _subscriptionUrl)
            url,
        ],
        exclude: _subscriptionUrl,
      );

      if (persist) {
        final isRawUriList = !raw.trimLeft().startsWith('{') &&
            !SubscriptionStorageCodec.isVpnVoucher(raw);
        await _persist(rawOverride: isRawUriList ? raw : null);
      }
      if (opGeneration != _generation) return;
      _updater?.configure(parsed);
      unawaited(syncRuleSets());
    } on SubscriptionParseException catch (e) {
      _errorMessage = e.message;
      _errorCode = SubscriptionStorageCodec.mapParseError(e.kind);
    } on SubscriptionFetchException catch (e) {
      if (kDebugMode) {
        debugPrint('[SubscriptionController] fetch failed: ${e.kind}');
      }
      _errorCode = SubscriptionStorageCodec.mapFetchError(e.kind);
      _errorMessage = SubscriptionStorageCodec.fetchDebugMessage(_errorCode!);
    } on DioException catch (e) {
      if (kDebugMode) {
        debugPrint('[SubscriptionController] fetch failed: ${e.type}');
      }
      _errorMessage = 'Сеть недоступна или сервер подписки не ответил';
      _errorCode = SubscriptionError.network;
    } on VpnKeysException catch (e) {
      _errorMessage = e.debugMessage;
      _errorCode = e.code;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SubscriptionController] load failed: ${e.runtimeType}');
      }
      _errorMessage = 'Не удалось загрузить подписку';
      _errorCode = SubscriptionError.loadFailed;
    } finally {
      _isLoading = false;
      if (showRefreshStatus && opGeneration == _generation) {
        _refreshStatus = (inProgress: false, error: _errorCode);
        _scheduleRefreshStatusReset();
      }
      notifyListeners();
    }
  }

  Future<void> _persist({String? rawOverride}) async {
    final storage = _storage;
    final subscription = _subscription;
    if (storage == null || subscription == null) return;
    try {
      await SubscriptionStorageCodec.persistRecord(
        storage,
        url: _subscriptionUrl,
        fallbackUrls: _fallbackUrls,
        raw: rawOverride ?? jsonEncode(subscription.toJson()),
      );
    } catch (e) {
      _errorMessage = 'Не удалось сохранить подписку: $e';
      _errorCode = SubscriptionError.saveFailed;
    }
  }

  Future<void> _clearStorage() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.delete(key: SubscriptionConstants.storageKey);
    } catch (_) {}
  }

  void _setError(String message, SubscriptionError code) {
    _errorMessage = message;
    _errorCode = code;
    notifyListeners();
  }

  /// Синхронизирует внешние `.srs`-наборы подписки через [RuleSetSyncService].
  ///
  /// Правило 32: сбой скачивания не ломает подписку — используется LKG-кэш.
  Future<void> syncRuleSets() async {
    final sync = _ruleSetSync;
    final descriptors =
        _subscription?.splitTunnel?.ruleSets ?? const <SubscriptionRuleSet>[];
    if (sync == null || descriptors.isEmpty) {
      _hasPendingRuleSetRetries = false;
      _ruleSetStatuses = const <String, PackSyncStatus>{};
      if (_activeRuleSets.isNotEmpty) {
        _activeRuleSets = const <LocalRuleSetRef>[];
        notifyListeners();
        _onRuleSetsUpdated?.call();
      }
      return;
    }

    // Подписка могла быть удалена или заменена, пока сети отвечали:
    // устаревший результат не должен воскресить чужие rule-set'ы.
    final generation = _generation;
    final outcome = await sync.syncAll(descriptors);
    if (generation != _generation) return;
    _hasPendingRuleSetRetries = outcome.hasPendingRetries;
    _ruleSetStatuses = outcome.statuses;
    _activeRuleSets = outcome.ruleSets;
    notifyListeners();
    _onRuleSetsUpdated?.call();
  }
}
