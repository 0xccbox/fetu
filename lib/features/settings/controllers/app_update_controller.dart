/// Контроллер проверки обновлений приложения (ChangeNotifier).
library;

import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/settings_constants.dart';
import '../../../core/diagnostics/core_event_log.dart';
import '../../../core/storage/key_value_storage.dart';
import '../services/app_update_checker.dart';

/// Хранит статус проверки обновлений для настроек и уведомления на главной.
class AppUpdateController extends ChangeNotifier {
  /// Создаёт контроллер поверх [checker].
  ///
  /// [storage] сохраняет момент последней успешной проверки и отложенную
  /// пользователем версию уведомления между запусками.
  AppUpdateController({
    AppUpdateChecker? checker,
    KeyValueStorage? storage,
    DateTime Function()? clock,
    bool playBuild = AppConstants.playBuild,
  })  : _checker = checker ?? AppUpdateChecker(storage: storage),
        _storage = storage,
        _clock = clock ?? (() => DateTime.now().toUtc()),
        _playBuild = playBuild;

  final AppUpdateChecker _checker;
  final KeyValueStorage? _storage;
  final DateTime Function() _clock;
  final bool _playBuild;

  AppUpdateCheckResult _result = const AppUpdateCheckResult.idle();
  String? _dismissedVersion;
  DateTime? _lastCheckedAt;
  DateTime? _lastBackgroundAttemptAt;
  Future<void>? _storageLoadInFlight;
  Future<AppUpdateCheckResult>? _checkInFlight;
  bool _storageLoaded = false;
  bool _backgroundInFlight = false;
  int _requestEpoch = 0;
  bool _disposed = false;

  /// Последний результат проверки.
  AppUpdateCheckResult get result => _result;

  /// Выполняется ли ручной запрос прямо сейчас.
  bool get isChecking => _result.status == AppUpdateStatus.checking;

  /// Есть ли доступное обновление по итогам последней проверки.
  bool get hasUpdate =>
      !_playBuild && _result.status == AppUpdateStatus.available;

  /// Подтверждена ли подпись метаданных последнего релиза.
  bool get isSignatureVerified =>
      _result.source == AppUpdateCheckSource.signedManifest;

  /// Безопасная HTTPS-ссылка на загрузку обновления.
  String get downloadUrl =>
      _result.releaseUrl ?? AppConstants.latestReleaseWebUrl;

  /// Показывать ли уведомление-баннер на главном экране.
  bool get shouldShowBanner {
    final latest = _result.latestVersion;
    return hasUpdate &&
        latest != null &&
        latest.isNotEmpty &&
        latest != _dismissedVersion;
  }

  /// Запускает ручную проверку обновлений (защищено от параллельных вызовов).
  Future<AppUpdateCheckResult> checkNow() async {
    if (_playBuild || _disposed || isChecking) return _result;
    final epoch = ++_requestEpoch;
    _result = AppUpdateCheckResult(
      status: AppUpdateStatus.checking,
      latestVersion: _result.latestVersion,
      releaseUrl: _result.releaseUrl,
      checkedAt: _result.checkedAt,
      source: _result.source,
      manifest: _result.manifest,
    );
    notifyListeners();

    await _ensureStorageLoaded();
    if (_disposed || epoch != _requestEpoch) return _result;

    final next = await _checkOnce();
    if (_disposed || epoch != _requestEpoch) return next;
    _result = next;
    if (next.status == AppUpdateStatus.upToDate ||
        next.status == AppUpdateStatus.available) {
      await _recordSuccessfulCheck();
      if (_disposed || epoch != _requestEpoch) return next;
    }
    notifyListeners();
    return next;
  }

  /// Выполняет тихую фоновую проверку, если с прошлой прошло достаточно времени.
  ///
  /// В оффлайне или при сбое сети не затирает состояние ошибкой и не пугает
  /// пользователя; следующая фоновая попытка повторится не раньше чем через час.
  Future<void> checkInBackgroundIfDue() async {
    if (_playBuild || _disposed || isChecking || _backgroundInFlight) return;
    _backgroundInFlight = true;
    final epoch = _requestEpoch;
    try {
      await _ensureStorageLoaded();
      if (_disposed || isChecking || epoch != _requestEpoch) return;

      final now = _clock().toUtc();
      if (_isWithinWindow(
        now,
        _lastCheckedAt,
        AppConstants.updateAutoCheckInterval,
      )) {
        return;
      }
      if (_isWithinWindow(
        now,
        _lastBackgroundAttemptAt,
        AppConstants.updateAutoCheckRetryDelay,
      )) {
        return;
      }
      _lastBackgroundAttemptAt = now;

      final next = await _checkOnce();
      if (_disposed || isChecking || epoch != _requestEpoch) return;
      if (next.status != AppUpdateStatus.upToDate &&
          next.status != AppUpdateStatus.available) {
        return;
      }
      await _recordSuccessfulCheck();
      if (_disposed || isChecking || epoch != _requestEpoch) return;
      _result = next;
      notifyListeners();
    } finally {
      _backgroundInFlight = false;
    }
  }

