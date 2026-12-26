import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/di/modules/network_restriction_coordinator.dart';
import '../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/connection_controller.dart';
import '../models/connection_error.dart';
import '../models/connection_metrics.dart';
import '../models/connection_state.dart' as vpn;

/// Смысловой тон статуса: определяет цвет индикатора и текста.
///
/// Одна суть — один цвет: «защищено» и «подключается» — бренд-акцент,
/// «выключено» — нейтральный slate, красный — только ошибка.
enum StatusTone {
  /// Туннель выключен.
  off,

  /// Идёт подключение, отключение или переключение сервера.
  progress,

  /// Туннель работает.
  on,

  /// Последняя операция завершилась ошибкой.
  error;

  /// Цвет тона в текущей теме.
  Color color(ThemeData theme) => switch (this) {
        StatusTone.on ||
        StatusTone.progress =>
          AppColors.brandFor(theme.brightness),
        StatusTone.error => theme.colorScheme.error,
        StatusTone.off => theme.colorScheme.onSurfaceVariant,
      };
}

/// Снимок состояния подключения для шапки главного экрана.
@immutable
class ConnectionStatusView {
  /// Создаёт снимок состояния.
  const ConnectionStatusView({
    required this.state,
    required this.error,
    required this.switching,
    this.preparing = false,
    this.ipMismatch = false,
    required this.duration,
    required this.download,
    required this.upload,
    this.totalTraffic = 0,
    required this.ping,
  });

  /// Читает снимок и подписывается только на изменения его полей.
  static ConnectionStatusView watch(BuildContext context) {
    // Вывод об ограничении оператора необязателен: без провайдера (тесты,
    // упрощённые деревья) просто нет подмены кода ошибки.
    final restricted = context.select(
      (NetworkRestrictionCoordinator? r) => r?.isWhitelist ?? false,
    );
    final hasMismatch = context.select(
      (StrictIsolationCoordinator? s) => s?.ipMismatch != null,
    );
    return context.select((ConnectionController c) {
      final metrics = c.metrics;
      final active = c.state.isActive;
      return ConnectionStatusView(
        state: c.state,
        error: withRestriction(c.errorCode, restricted),
        switching: c.switchingNodeId != null,
        preparing: c.isPreparing,
        ipMismatch: hasMismatch,
        duration: active ? metrics.connectionDuration : 0,
        download: active ? metrics.downloadSpeed : 0,
        upload: active ? metrics.uploadSpeed : 0,
        totalTraffic:
            active ? metrics.totalDownloaded + metrics.totalUploaded : 0,
        ping: active ? metrics.latency : null,
      );
    });
  }

  /// Подписывается только на код ошибки — без метрик скорости и таймера.
  ///
  /// Нужно шапке главного экрана: она выбирает высоту под карточку ошибки,
  /// но не должна перестраиваться каждую секунду на активном туннеле.
  static ConnectionError? watchEffectiveError(BuildContext context) {
    final restricted = context.select(
      (NetworkRestrictionCoordinator? r) => r?.isWhitelist ?? false,
    );
    final code = context.select(
      (ConnectionController c) =>
          c.errorCode ??
          (c.state == vpn.ConnectionState.error
              ? ConnectionError.connectFailed
              : null),
    );
    return withRestriction(code, restricted);
  }

  /// «Не удалось подключиться» при ограничении оператора — отдельное, понятное
  /// сообщение: причина не в Fetu, и человеку важно это знать.
  static ConnectionError? withRestriction(
    ConnectionError? code,
    bool restricted,
  ) =>
      restricted &&
              (code == ConnectionError.connectFailed ||
                  code == ConnectionError.channelsExhausted)
          ? ConnectionError.operatorRestricted
          : code;

  /// Состояние туннеля.
  final vpn.ConnectionState state;

  /// Код последней ошибки.
  final ConnectionError? error;

  /// Идёт live-переключение сервера.
  final bool switching;

  /// Идёт подбор маршрута/узла до запуска нативного туннеля.
  final bool preparing;

  /// Полная защита остановила интернет из-за смены выходного адреса.
  final bool ipMismatch;

  /// Длительность сессии, секунды.
  final int duration;

  /// Скорость загрузки, байт/с.
  final int download;

