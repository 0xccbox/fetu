/// Единый источник возможностей платформы для платформенных гейтов.
///
/// Заменяет разрозненные проверки `Platform.isAndroid` / `defaultTargetPlatform`
/// в разных слоях: гейты каналов, фоновой защиты, маршрутизации и диагностики
/// читают возможности отсюда, а тесты проверяют матрицу платформ без запуска
/// на каждой ОС.
library;

import 'dart:io';

import 'package:meta/meta.dart';

const bool _isWeb = bool.fromEnvironment('dart.library.js_interop') ||
    bool.fromEnvironment('dart.library.html');

/// Логическая платформа выполнения приложения.
enum PlatformKind {
  /// Android (включая Android TV).
  android,

  /// iOS (включая iPadOS).
  ios,

  /// macOS.
  macos,

  /// Windows.
  windows,

  /// Linux.
  linux,

  /// Fuchsia и прочие неподдерживаемые настольные цели.
  fuchsia,

  /// Web-сборка (нативных каналов нет).
  web,
}

/// Возможности текущей платформы или явно заданной платформы в тестах.
@immutable
class PlatformCapabilities {
  /// Создаёт возможности для явно указанной платформы.
  const PlatformCapabilities(this.kind);

  /// Возможности реальной платформы, на которой выполняется приложение.
  factory PlatformCapabilities.current() {
    if (_isWeb) return const PlatformCapabilities(PlatformKind.web);
    return PlatformCapabilities(_hostPlatformKind());
  }

  static PlatformKind _hostPlatformKind() {
    if (Platform.isAndroid) return PlatformKind.android;
    if (Platform.isIOS) return PlatformKind.ios;
    if (Platform.isMacOS) return PlatformKind.macos;
    if (Platform.isWindows) return PlatformKind.windows;
    if (Platform.isLinux) return PlatformKind.linux;
    return PlatformKind.fuchsia;
  }

  /// Платформа выполнения.
  final PlatformKind kind;

  /// Является ли сборка web-сборкой.
  bool get isWeb => kind == PlatformKind.web;

  /// Android (включая Android TV).
  bool get isAndroid => kind == PlatformKind.android;

  /// iOS/iPadOS.
  bool get isIOS => kind == PlatformKind.ios;

  /// macOS.
  bool get isMacOS => kind == PlatformKind.macos;

  /// Windows.
  bool get isWindows => kind == PlatformKind.windows;

  /// Linux.
  bool get isLinux => kind == PlatformKind.linux;

  /// Настольные ОС (Windows/Linux/macOS).
  bool get isDesktop => isWindows || isLinux || isMacOS;

  /// Мобильные ОС (Android/iOS).
  bool get isMobile => isAndroid || isIOS;

  /// VPN-канал на мобильных платформах (MethodChannel).
  bool get supportsVpnMethodChannel => isMobile;

  /// Системная служба VPN на настольных ОС.
  bool get supportsVpnSystemService => isDesktop;

  /// Прямой запуск закреплённого ядра на Windows без установленной службы.
  bool get supportsWindowsDirectCore => isWindows;

  /// Фоновая защита от энергосбережения доступна только на Android.
  bool get supportsBackgroundProtection => isAndroid;

  /// Вкладка «Приложения» в маршрутизации: Android/Windows/Linux.
  bool get supportsAppRouting => isAndroid || isWindows || isLinux;

  /// Нативный выбор desktop-приложений: Windows/Linux.
  bool get supportsDesktopApps => isWindows || isLinux;

  /// События сна и пробуждения ОС: Windows (`WM_POWERBROADCAST`).
  bool get supportsDesktopPowerEvents => isWindows;

  /// Deep-link ссылки (`fetu://...`): Android/iOS/Windows.
  bool get supportsDeepLinks => isAndroid || isIOS || isWindows;

  /// Desktop shell (трей, окно, автозапуск): Windows/Linux/macOS.
  bool get supportsDesktopShell => isDesktop;

  /// Android shell (быстрые действия, ТВ-фокус): Android.
  bool get supportsAndroidShell => isAndroid;

  /// Системный выбор файла подписки: Android (SAF) и Windows (диалог Win32).
  bool get supportsSubscriptionFilePicker => isAndroid || isWindows;

  /// Есть ли на платформе удобный встроенный сканер QR-камерой.
  bool get prefersCameraQrScanner => isAndroid || isIOS;

  /// Скрытие содержимого от скриншотов и безопасная копия: Android.
  bool get supportsSensitiveContent => isAndroid;

  /// Аварийный сброс хранилища через Keystore: Android.
  bool get supportsAndroidSecureStorage => isAndroid;

  /// Отпечаток сертификата подписи APK: Android.
  bool get supportsAppSignature => isAndroid;

  /// Системная проверка биометрии / блокировки экрана: Android.
  bool get supportsDeviceAuth => isAndroid;

  /// Человекочитаемое имя платформы для диагностического отчёта.
  String get platformLabel => switch (kind) {
        PlatformKind.android => 'Android',
        PlatformKind.ios => 'iOS',
        PlatformKind.macos => 'macOS',
        PlatformKind.windows => 'Windows',
        PlatformKind.linux => 'Linux',
        PlatformKind.fuchsia => 'Fuchsia',
        PlatformKind.web => 'Web',
      };
}