  /// Один общий сетевой запрос для ручной и фоновой проверки (A58).
  ///
  /// Если запрос уже идёт, второй вызов ждёт тот же результат и не делает
  /// повторный запрос к манифесту.
  Future<AppUpdateCheckResult> _checkOnce() {
    final existing = _checkInFlight;
    if (existing != null) return existing;
    final created = _checker.checkLatest();
    late final Future<AppUpdateCheckResult> tracked;
    tracked = created.whenComplete(() {
      if (identical(_checkInFlight, tracked)) _checkInFlight = null;
    });
    _checkInFlight = tracked;
    return tracked;
  }

  /// Скрывает уведомление для текущей найденной версии до выхода следующей.
  ///
  /// Возвращает `false`, если сохранить выбор не удалось: тогда баннер
  /// возвращается на экран, а не исчезает до перезапуска.
  Future<bool> dismissBanner() async {
    final latest = _result.latestVersion;
    if (_disposed || latest == null || latest.isEmpty) return false;
    final previous = _dismissedVersion;
    _dismissedVersion = latest;
    notifyListeners();
    final storage = _storage;
    if (storage == null) return true;
    try {
      await storage.write(
        key: SettingsConstants.updateDismissedVersionStorageKey,
        value: latest,
      );
      return true;
    } on Object {
      if (_dismissedVersion == latest) _dismissedVersion = previous;
      if (!_disposed) notifyListeners();
      CoreEventLog.instance.recordSubsystemIssue('update_dismiss_save_failed');
      return false;
    }
  }

  static bool _isWithinWindow(
    DateTime now,
    DateTime? previous,
    Duration window,
  ) {
    if (previous == null) return false;
    final elapsed = now.difference(previous);
    // При откате системных часов назад (elapsed < 0) не замораживаем проверку.
    return elapsed >= Duration.zero && elapsed < window;
  }

  Future<void> _ensureStorageLoaded() {
    if (_storageLoaded) return Future<void>.value();
    final inFlight = _storageLoadInFlight;
    if (inFlight != null) return inFlight;
    final created = _readStorageOnce();
    _storageLoadInFlight = created;
    return created.whenComplete(() {
      if (identical(_storageLoadInFlight, created)) {
        _storageLoadInFlight = null;
      }
    });
  }

  Future<void> _readStorageOnce() async {
    final storage = _storage;
    if (storage == null) {
      _storageLoaded = true;
      return;
    }
    try {
      final rawChecked = await storage.read(
        key: SettingsConstants.updateLastCheckedAtStorageKey,
      );
      if (rawChecked != null && rawChecked.isNotEmpty) {
        final parsed = DateTime.tryParse(rawChecked);
        if (parsed != null) {
          final parsedUtc = parsed.toUtc();
          final current = _lastCheckedAt;
          if (current == null || parsedUtc.isAfter(current)) {
            _lastCheckedAt = parsedUtc;
          }
        }
      }
      final rawDismissed = await storage.read(
        key: SettingsConstants.updateDismissedVersionStorageKey,
      );
      if (rawDismissed != null && rawDismissed.trim().isNotEmpty) {
        // Не перетираем версию, которую пользователь уже отложил в этой сессии.
        _dismissedVersion ??= rawDismissed.trim();
      }
      _storageLoaded = true;
    } on Object {
      // При транзиентном сбое оставляем _storageLoaded = false, чтобы
      // следующая попытка перечитала хранилище.
    }
  }

  Future<void> _recordSuccessfulCheck() async {
    final now = _clock().toUtc();
    _lastCheckedAt = now;
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.write(
        key: SettingsConstants.updateLastCheckedAtStorageKey,
        value: now.toIso8601String(),
      );
    } on Object {
      // Ошибка записи метки времени не мешает показу результата проверки.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
