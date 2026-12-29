/// Platform channel для взаимодействия с нативным VPN-кодом (Android/iOS).
///
/// Основной интерфейс для:
/// - Подключения/отключения VPN
/// - Передачи sing-box конфигурации в нативный слой
/// - Получения статуса подключения и метрик
/// - Обработки событий из нативного кода
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../constants/protocol_constants.dart';
import 'native_vpn_models.dart';
import 'physical_network_change.dart';
import 'vpn_lockdown_state.dart';

export 'native_vpn_models.dart';
export 'physical_network_change.dart';
export 'vpn_lockdown_state.dart';

/// Platform channel для VPN операций.
///
/// Использует единственный канал 'com.fetu.app/method_channel' для всех операций.
/// Регистрирует обработчик нативных событий через setMethodCallHandler.
///
/// Получает JSON-конфигурацию единого ядра sing-box.
class VpnMethodChannel {
  static const _channel = MethodChannel('com.fetu.app/method_channel');

  /// Stream контроллер для событий статуса VPN.
  final _statusController = StreamController<NativeVpnStatus>.broadcast();

  /// Stream контроллер для метрик VPN.
  final _metricsController = StreamController<NativeVpnMetrics>.broadcast();

  /// Stream контроллер для ошибок VPN.
  final _errorController = StreamController<String>.broadcast();

  /// Stream контроллер для событий физических сетей (`NOT_VPN`).
  final _physicalNetworkController =
      StreamController<PhysicalNetworkChange>.broadcast();

  /// Единственный экземпляр (синглтон).
  static final VpnMethodChannel instance = VpnMethodChannel._();

