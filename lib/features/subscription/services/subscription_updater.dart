/// Планировщик фонового автообновления подписки по `update.interval`
/// с защитой Last-Known-Good (LKG-fallback при любой ошибке сети/парсинга).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/subscription_constants.dart';
import '../../settings/models/subscription_auto_update_interval.dart';
import '../models/subscription.dart';

/// Колбэк выполнения одного обновления подписки.
typedef SubscriptionRefreshCallback = Future<void> Function();

/// Статус последнего фонового автообновления.
enum SubscriptionUpdateStatus {
  /// Ожидание следующего тика.
  idle,

  /// Идёт фоновое обновление.
  updating,

  /// Последнее обновление прошло успешно.
  succeeded,

  /// Ошибка обновления: сохранена LKG-подписка.
  fallbackLkg,
}

/// Сервис фонового автообновления подписки.
class SubscriptionUpdater {
  /// Создаёт планировщик автообновления.
  SubscriptionUpdater({
    SubscriptionRefreshCallback? onRefresh,
    int minIntervalSeconds = SubscriptionConstants.minAutoUpdateIntervalSeconds,
    DateTime Function()? clock,
  })  : _onRefresh = onRefresh,
        _minIntervalSeconds = minIntervalSeconds,
        _clock = clock ?? DateTime.now;

  SubscriptionRefreshCallback? _onRefresh;
  bool Function()? _isBusy;
  final int _minIntervalSeconds;
  final DateTime Function() _clock;
  final List<int> _retryBackoffSeconds =
      SubscriptionConstants.autoUpdateRetryBackoffSeconds;

  Timer? _timer;
  bool _isPeriodic = false;
  Duration? _activeInterval;
  DateTime? _nextDueAt;
  bool _isUpdating = false;
  Future<bool>? _inFlight;
  int _consecutiveFailures = 0;
  DateTime? _lastAttemptAt;
  DateTime? _lastSuccessAt;
  SubscriptionUpdateStatus _status = SubscriptionUpdateStatus.idle;

  /// Текущий статус автообновления.
  SubscriptionUpdateStatus get status => _status;

  /// Идёт ли прямо сейчас цикл обновления.
  bool get isUpdating => _isUpdating;

  /// Интервал активного расписания (null если автообновление остановлено).
  Duration? get activeInterval => _activeInterval;

  /// Плановое время следующего автообновления (null если остановлено).
  DateTime? get nextDueAt => _nextDueAt;

  /// Число подряд неудачных попыток обновления (сбрасывается при успехе).
  int get consecutiveFailures => _consecutiveFailures;

  /// Время последней попытки обновления.
  DateTime? get lastAttemptAt => _lastAttemptAt;

  /// Время последнего успешного обновления.
  DateTime? get lastSuccessAt => _lastSuccessAt;

  /// Задаёт колбэк обновления (удобно при связывании в конструкторе контроллера).
  void bindRefreshHandler(
    SubscriptionRefreshCallback handler, {
    bool Function()? isBusy,
  }) {
    _onRefresh = handler;
    _isBusy = isBusy;
  }

  /// Настраивает расписание с учётом интервала сервиса и выбора пользователя.
  ///
  /// Приоритет (правило приложения): ручной интервал из настроек главнее
  /// интервала сервиса; в режиме [SubscriptionAutoUpdateInterval.auto]
  /// используется интервал подписки (`update.interval` или HTTP-заголовок),
  /// а при [SubscriptionAutoUpdateInterval.off] автообновление отключается.
  /// Если [lastUpdatedAt] старше интервала — сразу запускает догон.
  void configure(
    Subscription? subscription, {
    String? subscriptionUrl,
    SubscriptionAutoUpdateInterval preference =
        SubscriptionAutoUpdateInterval.auto,
    int? headerIntervalSeconds,
    DateTime? lastUpdatedAt,
  }) {
    final interval = resolveInterval(
      subscription,
      subscriptionUrl: subscriptionUrl,
      preference: preference,
      headerIntervalSeconds: headerIntervalSeconds,
      minIntervalSeconds: _minIntervalSeconds,
    );
    if (interval == null) {
      stop();
      return;
    }

    if (lastUpdatedAt != null &&
        (_lastSuccessAt == null || lastUpdatedAt.isAfter(_lastSuccessAt!))) {
      _lastSuccessAt = lastUpdatedAt;
    }

    final now = _clock();
    // Идёт пауза после сбоев: перенастройка (например, после смены настроек)
    // не должна сбрасывать backoff и немедленно дёргать сервер (A43).
    final pendingRetryAt = _nextDueAt;
    if (_consecutiveFailures > 0 &&
        pendingRetryAt != null &&
        pendingRetryAt.isAfter(now)) {
      if (_activeInterval != interval || _timer == null || _isPeriodic) {
        _scheduleRetry(pendingRetryAt.difference(now), interval);
      }
      return;
    }
    final reference = lastUpdatedAt ?? _lastSuccessAt;

    if (reference == null) {
      if (_timer != null && _activeInterval == interval && _isPeriodic) {
        return;
      }
      _schedulePeriodic(interval, now);
      return;
    }

    final elapsed = now.difference(reference);
    if (elapsed >= interval) {
      _schedulePeriodic(interval, now);
      _nextDueAt = now;
      if (!_isUpdating) unawaited(triggerNow());
      return;
    }

    if (elapsed > Duration.zero) {
      final remaining = interval - elapsed;
      final dueAt = reference.add(interval);
      if (_timer != null &&
          _activeInterval == interval &&
          !_isPeriodic &&
          _nextDueAt == dueAt) {
        return;
      }
      _scheduleCatchUp(remaining, interval, dueAt);
      return;
    }

    if (_timer != null && _activeInterval == interval && _isPeriodic) {
      _nextDueAt = reference.add(interval);
      return;
    }
    _schedulePeriodic(interval, now);
  }

