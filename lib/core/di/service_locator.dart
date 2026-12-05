import 'dart:io';

import 'package:fetu/core/di/modules/diagnostics_module.dart';
import 'package:fetu/core/di/modules/servers_module.dart';
import 'package:fetu/core/di/modules/subscription_module.dart';
import 'package:fetu/core/di/modules/tunnel_module.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/design_system/theme/theme_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/services/subscription_key_store.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

export 'package:fetu/core/di/sl.dart' show sl;

/// Инициализирует базовые зависимости приложения.
///
/// Вызывается один раз при запуске в [main()]. Это композиционный корень:
/// порядок регистрации важен, а сами группы зависимостей вынесены в
/// core/di/modules/ (туннель, подписки, серверы, диагностика).
Future<void> setupDependencies() async {
  // 1. Инициализируем и регистрируем локальное хранилище.
  final hiveStorage = HiveStorage();
  await hiveStorage.init();
  sl.registerLazySingleton<KeyValueStorage>(() => hiveStorage);

  // 1.5. Выбор протоколов узлов (Auto / конкретный канал) для главного экрана.
  final nodeProtocolPreferences = NodeProtocolPreferenceController(
    storage: sl<KeyValueStorage>(),
  );
  try {
    await nodeProtocolPreferences.initialize();
  } catch (_) {}
  sl.registerLazySingleton<NodeProtocolPreferenceController>(
    () => nodeProtocolPreferences,
  );

  // 2. Регистрируем HTTP Connection Pool (синглтон уже создан внутри).
  sl.registerLazySingleton<HttpConnectionPool>(
    () => HttpConnectionPool.instance,
  );

  // 3. Регистрируем контроллер темы
  final themeController = ThemeController(sl<KeyValueStorage>());
  try {
    await themeController.initialize();
  } catch (_) {}
  sl.registerLazySingleton<ThemeController>(() => themeController);

  // Одинаковые Android-настройки для подписки и её ключей: плагин
  // мигрирует уже записанные значения при переходе на EncryptedSharedPreferences.
  final secureStorage = SerializedSecureStorage(
    const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ),
  );
  final settingsController = SettingsController(
    service: SettingsService(storage: sl<KeyValueStorage>()),
    keyStore: SubscriptionKeyStore(serialized: secureStorage),
  );
  try {
    await settingsController.initialize();
  } catch (_) {}
  sl.registerLazySingleton<SettingsController>(() => settingsController);

  // 4.5. Память сетевых профилей (Wi-Fi/Cellular) и статистика протоколов.
  final networkMemory = NetworkProfileMemory(storage: sl<KeyValueStorage>());
  try {
    await networkMemory.initialize();
  } catch (_) {}
  sl.registerLazySingleton<NetworkProfileMemory>(() => networkMemory);

  // 5. Регистрируем менеджер .srs кэша (правило 32, дисковое хранение), failover и VPN service.
  sl.registerLazySingleton<RuleSetCacheManager>(
    () => RuleSetCacheManager(
      storage: sl<KeyValueStorage>(),
      cacheDirProvider: _resolveRuleSetCacheDir,
    ),
  );
  sl.registerLazySingleton<ProtocolHealthMonitor>(ProtocolHealthMonitor.new);
  sl.registerLazySingleton<FailoverOrchestrator>(
    () => FailoverOrchestrator(healthMonitor: sl<ProtocolHealthMonitor>()),
  );

  // 5.5. Служба туннеля и контроллер подключения (см. modules/tunnel_module).
  registerTunnelServices();

  // 6. Регистрируем контроллер Split Tunneling.
  //    После каждого изменения правил/режима конфигурация активного туннеля
  //    перезагружается без разрыва (Zero-Drop Live Reload, правило 8).
  final splitTunnelController = SplitTunnelController(
    storage: sl<KeyValueStorage>(),
    initialRegionCode: PlatformDispatcher.instance.locale.countryCode,
    onRulesChanged: () => sl<VpnConnectionService>().applySplitRules(),
  );
  try {
    await splitTunnelController.initialize();
  } catch (_) {}
  sl.registerLazySingleton<SplitTunnelController>(() => splitTunnelController);

  // 7. Подписки и дополнительные провайдеры (modules/subscription_module).
  await registerSubscriptionServices(
    secureStorage: secureStorage,
    hiveStorage: hiveStorage,
    splitTunnelController: splitTunnelController,
  );

  // 7.5. Роуминг сетей, список серверов и наблюдатель сети.
  await registerServerServices();

  // 8. Диагностика (ФАЗА 10).
  registerDiagnosticsServices();
}

Future<Directory?> _resolveRuleSetCacheDir() async {
  try {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}${Platform.pathSeparator}rulesets');
  } catch (_) {
    return null;
  }
}
