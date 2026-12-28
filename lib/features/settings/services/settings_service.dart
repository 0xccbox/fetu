/// Сервис чтения/записи настроек приложения.
///
/// Обёртка над [KeyValueStorage]: хранит язык,
/// параметры сети (Kill Switch, Captive Portal, IPv6, автоподключение) и DNS.
library;

import 'package:fetu/core/storage/key_value_storage.dart';

import '../../../core/constants/settings_constants.dart';
import '../models/app_language_mode.dart';
import '../models/dns_settings.dart';
import '../models/strict_isolation_settings.dart';
import '../models/subscription_auto_update_interval.dart';

/// Персистентное состояние настроек интерфейса.
class SettingsService {
  /// Создаёт сервис.
  ///
  /// [storage] — хранилище (опционально для тестов).
  SettingsService({KeyValueStorage? storage}) : _storage = storage;

  final KeyValueStorage? _storage;

  Future<bool> _loadBool(String key, {required bool defaultValue}) async {
    final storage = _storage;
    if (storage == null) return defaultValue;
    try {
      final raw = await storage.read(key: key);
      if (raw == null) return defaultValue;
      // Повреждённое значение не трактуем как «включено» для настроек с
      // defaultValue=true: только явные 'true'/'false', иначе — дефолт.
      if (raw == 'true') return true;
      if (raw == 'false') return false;
      return defaultValue;
    } catch (_) {
      return defaultValue;
    }
  }

