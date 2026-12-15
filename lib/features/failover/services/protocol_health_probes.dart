/// Сетевые зонды доступности по умолчанию для [ProtocolHealthMonitor].
library;

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/network/http_connection_pool.dart';
import 'package:fetu/features/connection/models/server_node.dart';

/// Стандартные HTTP- и TCP-зонды для проверки канала и canary.
abstract final class ProtocolHealthProbes {
  const ProtocolHealthProbes._();

  /// Проверяет сквозную доступность по гонке независимых URL.
  static Future<bool> multiUrl(List<Uri> urls) {
    if (urls.isEmpty) return Future<bool>.value(false);
    final completer = Completer<bool>();
    var remaining = urls.length;
    for (final url in urls) {
      unawaited(
        singleUrl(url)
            .then((ok) {
              if (ok && !completer.isCompleted) completer.complete(true);
            })
            .catchError((Object _) {})
            .whenComplete(() {
              remaining--;
              if (remaining == 0 && !completer.isCompleted) {
                completer.complete(false);
              }
            }),
      );
    }
    return completer.future;
  }

  /// Одиночный HTTP 200/204 зонд без keep-alive, чтобы не цепляться за мёртвый сокет.
  static Future<bool> singleUrl(Uri url) async {
    try {
      final response = await HttpConnectionPool.instance.client.getUri<void>(
        url,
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
