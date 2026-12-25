import 'package:meta/meta.dart';

import '../../failover/models/connection_fix_result.dart';
import '../models/connection_error.dart';

/// Главное действие в карточке ошибки на главном экране.
enum ConnectionErrorPrimaryAction {
  /// В карточке нет кнопок.
  none,

  /// Пошаговая починка подключения.
  fix,

  /// Повтор последней попытки подключения.
  retry,

  /// Снятие удержания Kill Switch и отключение.
  unlockKillSwitch,

  /// Закрытие ошибки-подсказки.
  dismiss,
}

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

/// Какие действия предложить в карточке ошибки и в меню «Ещё».
///
/// На самой карточке показывается не больше двух капсул: главное действие
/// по ситуации ([primaryAction]) и тихая кнопка «Ещё» ([showsMore]), которая
/// открывает мини-окно со всеми вариантами и коротким пояснением к каждому.
/// Один расчёт используется и карточкой, и высотой сворачиваемой шапки.
@immutable
class ConnectionErrorOffer {
  /// Создаёт набор доступных действий.
  const ConnectionErrorOffer({
    required this.retry,
    required this.dismiss,
    required this.fix,
    required this.checkServers,
    this.unlockKillSwitch = false,
  });

  /// Вычисляет действия по коду ошибки и возможностям контроллеров.
  factory ConnectionErrorOffer.of({
    required ConnectionError? error,
    required bool canRetry,
    required bool canDismiss,
    required bool canFix,
    required bool canCheckServers,
    bool canUnlockKillSwitch = false,
  }) {
    if (error == ConnectionError.killSwitchActive) {
      return ConnectionErrorOffer(
        retry: false,
        dismiss: false,
        fix: false,
        checkServers: false,
        unlockKillSwitch: canUnlockKillSwitch,
      );
    }
    final retryable = error == ConnectionError.connectFailed ||
        error == ConnectionError.operatorRestricted ||
        error == ConnectionError.channelsExhausted ||
        error == ConnectionError.killSwitchUnavailable;
    final retry = error != null && retryable && canRetry;
    final dismiss = error != null && !retry && canDismiss;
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

  /// Доступно «Повторить попытку» (в карточке или в шторке «Ещё»).
  final bool retry;

  /// Доступно «Понятно» (когда повтора нет).
  final bool dismiss;

  /// Доступно «Починить автоматически».
  final bool fix;

  /// Доступно «Проверить все серверы» (в шторке «Ещё»).
  final bool checkServers;

  /// Доступно «Открыть сеть» при активной блокировке Kill Switch.
  final bool unlockKillSwitch;

  /// Главное действие, которое показывается прямо в карточке ошибки.
  ConnectionErrorPrimaryAction get primaryAction {
    if (unlockKillSwitch) return ConnectionErrorPrimaryAction.unlockKillSwitch;
    if (fix) return ConnectionErrorPrimaryAction.fix;
    if (retry) return ConnectionErrorPrimaryAction.retry;
    if (dismiss) return ConnectionErrorPrimaryAction.dismiss;
    return ConnectionErrorPrimaryAction.none;
  }

  /// Сколько всего действий доступно (включая пункты в шторке «Ещё»).
  int get actionCount =>
      (retry ? 1 : 0) +
      (dismiss ? 1 : 0) +
      (fix ? 1 : 0) +
      (checkServers ? 1 : 0) +
      (unlockKillSwitch ? 1 : 0);

  /// Показывать ли тихую кнопку «Ещё» рядом с главным действием.
  bool get showsMore =>
      primaryAction != ConnectionErrorPrimaryAction.none && actionCount > 1;

  /// Есть ли хоть одно действие.
  bool get hasActions => primaryAction != ConnectionErrorPrimaryAction.none;
}
