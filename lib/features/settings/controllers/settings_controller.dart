/// Контроллер настроек приложения для UI (ChangeNotifier).
///
/// Управляет режимом интерфейса ([UiExperienceMode], AGENTS.md
/// правило 33) и ключами vpn://-подписок. Экран выбора режима при
/// первом запуске показывается, пока режим не сохранён.
library;

import 'package:flutter/foundation.dart';

import '../models/app_language_mode.dart';
import '../models/subscription_auto_update_interval.dart';
import '../models/subscription_keys.dart';
import '../models/ui_experience_mode.dart';
import '../services/settings_service.dart';
import '../services/subscription_key_store.dart';

/// Контроллер настроек.
class SettingsController extends ChangeNotifier {
  /// Создаёт контроллер.
  ///
  /// [service] — персистентность режима; [keyStore] — secure-хранилище
  /// ключей подписки (опционально для тестов).
  SettingsController({
    required SettingsService service,
    SubscriptionKeyStore? keyStore,
  })  : _service = service,
        _keyStore = keyStore;

  final SettingsService _service;
  final SubscriptionKeyStore? _keyStore;

  UiExperienceMode? _mode;
  AppLanguageMode _language = AppLanguageMode.system;
  SubscriptionAutoUpdateInterval _subscriptionAutoUpdate =
      SubscriptionAutoUpdateInterval.auto;
  String? _errorMessage;
  bool _connectHintSeen = false;

  /// Загружает сохранённый режим, язык и автообновление при старте приложения.
  Future<void> initialize() async {
    _mode = await _service.loadMode();
    _language = await _service.loadLanguage();
    _subscriptionAutoUpdate = await _service.loadSubscriptionAutoUpdate();
    _connectHintSeen = await _service.loadConnectHintSeen();
    notifyListeners();
  }

  /// Текущий режим (до выбора — [UiExperienceMode.simple]).
  UiExperienceMode get mode => _mode ?? UiExperienceMode.simple;

  /// Текущий язык интерфейса (по умолчанию — системный).
  AppLanguageMode get language => _language;

  /// Текущий режим автообновления подписок (по умолчанию — как у сервиса).
  SubscriptionAutoUpdateInterval get subscriptionAutoUpdate =>
      _subscriptionAutoUpdate;

  /// Показана ли подсказка «нажмите на сервер, чтобы подключиться».
  bool get connectHintSeen => _connectHintSeen;

  /// Выбирал ли пользователь режим (false — показать экран выбора).
  bool get isModeSelected => _mode != null;

  /// Сообщение об ошибке последней операции (debug-текст).
  String? get errorMessage => _errorMessage;

  /// Выбирает и сохраняет режим (первый запуск или настройки).
  Future<void> setMode(UiExperienceMode mode) async {
    _errorMessage = null;
    _mode = mode;
    notifyListeners();
    try {
      await _service.saveMode(mode);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить режим: $e';
      notifyListeners();
    }
  }

  /// Выбирает и сохраняет язык интерфейса.
  Future<void> setLanguage(AppLanguageMode language) async {
    _errorMessage = null;
    _language = language;
    notifyListeners();
    try {
      await _service.saveLanguage(language);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить язык: $e';
      notifyListeners();
    }
  }

  /// Выбирает и сохраняет интервал автообновления подписок.
  Future<void> setSubscriptionAutoUpdate(
    SubscriptionAutoUpdateInterval interval,
  ) async {
    _errorMessage = null;
    _subscriptionAutoUpdate = interval;
    notifyListeners();
    try {
      await _service.saveSubscriptionAutoUpdate(interval);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить автообновление: $e';
      notifyListeners();
    }
  }

  /// Скрывает подсказку навсегда (закрыта или VPN уже включался).
  Future<void> markConnectHintSeen() async {
    if (_connectHintSeen) return;
    _connectHintSeen = true;
    notifyListeners();
    try {
      await _service.saveConnectHintSeen();
    } catch (_) {
      // Не удалось сохранить: подсказка вернётся при следующем запуске.
    }
  }

  /// Загружает ключи подписки из secure-storage.
  Future<SubscriptionKeys> loadKeys() async {
    final store = _keyStore;
    if (store == null) return const SubscriptionKeys();
    return store.load();
  }

  /// Сохраняет ключи подписки.
  ///
  /// Returns: true при успехе; false — ключи некорректны
  /// (детали в [errorMessage]).
  Future<bool> saveKeys(SubscriptionKeys keys) async {
    _errorMessage = null;
    final store = _keyStore;
    if (store == null) return true;

    final error = _validateKeys(keys);
    if (error != null) {
      _errorMessage = error;
      notifyListeners();
      return false;
    }

    try {
      await store.save(keys);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Не удалось сохранить ключи: $e';
      notifyListeners();
      return false;
    }
  }

  /// Удаляет ключи подписки.
  Future<void> clearKeys() async {
    _errorMessage = null;
    final store = _keyStore;
    if (store == null) return;
    try {
      await store.clear();
    } catch (e) {
      _errorMessage = 'Не удалось удалить ключи: $e';
    }
    notifyListeners();
  }

  /// Проверка: ключи должны быть пустыми или корректным Base64,
  /// который декодируется (длина проверяется при использовании).
  String? _validateKeys(SubscriptionKeys keys) {
    if (keys.usesHmac && (keys.verifyKeyMaterial?.isEmpty ?? true)) {
      return 'После hmac: нужен ключ в Base64';
    }
    for (final value in [keys.verifyKeyMaterial, keys.decryptKey]) {
      final key = value?.trim();
      if (key == null || key.isEmpty) continue;
      if (!base64Pattern.hasMatch(key)) {
        return 'Ключ должен быть корректным Base64';
      }
    }
    return null;
  }

  static final RegExp base64Pattern = RegExp(
    r'^[A-Za-z0-9+/=_-]+$',
  );
}
