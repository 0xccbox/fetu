import 'dart:async';

import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/platform/desktop_shell_channel.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/services/regional_pack_catalog.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:flutter/foundation.dart';

/// Координатор полного сброса приложения до состояния первой установки.
///
/// Последовательно отключает активный туннель и Kill Switch, удаляет подписки,
/// кэши `.srs`, защищённое и локальное хранилища, снимает автозапуск на ПК и
/// возвращает все контроллеры к начальному состоянию (экран выбора режима).
class AppResetCoordinator extends ChangeNotifier {
  /// Создаёт координатор сброса поверх зарегистрированных модулей.
  AppResetCoordinator({
    required SettingsController settings,
    required ThemeController theme,
    ConnectionController? connection,
    VpnConnectionService? vpnService,
    ProvidersController? providers,
    RuleSetCacheManager? ruleSetCache,
    SerializedSecureStorage? secureStorage,
    KeyValueStorage? keyValueStorage,
    DataDisclosurePreferences? dataDisclosures,
    DeviceIdentity? deviceIdentity,
    NodeProtocolPreferenceController? protocolPreferences,
    SplitTunnelController? splitTunnel,
    NetworkRoamingController? roaming,
    ServerListController? servers,
    DiagnosticsController? diagnostics,
    DesktopShellChannel? desktopShell,
    CoreEventLog? eventLog,
    AppLockController? appLock,
    Future<void> Function()? clearAllStorageOverride,
    Future<void> Function()? disableAutostartOverride,
  })  : _settings = settings,
        _theme = theme,
        _connection = connection,
        _vpnService = vpnService,
        _providers = providers,
        _ruleSetCache = ruleSetCache,
        _secureStorage = secureStorage,
        _keyValueStorage = keyValueStorage,
        _dataDisclosures = dataDisclosures,
        _deviceIdentity = deviceIdentity,
        _protocolPreferences = protocolPreferences,
        _splitTunnel = splitTunnel,
        _roaming = roaming,
        _servers = servers,
        _diagnostics = diagnostics,
        _desktopShell = desktopShell,
        _eventLog = eventLog,
        _appLock = appLock,
        _clearAllStorageOverride = clearAllStorageOverride,
        _disableAutostartOverride = disableAutostartOverride;

  final SettingsController _settings;
  final ThemeController _theme;
  final ConnectionController? _connection;
  final VpnConnectionService? _vpnService;
  final ProvidersController? _providers;
  final RuleSetCacheManager? _ruleSetCache;
  final SerializedSecureStorage? _secureStorage;
  final KeyValueStorage? _keyValueStorage;
  final DataDisclosurePreferences? _dataDisclosures;
  final DeviceIdentity? _deviceIdentity;
  final NodeProtocolPreferenceController? _protocolPreferences;
  final SplitTunnelController? _splitTunnel;
  final NetworkRoamingController? _roaming;
  final ServerListController? _servers;
  final DiagnosticsController? _diagnostics;
  final DesktopShellChannel? _desktopShell;
  final CoreEventLog? _eventLog;
  final AppLockController? _appLock;
  final Future<void> Function()? _clearAllStorageOverride;
  final Future<void> Function()? _disableAutostartOverride;

  bool _isResetting = false;
  bool _disposed = false;

  /// Выполняется ли прямо сейчас полный сброс.
  bool get isResetting => _isResetting;

  /// Полностью сбрасывает данные, подписки, кэш и настройки приложения.
  ///
  /// Шаги выполняются независимо: сбой одного (например, нативного
  /// отключения) не оставляет приложение «полусброшенным» — остальные
  /// данные всё равно очищаются, а итог возвращает `false`, если что-то
  /// не удалось.
  Future<bool> resetAll() async {
    if (_isResetting || _disposed) return false;
    _isResetting = true;
    _safeNotify();
    var failed = false;
    Future<void> step(String code, Future<void> Function() action) async {
      try {
        await action();
      } on Object {
        failed = true;
        (_eventLog ?? CoreEventLog.instance)
            .recordSubsystemIssue(code, level: CoreLogLevel.warn);
      }
    }

    try {
      // 1. Сначала корректно гасим туннель и нативный Kill Switch.
      if ((_vpnService?.hasActiveSession ?? false) ||
          (_vpnService?.isKillSwitchActive ?? false) ||
          (_connection?.state.hasSession ?? false)) {
        await step('app_reset_disconnect_failed', () async {
          await _connection?.disconnect();
        });
      }
      await step('app_reset_kill_switch_failed', () async {
        await _vpnService?.setKillSwitchEnabled(false);
      });

      // 2. Останавливаем автообновление подписок и удаляем кэш правил.
      await step('app_reset_providers_failed', () async {
        await _providers?.clearAll();
      });
      await step('app_reset_ruleset_cache_failed', () async {
        await _ruleSetCache?.clearDirectory();
      });

      // 3. Стираем хранилища с дисков (включая подписки, HWID и настройки).
      // Если стереть хранилища не удалось — дальше не идём: сброс состояния
      // в памяти при старых данных на диске только запутает пользователя.
      try {
        final clearOverride = _clearAllStorageOverride;
        if (clearOverride != null) {
          await clearOverride();
        } else {
          await _secureStorage?.deleteAll();
          final kv = _keyValueStorage;
          if (kv is HiveStorage) {
            await kv.clear();
            await kv.compact();
          }
        }
      } on Object {
        (_eventLog ?? CoreEventLog.instance)
            .recordSubsystemIssue('app_reset_storage_failed');
        return false;
      }

      // 4. На ПК снимаем автозапуск при входе в систему (не блокируя сброс).
      await step('app_reset_autostart_failed', () async {
        final disableOverride = _disableAutostartOverride;
        if (disableOverride != null) {
          await disableOverride();
        } else if (DesktopShellChannel.isDesktopPlatform) {
          await _desktopShell?.setAutostartEnabled(false);
        }
      });

      // 5. Сбрасываем состояние контроллеров в памяти к первому запуску.
      _dataDisclosures?.reset();
      _deviceIdentity?.reset();
      _protocolPreferences?.resetToDefaults();
      final locale = PlatformDispatcher.instance.locale;
      await step('app_reset_split_tunnel_failed', () async {
        _splitTunnel?.resetToDefaults(
          initialRegionCode: RegionalPackCatalog.detectRegionFromLocale(
            countryCode: locale.countryCode,
            languageCode: locale.languageCode,
          ),
        );
      });
      await step('app_reset_roaming_failed', () async {
        await _roaming?.resetToDefaults();
      });
      await step('app_reset_servers_failed', () async {
        await _servers?.resetToDefaults();
      });
      _theme.resetToDefaults();
      _eventLog?.resetAll();
      await step('app_reset_settings_failed', () async {
        await _settings.resetToDefaults();
      });
      // Блокировку снимаем в любом случае, даже если настройки сбросить
      // не удалось: иначе пользователь останется на PIN-экране без данных.
      _appLock?.resetAfterStorageClear();
      _diagnostics?.refresh();
      return !failed;
    } finally {
      _isResetting = false;
      _safeNotify();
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