  Future<void> _saveBool(String key, bool enabled) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(key: key, value: enabled ? 'true' : 'false');
  }

  /// Загружает выбранный язык; [AppLanguageMode.system] — следовать системе.
  Future<AppLanguageMode> loadLanguage() async {
    final storage = _storage;
    if (storage == null) return AppLanguageMode.system;
    try {
      return AppLanguageMode.fromStorage(
        await storage.read(key: SettingsConstants.uiLanguageStorageKey),
      );
    } catch (_) {
      return AppLanguageMode.system;
    }
  }

  /// Сохраняет выбранный язык интерфейса.
  Future<void> saveLanguage(AppLanguageMode language) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      key: SettingsConstants.uiLanguageStorageKey,
      value: language.storageName,
    );
  }

  /// Загружает интервал автообновления подписок; по умолчанию — от сервиса.
  Future<SubscriptionAutoUpdateInterval> loadSubscriptionAutoUpdate() async {
    final storage = _storage;
    if (storage == null) return SubscriptionAutoUpdateInterval.auto;
    try {
      return SubscriptionAutoUpdateInterval.fromStorage(
        await storage.read(
          key: SettingsConstants.subscriptionAutoUpdateStorageKey,
        ),
      );
    } catch (_) {
      return SubscriptionAutoUpdateInterval.auto;
    }
  }

  /// Сохраняет интервал автообновления подписок.
  Future<void> saveSubscriptionAutoUpdate(
    SubscriptionAutoUpdateInterval interval,
  ) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      key: SettingsConstants.subscriptionAutoUpdateStorageKey,
      value: interval.storageName,
    );
  }

  /// Показывалась ли пользователю подсказка «нажмите на сервер».
  Future<bool> loadConnectHintSeen() async {
    final storage = _storage;
    if (storage == null) return false;
    try {
      return await storage.read(
            key: SettingsConstants.connectHintSeenStorageKey,
          ) ==
          'true';
    } catch (_) {
      return true;
    }
  }

  /// Запоминает, что подсказка показана и больше не нужна.
  Future<void> saveConnectHintSeen() =>
      _saveBool(SettingsConstants.connectHintSeenStorageKey, true);

  /// Проверять ли серверы сразу после ручного обновления списка (по умолчанию `true`).
  Future<bool> loadCheckServersOnRefresh() => _loadBool(
        SettingsConstants.checkServersOnRefreshStorageKey,
        defaultValue: true,
      );

  /// Сохраняет настройку проверки серверов при ручном обновлении списка.
  Future<void> saveCheckServersOnRefresh(bool enabled) =>
      _saveBool(SettingsConstants.checkServersOnRefreshStorageKey, enabled);

  /// Загружает состояние Kill Switch (по умолчанию `false`).
  Future<bool> loadKillSwitch() =>
      _loadBool(SettingsConstants.killSwitchStorageKey, defaultValue: false);

  /// Сохраняет состояние Kill Switch.
  Future<void> saveKillSwitch(bool enabled) =>
      _saveBool(SettingsConstants.killSwitchStorageKey, enabled);

  /// Загружает автоподключение при запуске приложения (по умолчанию `false`).
  Future<bool> loadAutoConnectOnLaunch() => _loadBool(
        SettingsConstants.autoConnectOnLaunchStorageKey,
        defaultValue: false,
      );

  /// Сохраняет автоподключение при запуске приложения.
  Future<void> saveAutoConnectOnLaunch(bool enabled) =>
      _saveBool(SettingsConstants.autoConnectOnLaunchStorageKey, enabled);

  /// Загружает автоподключение при входе в недоверенный Wi-Fi (по умолчанию `false`).
  Future<bool> loadAutoConnectUntrustedWifi() => _loadBool(
        SettingsConstants.autoConnectUntrustedWifiStorageKey,
        defaultValue: false,
      );

  /// Сохраняет автоподключение при входе в недоверенный Wi-Fi.
  Future<void> saveAutoConnectUntrustedWifi(bool enabled) =>
      _saveBool(SettingsConstants.autoConnectUntrustedWifiStorageKey, enabled);

  /// Загружает режим «в сотовой сети только скрытный TCP-канал» (по умолчанию
  /// включён — так было до появления настройки).
  Future<bool> loadCellularStealthOnly() => _loadBool(
        SettingsConstants.cellularStealthOnlyStorageKey,
        defaultValue: true,
      );

  /// Сохраняет режим «в сотовой сети только скрытный TCP-канал».
  Future<void> saveCellularStealthOnly(bool enabled) =>
      _saveBool(SettingsConstants.cellularStealthOnlyStorageKey, enabled);

  /// Загружает режим IPv6 через VPN (по умолчанию `false` — только IPv4).
  Future<bool> loadIpv6Enabled() =>
      _loadBool(SettingsConstants.ipv6EnabledStorageKey, defaultValue: false);

  /// Сохраняет настройку IPv6 через VPN.
  Future<void> saveIpv6Enabled(bool enabled) =>
      _saveBool(SettingsConstants.ipv6EnabledStorageKey, enabled);

  /// Загружает пользовательские настройки DNS (каталог, приоритет, резерв).
  Future<DnsSettings> loadDnsSettings() async {
    final storage = _storage;
    if (storage == null) return const DnsSettings();
    try {
      return DnsSettings.fromJsonString(
        await storage.read(key: SettingsConstants.dnsSettingsStorageKey),
      );
    } catch (_) {
      return const DnsSettings();
    }
  }

  /// Сохраняет настройки DNS.
  Future<void> saveDnsSettings(DnsSettings settings) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      key: SettingsConstants.dnsSettingsStorageKey,
      value: settings.toJsonString(),
    );
  }

  /// Загружает настройки режима «Строгая изоляция».
  Future<StrictIsolationSettings> loadStrictIsolationSettings() async {
    final storage = _storage;
    if (storage == null) return const StrictIsolationSettings();
    try {
      return StrictIsolationSettings.fromJsonString(
        await storage.read(key: SettingsConstants.strictIsolationStorageKey),
      );
    } catch (_) {
      return const StrictIsolationSettings();
    }
  }

  /// Сохраняет настройки режима «Строгая изоляция».
  Future<void> saveStrictIsolationSettings(
    StrictIsolationSettings settings,
  ) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      key: SettingsConstants.strictIsolationStorageKey,
      value: settings.toJsonString(),
    );
  }
}
