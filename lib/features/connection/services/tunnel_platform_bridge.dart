import 'dart:io';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/platform/service/service_vpn_channel.dart';
import '../../../core/platform/vpn_method_channel.dart';
import '../../../core/platform/windows/windows_vpn_channel.dart';
import '../models/config_generation_exception.dart';
import '../models/connection_state.dart';
import 'connection_native_events.dart';
import 'tunnel_status_coordinator.dart';

/// Платформенный мост [VpnConnectionService]: нативные системные события,
/// зонды, управление Kill Switch и завершение standalone-ядра при выходе.
class TunnelPlatformBridge {
  /// Создаёт мост вокруг платформенного канала и координатора статусов.
  const TunnelPlatformBridge({
    required VpnMethodChannel? channel,
    required bool isMock,
    required TunnelStatusCoordinator status,
    required void Function() resetAppliedConfig,
    required void Function() clearMetricsAndRelays,
    required void Function() resetTunnelState,
  })  : _channel = channel,
        _isMock = isMock,
        _status = status,
        _resetAppliedConfig = resetAppliedConfig,
        _clearMetricsAndRelays = clearMetricsAndRelays,
        _resetTunnelState = resetTunnelState;

  final VpnMethodChannel? _channel;
  final bool _isMock;
  final TunnelStatusCoordinator _status;
  final void Function() _resetAppliedConfig;
  final void Function() _clearMetricsAndRelays;
  final void Function() _resetTunnelState;

  /// Работает ли сервис напрямую с локальным процессом `sing-box` на Windows.
  bool get usesStandaloneCore => !_isMock && _channel is WindowsVpnChannel;

  /// Работает ли сейчас живой дочерний процесс standalone-ядра.
  bool get hasLiveNativeProcess {
    final channel = _channel;
    return channel is WindowsVpnChannel && channel.hasLiveProcess;
  }

  /// Поддерживает ли текущий канал нативное удержание Kill Switch.
  bool get isKillSwitchSupported =>
      _isMock || (_channel?.supportsPostCrashKillSwitch ?? true);

  /// Итоговая доступность Kill Switch с указанием причины при отсутствии поддержки.
  KillSwitchAvailability get killSwitchAvailability {
    if (isKillSwitchSupported) return KillSwitchAvailability.supported;
    if (usesStandaloneCore) return KillSwitchAvailability.needsServiceInstall;
    final channel = _channel;
    if (!_isMock &&
        channel is ServiceVpnChannel &&
        !channel.isServiceReachable &&
        Platform.isWindows) {
      return KillSwitchAvailability.serviceUnavailable;
    }
    return KillSwitchAvailability.unsupportedPlatform;
  }

  /// Уведомляет платформенный канал об уходе ОС в сон.
  Future<void> notifySystemSuspend() =>
      _channel?.onSystemSuspend() ?? Future<void>.value();

  /// Уведомляет платформенный канал о выходе ОС из сна.
  Future<void> notifySystemResume() =>
      _channel?.onSystemResume() ?? Future<void>.value();

  /// Выполняет TCP-зонд в обход активного TUN через платформенный канал.
  Future<bool?> probeTcpBypass({
    required String host,
    required int port,
    int timeoutMs = 2000,
  }) =>
      _channel?.probeTcpBypass(host: host, port: port, timeoutMs: timeoutMs) ??
      Future<bool?>.value(null);

  /// Проверяет наличие системного Captive Portal через платформенный канал.
  Future<bool> isUnderlyingCaptivePortal() =>
      _channel?.isUnderlyingCaptivePortal() ?? Future<bool>.value(false);

  /// Возвращает последние обезличенные события нативного ядра `sing-box`.
  Future<List<String>> getCoreLogs() => (_isMock || _channel == null)
      ? Future<List<String>>.value(const <String>[])
      : _channel.getCoreLogs();

  /// Подключает поток событий нативного канала и запускает первичную сверку.
  ConnectionNativeEvents? attachNativeEvents({
    required Future<void> Function(Future<void> Function()) onInitialSync,
  }) {
    final channel = _channel;
    if (channel == null) return null;
    final events = ConnectionNativeEvents(
      channel: channel,
      connectionDuration: () => _status.connectionDurationSeconds,
      measuredLatency: () => _status.measuredLatency,
      onNativeDuration: _status.syncNativeDuration,
      onState: (next) {
        _status.handleNativeState(next);
        if (next == ConnectionState.disconnected &&
            _status.current == ConnectionState.disconnected) {
          _resetTunnelState();
        }
      },
      onMetrics: _status.setMetrics,
      onError: _status.handleNativeError,
    );
    onInitialSync(() => _status.syncInitialState(channel));
    return events;
  }

  /// Устанавливает блокировку и сохраняет действующий маршрут при отказе ОС.
  Future<void> engageKillSwitch({String? failureReason}) async {
    final channel = _channel;
    final canHold = (channel?.supportsPostCrashKillSwitch ?? false) ||
        _status.isKillSwitchHold;
    final held = _isMock ||
        (channel != null && canHold && await channel.enterKillSwitchHold());
    _resetAppliedConfig();
    _clearMetricsAndRelays();
    if (held) {
      _status.engageKillSwitch();
    } else if (canHold) {
      _status
          .handleNativeError(DiagnosticsConstants.killSwitchUnavailableError);
      return;
    } else if (channel != null) {
      await _status.disconnectPreservingError(channel.disconnect);
    } else {
      _status.set(ConnectionState.error);
    }
    if (failureReason != null) _status.handleNativeError(failureReason);
  }

