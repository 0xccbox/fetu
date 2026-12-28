/// Контроллер блокировки приложения (отпечаток/код телефона или свой PIN).
library;

import 'package:flutter/foundation.dart';

import '../../../core/platform/biometric_auth_channel.dart';
import '../models/app_lock_state.dart';
import '../services/app_lock_service.dart';
import 'app_lock_attempts.dart';

part 'app_lock_controller_auth.dart';

/// Держит состояние блокировки для интерфейса и приложения.
///
/// Блокировка закрывает только экран Fetu: туннель, плитка, виджет и
/// уведомления продолжают работать. Холодный старт запирает приложение сразу;
/// после возврата из фона — по выбранной задержке.
class AppLockController extends ChangeNotifier {
  /// Создаёт контроллер поверх [service] и необязательного [deviceAuth].
  AppLockController({
    required AppLockService service,
    DeviceAuthClient? deviceAuth,
    DateTime Function()? now,
  })  : _service = service,
        _deviceAuth = deviceAuth,
        _now = now ?? DateTime.now,
        _attempts = AppLockAttempts(service, now ?? DateTime.now);

  final AppLockService _service;
  final DeviceAuthClient? _deviceAuth;
  final DateTime Function() _now;
  final AppLockAttempts _attempts;

  AppLockSettings _settings = const AppLockSettings();
  BiometricCapability _capability = BiometricCapability.unavailable;
  bool _hasPin = false;
  bool _pinPresenceUnknown = false;
  bool _locked = false;
  bool _ready = false;
  bool _disposed = false;
  int _authPromptsInFlight = 0;
  bool _deviceSwitchVerified = false;
  DateTime? _hiddenAt;

  /// Загружены ли настройки и возможности биометрии.
  bool get isReady => _ready;

  /// Закрыт ли сейчас экран приложения.
  bool get locked => _locked;

  /// Задан ли собственный PIN Fetu.
  bool get hasPin => _hasPin;

  /// Режим PIN включён, но валидной записи PIN прочитать не удалось.
  ///
  /// Показываем восстановление вместо ввода PIN, который заведомо не проверить.
  bool get needsPinRecovery => isPinActive && !_hasPin;

  /// Последняя попытка проверить наличие PIN закончилась ошибкой хранилища.
  bool get pinPresenceUnknown => _pinPresenceUnknown;

  /// Доступна ли на устройстве сильная биометрия (`BIOMETRIC_STRONG`).
  bool get canUseStrongBiometric => _capability.biometricAvailable;

  /// Доступен ли режим «Отпечаток / блокировка телефона».
  bool get canUseDeviceAuth => _capability.deviceAuthAvailable;

  /// Достоверно ли подтверждено ОС, что блокировка телефона отключена.
  bool get isDeviceAuthConfirmedMissing =>
      _capability.statusKnown && !_capability.deviceAuthAvailable;

  /// Активен ли режим входа через системный отпечаток / блокировку телефона.
  bool get isDeviceAuthActive =>
      _settings.enabled && _settings.mode == AppLockMode.deviceAuth;

  /// Активен ли режим собственного PIN Fetu.
  bool get isPinActive =>
      _settings.enabled && _settings.mode == AppLockMode.pin;

  /// Показывать ли кнопку отпечатка поверх экрана ввода PIN.
  bool get canUnlockPinWithBiometric =>
      isPinActive &&
      _hasPin &&
      _settings.biometricWithPin &&
      _capability.biometricAvailable;

  /// Текущие настройки блокировки.
  AppLockSettings get settings => _settings;

  /// Сколько неудачных попыток подряд.
  int get failedAttempts => _attempts.failedAttempts;

  /// Сколько ещё ждать перед следующей попыткой (ноль — можно пробовать).
  Duration get retryRemaining => _attempts.retryRemaining;

  /// Действует ли сейчас задержка после ошибок.
  bool get isBlocked => _attempts.isBlocked;

  /// Загружает настройки, возможности биометрии и решает, запирать ли старт.
  Future<void> initialize() async {
    var settingsUnavailable = false;
    try {
      _settings = await _service.loadSettings();
    } on Object {
      settingsUnavailable = true;
      _settings = const AppLockSettings(enabled: true);
    }
    try {
      _hasPin = await _service.hasPin();
      _pinPresenceUnknown = false;
    } on Object {
      // Хранилище недоступно: не считаем, что PIN нет (иначе защита
      // перестанет запирать приложение при возврате из фона).
      _hasPin = false;
      _pinPresenceUnknown = true;
    }
    await _attempts.initialize();
    await refreshCapabilities(notify: false);
    _locked = settingsUnavailable || _settings.enabled;
    _ready = true;
    _safeNotify();
  }

