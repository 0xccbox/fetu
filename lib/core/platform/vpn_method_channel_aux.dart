part of 'vpn_method_channel.dart';

/// Диагностические зонды и системные настройки VPN через MethodChannel.
///
/// Вынесены из [VpnMethodChannel], чтобы основной файл канала оставался
/// в пределах архитектурного лимита. Ошибки вспомогательных вызовов
/// превращаются в `null`/`false`: недоступность зонда не должна ронять UI.
abstract final class VpnMethodChannelAux {
  /// Выполняет TCP-зонд в обход активного TUN (на физической сети), чтобы
  /// [ProtocolHealthMonitor] мог отличать падение протокола от потери интернета.
  ///
  /// Returns: `true`/`false` если физический bypass-зонд поддерживается платформой,
  /// `null` если платформа не умеет обходить TUN (тогда результат не считается canary).
  static Future<bool?> probeTcpBypass({
    required String host,
    required int port,
    int timeoutMs = 2000,
  }) async {
    try {
      return await VpnMethodChannel._channel
          .invokeMethod<bool>('probeTcpBypass', {
        'host': host,
        'port': port,
        'timeoutMs': timeoutMs,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Выполняет TLS-рукопожатие в обход активного TUN (на физической сети).
  ///
  /// [host] — IP-адрес точки, [sni] — имя для SNI. `null` — платформа не
  /// умеет обходить TUN или зонд не поддерживается.
  static Future<bool?> probeTlsBypass({
    required String host,
    required int port,
    required String sni,
    int timeoutMs = 2000,
  }) async {
    try {
      return await VpnMethodChannel._channel
          .invokeMethod<bool>('probeTlsBypass', {
        'host': host,
        'port': port,
        'sni': sni,
        'timeoutMs': timeoutMs,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Проверяет средствами ОС (например, Android `NET_CAPABILITY_CAPTIVE_PORTAL`),
  /// требует ли текущая базовая физическая сеть авторизации на портале.
  static Future<bool> isUnderlyingCaptivePortal() async {
    try {
      return await VpnMethodChannel._channel
              .invokeMethod<bool>('isUnderlyingCaptivePortal') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Подтвердила ли ОС интернет на физической не-VPN сети (без отправки пакетов).
  ///
  /// Returns: `true` — интернет подтверждён, `false` — физической сети нет
  /// вовсе, `null` — сеть есть, но выход не подтверждён, либо платформа
  /// такого не отдаёт или чтение не удалось.
  static Future<bool?> getPhysicalInternetState() async {
    try {
      return await VpnMethodChannel._channel
          .invokeMethod<bool>('getPhysicalInternetState');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Состояние системного Always-on VPN Android («Постоянный VPN» и
  /// «Блокировка подключений без VPN»).
  ///
  /// Returns: `null`, если платформа без такого понятия (настольные ОС)
  /// или статус прочитать не удалось — тогда UI его просто не показывает.
  static Future<VpnLockdownState?> getSystemVpnLockdown() async {
    try {
      final raw = await VpnMethodChannel._channel
          .invokeMapMethod<String, Object?>('getSystemVpnLockdown');
      if (raw == null) return null;
      return VpnLockdownState(
        alwaysOn: raw['alwaysOn'] == true,
        lockdown: raw['lockdown'] == true,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Открывает системные настройки VPN (Android).
  ///
  /// Returns: `true`, если экран настроек открыт.
  static Future<bool> openVpnSettings() async {
    try {
      return await VpnMethodChannel._channel
              .invokeMethod<bool>('openVpnSettings') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
