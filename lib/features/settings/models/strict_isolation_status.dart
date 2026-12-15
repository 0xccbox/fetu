/// Простой статус режима «Строгая изоляция» для человека без технических знаний.
library;

import '../../connection/models/exit_network_identity.dart';

/// Итоговое состояние защиты — одна строка вместо россыпи технических проверок.
enum StrictIsolationStatusKind {
  /// Режим выключен.
  off,

  /// Режим включён, но VPN ещё не подключён.
  waiting,

  /// Идёт проверка выходного адреса.
  checking,

  /// Всё в порядке: выход проверен, замечаний нет.
  ok,

  /// Защита работает, но окружение заметно (время, язык, дата-центр).
  warning,

  /// Не удалось определить выходной адрес.
  unverified,

  /// Выходной адрес неожиданно сменился, трафик удерживается.
  mismatch,
}

/// Причина мягкого предупреждения в статусе [StrictIsolationStatusKind.warning].
enum StrictIsolationWarning {
  /// Часовой пояс или язык устройства не совпадают со страной VPN.
  device,

  /// IP принадлежит дата-центру.
  datacenter,
}

/// Снимок статуса, из которого виджет строит одну понятную карточку.
class StrictIsolationStatus {
  /// Создаёт статус [kind] с необязательными [warning] и [exit].
  const StrictIsolationStatus({required this.kind, this.warning, this.exit});

  /// Выводит статус из состояния режима, туннеля и результатов проверок.
  ///
  /// При [includeEnvironmentWarnings] == `false` (простой режим) технические
  /// заметки о часовом поясе, языке и дата-центре не переводят статус в жёлтый,
  /// чтобы не пугать обычного пользователя.
  factory StrictIsolationStatus.resolve({
    required bool enabled,
    required bool isTunnelConnected,
    required bool isChecking,
    required bool hasMismatch,
    required EnvironmentReadiness? readiness,
    bool includeEnvironmentWarnings = true,
  }) {
    if (!enabled) {
      return const StrictIsolationStatus(kind: StrictIsolationStatusKind.off);
    }
    if (hasMismatch) {
      return const StrictIsolationStatus(
        kind: StrictIsolationStatusKind.mismatch,
      );
    }
    if (isChecking) {
      return const StrictIsolationStatus(
        kind: StrictIsolationStatusKind.checking,
      );
    }
    if (!isTunnelConnected) {
      return const StrictIsolationStatus(
        kind: StrictIsolationStatusKind.waiting,
      );
    }
    final exit = readiness?.exitIdentity;
    if (exit == null) {
      return const StrictIsolationStatus(
        kind: StrictIsolationStatusKind.unverified,
      );
    }
    if (includeEnvironmentWarnings &&
        (readiness!.timezoneMatches == false ||
            readiness.languageMatches == false)) {
      return StrictIsolationStatus(
        kind: StrictIsolationStatusKind.warning,
        warning: StrictIsolationWarning.device,
        exit: exit,
      );
    }
    if (includeEnvironmentWarnings &&
        readiness!.nodeIpKind == NodeIpKind.datacenter) {
      return StrictIsolationStatus(
        kind: StrictIsolationStatusKind.warning,
        warning: StrictIsolationWarning.datacenter,
        exit: exit,
      );
    }
    return StrictIsolationStatus(
      kind: StrictIsolationStatusKind.ok,
      exit: exit,
    );
  }

  /// Вид статуса.
  final StrictIsolationStatusKind kind;

  /// Причина предупреждения (только для [StrictIsolationStatusKind.warning]).
  final StrictIsolationWarning? warning;

  /// Проверенный выходной адрес, если известен.
  final ExitNetworkIdentity? exit;

  /// Можно ли запустить проверку нажатием на карточку.
  bool get canVerify =>
      kind == StrictIsolationStatusKind.ok ||
      kind == StrictIsolationStatusKind.warning ||
      kind == StrictIsolationStatusKind.unverified;

  /// Короткая подпись выхода: `DE · 185.252.•.73`.
  String? get exitLabel =>
      exit == null ? null : '${exit!.countryCode} · ${exit!.maskedIp}';
}