  /// Скорость отдачи, байт/с.
  final int upload;

  /// Суммарный трафик за сессию (отдача + загрузка), байты.
  final int totalTraffic;

  /// Задержка, мс.
  final int? ping;

  /// Ошибка с учётом состояния: в `error` без кода это «не удалось подключиться».
  ConnectionError? get effectiveError =>
      error ??
      (state == vpn.ConnectionState.error
          ? ConnectionError.connectFailed
          : null);

  /// Туннель работает (включая момент переключения сервера).
  bool get active => state.isActive;

  /// Туннель сейчас отключается.
  bool get disconnecting => state == vpn.ConnectionState.disconnecting;

  /// Можно ли отключить туннель прямо сейчас.
  bool get canDisconnect => state.isActive && !switching;

  /// Сработала защита (Kill Switch или смена адреса): интернет поставлен на
  /// паузу ради безопасности — это не поломка, а янтарный статус «На паузе».
  bool get isProtectionPause =>
      !active &&
      (ipMismatch || effectiveError == ConnectionError.killSwitchActive);

  /// Ограничение оператора и пауза защиты — не поломка Fetu: янтарный тон.
  bool get isWarning =>
      !active &&
      (effectiveError == ConnectionError.operatorRestricted ||
          isProtectionPause);

  /// Тон индикатора.
  StatusTone get tone {
    // На активном туннеле идёт live-переключение через reloadConfig:
    // защита ещё держится, но подпись уже не «Защищено», а «Переключаем».
    if (switching) return StatusTone.progress;
    if (state.isActive) return StatusTone.on;
    if (state.isTransitioning || preparing) {
      return StatusTone.progress;
    }
    if (ipMismatch) return StatusTone.error;
    if (state == vpn.ConnectionState.error) return StatusTone.error;
    return error != null ? StatusTone.error : StatusTone.off;
  }

  /// Крупная строка статуса: спокойные этапы подключения вместо рывка
  /// «Не защищено» → «Защищено».
  String title(AppLocalizations l10n) {
    if (state.isActive) {
      return switching ? l10n.homeStatusSwitching : l10n.homeStatusProtected;
    }
    if (switching) return l10n.homeStatusSwitching;
    if (preparing && !state.isTransitioning) {
      return l10n.connectionStagePreparing;
    }
    if (isProtectionPause) return l10n.statusPaused;
    if (isWarning) return l10n.statusRestricted;
    return switch (state) {
      vpn.ConnectionState.connecting => l10n.connectionStageSecuring,
      vpn.ConnectionState.disconnecting => l10n.statusDisconnecting,
      vpn.ConnectionState.connected => l10n.homeStatusProtected,
      vpn.ConnectionState.error => l10n.statusError,
      _ => error != null ? l10n.statusError : l10n.homeStatusOff,
    };
  }

  /// Пояснение: подсказка, ошибка или живая телеметрия; null — не нужно.
  String? subtitle(AppLocalizations l10n, {bool withSpeed = true}) {
    final err = effectiveError;
    if (!state.isTransitioning && !state.isActive && !preparing) {
      return err != null
          ? UxTerminologyTranslator.connectionErrorLabel(l10n, err)
          : l10n.homeStatusOffHint;
    }
    if (!state.isActive) return null;
    final parts = <String>[
      ConnectionMetrics.formatDuration(duration, alwaysShowHours: true),
      if (withSpeed) ...[
        '↓ ${ConnectionMetrics.formatSpeed(download)}',
        '↑ ${ConnectionMetrics.formatSpeed(upload)}',
      ],
      if (ping != null) l10n.telemetryLatencyValue(ping!),
    ];
    return parts.join('  ·  ');
  }

  @override
  bool operator ==(Object other) =>
      other is ConnectionStatusView &&
      other.state == state &&
      other.error == error &&
      other.switching == switching &&
      other.preparing == preparing &&
      other.ipMismatch == ipMismatch &&
      other.duration == duration &&
      other.download == download &&
      other.upload == upload &&
      other.totalTraffic == totalTraffic &&
      other.ping == ping;

  @override
  int get hashCode => Object.hash(
        state,
        error,
        switching,
        preparing,
        ipMismatch,
        duration,
        download,
        upload,
        totalTraffic,
        ping,
      );
}
