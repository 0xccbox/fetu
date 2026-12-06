/// Контроллер настроек приложения для UI (ChangeNotifier).
///
/// Управляет режимом интерфейса ([UiExperienceMode], AGENTS.md правило 33),
/// языком и интервалом автообновления подписок. Экран выбора режима при
/// первом запуске показывается, пока режим не сохранён.
library;

import 'package:flutter/foundation.dart';

import '../../subscription/models/subscription_dns.dart';
import '../models/app_language_mode.dart';
import '../models/dns_settings.dart';
import '../models/subscription_auto_update_interval.dart';
import '../models/ui_experience_mode.dart';
import '../services/settings_service.dart';

/// Контроллер настроек.
class SettingsController extends ChangeNotifier {
  /// Создаёт контроллер.
  SettingsController({
    required SettingsService service,
    Future<void> Function(bool enabled)? onKillSwitchApplied,
    Future<void> Function(DnsSettings settings)? onDnsApplied,
    SubscriptionDnsConfig? Function()? subscriptionDnsProvider,
  })  : _service = service,
        _onKillSwitchApplied = onKillSwitchApplied,
        _onDnsApplied = onDnsApplied,
        _subscriptionDnsProvider = subscriptionDnsProvider;

  final SettingsService _service;
  final Future<void> Function(bool enabled)? _onKillSwitchApplied;
  final Future<void> Function(DnsSettings settings)? _onDnsApplied;
  final SubscriptionDnsConfig? Function()? _subscriptionDnsProvider;

  /// Опциональный DNS активной VPN-подписки (для шторки DNS и разрешения конфликта).
  SubscriptionDnsConfig? get activeSubscriptionDns =>
      _subscriptionDnsProvider?.call();

  UiExperienceMode? _mode;
  AppLanguageMode _language = AppLanguageMode.system;
  SubscriptionAutoUpdateInterval _subscriptionAutoUpdate =
      SubscriptionAutoUpdateInterval.auto;
  String? _errorMessage;
  bool _connectHintSeen = false;
  bool _killSwitchEnabled = false;
  bool _captiveAutoPauseEnabled = true;
  DnsSettings _dnsSettings = const DnsSettings();

  /// Загружает сохранённый режим, язык, автообновление, Kill Switch и DNS.
  Future<void> initialize() async {
    _mode = await _service.loadMode();
    _language = await _service.loadLanguage();
    _subscriptionAutoUpdate = await _service.loadSubscriptionAutoUpdate();
    _connectHintSeen = await _service.loadConnectHintSeen();
    _killSwitchEnabled = await _service.loadKillSwitch();
    _captiveAutoPauseEnabled = await _service.loadCaptiveAutoPause();
    _dnsSettings = await _service.loadDnsSettings();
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

  /// Включён ли Kill Switch (блокировка сети при аварийном сбое туннеля).
  bool get killSwitchEnabled => _killSwitchEnabled;

  /// Разрешена ли авто-пауза VPN при обнаружении Captive Portal.
  bool get captiveAutoPauseEnabled => _captiveAutoPauseEnabled;

  /// Текущие настройки DNS (выбранный пресет, резерв, приоритет).
  DnsSettings get dnsSettings => _dnsSettings;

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

  /// Включает или выключает Kill Switch и применяет состояние к активному туннелю.
  Future<void> setKillSwitch(bool enabled) async {
    _errorMessage = null;
    _killSwitchEnabled = enabled;
    notifyListeners();
    try {
      await _service.saveKillSwitch(enabled);
      await _onKillSwitchApplied?.call(enabled);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить Kill Switch: $e';
      notifyListeners();
    }
  }

  /// Включает или выключает авто-паузу при Captive Portal.
  Future<void> setCaptiveAutoPause(bool enabled) async {
    _errorMessage = null;
    _captiveAutoPauseEnabled = enabled;
    notifyListeners();
    try {
      await _service.saveCaptiveAutoPause(enabled);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить Captive Portal: $e';
      notifyListeners();
    }
  }

  /// Сохраняет настройки DNS и при необходимости мягко перезагружает туннель.
  Future<void> setDnsSettings(DnsSettings settings) async {
    _errorMessage = null;
    _dnsSettings = settings;
    notifyListeners();
    try {
      await _service.saveDnsSettings(settings);
      await _onDnsApplied?.call(settings);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить DNS: $e';
      notifyListeners();
    }
  }
}