  /// Повторно проверяет наличие PIN в защищённом хранилище (например,
  /// после временного сбоя Keystore). Возвращает `true`, если запись найдена.
  Future<bool> refreshPinPresence() async {
    try {
      _hasPin = await _service.hasPin();
      _pinPresenceUnknown = false;
    } on Object {
      _hasPin = false;
      _pinPresenceUnknown = true;
    }
    _safeNotify();
    return _hasPin;
  }

  /// Перечитывает доступность отпечатка и блокировки экрана у ОС.
  Future<BiometricCapability> refreshCapabilities({bool notify = true}) async {
    final client = _deviceAuth;
    if (client == null) {
      _capability = BiometricCapability.unavailable;
    } else {
      try {
        _capability = await client.getCapabilities();
      } on Object {
        _capability = BiometricCapability.unknown;
      }
    }
    if (notify) _safeNotify();
    return _capability;
  }

  /// Проверяет PIN на экране блокировки.
  Future<AppLockResult> submitPin(String pin) async {
    if (!_settings.enabled) return AppLockResult.success;
    if (_settings.mode == AppLockMode.deviceAuth) {
      return AppLockResult.notConfigured;
    }
    if (!isValidPin(pin)) return AppLockResult.invalidPin;
    if (isBlocked) return AppLockResult.blocked;
    if (!_hasPin && !await refreshPinPresence()) {
      return _pinPresenceUnknown
          ? AppLockResult.storageError
          : AppLockResult.pinRecoveryRequired;
    }
    if (!await _attempts.beginAttempt()) {
      _safeNotify();
      return AppLockResult.storageError;
    }
    bool verified;
    try {
      verified = await _service.verifyPin(pin);
    } on Object {
      _safeNotify();
      return AppLockResult.storageError;
    }
    if (verified) {
      _hasPin = true;
      _pinPresenceUnknown = false;
      await _finishUnlock();
      return AppLockResult.success;
    }
    _safeNotify();
    return AppLockResult.wrongPin;
  }

  /// Открывает экран блокировки системным отпечатком (или кодом телефона).
  Future<AppLockResult> unlockWithSystemAuth(DeviceAuthPrompt prompt) async {
    if (!_settings.enabled) return AppLockResult.success;
    final allowCredential = _settings.mode == AppLockMode.deviceAuth;
    if (!allowCredential && (!_settings.biometricWithPin || !_hasPin)) {
      return AppLockResult.biometricUnavailable;
    }
    final result = await _runSystemPrompt(
      allowDeviceCredential: allowCredential,
      prompt: prompt,
    );
    if (result == AppLockResult.success) {
      await _finishUnlock();
    } else if (result == AppLockResult.biometricUnavailable) {
      await refreshCapabilities(notify: false);
      _safeNotify();
    }
    return result;
  }

  /// Проверяет личность через ОС и разрешает разовый переход на свой PIN.
  Future<AppLockResult> verifyDeviceAuth(DeviceAuthPrompt prompt) async {
    final result = await _runSystemPrompt(
      allowDeviceCredential: true,
      prompt: prompt,
    );
    if (!_disposed) {
      _deviceSwitchVerified = result == AppLockResult.success;
    }
    return result;
  }

  /// Сбрасывает разовое разрешение на переход с `deviceAuth` на PIN.
  void clearDeviceSwitchApproval() {
    _deviceSwitchVerified = false;
  }

  /// Включает режим «Отпечаток / блокировка телефона» без отдельного PIN.
  Future<AppLockResult> enableDeviceAuth(DeviceAuthPrompt prompt) async {
    if (isPinActive) return AppLockResult.alreadyConfigured;
    await refreshCapabilities(notify: false);
    if (!_capability.deviceAuthAvailable) {
      return AppLockResult.biometricUnavailable;
    }
    final check = await _runSystemPrompt(
      allowDeviceCredential: true,
      prompt: prompt,
    );
    if (check != AppLockResult.success) return check;
    final next = _settings.copyWith(
      enabled: true,
      mode: AppLockMode.deviceAuth,
      biometricWithPin: false,
    );
    if (!await _saveSettings(next)) return AppLockResult.storageError;
    if (_hasPin) {
      try {
        await _service.clearPin();
      } on Object {
        // Старый хеш вне режима PIN не используется; сотрётся позже.
      }
      _hasPin = false;
    }
    _settings = next;
    _deviceSwitchVerified = false;
    await _finishUnlock();
    return AppLockResult.success;
  }

