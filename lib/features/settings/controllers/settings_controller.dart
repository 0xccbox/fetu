/// Контроллер настроек приложения для UI (ChangeNotifier).
///
/// Управляет языком, автообновлением подписок, Kill Switch, DNS, IPv6,
/// полной защитой и автоподключением. Интерфейс один для всех пользователей.
library;

import 'package:flutter/foundation.dart';

import '../../../core/diagnostics/core_event_log.dart';
import '../../subscription/models/subscription_dns.dart';
import '../models/app_language_mode.dart';
import '../models/dns_settings.dart';
import '../models/strict_isolation_settings.dart';
import '../models/subscription_auto_update_interval.dart';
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
    void Function(bool enabled)? onCellularStealthChanged,
    SubscriptionDnsConfig? Function()? subscriptionDnsProvider,
    bool Function()? killSwitchSupported,
  })  : _service = service,
        _onKillSwitchApplied = onKillSwitchApplied,
        _onDnsApplied = onDnsApplied,
        _onIpv6Applied = onIpv6Applied,
        _onStrictIsolationApplied = onStrictIsolationApplied,
        _onAutoConnectUntrustedWifiChanged = onAutoConnectUntrustedWifiChanged,
        _onCellularStealthChanged = onCellularStealthChanged,
        _subscriptionDnsProvider = subscriptionDnsProvider,
        _killSwitchSupported = killSwitchSupported ?? (() => true);

  final SettingsService _service;
  final Future<void> Function(bool enabled)? _onKillSwitchApplied;
  final Future<void> Function(DnsSettings settings)? _onDnsApplied;
  final Future<void> Function(bool enabled)? _onIpv6Applied;
  final Future<void> Function(StrictIsolationSettings settings)?
      _onStrictIsolationApplied;
  final void Function(bool enabled)? _onAutoConnectUntrustedWifiChanged;
  final void Function(bool enabled)? _onCellularStealthChanged;
  final SubscriptionDnsConfig? Function()? _subscriptionDnsProvider;
  final bool Function() _killSwitchSupported;

  /// Опциональный DNS активной VPN-подписки (для шторки DNS и разрешения конфликта).
  SubscriptionDnsConfig? get activeSubscriptionDns =>
      _subscriptionDnsProvider?.call();

  AppLanguageMode _language = AppLanguageMode.system;
  SubscriptionAutoUpdateInterval _subscriptionAutoUpdate =
      SubscriptionAutoUpdateInterval.auto;
  String? _errorMessage;
  bool _connectHintSeen = false;
  bool _checkServersOnRefresh = true;
  bool _killSwitchEnabled = false;
  bool _killSwitchChangeInProgress = false;
  bool _killSwitchChangeFailed = false;
  bool _autoConnectOnLaunch = false;
  bool _autoConnectUntrustedWifi = false;
  bool _cellularStealthOnly = true;
  bool _ipv6Enabled = false;
  DnsSettings _dnsSettings = const DnsSettings();
  StrictIsolationSettings _strictIsolation = const StrictIsolationSettings();
  Future<void> _securityQueue = Future<void>.value();
  final Map<String, Future<void>> _settingQueues = <String, Future<void>>{};

  Future<void> _runSerializedSecurity(Future<void> Function() action) {
    final next = _securityQueue.then((_) => action());
    _securityQueue = next.catchError((Object _) {});
    return next;
  }

  Future<T> _runSetting<T>(String key, Future<T> Function() action) {
    final previous = _settingQueues[key];
    final next = previous == null ? action() : previous.then((_) => action());
    final tracked = next.then<void>((_) {}, onError: (Object _) {});
    _settingQueues[key] = tracked;
    tracked.whenComplete(() {
      if (identical(_settingQueues[key], tracked)) {
        _settingQueues.remove(key);
      }
    });
    return next;
  }

  /// Загружает сохранённые настройки при старте.
  Future<void> initialize() async {
    _language = await _service.loadLanguage();
    _subscriptionAutoUpdate = await _service.loadSubscriptionAutoUpdate();
    _connectHintSeen = await _service.loadConnectHintSeen();
    _checkServersOnRefresh = await _service.loadCheckServersOnRefresh();
    _killSwitchEnabled = await _service.loadKillSwitch();
    _autoConnectOnLaunch = await _service.loadAutoConnectOnLaunch();
    _autoConnectUntrustedWifi = await _service.loadAutoConnectUntrustedWifi();
    _cellularStealthOnly = await _service.loadCellularStealthOnly();
    _ipv6Enabled = await _service.loadIpv6Enabled();
    _dnsSettings = await _service.loadDnsSettings();
    _strictIsolation = await _service.loadStrictIsolationSettings();
    _onAutoConnectUntrustedWifiChanged?.call(_autoConnectUntrustedWifi);
    notifyListeners();
  }

  /// Текущий язык интерфейса (по умолчанию — системный).
  AppLanguageMode get language => _language;

  /// Текущий режим автообновления подписок (по умолчанию — как у сервиса).
  SubscriptionAutoUpdateInterval get subscriptionAutoUpdate =>
      _subscriptionAutoUpdate;

  /// Показана ли подсказка «нажмите на сервер, чтобы подключиться».
  bool get connectHintSeen => _connectHintSeen;

  /// Запускать ли проверку доступности серверов после ручного обновления списка.
  bool get checkServersOnRefresh => _checkServersOnRefresh;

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

  /// Авто-пауза VPN при обнаружении Captive Portal работает всегда.
  bool get captiveAutoPauseEnabled => true;

  /// Включено ли автоподключение VPN при запуске приложения.
  bool get autoConnectOnLaunch => _autoConnectOnLaunch;

  /// Включено ли автоподключение при входе в недоверенный Wi-Fi.
  bool get autoConnectUntrustedWifi => _autoConnectUntrustedWifi;

  /// В сотовой сети использовать только скрытный TCP-канал (по умолчанию).
  bool get cellularStealthOnly => _cellularStealthOnly;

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

  /// Сообщение об ошибке последней операции (debug-текст).
  String? get errorMessage => _errorMessage;

  /// Выбирает и сохраняет язык интерфейса.
  Future<void> setLanguage(AppLanguageMode language) =>
      _runSetting<void>('language', () async {
        _errorMessage = null;
        final previous = _language;
        _language = language;
        notifyListeners();
        try {
          await _service.saveLanguage(language);
        } catch (e) {
          _language = previous;
          _errorMessage = 'Не удалось сохранить язык: $e';
          notifyListeners();
        }
      });

  /// Выбирает и сохраняет интервал автообновления подписок.
  Future<void> setSubscriptionAutoUpdate(
    SubscriptionAutoUpdateInterval interval,
  ) =>
      _runSetting<void>('subscription_auto_update', () async {
        _errorMessage = null;
        final previous = _subscriptionAutoUpdate;
        _subscriptionAutoUpdate = interval;
        notifyListeners();
        try {
          await _service.saveSubscriptionAutoUpdate(interval);
        } catch (e) {
          _subscriptionAutoUpdate = previous;
          _errorMessage = 'Не удалось сохранить автообновление: $e';
          notifyListeners();
        }
      });

  /// Скрывает подсказку навсегда (закрыта или VPN уже включался).
  Future<void> markConnectHintSeen() async {
    if (_connectHintSeen) return;
    _connectHintSeen = true;
    notifyListeners();
    try {
      await _service.saveConnectHintSeen();
    } catch (_) {}
  }

  /// Включает или выключает проверку серверов после ручного обновления списка.
  Future<void> setCheckServersOnRefresh(bool enabled) =>
      _runSetting<void>('check_servers_on_refresh', () async {
        _errorMessage = null;
        final previous = _checkServersOnRefresh;
        _checkServersOnRefresh = enabled;
        notifyListeners();
        try {
          await _service.saveCheckServersOnRefresh(enabled);
        } catch (e) {
          _checkServersOnRefresh = previous;
          _errorMessage = 'Не удалось сохранить проверку при обновлении: $e';
          notifyListeners();
        }
      });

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
          CoreEventLog.instance.recordSubsystemIssue('settings_save_failed');
          try {
            await _service.saveKillSwitch(previous);
          } catch (_) {
            CoreEventLog.instance
                .recordSubsystemIssue('settings_rollback_failed');
          }
          // Хранилище откатили — возвращаем и нативное состояние, иначе
          // настройка и фактическая блокировка разойдутся.
          try {
            await _onKillSwitchApplied?.call(
              isKillSwitchSupported && (previous || _strictIsolation.enabled),
            );
          } catch (_) {
            CoreEventLog.instance
                .recordSubsystemIssue('settings_rollback_failed');
          }
          _killSwitchChangeFailed = true;
          _errorMessage = 'Не удалось применить Kill Switch';
        } finally {
          _killSwitchChangeInProgress = false;
          notifyListeners();
        }
      });

  /// Включает или выключает автоподключение при запуске приложения.
  Future<void> setAutoConnectOnLaunch(bool enabled) =>
      _runSetting<void>('auto_connect_launch', () async {
        _errorMessage = null;
        final previous = _autoConnectOnLaunch;
        _autoConnectOnLaunch = enabled;
        notifyListeners();
        try {
          await _service.saveAutoConnectOnLaunch(enabled);
        } catch (e) {
          _autoConnectOnLaunch = previous;
          _errorMessage = 'Не удалось сохранить автоподключение: $e';
          notifyListeners();
        }
      });

  /// Включает или выключает режим «в сотовой сети только скрытный TCP-канал».
  Future<void> setCellularStealthOnly(bool enabled) =>
      _runSetting<void>('cellular_stealth', () async {
        if (_cellularStealthOnly == enabled) return;
        final previous = _cellularStealthOnly;
        _cellularStealthOnly = enabled;
        notifyListeners();
        try {
          await _service.saveCellularStealthOnly(enabled);
        } on Object {
          _cellularStealthOnly = previous;
          notifyListeners();
          return;
        }
        _onCellularStealthChanged?.call(enabled);
      });

  /// Включает или выключает автоподключение при входе в недоверенный Wi-Fi.
  Future<void> setAutoConnectUntrustedWifi(bool enabled) =>
      _runSetting<void>('auto_connect_wifi', () async {
        _errorMessage = null;
        final previous = _autoConnectUntrustedWifi;
        _autoConnectUntrustedWifi = enabled;
        notifyListeners();
        try {
          await _service.saveAutoConnectUntrustedWifi(enabled);
        } catch (e) {
          _autoConnectUntrustedWifi = previous;
          _errorMessage = 'Не удалось сохранить Wi-Fi автоподключение: $e';
          notifyListeners();
          return;
        }
        _onAutoConnectUntrustedWifiChanged?.call(enabled);
      });

  /// Включает или выключает IPv6 через VPN с Zero-Drop перезагрузкой туннеля.
  ///
  /// Если применить настройку к туннелю не удалось, возвращаем и сохранённое
  /// значение, и нативное состояние (аудит C22).
  Future<void> setIpv6Enabled(bool enabled) async {
    var previous = _ipv6Enabled;
    final saved = await _runSetting<bool>('ipv6', () async {
      _errorMessage = null;
      previous = _ipv6Enabled;
      _ipv6Enabled = enabled;
      notifyListeners();
      try {
        await _service.saveIpv6Enabled(enabled);
        return true;
      } catch (e) {
        _ipv6Enabled = previous;
        _errorMessage = 'Не удалось сохранить настройку IPv6: $e';
        notifyListeners();
        return false;
      }
    });
    if (!saved) return;
    try {
      await _onIpv6Applied?.call(enabled);
    } catch (_) {
      CoreEventLog.instance.recordSubsystemIssue('settings_save_failed');
      await _rollbackIpv6(enabled, previous);
    }
  }

  Future<void> _rollbackIpv6(bool attempted, bool previous) async {
    if (_ipv6Enabled == attempted) {
      _ipv6Enabled = previous;
      try {
        await _service.saveIpv6Enabled(previous);
      } catch (_) {
        CoreEventLog.instance.recordSubsystemIssue('settings_rollback_failed');
      }
    }
    try {
      await _onIpv6Applied?.call(previous);
    } catch (_) {
      CoreEventLog.instance.recordSubsystemIssue('settings_rollback_failed');
    }
    _errorMessage = 'Не удалось применить IPv6 — возвращена прежняя настройка';
    notifyListeners();
  }

  /// Сохраняет настройки DNS и при необходимости мягко перезагружает туннель.
  ///
  /// Если применить DNS к туннелю не удалось, возвращаем прежние настройки
  /// в память и хранилище и просим туннель применить их снова (аудит C22).
  Future<void> setDnsSettings(DnsSettings settings) async {
    var previous = _dnsSettings;
    final saved = await _runSetting<bool>('dns', () async {
      _errorMessage = null;
      previous = _dnsSettings;
      _dnsSettings = settings;
      notifyListeners();
      try {
        await _service.saveDnsSettings(settings);
        return true;
      } catch (e) {
        if (_dnsSettings == settings) _dnsSettings = previous;
        _errorMessage = 'Не удалось сохранить DNS: $e';
        notifyListeners();
        return false;
      }
    });
    if (!saved) return;
    try {
      await _onDnsApplied?.call(settings);
    } catch (_) {
      CoreEventLog.instance.recordSubsystemIssue('settings_save_failed');
      await _rollbackDns(settings, previous);
    }
  }

  Future<void> _rollbackDns(DnsSettings attempted, DnsSettings previous) async {
    if (_dnsSettings == attempted) {
      _dnsSettings = previous;
      try {
        await _service.saveDnsSettings(previous);
      } catch (_) {
        CoreEventLog.instance.recordSubsystemIssue('settings_rollback_failed');
      }
    }
    try {
      await _onDnsApplied?.call(previous);
    } catch (_) {
      CoreEventLog.instance.recordSubsystemIssue('settings_rollback_failed');
    }
    _errorMessage = 'Не удалось применить DNS — возвращены прежние настройки';
    notifyListeners();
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
          } catch (_) {
            CoreEventLog.instance
                .recordSubsystemIssue('settings_rollback_failed');
          }
          _errorMessage = 'Не удалось сохранить строгую изоляцию: $e';
          notifyListeners();
        }
      });

  /// Быстрое включение/выключение строгой изоляции.
  Future<void> setStrictIsolationEnabled(bool enabled) =>
      setStrictIsolationSettings(_strictIsolation.copyWith(enabled: enabled));

  /// Сбрасывает все настройки в памяти и возвращает приложение к первому запуску.
  Future<void> resetToDefaults() => _runSerializedSecurity(() async {
        _language = AppLanguageMode.system;
        _subscriptionAutoUpdate = SubscriptionAutoUpdateInterval.auto;
        _errorMessage = null;
        _connectHintSeen = false;
        _checkServersOnRefresh = true;
        _killSwitchEnabled = false;
        _killSwitchChangeInProgress = false;
        _killSwitchChangeFailed = false;
        _autoConnectOnLaunch = false;
        _autoConnectUntrustedWifi = false;
        _cellularStealthOnly = true;
        _ipv6Enabled = false;
        _dnsSettings = const DnsSettings();
        _strictIsolation = const StrictIsolationSettings();
        _onAutoConnectUntrustedWifiChanged?.call(false);
        _onCellularStealthChanged?.call(true);
        await _onKillSwitchApplied?.call(false);
        await _onStrictIsolationApplied?.call(const StrictIsolationSettings());
        notifyListeners();
      });
}
