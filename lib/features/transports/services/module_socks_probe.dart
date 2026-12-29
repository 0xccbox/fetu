/// Выделение loopback-порта и проверка SOCKS5-готовности модуля.
library;

import 'dart:io';

import '../../../core/transports/transport_module_runtime.dart';

/// Выделяет свободный loopback-порт.
typedef ModulePortAllocator = Future<int> Function();

/// Проверяет готовность локального SOCKS5.
typedef ModuleSocksProbe = Future<void> Function(
  TransportModuleEndpoint endpoint,
  Duration timeout,
);

/// Выделяет эфемерный порт на `127.0.0.1`.
Future<int> allocateLoopbackPort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

/// Проверяет SOCKS5 handshake без аутентификации на loopback-эндпоинте.
Future<void> probeSocks5(
  TransportModuleEndpoint endpoint,
  Duration timeout,
) async {
  final socket = await Socket.connect(
    endpoint.host,
    endpoint.port,
    timeout: timeout,
  );
  try {
    socket.add(const [0x05, 0x01, 0x00]);
    await socket.flush();
    final response = await socket.first.timeout(timeout);
    if (response.length < 2 || response[0] != 0x05 || response[1] != 0x00) {
      throw TransportModuleException(
        TransportModuleErrorCode.probeFailed,
        'SOCKS5 handshake rejected on $endpoint',
      );
    }
  } finally {
    socket.destroy();
  }
}
