import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/l10n/app_localizations.dart';

/// Человекочитаемые подписи для обезличенных записей журнала.
///
/// В отчёт и буфер обмена по-прежнему уходят машинные строки
/// (`CoreLogEntry.format()`), а в интерфейсе показываются понятные фразы.
abstract final class CoreLogLabels {
  /// Название уровня важности.
  static String level(AppLocalizations l10n, CoreLogLevel level) =>
      switch (level) {
        CoreLogLevel.info => l10n.diagnosticsLevelInfo,
        CoreLogLevel.warn => l10n.diagnosticsLevelWarn,
        CoreLogLevel.error => l10n.diagnosticsLevelError,
        CoreLogLevel.fatal => l10n.diagnosticsLevelFatal,
      };

  /// Название источника события; неизвестный источник остаётся как есть.
  static String source(AppLocalizations l10n, String source) =>
      switch (source) {
        'startup' => l10n.diagnosticsSourceStartup,
        'core' => l10n.diagnosticsSourceCore,
        'tunnel' => l10n.diagnosticsSourceTunnel,
        'failover' => l10n.diagnosticsSourceFailover,
        'flutter' => l10n.diagnosticsSourceFlutter,
        'platform' => l10n.diagnosticsSourcePlatform,
        'zone' => l10n.diagnosticsSourceZone,
        'strict_isolation' => l10n.diagnosticsSourceStrictIsolation,
        'auto_connect' => l10n.diagnosticsSourceAutoConnect,
        _ => source,
      };

  /// Понятное описание события; неизвестный код остаётся как есть.
  static String message(AppLocalizations l10n, String message) =>
      switch (message) {
        'init_failed' => l10n.diagnosticsEventInitFailed,
        'bootstrap_failed' => l10n.diagnosticsEventBootstrapFailed,
        'tunnel_connected' => l10n.diagnosticsEventTunnelConnected,
        'tunnel_disconnected' => l10n.diagnosticsEventTunnelDisconnected,
        'tunnel_error' => l10n.diagnosticsEventTunnelError,
        'tunnel_event' => l10n.diagnosticsEventTunnel,
        'channels_exhausted' => l10n.diagnosticsEventChannelsExhausted,
        'channel_switched' => l10n.diagnosticsEventChannelSwitched,
        'exit_pinned' => l10n.diagnosticsEventExitPinned,
        'exit_confirmed' => l10n.diagnosticsEventExitConfirmed,
        'exit_changed' => l10n.diagnosticsEventExitChanged,
        'auto_connect_started' => l10n.diagnosticsEventAutoConnectStarted,
        'auto_connect_skipped' => l10n.diagnosticsEventAutoConnectSkipped,
        'core_event' => l10n.diagnosticsEventCoreEvent,
        'core_warning' => l10n.diagnosticsEventCoreWarning,
        'core_error' => l10n.diagnosticsEventCoreError,
        'core_fatal' => l10n.diagnosticsEventCoreFatal,
        'framework_error' => l10n.diagnosticsEventFrameworkError,
        'platform_error' => l10n.diagnosticsEventPlatformError,
        'unhandled_error' => l10n.diagnosticsEventUnhandledError,
        _ => message,
      };

  /// Локальное время записи в формате ЧЧ:ММ:СС.
  static String clock(DateTime timestamp) {
    final local = timestamp.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
}
