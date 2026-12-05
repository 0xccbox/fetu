/// Верификация реального прохождения трафика через туннель.
///
/// Нативный слой сообщает «connected» сразу после поднятия TUN, но это не
/// значит, что канал до интернета жив. Зонд (HTTP 204 через общий пул,
/// AGENTS.md правило 3) закрывает дыру «Защищено, а интернета нет».
library;

import 'dart:async';

import '../../../core/constants/diagnostics_constants.dart';

/// Один зонд: true — трафик проходит, false — нет.
typedef TunnelConnectivityProbe = Future<bool> Function(Duration timeout);

/// Проверяет, что через туннель реально ходит трафик.
///
/// Пробует несколько раз с паузой: канал может подниматься не мгновенно.
class TunnelConnectivityVerifier {
  /// Создаёт верификатор.
  ///
  /// [probe] — транспорт зонда (в тестах подменяется).
  TunnelConnectivityVerifier({
    required TunnelConnectivityProbe probe,
    Duration timeout = DiagnosticsConstants.connectivityVerificationTimeout,
    int attempts = DiagnosticsConstants.connectivityVerificationAttempts,
    Duration retryDelay =
        DiagnosticsConstants.connectivityVerificationRetryDelay,
  })  : _probe = probe,
        _timeout = timeout,
        _attempts = attempts,
        _retryDelay = retryDelay;

  final TunnelConnectivityProbe _probe;
  final Duration _timeout;
  final int _attempts;
  final Duration _retryDelay;

  /// Выполняет серию попыток.
  ///
  /// Returns: true, если хотя бы один зонд прошёл успешно.
  Future<bool> verify() async {
    for (var attempt = 0; attempt < _attempts; attempt++) {
      if (attempt > 0) await Future<void>.delayed(_retryDelay);
      try {
        if (await _probe(_timeout)) return true;
      } catch (_) {
        // Зонд упал — считаем попытку неуспешной и продолжаем.
      }
    }
    return false;
  }
}
