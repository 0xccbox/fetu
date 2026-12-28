/// Контроллер провайдеров: основная подписка и дополнительные источники.
///
/// Основная подписка ([SubscriptionController]) по-прежнему отвечает за
/// маршрутизацию, `.srs`-наборы и автообновление. Дополнительные провайдеры
/// — такие же контроллеры со своим ключом хранилища: у каждого свои серверы,
/// название и ссылки (сайт, бот, поддержка), но без влияния на правила
/// раздельного туннелирования.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/subscription_constants.dart';
import '../../../core/diagnostics/core_event_log.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../settings/models/subscription_auto_update_interval.dart';
import '../models/provider_refresh_summary.dart';
import '../models/share_models.dart';
import '../models/subscription_error.dart';
import '../services/subscription_index_codec.dart';
import 'subscription_controller.dart';

/// Создаёт контроллер дополнительного провайдера с записью под [storageKey].
typedef ExtraProviderFactory = SubscriptionController Function(
  String storageKey,
);

/// Колбэк очистки связанных данных после удаления провайдера.
typedef ProviderRemovedCallback = Future<void> Function({
  required Set<String> removedNodeIds,
  required Set<String> remainingNodeIds,
});

/// Сброс защищённого хранилища после сбоя чтения.
typedef ProviderResetCallback = Future<bool> Function();

/// Список провайдеров для главного экрана.
class ProvidersController extends ChangeNotifier {
  /// Создаёт контроллер поверх основной подписки [primary].
  ///
  /// [storage] хранит список ключей дополнительных записей; сами записи
  /// пишут их контроллеры, созданные [createExtra].
  ProvidersController({
    required this.primary,
    required ExtraProviderFactory createExtra,
    KeyValueStorage? storage,
    DateTime Function()? clock,
    ProviderRemovedCallback? onProviderRemoved,
    ProviderResetCallback? onResetProtectedStorage,
  })  : _createExtra = createExtra,
        _storage = storage,
        _clock = clock ?? DateTime.now,
        _onProviderRemoved = onProviderRemoved,
        _onResetProtectedStorage = onResetProtectedStorage {
    primary.addListener(notifyListeners);
  }

  /// Часы для уникальных ключей записей (подменяются в тестах).
  final DateTime Function() _clock;

  /// Основная подписка.
  final SubscriptionController primary;

  final ExtraProviderFactory _createExtra;
  final KeyValueStorage? _storage;
  final ProviderRemovedCallback? _onProviderRemoved;
  final ProviderResetCallback? _onResetProtectedStorage;
  final List<SubscriptionController> _extras = <SubscriptionController>[];
  final Set<String> _usedExtraKeys = <String>{};
  int _lastExtraStamp = 0;
  SubscriptionAutoUpdateInterval _autoUpdatePreference =
      SubscriptionAutoUpdateInterval.auto;
  List<SubscriptionController>? _allCache;
  Future<void>? _initialLoad;
  bool _initialized = false;
  bool _disposed = false;

  /// Завершение первичной загрузки основного и дополнительных провайдеров.
  ///
  /// Старт приложения не ждёт защищённое хранилище; координаторы, которым
  /// нужен готовый список (автоподключение), ждут этот Future.
  Future<void> get ready async {
    final pending = _initialLoad;
    await Future.wait<void>([
      primary.ready,
      if (pending != null) pending,
    ]);
  }

  /// Первичная загрузка дополнительных провайдеров завершилась.
  bool get isInitialized => _initialized;

  /// Дополнительные провайдеры в порядке добавления.
  List<SubscriptionController> get extras => List.unmodifiable(_extras);

  /// Все провайдеры: основной первым.
  ///
  /// Список кэшируется до изменения состава: главный экран читает его
  /// многократно за кадр, а провайдеры меняются редко.
  List<SubscriptionController> get all =>
      _allCache ??= List.unmodifiable([primary, ..._extras]);

  /// Идёт загрузка у любого из провайдеров.
  bool get isLoading => all.any((c) => c.isLoading);

  /// Можно ли добавить ещё одного провайдера.
  bool get canAddExtra =>
      _extras.length < SubscriptionConstants.maxExtraProviders;

  /// Есть ли у основного слота подписка или сохранённая запись.
  bool get primaryOccupied =>
      primary.subscription != null ||
      primary.isExpired ||
      primary.restoreFailed;

  /// Применяет общую настройку автообновления ко всем подпискам (основной и доп.).
  void applyAutoUpdatePreference(SubscriptionAutoUpdateInterval preference) {
    _autoUpdatePreference = preference;
    for (final controller in all) {
      controller.setAutoUpdatePreference(preference);
    }
  }

  /// Проверяет, не наступил ли срок фонового обновления у любого из провайдеров.
  Future<void> checkAutoUpdatesIfDue() async {
    await Future.wait<void>([
      for (final controller in all) controller.checkAutoUpdateIfDue(),
    ]);
  }

