/// Контроллер настроек приложения для UI (ChangeNotifier).
///
/// Управляет режимом интерфейса ([UiExperienceMode], AGENTS.md правило 33),
/// языком, автообновлением подписок, Kill Switch, DNS, IPv6 и автоподключением.
library;

import 'package:flutter/foundation.dart';

import '../../subscription/models/subscription_dns.dart';
import '../models/app_language_mode.dart';
import '../models/dns_settings.dart';
import '../models/strict_isolation_settings.dart';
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
    Future<void> Function(bool enabled)? onIpv6Applied,
    Future<void> Function(StrictIsolationSettings settings)?
        onStrictIsolationApplied,
    void Function(bool enabled)? onAutoConnectUntrustedWifiChanged,
    SubscriptionDnsConfig? Function()? subscriptionDnsProvider,
    bool Function()? killSwitchSupported,
  })  : _service = service,
        _onKillSwitchApplied = onKillSwitchApplied,
        _onDnsApplied = onDnsApplied,
        _onIpv6Applied = onIpv6Applied,
        _onStrictIsolationApplied = onStrictIsolationApplied,
        _onAutoConnectUntrustedWifiChanged = onAutoConnectUntrustedWifiChanged,
        _subscriptionDnsProvider = subscriptionDnsProvider,
        _killSwitchSupported = killSwitchSupported ?? (() => true);

  final SettingsService _service;
  final Future<void> Function(bool enabled)? _onKillSwitchApplied;
  final Future<void> Function(DnsSettings settings)? _onDnsApplied;
  final Future<void> Function(bool enabled)? _onIpv6Applied;
  final Future<void> Function(StrictIsolationSettings settings)?
      _onStrictIsolationApplied;
  final void Function(bool enabled)? _onAutoConnectUntrustedWifiChanged;
  final SubscriptionDnsConfig? Function()? _subscriptionDnsProvider;
  final bool Function() _killSwitchSupported;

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
  bool _killSwitchChangeInProgress = false;
  bool _killSwitchChangeFailed = false;
  bool _captiveAutoPauseEnabled = true;
  bool _autoConnectOnLaunch = false;
  bool _autoConnectUntrustedWifi = false;
  bool _ipv6Enabled = false;
  DnsSettings _dnsSettings = const DnsSettings();
  StrictIsolationSettings _strictIsolation = const StrictIsolationSettings();
  Future<void> _securityQueue = Future<void>.value();

  Future<void> _runSerializedSecurity(Future<void> Function() action) {
    final next = _securityQueue.then((_) => action());
    _securityQueue = next.catchError((Object _) {});
    return next;
  }

  /// Загружает сохранённые настройки при старте.
  Future<void> initialize() async {
    _mode = await _service.loadMode();
    _language = await _service.loadLanguage();
    _subscriptionAutoUpdate = await _service.loadSubscriptionAutoUpdate();
    _connectHintSeen = await _service.loadConnectHintSeen();
    _killSwitchEnabled = await _service.loadKillSwitch();
    _captiveAutoPauseEnabled = await _service.loadCaptiveAutoPause();
    _autoConnectOnLaunch = await _service.loadAutoConnectOnLaunch();
    _autoConnectUntrustedWifi = await _service.loadAutoConnectUntrustedWifi();
    _ipv6Enabled = await _service.loadIpv6Enabled();
    _dnsSettings = await _service.loadDnsSettings();
    _strictIsolation = await _service.loadStrictIsolationSettings();
    _onAutoConnectUntrustedWifiChanged?.call(_autoConnectUntrustedWifi);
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

  /// Поддерживается ли системный Kill Switch на текущей платформе/режиме.
  bool get isKillSwitchSupported => _killSwitchSupported();

  /// Включён ли Kill Switch (блокировка сети при аварийном сбое туннеля).
  ///
  /// На платформах без поддержки службы всегда возвращает `false`, чтобы UI
  /// не показывал фиктивную защиту от прежних запусков.
  bool get killSwitchEnabled => isKillSwitchSupported && _killSwitchEnabled;

  /// Подтверждает ли сейчас системная служба изменение Kill Switch.
  bool get killSwitchChangeInProgress => _killSwitchChangeInProgress;

  /// Не удалось применить последний ручной выбор защиты.
  bool get killSwitchChangeFailed => _killSwitchChangeFailed;

  /// Разрешена ли авто-пауза VPN при обнаружении Captive Portal.
  bool get captiveAutoPauseEnabled => _captiveAutoPauseEnabled;

  /// Включено ли автоподключение VPN при запуске приложения.
  bool get autoConnectOnLaunch => _autoConnectOnLaunch;

  /// Включено ли автоподключение при входе в недоверенный Wi-Fi.
  bool get autoConnectUntrustedWifi => _autoConnectUntrustedWifi;

  /// Разрешён ли IPv6 через туннель (`false` — только IPv4, без утечек).
  bool get ipv6Enabled => _ipv6Enabled;

  /// Текущие настройки DNS (выбранный пресет, резерв, приоритет).
  DnsSettings get dnsSettings => _dnsSettings;

  /// Настройки режима «Строгая изоляция» (Lockdown).
  StrictIsolationSettings get strictIsolationSettings => _strictIsolation;

  /// Активен ли режим «Строгая изоляция».
  bool get strictIsolationEnabled => _strictIsolation.enabled;

  /// Итоговый статус Kill Switch с учётом принудительной строгой изоляции.
  bool get effectiveKillSwitchEnabled =>
      isKillSwitchSupported && (_killSwitchEnabled || _strictIsolation.enabled);

  /// Перечитывает доступность платформенных возможностей после старта ядра.
  void refreshCapabilities() => notifyListeners();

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
    } catch (_) {}
  }

  /// Включает или выключает Kill Switch и применяет состояние к активному туннелю.
  Future<void> setKillSwitch(bool enabled) => _runSerializedSecurity(() async {
        _errorMessage = null;
        if (enabled && !isKillSwitchSupported) {
          _killSwitchChangeFailed = true;
          _errorMessage = 'Kill Switch требует системную службу';
          notifyListeners();
          return;
        }
        final previous = _killSwitchEnabled;
        _killSwitchChangeInProgress = true;
        _killSwitchChangeFailed = false;
        notifyListeners();
        try {
          await _service.saveKillSwitch(enabled);
          await _onKillSwitchApplied?.call(
            isKillSwitchSupported && (enabled || _strictIsolation.enabled),
          );
          _killSwitchEnabled = enabled;
        } catch (_) {
          try {
            await _service.saveKillSwitch(previous);
          } catch (_) {}
          _killSwitchChangeFailed = true;
          _errorMessage = 'Не удалось применить Kill Switch';
        } finally {
          _killSwitchChangeInProgress = false;
          notifyListeners();
        }
      });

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

  /// Включает или выключает автоподключение при запуске приложения.
  Future<void> setAutoConnectOnLaunch(bool enabled) async {
    _errorMessage = null;
    _autoConnectOnLaunch = enabled;
    notifyListeners();
    try {
      await _service.saveAutoConnectOnLaunch(enabled);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить автоподключение: $e';
      notifyListeners();
    }
  }

  /// Включает или выключает автоподключение при входе в недоверенный Wi-Fi.
  Future<void> setAutoConnectUntrustedWifi(bool enabled) async {
    _errorMessage = null;
    _autoConnectUntrustedWifi = enabled;
    _onAutoConnectUntrustedWifiChanged?.call(enabled);
    notifyListeners();
    try {
      await _service.saveAutoConnectUntrustedWifi(enabled);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить Wi-Fi автоподключение: $e';
      notifyListeners();
    }
  }

  /// Включает или выключает IPv6 через VPN с Zero-Drop перезагрузкой туннеля.
  Future<void> setIpv6Enabled(bool enabled) async {
    _errorMessage = null;
    _ipv6Enabled = enabled;
    notifyListeners();
    try {
      await _service.saveIpv6Enabled(enabled);
      await _onIpv6Applied?.call(enabled);
    } catch (e) {
      _errorMessage = 'Не удалось сохранить настройку IPv6: $e';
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
    } catch (e) {
      _errorMessage = 'Не удалось сохранить DNS: $e';
      notifyListeners();
      return;
    }
    try {
      await _onDnsApplied?.call(settings);
    } catch (e) {
      _errorMessage = 'DNS сохранён, но применить его не удалось: $e';
      notifyListeners();
    }
  }

  /// Обновляет настройки режима «Строгая изоляция» и применяет политику.
  Future<void> setStrictIsolationSettings(
    StrictIsolationSettings settings,
  ) =>
      _runSerializedSecurity(() async {
        _errorMessage = null;
        _killSwitchChangeFailed = false;
        final previous = _strictIsolation;
        _strictIsolation = settings;
        notifyListeners();
        try {
          await _service.saveStrictIsolationSettings(settings);
          await _onStrictIsolationApplied?.call(settings);
        } catch (e) {
          _strictIsolation = previous;
          try {
            await _service.saveStrictIsolationSettings(previous);
          } catch (_) {}
          _errorMessage = 'Не удалось сохранить строгую изоляцию: $e';
          notifyListeners();
        }
      });

  /// Быстрое включение/выключение строгой изоляции.
  Future<void> setStrictIsolationEnabled(bool enabled) =>
      setStrictIsolationSettings(_strictIsolation.copyWith(enabled: enabled));

  /// Сбрасывает все настройки в памяти и возвращает приложение к первому запуску.
  Future<void> resetToDefaults() => _runSerializedSecurity(() async {
        _mode = null;
        _language = AppLanguageMode.system;
        _subscriptionAutoUpdate = SubscriptionAutoUpdateInterval.auto;
        _errorMessage = null;
        _connectHintSeen = false;
        _killSwitchEnabled = false;
        _killSwitchChangeInProgress = false;
        _killSwitchChangeFailed = false;
        _captiveAutoPauseEnabled = true;
        _autoConnectOnLaunch = false;
        _autoConnectUntrustedWifi = false;
        _ipv6Enabled = false;
        _dnsSettings = const DnsSettings();
        _strictIsolation = const StrictIsolationSettings();
        _onAutoConnectUntrustedWifiChanged?.call(false);
        await _onKillSwitchApplied?.call(false);
        await _onStrictIsolationApplied?.call(const StrictIsolationSettings());
        notifyListeners();
      });
}
