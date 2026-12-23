import 'package:meta/meta.dart';

import '../../failover/models/connection_fix_result.dart';
import '../models/connection_error.dart';

/// Подходит ли ошибка для предложения проверить доступность серверов.
///
/// Проверка TCP-портов полезна, когда не удалось подключиться/переключиться
/// или все каналы сервера замолчали. При активном Kill Switch, ошибках ядра
/// и прав проверять серверы бессмысленно или вредно.
bool isServerHealthRelevantError(ConnectionError? error) => switch (error) {
      ConnectionError.connectFailed ||
      ConnectionError.operatorRestricted ||
      ConnectionError.channelsExhausted ||
      ConnectionError.switchFailed =>
        true,
      _ => false,
    };

/// Какие действия предложить в карточке ошибки.
///
/// Один расчёт для карточки и для высоты сворачиваемой шапки, чтобы кнопки
/// не «пропадали» из-за расхождения условий.
@immutable
class ConnectionErrorOffer {
  /// Создаёт набор доступных действий.
  const ConnectionErrorOffer({
    required this.retry,
    required this.dismiss,
    required this.fix,
    required this.checkServers,
  });

  /// Вычисляет действия по коду ошибки и возможностям контроллеров.
  factory ConnectionErrorOffer.of({
    required ConnectionError? error,
    required bool canRetry,
    required bool canDismiss,
    required bool canFix,
    required bool canCheckServers,
  }) {
    final retryable = error == ConnectionError.connectFailed ||
        error == ConnectionError.operatorRestricted ||
        error == ConnectionError.channelsExhausted ||
        error == ConnectionError.killSwitchUnavailable;
    final retry = error != null && retryable && canRetry;
    final dismiss = error != null &&
        error != ConnectionError.killSwitchActive &&
        !retry &&
        canDismiss;
    final fix = error != null && isFixableConnectionError(error) && canFix;
    final check =
        error != null && isServerHealthRelevantError(error) && canCheckServers;
    return ConnectionErrorOffer(
      retry: retry,
      dismiss: dismiss,
      fix: fix,
      checkServers: check,
    );
  }

  /// Показать «Повторить».
  final bool retry;

  /// Показать «Понятно» (только если повтора нет).
  final bool dismiss;

  /// Показать «Починить».
  final bool fix;

  /// Показать «Проверить серверы».
  final bool checkServers;

  /// Сколько кнопок будет в карточке.
  int get actionCount =>
      (retry ? 1 : 0) +
      (dismiss ? 1 : 0) +
      (fix ? 1 : 0) +
      (checkServers ? 1 : 0);

  /// Есть ли хоть одно действие.
  bool get hasActions => actionCount > 0;
}
