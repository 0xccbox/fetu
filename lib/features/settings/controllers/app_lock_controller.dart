/// Контроллер блокировки приложения PIN-кодом.
library;

import 'package:flutter/foundation.dart';

import '../../../core/constants/app_lock_constants.dart';
import '../models/app_lock_state.dart';
import '../services/app_lock_service.dart';

/// Держит состояние блокировки для интерфейса и приложения.
///
/// PIN закрывает только экран Fetu: туннель, плитка, виджет и уведомления
/// продолжают работать. Холодный старт запирает приложение сразу; после
/// возврата из фона — по выбранной задержке.
class AppLockController extends ChangeNotifier {
  /// Создаёт контроллер поверх [service].
  AppLockController({
    required AppLockService service,
    DateTime Function()? now,
  })  : _service = service,
        _now = now ?? DateTime.now;

  final AppLockService _service;
  final DateTime Function() _now;

  AppLockSettings _settings = const AppLockSettings();
  bool _hasPin = false;
  bool _locked = false;
  bool _ready = false;
  bool _disposed = false;
  int _failedAttempts = 0;
  DateTime? _retryAt;
  DateTime? _hiddenAt;

  /// Загружены ли настройки и наличие PIN.
  bool get isReady => _ready;

  /// Закрыт ли сейчас экран приложения.
  bool get locked => _locked;

  /// Задан ли PIN.
  bool get hasPin => _hasPin;

  /// Текущие настройки блокировки.
  AppLockSettings get settings => _settings;

  /// Сколько неудачных попыток подряд.
  int get failedAttempts => _failedAttempts;

  /// Сколько ещё ждать перед следующей попыткой (ноль — можно пробовать).
  Duration get retryRemaining {
    final retryAt = _retryAt;
    if (retryAt == null) return Duration.zero;
    final left = retryAt.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Действует ли сейчас задержка после ошибок.
  bool get isBlocked => retryRemaining > Duration.zero;

  /// Загружает настройки и решает, запирать ли приложение на старте.
  Future<void> initialize() async {
    var settingsUnavailable = false;
    try {
      _settings = await _service.loadSettings();
    } on Object {
      // Не смогли прочитать/разобрать настройки: не снимаем защиту молча.
      settingsUnavailable = true;
      _settings = const AppLockSettings(enabled: true);
    }
    _hasPin = await _service.hasPin();
    _failedAttempts = await _service.loadFailedAttempts();
    _retryAt = await _service.loadRetryAt();
    // Настройка «включено» — источник истины: даже если хеш PIN не прочитался,
    // приложение остаётся закрытым (fail-closed). Выход — полный сброс.
    _locked = settingsUnavailable || _settings.enabled;
    _ready = true;
    _safeNotify();
  }

  /// Проверяет PIN на экране блокировки.
  Future<AppLockResult> submitPin(String pin) async {
    if (!_settings.enabled) return AppLockResult.success;
    if (!isValidPin(pin)) return AppLockResult.invalidPin;
    if (isBlocked) return AppLockResult.blocked;
    final ok = await _verify(pin);
    if (ok) {
      await _resetAttempts();
      _hasPin = true;
      _locked = false;
      _safeNotify();
      return AppLockResult.success;
    }
    await _registerFailure();
    _safeNotify();
    return AppLockResult.wrongPin;
  }

  /// Задаёт PIN впервые (когда PIN ещё не настроен).
  Future<AppLockResult> enablePin(String pin) async {
    if (!isValidPin(pin)) return AppLockResult.invalidPin;
    if (_hasPin && _settings.enabled) return AppLockResult.alreadyConfigured;
    try {
      await _service.setPin(pin);
    } on Object {
      return AppLockResult.storageError;
    }
    final next = _settings.copyWith(enabled: true);
    try {
      await _service.saveSettings(next);
    } on Object {
      try {
        await _service.clearPin();
      } on Object {
        // Откат не удался; при следующем старте PIN без настройки будет снят.
      }
      return AppLockResult.storageError;
    }
    _settings = next;
    _hasPin = true;
    _locked = false;
    await _resetAttempts();
    _safeNotify();
    return AppLockResult.success;
  }

  /// Проверяет текущий PIN до ввода нового (для ранней ошибки в мастере).
  ///
  /// Учитывает формат, задержку после неудач и увеличивает счётчик ошибок.
  Future<AppLockResult> verifyCurrentPin(String pin) async {
    if (!_hasPin || !_settings.enabled) return AppLockResult.notConfigured;
    return _checkCurrent(pin);
  }

  /// Смена PIN с проверкой текущего.
  Future<AppLockResult> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (!_hasPin || !_settings.enabled) return AppLockResult.notConfigured;
    if (!isValidPin(newPin)) return AppLockResult.invalidPin;
    final checked = await _checkCurrent(currentPin);
    if (checked != AppLockResult.success) return checked;
    try {
      await _service.setPin(newPin);
    } on Object {
      return AppLockResult.storageError;
    }
    await _resetAttempts();
    _safeNotify();
    return AppLockResult.success;
  }