  VpnMethodChannel._() {
    // Регистрируем обработчик событий из нативного кода
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  /// Stream статусов VPN.
  Stream<NativeVpnStatus> get statusStream => _statusController.stream;

  /// Stream метрик VPN.
  Stream<NativeVpnMetrics> get metricsStream => _metricsController.stream;

  /// Stream ошибок VPN.
  Stream<String> get errorStream => _errorController.stream;

  /// Поток изменений физических сетей (не включает сам VPN-интерфейс).
  Stream<PhysicalNetworkChange> get physicalNetworkStream =>
      _physicalNetworkController.stream;

  /// Обработчик вызовов из нативного кода.
  Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'onStatusChanged':
        final status = NativeVpnStatus.fromString(call.arguments as String);
        _statusController.add(status);
        break;

      case 'onMetricsUpdated':
        final metrics = NativeVpnMetrics.fromMap(call.arguments as Map);
        _metricsController.add(metrics);
        break;

      case 'onError':
        final error = call.arguments as String;
        _errorController.add(error);
        break;

      case 'onPhysicalNetworkChanged':
        final change = PhysicalNetworkChange.fromMap(call.arguments);
        if (change != null) _physicalNetworkController.add(change);
        break;

      default:
        throw MissingPluginException(
          'Unknown method: ${call.method}',
        );
    }
  }

  /// Проверяет доступность VPN на устройстве.
  ///
  /// Returns: true если VPN поддерживается, false иначе.
  Future<bool> isVpnAvailable() async {
    try {
      final result = await _channel.invokeMethod<bool>('isVpnAvailable');
      return result ?? false;
    } on PlatformException catch (e) {
      throw VpnChannelException(
        'Failed to check VPN availability',
        code: e.code,
        details: e.details,
      );
    }
  }

  /// Запрашивает разрешение VPN у пользователя (Android).
  ///
  /// На iOS этот метод ничего не делает (разрешения запрашиваются автоматически).
  ///
  /// Returns: true если разрешение получено, false если отклонено.
  Future<bool> requestVpnPermission() async {
    try {
      final result = await _channel
          .invokeMethod<bool>('requestVpnPermission')
          .timeout(ProtocolConstants.nativeConnectTimeout);
      return result ?? false;
    } on TimeoutException {
      // Диалог потерял результат (активити пересоздано): честная ошибка,
      // а не вечное ожидание, блокирующее очередь операций.
      throw const VpnChannelException(
        'VPN permission dialog timed out',
        code: 'PERMISSION_TIMEOUT',
      );
    } on PlatformException catch (e) {
      throw VpnChannelException(
        'Failed to request VPN permission',
        code: e.code,
        details: e.details,
      );
    }
  }

  /// Подключается к VPN с указанной JSON-конфигурацией sing-box.
  ///
  /// Ответ может включать ожидание системного диалога VPN-разрешения;
  /// таймаут страхует от потерянного результата диалога (иначе операция
  /// висела бы вечно и блокировала все последующие подключения).
  ///
  /// Throws: [VpnChannelException] если подключение не удалось.
  Future<void> connect(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    try {
      _validateConfig(configJson);

      await _channel.invokeMethod<void>('connect', {
        'config': configJson,
        if (killSwitchEnabled != null) 'killSwitch': killSwitchEnabled,
      }).timeout(ProtocolConstants.nativeConnectTimeout);
    } on TimeoutException {
      throw const VpnChannelException(
        'VPN connect timed out (permission dialog lost?)',
        code: 'CONNECT_TIMEOUT',
      );
    } on PlatformException catch (e) {
      throw VpnChannelException(
        'Failed to connect VPN: ${e.message}',
        code: e.code,
        details: e.details,
      );
    }
  }

  /// Проверяет JSON-конфигурацию sing-box до отправки.
  static void _validateConfig(String config) {
    try {
      jsonDecode(config);
    } on FormatException catch (e) {
      throw VpnChannelException(
        'Invalid JSON configuration: ${e.message}',
        code: 'INVALID_CONFIG',
      );
    }
  }

  /// Отключается от VPN.
  ///
  /// Throws: [VpnChannelException] если отключение не удалось.
  Future<void> disconnect() async {
    try {
      await _channel.invokeMethod<void>('disconnect');
    } on PlatformException catch (e) {
      throw VpnChannelException(
        'Failed to disconnect VPN: ${e.message}',
        code: e.code,
        details: e.details,
      );
    }
  }

  /// Обновляет конфигурацию работающего VPN без разрыва туннеля.
  ///
  /// Zero-Drop Live Reload: sing-box применяет новую конфигурацию
  /// на лету (AGENTS.md, инвариант №8). Используется при смене
  /// правил раздельного туннелирования и failover протоколов.
  ///
  /// На Android вызов не возвращается успехом «мгновенно»: нативный слой
  /// закрывает ответ только после фактического применения конфига (или
  /// отказа с восстановлением прежнего), поэтому Dart-откат отрабатывает
  /// по реальному результату reload.
  ///
  /// [configJson] — JSON-строка с полной конфигурацией sing-box.
  ///
  /// Throws: [VpnChannelException] если перезагрузка не удалась.
  Future<void> reloadConfig(
    String configJson, {
    bool? killSwitchEnabled,
  }) async {
    try {
      _validateConfig(configJson);

      await _channel.invokeMethod<void>('reloadConfig', {
        'config': configJson,
        if (killSwitchEnabled != null) 'killSwitch': killSwitchEnabled,
      }).timeout(ProtocolConstants.liveReloadTimeout);
    } on TimeoutException {
      throw const VpnChannelException(
        'Live reload timed out',
        code: 'RELOAD_TIMEOUT',
      );
    } on PlatformException catch (e) {
      throw VpnChannelException(
        'Failed to reload VPN config: ${e.message}',
        code: e.code,
        details: e.details,
      );
    }
  }

  /// Получает текущий статус VPN.
  ///
  /// Returns: Текущий статус VPN из нативного слоя.
  Future<NativeVpnStatus> getStatus() async {
    try {
      final result = await _channel.invokeMethod<String>('getStatus');
      return NativeVpnStatus.fromString(result ?? 'disconnected');
    } on PlatformException catch (e) {
      throw VpnChannelException(
        'Failed to get VPN status: ${e.message}',
        code: e.code,
        details: e.details,
      );
    }
  }

  /// Получает текущие метрики VPN.
  ///
  /// Returns: Метрики трафика и скорости из нативного слоя.
  /// Returns null если VPN не подключен.
  Future<NativeVpnMetrics?> getMetrics() async {
    try {
      final result = await _channel.invokeMethod<Map>('getMetrics');
      if (result == null) return null;
      return NativeVpnMetrics.fromMap(result);
    } on PlatformException catch (e) {
      throw VpnChannelException(
        'Failed to get VPN metrics: ${e.message}',
        code: e.code,
        details: e.details,
      );
    }
  }

  /// Обновляет данные узла в системном уведомлении о работе VPN.
  ///
  /// [sessionJson] — JSON-снимок сессии, собранный
  /// `TunnelNotificationPayload`: имя узла, протокол и локализованные подписи.
  /// Уведомление живёт в foreground-сервисе, поэтому данные передаются
  /// отдельным вызовом, не разрывая туннель.
  ///
  /// Throws: [VpnChannelException] если передача данных не удалась.
  Future<void> updateNotificationSession(String sessionJson) async {
    try {
      await _channel.invokeMethod<void>('updateNotificationSession', {
        'session': sessionJson,
      });
    } on PlatformException catch (e) {
      throw VpnChannelException(
        'Failed to update notification session: ${e.message}',
        code: e.code,
        details: e.details,
      );
    }
  }

  /// Сообщает Android, что туннель поднят, но трафик ещё проверяется.
  ///
  /// Системное уведомление, плитка и виджет не должны писать «VPN активен»,
  /// пока Dart-проверка не подтвердила прохождение трафика. На платформах
  /// без такого уведомления вызов ничего не делает.
  Future<void> setTrafficVerificationPending(bool pending) async {
    try {
      await _channel.invokeMethod<void>('setTrafficVerificationPending', {
        'pending': pending,
      });
    } on MissingPluginException {
      // Платформа не поддерживает системную шторку — это нормально.
    } on PlatformException {
      // Вспомогательный слой индикации не должен ломать подключение.
    }
  }

  /// Поддерживает ли текущий канал аппаратное/ОС удержание Kill Switch
  /// после аварийной смерти ядра (Windows Direct без службы — `false`).
  bool get supportsPostCrashKillSwitch => true;

  /// Включает или выключает нативный Kill Switch.
  ///
  /// На Android удерживает чёрную дыру TUN `0.0.0.0/0` и `::/0` при сбое ядра;
  /// на Windows с системной службой включает/снимает WFP-блокировку вне туннеля.
  Future<bool> setKillSwitch(bool enabled) async {
    try {
      final result = await _channel.invokeMethod<bool>('setKillSwitch', {
        'enabled': enabled,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Останавливает сбойное ядро и переводит нативный слой в блокировку Kill Switch
  /// (Android — чистый blackhole TUN `0.0.0.0/0` + `::/0`, Windows Service — WFP).
  ///
  /// Returns: `true`, если блокировка реально удержана нативным слоем.
  Future<bool> enterKillSwitchHold() async {
    try {
      final result = await _channel.invokeMethod<bool>('enterKillSwitchHold');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Возвращает код последней ошибки нативного сервиса (например `kill_switch_active`
  /// после перезапуска приложения).
  Future<String?> getLastError() => _stringOrNull('getLastError');

  /// Возвращает последние обезличенные предупреждения/ошибки нативного ядра `sing-box`.
  Future<List<String>> getCoreLogs() async {
    try {
      final result = await _channel.invokeListMethod<String>('getCoreLogs');
      return result ?? const <String>[];
    } on MissingPluginException {
      return const <String>[];
    } on PlatformException {
      return const <String>[];
    }
  }

  Future<String?> getNativeLibraryDir() => _stringOrNull('getNativeLibraryDir');

  Future<String?> _stringOrNull(String method) async {
    try {
      return await _channel.invokeMethod<String>(method);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Выполняет TCP-зонд в обход активного TUN (на физической сети), чтобы
  /// [ProtocolHealthMonitor] мог отличать падение протокола от потери интернета.
  ///
  /// Returns: `true`/`false` если физический bypass-зонд поддерживается платформой,
  /// `null` если платформа не умеет обходить TUN (тогда результат не считается canary).
  Future<bool?> probeTcpBypass({
    required String host,
    required int port,
    int timeoutMs = 2000,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('probeTcpBypass', {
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
  Future<bool?> probeTlsBypass({
    required String host,
    required int port,
    required String sni,
    int timeoutMs = 2000,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('probeTlsBypass', {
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
  Future<bool> isUnderlyingCaptivePortal() async {
    try {
      return await _channel.invokeMethod<bool>('isUnderlyingCaptivePortal') ??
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
  Future<bool?> getPhysicalInternetState() async {
    try {
      return await _channel.invokeMethod<bool>('getPhysicalInternetState');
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
  Future<VpnLockdownState?> getSystemVpnLockdown() async {
    try {
      final raw = await _channel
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
  Future<bool> openVpnSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openVpnSettings') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Уведомляет канал о переходе ОС в сон (настольные ОС).
  Future<void> onSystemSuspend() async {}

  /// Уведомляет канал о пробуждении ОС (сброс зависших сокетов/перезапуск ядра).
  Future<void> onSystemResume() async {}

  /// Сбрасывает активные соединения внутри работающего ядра без разрыва туннеля.
  Future<bool> resetConnections() async => false;

  /// Очищает ресурсы (закрывает stream контроллеры).
  void dispose() {
    _statusController.close();
    _metricsController.close();
    _errorController.close();
    _physicalNetworkController.close();
  }
}