  /// Вычисляет итоговый интервал автообновления или `null`, если оно выключено.
  static Duration? resolveInterval(
    Subscription? subscription, {
    String? subscriptionUrl,
    SubscriptionAutoUpdateInterval preference =
        SubscriptionAutoUpdateInterval.auto,
    int? headerIntervalSeconds,
    int minIntervalSeconds = SubscriptionConstants.minAutoUpdateIntervalSeconds,
  }) {
    if (subscription == null || !preference.isEnabled) return null;

    final hasUrl = (subscriptionUrl?.trim().isNotEmpty ?? false) ||
        (subscription.update?.url.trim().isNotEmpty ?? false);
    if (!hasUrl) return null;

    final int rawSeconds;
    if (preference.duration != null) {
      rawSeconds = preference.duration!.inSeconds;
    } else if (subscription.update != null) {
      final update = subscription.update!;
      if (update.hasExplicitInterval) {
        if (update.intervalSeconds <= 0) return null;
        rawSeconds = update.intervalSeconds;
      } else {
        rawSeconds = headerIntervalSeconds ?? update.intervalSeconds;
        if (rawSeconds <= 0) return null;
      }
    } else {
      rawSeconds = headerIntervalSeconds ??
          SubscriptionConstants.defaultAutoUpdateIntervalSeconds;
      if (rawSeconds <= 0) return null;
    }

    final clampedSeconds =
        rawSeconds < minIntervalSeconds ? minIntervalSeconds : rawSeconds;
    return Duration(seconds: clampedSeconds);
  }

  /// Догоняет пропущенное обновление, если срок уже наступил (при возврате в приложение).
  Future<bool> checkDueIfNeeded() async {
    final interval = _activeInterval;
    final dueAt = _nextDueAt;
    if (interval == null || dueAt == null || _isUpdating) return false;
    final now = _clock();
    if (now.isBefore(dueAt)) return false;

    _schedulePeriodic(interval, now);
    return triggerNow();
  }

  void _schedulePeriodic(Duration interval, DateTime now) {
    _cancelTimer();
    _activeInterval = interval;
    _isPeriodic = true;
    _nextDueAt = now.add(interval);
    _timer = Timer.periodic(interval, (_) {
      _nextDueAt = _clock().add(interval);
      unawaited(triggerNow());
    });
  }

  void _scheduleCatchUp(Duration delay, Duration interval, DateTime dueAt) {
    _cancelTimer();
    _activeInterval = interval;
    _isPeriodic = false;
    _nextDueAt = dueAt;
    _timer = Timer(delay, () {
      _schedulePeriodic(interval, _clock());
      unawaited(triggerNow());
    });
  }

  void _scheduleRetry(Duration delay, Duration interval) {
    _cancelTimer();
    _activeInterval = interval;
    _isPeriodic = false;
    _nextDueAt = _clock().add(delay);
    _timer = Timer(delay, () {
      _schedulePeriodic(interval, _clock());
      unawaited(triggerNow());
    });
  }

  /// Немедленно запускает цикл обновления с защитой от повторного входа и LKG-fallback.
  ///
  /// Повторный вызов во время уже идущего обновления не игнорируется: он
  /// присоединяется к нему и возвращает тот же результат (B39).
  ///
  /// Returns: `true` при успешном обновлении, `false` при сбое (LKG сохранён).
  Future<bool> triggerNow({bool Function()? isSuccess}) {
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    final handler = _onRefresh;
    if (handler == null || _isUpdating || (_isBusy?.call() ?? false)) {
      return Future<bool>.value(false);
    }
    final future = _triggerOnce(handler, isSuccess);
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
    return future;
  }

  Future<bool> _triggerOnce(
    SubscriptionRefreshCallback handler,
    bool Function()? isSuccess,
  ) async {
    _isUpdating = true;
    _status = SubscriptionUpdateStatus.updating;
    _lastAttemptAt = _clock();

    try {
      await handler();
      final ok = isSuccess?.call() ?? true;
      if (ok) {
        _markSucceeded();
        return true;
      }
      _markFailedWithBackoff();
      return false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SubscriptionUpdater] LKG fallback: ${e.runtimeType}');
      }
      _markFailedWithBackoff();
      return false;
    } finally {
      _isUpdating = false;
    }
  }

  void _markSucceeded() {
    final completedAt = _clock();
    _consecutiveFailures = 0;
    _lastSuccessAt = completedAt;
    _status = SubscriptionUpdateStatus.succeeded;
    final interval = _activeInterval;
    if (interval != null) {
      if (!_isPeriodic) {
        _schedulePeriodic(interval, completedAt);
      } else {
        _nextDueAt = completedAt.add(interval);
      }
    }
  }

  void _markFailedWithBackoff() {
    _consecutiveFailures++;
    _status = SubscriptionUpdateStatus.fallbackLkg;
    final interval = _activeInterval;
    if (interval == null || _retryBackoffSeconds.isEmpty) return;
    final index =
        (_consecutiveFailures - 1).clamp(0, _retryBackoffSeconds.length - 1);
    final candidate = Duration(seconds: _retryBackoffSeconds[index]);
    if (candidate < interval) {
      _scheduleRetry(candidate, interval);
    } else {
      _nextDueAt = _clock().add(interval);
    }
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
    _isPeriodic = false;
  }

  /// Останавливает фоновое автообновление.
  void stop() {
    _cancelTimer();
    _consecutiveFailures = 0;
    _activeInterval = null;
    _nextDueAt = null;
  }

  /// Освобождает ресурсы.
  void dispose() {
    stop();
  }
}