  /// Выключает режим «Отпечаток / блокировка телефона» после проверки ОС.
  Future<AppLockResult> disableDeviceAuth(DeviceAuthPrompt prompt) async {
    if (!isDeviceAuthActive) return AppLockResult.success;
    final check = await _runSystemPrompt(
      allowDeviceCredential: true,
      prompt: prompt,
    );
    if (check != AppLockResult.success) return check;
    return _persistDisableWithoutPin();
  }

  /// Снимает защиту `deviceAuth`, только если ОС явно подтвердила (без сбоев),
  /// что блокировка экрана телефона отключена и проверять больше нечего.
  Future<AppLockResult> clearUnavailableDeviceAuth() async {
    if (!isDeviceAuthActive) return AppLockResult.notConfigured;
    await refreshCapabilities(notify: false);
    if (!_capability.statusKnown || _capability.deviceAuthAvailable) {
      return AppLockResult.biometricUnavailable;
    }
    return _persistDisableWithoutPin();
  }

  /// Включает или выключает сильный отпечаток поверх собственного PIN Fetu.
  Future<AppLockResult> setBiometricWithPin(
    bool value, {
    required DeviceAuthPrompt prompt,
  }) async {
    if (!isPinActive) return AppLockResult.notConfigured;
    if (_settings.biometricWithPin == value) return AppLockResult.success;
    if (value) {
      await refreshCapabilities(notify: false);
      if (!_capability.biometricAvailable) {
        return AppLockResult.biometricUnavailable;
      }
    }
    // Включение и выключение отпечатка поверх PIN требуют подтверждения:
    // снятие защиты — такое же изменение уровня доступа, как и её включение.
    final check = await _runSystemPrompt(
      allowDeviceCredential: false,
      prompt: prompt,
    );
    if (check != AppLockResult.success) return check;
    final next = _settings.copyWith(biometricWithPin: value);
    if (!await _saveSettings(next)) return AppLockResult.storageError;
    _settings = next;
    _safeNotify();
    return AppLockResult.success;
  }

  /// Задаёт PIN впервые (или после подтверждённого перехода с `deviceAuth`).
  Future<AppLockResult> enablePin(String pin) async {
    if (!isValidPin(pin)) return AppLockResult.invalidPin;
    if (isPinActive) {
      if (_hasPin) return AppLockResult.alreadyConfigured;
      return _pinPresenceUnknown
          ? AppLockResult.storageError
          : AppLockResult.pinRecoveryRequired;
    }
    if (isDeviceAuthActive && !_deviceSwitchVerified) {
      return AppLockResult.alreadyConfigured;
    }
    try {
      await _service.setPin(pin);
    } on Object {
      return AppLockResult.storageError;
    }
    final next = _settings.copyWith(
      enabled: true,
      mode: AppLockMode.pin,
      biometricWithPin: false,
    );
    if (!await _saveSettings(next)) {
      try {
        await _service.clearPin();
      } on Object {
        // Откат не удался; при следующем старте PIN без настройки будет снят.
      }
      return AppLockResult.storageError;
    }
    _settings = next;
    _hasPin = true;
    _pinPresenceUnknown = false;
    _deviceSwitchVerified = false;
    await _finishUnlock();
    return AppLockResult.success;
  }

  /// Проверяет текущий PIN до ввода нового (для ранней ошибки в мастере).
  Future<AppLockResult> verifyCurrentPin(String pin) async {
    if (!isPinActive) return AppLockResult.notConfigured;
    if (!_hasPin) {
      return _pinPresenceUnknown
          ? AppLockResult.storageError
          : AppLockResult.pinRecoveryRequired;
    }
    return _checkCurrent(pin);
  }

