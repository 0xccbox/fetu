/// Фоновая защита VPN-сервиса на Android: энергосбережение и автозапуск.
///
/// На Xiaomi/Huawei/Samsung системные «оптимизаторы» убивают фоновый
/// VPN-сервис. Нативный слой (MainActivity) предоставляет методы канала:
/// `requestIgnoreBatteryOptimizations`, `isIgnoringBatteryOptimizations`,
/// `openVendorAutostartSettings`. Сервис — тонкая обёртка над каналом.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/notification_constants.dart';
import '../../../core/platform/platform_capabilities.dart';
import '../../../core/storage/key_value_storage.dart';

/// Управляет исключением приложения из агрессивного энергосбережения.
class BackgroundProtectionService {
  /// Создаёт сервис.
  ///
  /// [channel] — переопределение платформенного канала (только для тестов),
  /// [storage] — хранилище флага «предложение уже показано»,
  /// [capabilities] — переопределение платформенных возможностей в тестах.
  BackgroundProtectionService({
    @visibleForTesting MethodChannel? channel,
    KeyValueStorage? storage,
    @visibleForTesting PlatformCapabilities? capabilities,
  })  : _channel = channel ??
            _defaultChannel(capabilities ?? PlatformCapabilities.current()),
        _storage = storage;

  final MethodChannel? _channel;
  final KeyValueStorage? _storage;

  static MethodChannel? _defaultChannel(PlatformCapabilities capabilities) {
    // Канал существует только на Android; на desktop — no-op.
    if (!capabilities.supportsBackgroundProtection) return null;
    return const MethodChannel('com.fetu.app/method_channel');
  }

  /// Исключено ли приложение из оптимизации батареи.
  Future<bool> isBatteryOptimizationIgnored() async {
    final channel = _channel;
    if (channel == null) return true;
    try {
      return await channel
              .invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Показывает системный диалог исключения из оптимизации батареи.
  ///
  /// Returns: true, если исключение уже выдано или диалог показан.
  Future<bool> requestIgnoreBatteryOptimizations() async {
    final channel = _channel;
    if (channel == null) return false;
    try {
      return await channel.invokeMethod<bool>(
            'requestIgnoreBatteryOptimizations',
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Открывает настройки батареи максимально близко к приложению Fetu.
  Future<bool> openAppBatterySettings() async {
    final channel = _channel;
    if (channel == null) return false;
    try {
      return await channel.invokeMethod<bool>('openAppBatterySettings') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Есть ли на устройстве вендорский экран автозапуска (Xiaomi/Huawei/Samsung и др.).
  Future<bool> hasVendorAutostartSettings() async {
    final channel = _channel;
    if (channel == null) return false;
    try {
      return await channel.invokeMethod<bool>('hasVendorAutostartSettings') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Открывает вендорские настройки автозапуска (MIUI/EMUI/One UI).
  Future<void> openVendorAutostartSettings() async {
    final channel = _channel;
    if (channel == null) return;
    try {
      await channel.invokeMethod<void>('openVendorAutostartSettings');
    } on PlatformException {
      // Настройки недоступны — молча игнорируем (best effort).
    } on MissingPluginException {
      // Нативный слой старой сборки — не критично.
    }
  }

  /// Один раз предлагает исключить приложение из энергосбережения.
  ///
  /// Вызывается после первого успешного подключения: именно тогда
  /// вендорские «оптимизаторы» (Xiaomi, Huawei, Samsung) начинают убивать
  /// фоновый VPN. Если приложение уже исключено или предложение показывалось
  /// ранее, ничего не происходит.
  ///
  /// Returns: 	rue, если системный диалог был показан.
  Future<bool> maybePromptAfterFirstConnect() async {
    final channel = _channel;
    final storage = _storage;
    if (channel == null || storage == null) return false;
    try {
      final shown = await storage.read(
        key: NotificationConstants.batteryPromptShownKey,
      );
      if (shown != null) return false;
      // Флаг ставим до диалога: отказ пользователя не должен повторяться.
      await storage.write(
        key: NotificationConstants.batteryPromptShownKey,
        value: '1',
      );
      if (await isBatteryOptimizationIgnored()) return false;
      return await requestIgnoreBatteryOptimizations();
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[BackgroundProtection] prompt failed: ');
      }
      return false;
    }
  }

  /// Действие по тапу: сначала исключение из батареи, затем автозапуск.
  ///
  /// Пока приложение не исключено из оптимизации — показываем системный
  /// диалог; после исключения тап открывает вендорские настройки автозапуска.
  Future<void> ensureBackgroundProtection() async {
    final ignored = await isBatteryOptimizationIgnored();
    if (!ignored) {
      await requestIgnoreBatteryOptimizations();
      return;
    }
    await openVendorAutostartSettings();
  }
}