  bool get _canArmKillSwitchNow =>
      _status.current != ConnectionState.disconnected &&
      (_status.current != ConnectionState.error || _status.isKillSwitchHold);

  /// Временно переключает нативный Kill Switch без перезаписи настройки.
  Future<void> suspendKillSwitch(bool enabled) async {
    final channel = _channel;
    if (_isMock || channel == null) return;
    if (enabled && !_canArmKillSwitchNow) return;
    await _applyKillSwitch(channel, enabled);
  }

  Future<bool> _applyKillSwitch(VpnMethodChannel channel, bool enabled) async {
    final needsConfirmation =
        channel.supportsPostCrashKillSwitch || _status.isKillSwitchHold;
    final applied = await channel.setKillSwitch(enabled);
    if (!applied && needsConfirmation) {
      throw const VpnChannelException(
        'VPN service did not apply the Kill Switch setting',
        code: 'KILL_SWITCH_CHANGE_FAILED',
      );
    }
    return applied;
  }

  /// Применяет переключение Kill Switch из настроек (при снятии очищает error).
  ///
  /// Возвращает `true`, только если канал подтвердил смену (аудит A25): иначе
  /// при снятии блокировки вызывающий узнает, что удержание могло остаться.
  Future<bool> setKillSwitchEnabled(bool enabled) async {
    final channel = _channel;
    if (_isMock || channel == null) return true;
    // Не блокируем весь интернет в отключённом состоянии и при обычной ошибке
    // подключения (без активного hold); connect() сам передаст актуальный флаг.
    if (enabled && !_canArmKillSwitchNow) {
      return true;
    }
    final wasHolding = _status.isKillSwitchHold;
    final applied = await _applyKillSwitch(channel, enabled);
    if (!enabled && wasHolding && _status.current == ConnectionState.error) {
      try {
        await channel.disconnect();
      } on VpnChannelException catch (e) {
        if (e.code != 'NOT_CONNECTED') rethrow;
      }
      _resetTunnelState();
      _status.set(ConnectionState.disconnected);
    }
    if (applied) return true;
    // Канал не подтвердил смену. На платформе без нативного Kill Switch
    // снимать нечего — это не ошибка. Если удержание ещё числится, снятие
    // не подтверждено.
    return !enabled && !isKillSwitchSupported && !_status.isKillSwitchHold;
  }

  /// Останавливает мёртвый нативный TUN, сохраняя статус `error` в UI.
  Future<void> abortDeadTunnel() async {
    if (_status.current != ConnectionState.error) return;
    _resetAppliedConfig();
    _clearMetricsAndRelays();
    final channel = _channel;
    if (!_isMock && channel != null) {
      await _status.disconnectPreservingError(channel.disconnect);
    }
  }

  /// Все каналы узла отказали посреди сессии (failover исчерпан).
  ///
  /// Честная ошибка вместо молчаливого «зелёного» туннеля: при включённом
  /// Kill Switch удерживаем блокировку (инвариант #4), иначе закрываем
  /// мёртвый TUN, чтобы трафик не висел в чёрной дыре без ведома пользователя.
  /// Код причины ставится ПОСЛЕДНИМ: иначе `kill_switch_active` из
  /// [engageKillSwitch] затрёт его, и пользователь не узнает причину.
  Future<void> handleChannelsExhausted(bool killSwitchEnabled) async {
    if (_status.current == ConnectionState.disconnected) return;
    if (killSwitchEnabled) {
      await engageKillSwitch(
        failureReason: DiagnosticsConstants.channelsExhaustedError,
      );
      return;
    }
    // Сначала переводим в error с кодом причины (иначе abortDeadTunnel()
    // выйдет на статусе `connected` и оставит мёртвый TUN открытым).
    _status.handleNativeError(DiagnosticsConstants.channelsExhaustedError);
    await abortDeadTunnel();
  }

  /// Является ли ошибка до-туннельной (нет прав/ядра/невалидный конфиг),
  /// при которой Kill Switch активировать не нужно.
  static bool isPreTunnelError(Object error) =>
      error is ConfigGenerationException ||
      (error is VpnChannelException &&
          const {
            'VPN_CORE_UNAVAILABLE',
            DiagnosticsConstants.windowsCoreIntegrityError,
            'VPN_ELEVATION_REQUIRED',
            'PERMISSION_DENIED',
            'VPN_PERMISSION_DENIED',
            'PERMISSION_ERROR',
            'PERMISSION_IN_PROGRESS',
            'PERMISSION_TIMEOUT',
            'ACTIVITY_DESTROYED',
            'CONNECT_TIMEOUT',
            'INVALID_CONFIG',
          }.contains(error.code));

  /// Корректно останавливает standalone-процесс ядра или mock-сессию перед выходом.
  ///
  /// Системная служба (`ServiceVpnChannel`) продолжает работу при выходе из трея.
  Future<void> shutdownForQuit({
    required bool isBusy,
    required Future<void> Function() disconnect,
    required Duration timeout,
  }) async {
    if (_isMock) {
      if (_status.current != ConnectionState.disconnected || isBusy) {
        try {
          await disconnect().timeout(timeout, onTimeout: () {});
        } catch (_) {}
      }
      return;
    }
    final channel = _channel;
    if (channel is! WindowsVpnChannel) return;
    if (_status.current == ConnectionState.disconnected &&
        !isBusy &&
        !channel.hasLiveProcess) {
      return;
    }
    try {
      await disconnect().timeout(timeout, onTimeout: () {});
    } catch (_) {
    } finally {
      if (channel.hasLiveProcess) {
        channel.forceKillProcess();
      }
      _status.set(ConnectionState.disconnected);
      _resetTunnelState();
    }
  }
}