  /// Обновляет все подписки, у которых есть ссылка обновления.
  ///
  /// Уже идущее обновление не запускается повторно: метод дожидается его
  /// завершения, чтобы индикатор жеста не пропадал раньше времени. Возвращает
  /// краткий итог для микроуведомления; ошибки отдельного провайдера не
  /// прерывают обновление остальных.
  Future<ProviderRefreshSummary> refreshAll() async {
    final targets = [
      for (final controller in all)
        if ((controller.subscriptionUrl != null ||
                controller.subscription?.update?.url != null) &&
            !(controller.restoreFailed && !controller.sessionOnly))
          controller,
    ];
    final results = await Future.wait<bool>([
      for (final controller in targets)
        () async {
          try {
            if (controller.isLoading) {
              await controller.whenLoaded;
            } else {
              await controller.refresh();
            }
            return controller.errorCode == null;
          } catch (e) {
            // Неожиданный сбой одного провайдера не должен отменять итог
            // и обновление остальных; в лог — только тип ошибки.
            if (kDebugMode) {
              debugPrint(
                '[ProvidersController] refresh failed: ${e.runtimeType}',
              );
            }
            return false;
          }
        }(),
    ]);
    return ProviderRefreshSummary(
      total: targets.length,
      updated: results.where((ok) => ok).length,
    );
  }

  /// Читает сохранённые дополнительные записи.
  Future<void> initialize() {
    final load = _initialize().whenComplete(() => _initialized = true);
    _initialLoad ??= load;
    return load;
  }

  Future<void> _initialize() async {
    final storage = _storage;
    if (storage == null) return;
    final String? raw;
    try {
      raw = await storage.read(key: SubscriptionConstants.extraIndexKey);
    } catch (_) {
      return;
    }
    if (_disposed) return;
    var changed = false;
    final keys = SubscriptionIndexCodec.decode(raw)
        .take(SubscriptionConstants.maxExtraProviders)
        .toList(growable: false);
    final initialized = await Future.wait([
      for (final key in keys)
        () async {
          final controller = _createExtra(key);
          await controller.initialize();
          return controller;
        }(),
    ]);
    if (_disposed) {
      for (final controller in initialized) {
        controller.dispose();
      }
      return;
    }
    for (final controller in initialized) {
      _usedExtraKeys.add(controller.storageKey);
    }
    for (final controller in initialized) {
      final usable = controller.subscription != null ||
          controller.isExpired ||
          controller.restoreFailed;
      if (!usable) {
        controller.dispose();
        changed = true;
        continue;
      }
      controller.setAutoUpdatePreference(_autoUpdatePreference);
      controller.addListener(notifyListeners);
      _extras.add(controller);
      _allCache = null;
    }
    if (changed) await _saveIndex();
    notifyListeners();
  }

  /// Добавляет подписку: в свободный основной слот или как нового провайдера.
  ///
  /// Повторный адрес обновляет существующего провайдера. Возвращает код
  /// ошибки или null при успехе.
  Future<SubscriptionError?> addFromUrl(String url) async {
    final canonical = canonicalSubscriptionUrl(url);
    for (final existing in all) {
      final currentUrl = existing.subscriptionUrl;
      if (canonical.isNotEmpty &&
          currentUrl != null &&
          canonicalSubscriptionUrl(currentUrl) == canonical) {
        await existing.refresh();
        return existing.errorCode;
      }
    }
    if (!primaryOccupied) {
      await primary.addFromUrl(url);
      return primary.errorCode;
    }
    if (!canAddExtra) return SubscriptionError.limitReached;
    final controller = _createExtra(_nextExtraStorageKey());
    controller.setAutoUpdatePreference(_autoUpdatePreference);
    await controller.addFromUrl(url);
    final error = controller.errorCode;
    if (controller.subscription == null) {
      controller.dispose();
      return error ?? SubscriptionError.loadFailed;
    }
    controller.addListener(notifyListeners);
    _extras.add(controller);
    _allCache = null;
    final indexSaved = await _saveIndex();
    if (!indexSaved) {
      // Индекс не записался: после перезапуска провайдера не было бы, значит
      // не показываем его и сейчас (B40).
      _extras.remove(controller);
      _allCache = null;
      controller.removeListener(notifyListeners);
      controller.dispose();
      notifyListeners();
      return SubscriptionError.saveFailed;
    }
    notifyListeners();
    if (error != null) return error;
    return null;
  }

  /// Удаляет провайдера; основной слот просто освобождается.
  ///
  /// Возвращает `true`, если провайдер убран из памяти и индекса; `false` —
  /// если запись индекса не удалась и провайдер оставлен на месте (B40).
  Future<bool> remove(SubscriptionController controller) async {
    if (identical(controller, primary)) {
      final removedIds = _nodeIds(primary);
      await primary.remove();
      final removed = primary.subscription == null;
      if (removed) await _notifyRemoved(removedIds);
      return removed;
    }
    if (!_extras.contains(controller)) return true;
    final index = _extras.indexOf(controller);
    final removedIds = _nodeIds(controller);
    // Сначала убираем ключ из индекса, затем запись подписки: если запись
    // индекса не удалась, провайдер остаётся в памяти и на экране (B40).
    final previous = List<SubscriptionController>.from(_extras);
    _extras.removeAt(index);
    _allCache = null;
    final indexSaved = await _saveIndex();
    if (!indexSaved) {
      _extras
        ..clear()
        ..addAll(previous);
      _allCache = null;
      notifyListeners();
      return false;
    }
    controller.removeListener(notifyListeners);
    await controller.remove();
    await _notifyRemoved(removedIds);
    controller.dispose();
    notifyListeners();
    return true;
  }