  /// Смена PIN с проверкой текущего.
  Future<AppLockResult> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (!isPinActive) return AppLockResult.notConfigured;
    if (!_hasPin) {
      return _pinPresenceUnknown
          ? AppLockResult.storageError
          : AppLockResult.pinRecoveryRequired;
    }
    if (!isValidPin(newPin)) return AppLockResult.invalidPin;
    final checked = await _checkCurrent(currentPin);
    if (checked != AppLockResult.success) return checked;
    try {
      await _service.setPin(newPin);
    } on Object {
      return AppLockResult.storageError;
    }
    await _attempts.reset();
    _safeNotify();
    return AppLockResult.success;
  }

  /// Выключает PIN с проверкой текущего.
  Future<AppLockResult> disablePin(String currentPin) async {
    if (isDeviceAuthActive) return AppLockResult.notConfigured;
    if (isPinActive && !_hasPin) {
      // PIN включён, но самой записи нет: проверять нечего — только сброс.
      return _pinPresenceUnknown
          ? AppLockResult.storageError
          : AppLockResult.pinRecoveryRequired;
    }
    if (!_hasPin) {
      if (_pinPresenceUnknown) return AppLockResult.storageError;
      return _persistDisableWithoutPin();
    }
    final checked = await _checkCurrent(currentPin);
    if (checked != AppLockResult.success) return checked;
    final previous = _settings;
    final next = previous.copyWith(
      enabled: false,
      mode: AppLockMode.pin,
      biometricWithPin: false,
    );
    if (!await _saveSettings(next)) return AppLockResult.storageError;
    try {
      await _service.clearPin();
    } on Object {
      await _saveSettings(previous);
      _settings = previous;
      _hasPin = true;
      // Запись PIN не удалили: защита остаётся включённой, экран снова закрыт.
      _hiddenAt = null;
      _locked = true;
      _safeNotify();
      return AppLockResult.storageError;
    }
    _settings = next;
    _hasPin = false;
    _pinPresenceUnknown = false;
    _hiddenAt = null;
    _locked = false;
    await _attempts.reset();
    _safeNotify();
    return AppLockResult.success;
  }

  /// Порог, после которого спрашивать защиту при возврате в приложение.
  Future<void> setReturnDelay(AppLockReturnDelay delay) async {
    if (_settings.returnDelay == delay) return;
    final next = _settings.copyWith(returnDelay: delay);
    if (!await _saveSettings(next)) return;
    _settings = next;
    _safeNotify();
  }

  /// Скрывать ли содержимое приложения в списке недавних (Android).
  Future<void> setHideInRecents(bool value) async {
    if (_settings.hideInRecents == value) return;
    final next = _settings.copyWith(hideInRecents: value);
    if (!await _saveSettings(next)) return;
    _settings = next;
    _safeNotify();
  }

  /// Запереть приложение прямо сейчас (кнопка в настройках).
  void lockNow() => _appLockNow(this);

  /// Приложение ушло в фон: запоминаем момент (кроме системного диалога ОС).
  void noteHidden() => _appLockNoteHidden(this);

  /// Приложение вернулось из фона: запираем, если прошло достаточно времени.
  void noteResumed() => _appLockNoteResumed(this);

  /// После полного сброса приложения: сбрасываем состояние в памяти.
  void resetAfterStorageClear() => _appLockResetAfterStorageClear(this);

  bool get _canLockNow => _settings.enabled;

  Future<void> _finishUnlock() => _appLockFinishUnlock(this);

  Future<bool> _saveSettings(AppLockSettings next) =>
      _appLockSaveSettings(this, next);

  Future<AppLockResult> _runSystemPrompt({
    required bool allowDeviceCredential,
    required DeviceAuthPrompt prompt,
  }) =>
      _appLockRunSystemPrompt(
        this,
        allowDeviceCredential: allowDeviceCredential,
        prompt: prompt,
      );

  Future<AppLockResult> _checkCurrent(String pin) =>
      _appLockCheckCurrent(this, pin);

  Future<AppLockResult> _persistDisableWithoutPin() async {
    final next = _settings.copyWith(
      enabled: false,
      mode: AppLockMode.pin,
      biometricWithPin: false,
    );
    if (!await _saveSettings(next)) return AppLockResult.storageError;
    _settings = next;
    _hiddenAt = null;
    _locked = false;
    await _attempts.reset();
    _safeNotify();
    return AppLockResult.success;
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
