/// Выбор платформенного VPN-канала.
library;

import 'package:flutter/foundation.dart';

import 'platform_capabilities.dart';
import 'service/service_endpoint.dart';
import 'service/service_vpn_channel.dart';
import 'vpn_method_channel.dart';
import 'windows/windows_vpn_channel.dart';

/// Подменяет выбор канала в тестах: `true` — всегда MethodChannel.
///
/// Нужен виджет-тестам, которые мокируют `com.fetu.app/method_channel`
/// и должны проходить одинаково на любой ОС хоста.
@visibleForTesting
bool forceMethodChannelForTests = false;

/// Канал по умолчанию.
///
/// - Android/iOS — нативный MethodChannel.
/// - Windows/Linux/macOS — системная служба, если она установлена
///   (работает без прав администратора); иначе на Windows запуск ядра
///   напрямую (нужны права администратора).
VpnMethodChannel defaultVpnChannel({
  @visibleForTesting PlatformCapabilities? capabilities,
}) {
  if (forceMethodChannelForTests) return VpnMethodChannel.instance;
  final caps = capabilities ?? PlatformCapabilities.current();
  if (caps.isWeb || caps.supportsVpnMethodChannel) {
    return VpnMethodChannel.instance;
  }
  if (readServiceEndpoint() != null) return ServiceVpnChannel.instance;
  return caps.supportsWindowsDirectCore
      ? WindowsVpnChannel.instance
      : ServiceVpnChannel.instance;
}
