/// Сетевые зонды доступности по умолчанию для [ProtocolHealthMonitor].
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/core/network/probe_race.dart';
import 'package:fetu/features/connection/models/server_node.dart';

/// Стандартные HTTP- и TCP-зонды для проверки канала и canary.
abstract final class ProtocolHealthProbes {
  const ProtocolHealthProbes._();

  /// Проверяет сквозную доступность по гонке независимых URL.
  ///
  /// Первый успешный ответ побеждает, остальные запросы отменяются, а ещё не
  /// запущенные — не стартуют: монитор здоровья (раз в 5 с) не копит лишние
  /// TLS-соединения в фоне.
  static Future<bool> multiUrl(List<Uri> urls) async {
    if (urls.isEmpty) return false;
    if (urls.length == 1) return singleUrl(urls.first);
    final result = await raceProbes<bool>(
      candidates: urls.length,
      stagger: probeRaceStagger,
      launch: (index, attempt) => _singleUrlCancellable(urls[index], attempt),
      isSuccess: (value) => value == true,
    );
    return result ?? false;
  }

  /// Одиночный HTTP 200/204 зонд без keep-alive, чтобы не цепляться за мёртвый сокет.
  static Future<bool> singleUrl(Uri url) =>
      _singleUrlCancellable(url, ProbeAttempt());

  /// Отменяемый HTTP-зонд: [attempt] обрывает запрос, когда гонка уже выиграна.
  static Future<bool> _singleUrlCancellable(
    Uri url,
    ProbeAttempt attempt,
  ) async {
    final cancel = CancelToken();
    attempt.onCancel(cancel.cancel);
    if (attempt.isCancelled) return false;
    try {
      final response = await HttpConnectionPool.instance.client.getUri<void>(
        url,
        cancelToken: cancel,
        options: Options(
          connectTimeout: DiagnosticsConstants.realDelayTimeout,
          receiveTimeout: DiagnosticsConstants.realDelayTimeout,
          sendTimeout: DiagnosticsConstants.realDelayTimeout,
          persistentConnection: false,
          headers: const {'Connection': 'close'},
          validateStatus: (status) => status == 204 || status == 200,
        ),
      );
      return response.statusCode == 204 || response.statusCode == 200;
    } on DioException {
      return false;
    }
  }

  /// Canary TCP-зонд до заданного узла и порта.
  static Future<bool> canaryTcp(ServerNode node, int port) async {
    if (node.address.isEmpty || port <= 0) return false;
    Socket? socket;
    try {
      socket = await Socket.connect(
        node.address,
        port,
        timeout: FailoverConstants.bypassProbeTimeout,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }
}
