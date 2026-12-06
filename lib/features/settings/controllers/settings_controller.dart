/// Контроллер настроек приложения для UI (ChangeNotifier).
///
/// Управляет режимом интерфейса ([UiExperienceMode], AGENTS.md правило 33),
/// языком и интервалом автообновления подписок. Экран выбора режима при
/// первом запуске показывается, пока режим не сохранён.
library;

import 'package:flutter/foundation.dart';

import '../models/app_language_mode.dart';
import '../models/subscription_auto_update_interval.dart';
import '../models/ui_experience_mode.dart';
import '../services/settings_service.dart';

/// Контроллер настроек.
class SettingsController extends ChangeNotifier {
  /// Создаёт контроллер.
  SettingsController({
    required SettingsService service,
  }) : _service = service;

  final SettingsService _service;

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
}