  /// Генерирует свободный ключ дополнительного провайдера синхронно до `await`.
  ///
  /// Даже если часы стоят на месте (один тик) или два `addFromUrl` идут
  /// параллельно, ключ не совпадёт ни с существующими, ни с незавершёнными
  /// записями, и одна подписка не перезапишет в хранилище другую.
  String _nextExtraStorageKey() {
    final taken = <String>{
      primary.storageKey,
      for (final c in _extras) c.storageKey,
      ..._usedExtraKeys,
    };
    var stamp = _clock().microsecondsSinceEpoch;
    if (stamp <= _lastExtraStamp) stamp = _lastExtraStamp + 1;
    var candidate = '${SubscriptionConstants.extraKeyPrefix}$stamp';
    while (taken.contains(candidate)) {
      stamp++;
      candidate = '${SubscriptionConstants.extraKeyPrefix}$stamp';
    }
    _lastExtraStamp = stamp;
    _usedExtraKeys.add(candidate);
    return candidate;
  }

  static Set<String> _nodeIds(SubscriptionController controller) => {
        for (final node in controller.nodes) node.id,
      };

  Future<void> _notifyRemoved(Set<String> removedNodeIds) async {
    final callback = _onProviderRemoved;
    if (callback == null || removedNodeIds.isEmpty) return;
    final remaining = {
      for (final provider in all)
        for (final node in provider.nodes) node.id,
    };
    try {
      await callback(
        removedNodeIds: removedNodeIds,
        remainingNodeIds: remaining,
      );
    } catch (_) {
      // Очистка вторичных данных не должна срывать удаление провайдера.
    }
  }

  /// Сбрасывает защищённое хранилище и связанные данные после сбоя чтения.
  Future<bool> resetProtectedStorage() async {
    final handler = _onResetProtectedStorage;
    if (handler == null) return false;
    try {
      return await handler();
    } catch (_) {
      CoreEventLog.instance.recordSubsystemIssue('providers_clear_failed');
      return false;
    }
  }

  /// Стирает сохранённые записи провайдеров (включая повреждённые) и очищает
  /// контроллеры в памяти, не трогая настройки и правила в Hive.
  Future<void> clearStoredProviders() async {
    final storage = _storage;
    final keys = <String>{
      primary.storageKey,
      for (final controller in _extras) controller.storageKey,
    };
    if (storage != null) {
      try {
        final raw =
            await storage.read(key: SubscriptionConstants.extraIndexKey);
        keys.addAll(SubscriptionIndexCodec.decode(raw));
      } catch (_) {
        // Индекс мог быть повреждён — чистим то, что знаем.
      }
      for (final key in keys) {
        try {
          await storage.delete(key: key);
        } catch (_) {
          // Не удалённая запись может вернуться после перезапуска — фиксируем.
          CoreEventLog.instance.recordSubsystemIssue(
            'providers_clear_failed',
            level: CoreLogLevel.warn,
          );
        }
      }
      try {
        await storage.delete(key: SubscriptionConstants.extraIndexKey);
      } catch (_) {
        CoreEventLog.instance.recordSubsystemIssue(
          'providers_clear_failed',
          level: CoreLogLevel.warn,
        );
      }
    }
    final extras = List<SubscriptionController>.from(_extras);
    _extras.clear();
    _allCache = null;
    for (final controller in extras) {
      controller.removeListener(notifyListeners);
      await controller.remove();
      controller.dispose();
    }
    await primary.remove();
    notifyListeners();
  }

  /// Удаляет основную и все дополнительные подписки (при полном сбросе приложения).
  Future<void> clearAll() async {
    final snapshot = List<SubscriptionController>.from(_extras);
    _extras.clear();
    _allCache = null;
    for (final controller in snapshot) {
      controller.removeListener(notifyListeners);
      await controller.remove();
      controller.dispose();
    }
    await primary.remove();
    await _storage?.delete(key: SubscriptionConstants.extraIndexKey);
    notifyListeners();
  }

  /// Провайдер, которому принадлежит [subscription], или null.
  SubscriptionController? ownerOf(Object? subscription) {
    if (subscription == null) return null;
    for (final controller in all) {
      if (identical(controller.subscription, subscription)) return controller;
    }
    return null;
  }

  Future<bool> _saveIndex() async {
    final storage = _storage;
    if (storage == null) return true;
    try {
      await storage.write(
        key: SubscriptionConstants.extraIndexKey,
        value: SubscriptionIndexCodec.encode(
          [for (final c in _extras) c.storageKey],
        ),
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ProvidersController] index save failed: ${e.runtimeType}');
      }
      return false;
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    primary.removeListener(notifyListeners);
    for (final controller in _extras) {
      controller.removeListener(notifyListeners);
      controller.dispose();
    }
    super.dispose();
  }
}
