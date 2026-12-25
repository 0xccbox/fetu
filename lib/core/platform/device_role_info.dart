/// Определение типа устройства и роли обмена подписками по умолчанию.
library;

import 'platform_capabilities.dart';

/// Класс устройства для понятных подписей и выбора роли обмена.
enum ShareDeviceKind {
  /// Телевизор или приставка (Android TV).
  tv,

  /// Настольный компьютер или ноутбук (Windows/Linux/macOS).
  desktop,

  /// Планшет (широкий мобильный экран).
  tablet,

  /// Смартфон.
  phone,
}

/// Роль устройства в локальном обмене подписками.
enum ShareDeviceRole {
  /// Принимать подписки (слушать сеть, показывать QR).
  receive,

  /// Отправлять подписки (искать рядом, сканировать QR или раздавать QR).
  send,
}

/// Чистые эвристики типа устройства и коротких кодов.
abstract final class DeviceRoleInfo {
  /// Определяет [ShareDeviceKind] по платформе, флагу ТВ и меньшей стороне экрана.
  static ShareDeviceKind resolveKind({
    required PlatformCapabilities capabilities,
    required bool isTelevision,
    double shortestSide = 0,
  }) {
    if (isTelevision) return ShareDeviceKind.tv;
    if (capabilities.isDesktop) return ShareDeviceKind.desktop;
    if (capabilities.isMobile && shortestSide >= 600) {
      return ShareDeviceKind.tablet;
    }
    return ShareDeviceKind.phone;
  }

  /// Нужно ли по умолчанию открывать режим приёма (QR + автопоиск) вместо камеры.
  ///
  /// На Android TV и всех настольных ОС (включая macOS) сканировать экран ТВ
  /// камерой неудобно, поэтому по умолчанию открывается приём.
  static bool defaultsToReceiver({
    required PlatformCapabilities capabilities,
    required bool isTelevision,
  }) {
    if (capabilities.isWeb) return false;
    if (isTelevision) return true;
    return !capabilities.prefersCameraQrScanner;
  }

  /// Короткий код типа устройства для компактного QR и UDP-маяка.
  static String wireCode(ShareDeviceKind kind) => switch (kind) {
        ShareDeviceKind.tv => 'tv',
        ShareDeviceKind.desktop => 'pc',
        ShareDeviceKind.tablet => 'tab',
        ShareDeviceKind.phone => 'ph',
      };

  /// Восстанавливает [ShareDeviceKind] из короткого кода сети.
  static ShareDeviceKind parseKind(String? raw) => switch (raw?.trim()) {
        'tv' => ShareDeviceKind.tv,
        'pc' || 'desktop' => ShareDeviceKind.desktop,
        'tab' || 'tablet' => ShareDeviceKind.tablet,
        _ => ShareDeviceKind.phone,
      };
}