  /// Выключает PIN с проверкой текущего.
  Future<AppLockResult> disablePin(String currentPin) async {
    if (!_hasPin) {
      final next = _settings.copyWith(enabled: false);
      try {
        await _service.saveSettings(next);
      } on Object {
        return AppLockResult.storageError;
      }
      _settings = next;
      _locked = false;
      await _resetAttempts();
      _safeNotify();
      return AppLockResult.success;
    }
    final checked = await _checkCurrent(currentPin);
    if (checked != AppLockResult.success) return checked;
    final previous = _settings;
    final next = previous.copyWith(enabled: false);
    // Сначала выключаем настройку, потом стираем хеш: если запись настройки
    // не удалась, PIN и защита остаются как были.
    try {
      await _service.saveSettings(next);
    } on Object {
      return AppLockResult.storageError;
    }
    try {
      await _service.clearPin();
    } on Object {
      // Хеш не стёрся — возвращаем настройку, чтобы не осталась несогласованность
      // «выключено, но PIN есть». Если и откат не записался, следующий старт
      // будет без PIN: пользователь сможет задать его заново.
      try {
        await _service.saveSettings(previous);
      } on Object {
        // Настройка осталась выключенной; хеш можно перезаписать при включении.
      }
      _settings = previous;
      _hasPin = true;
      _locked = false;
      _safeNotify();
      return AppLockResult.storageError;
    }
    _settings = next;
    _hasPin = false;
    _locked = false;
    await _resetAttempts();
    _safeNotify();
    return AppLockResult.success;
  }

  /// Порог, после которого спрашивать PIN при возврате в приложение.
  Future<void> setReturnDelay(AppLockReturnDelay delay) async {
    if (_settings.returnDelay == delay) return;
    final next = _settings.copyWith(returnDelay: delay);
    try {
      await _service.saveSettings(next);
    } on Object {
      return;
    }
    _settings = next;
    _safeNotify();
  }

  /// Скрывать ли содержимое приложения в списке недавних (Android).
  Future<void> setHideInRecents(bool value) async {
    if (_settings.hideInRecents == value) return;
    final next = _settings.copyWith(hideInRecents: value);
    try {
      await _service.saveSettings(next);
    } on Object {
      return;
    }
    _settings = next;
    _safeNotify();
  }

  /// Запереть приложение прямо сейчас (кнопка в настройках).
  void lockNow() {
    if (!_settings.enabled || !_hasPin || _locked) return;
    _locked = true;
    _safeNotify();
  }

  /// Приложение ушло в фон: запоминаем момент.
  void noteHidden() {
    if (!_settings.enabled || !_hasPin) return;
    _hiddenAt = _now();
  }

  /// Приложение вернулось из фона: запираем, если прошло достаточно времени.
  void noteResumed() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (hiddenAt == null || !_settings.enabled || !_hasPin || _locked) return;
    if (_now().difference(hiddenAt) >= _settings.returnDelay.duration) {
      _locked = true;
      _safeNotify();
    }
  }

  /// После полного сброса приложения: сбрасываем состояние в памяти.
  ///
  /// Хранилища уже очищены координатором сброса; повторно писать в них нельзя.
  void resetAfterStorageClear() {
    _settings = const AppLockSettings();
    _hasPin = false;
    _locked = false;
    _failedAttempts = 0;
    _retryAt = null;
    _hiddenAt = null;
    _safeNotify();
  }

  Future<bool> _verify(String pin) async {
    try {
      return await _service.verifyPin(pin);
    } on Object {
      return false;
    }
  }

  Future<AppLockResult> _checkCurrent(String pin) async {
    if (!isValidPin(pin)) return AppLockResult.invalidPin;
    if (isBlocked) return AppLockResult.blocked;
    if (await _verify(pin)) {
      await _resetAttempts();
      _safeNotify();
      return AppLockResult.success;
    }
    await _registerFailure();
    _safeNotify();
    return AppLockResult.wrongPin;
  }

  Future<void> _registerFailure() async {
    _failedAttempts++;
    final delay = AppLockConstants.failureDelay(_failedAttempts);
    _retryAt = delay > Duration.zero ? _now().add(delay) : null;
    try {
      await _service.saveFailedAttempts(_failedAttempts);
      await _service.saveRetryAt(_retryAt);
    } on Object {
      // Счётчик в памяти всё равно ограничивает перебор до перезапуска.
    }
  }

  Future<void> _resetAttempts() async {
    _failedAttempts = 0;
    _retryAt = null;
    try {
      await _service.saveFailedAttempts(0);
      await _service.saveRetryAt(null);
    } on Object {
      // Сброс счётчика не должен мешать входу.
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
