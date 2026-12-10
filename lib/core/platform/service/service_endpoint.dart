/// Поиск и чтение файла подключения к системной службе Fetu.
library;

import 'dart:convert';
import 'dart:io';

import '../../constants/service_constants.dart';
import 'windows_service_identity.dart';

/// Порт и токен локальной службы.
class ServiceEndpoint {
  /// Порт loopback.
  final int port;

  /// Токен авторизации (Bearer).
  final String token;

  /// Версия протокола службы.
  final String version;

  const ServiceEndpoint({
    required this.port,
    required this.token,
    required this.version,
  });

  /// Разбирает содержимое `service.json`; `null`, если формат неверен.
  static ServiceEndpoint? tryParse(String raw) {
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) return null;
      final port = data['port'];
      final token = data['token'];
      final version = data['version'];
      if (port is! int || port <= 0 || port > 65535) return null;
      if (token is! String || token.isEmpty) return null;
      if (version != ServiceConstants.protocolVersion) return null;
      return ServiceEndpoint(
        port: port,
        token: token,
        version: ServiceConstants.protocolVersion,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Каталог данных службы для текущей ОС.
String serviceDataDirectory({
  Map<String, String>? environment,
  String? operatingSystem,
}) {
  final env = environment ?? Platform.environment;
  final override = env[ServiceConstants.dirOverrideEnv];
  if (override != null && override.isNotEmpty) return override;
  return switch (operatingSystem ?? Platform.operatingSystem) {
    'windows' => '${env['ProgramData'] ?? r'C:\ProgramData'}'
        '\\${ServiceConstants.windowsDirName}',
    'macos' => ServiceConstants.macosDir,
    _ => ServiceConstants.linuxDir,
  };
}

/// Читает `service.json`; `null`, если службы нет или файл недоступен.
ServiceEndpoint? readServiceEndpoint({String? directory}) {
  const maxEndpointBytes = 4096;
  try {
    final String dir;
    if (Platform.isWindows && directory == null) {
      final base = windowsProgramDataDirectory();
      if (base == null) return null;
      dir = '$base\\${ServiceConstants.windowsDirName}';
    } else {
      dir = directory ?? serviceDataDirectory();
    }
    final path = '$dir${Platform.pathSeparator}'
        '${ServiceConstants.connectionFileName}';
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.file) {
      return null;
    }
    final file = File(path).openSync();
    final List<int> bytes;
    try {
      bytes = file.readSync(maxEndpointBytes + 1);
    } finally {
      file.closeSync();
    }
    if (bytes.length > maxEndpointBytes) return null;
    final endpoint = ServiceEndpoint.tryParse(utf8.decode(bytes));
    if (endpoint != null &&
        Platform.isWindows &&
        !isWindowsFetuServicePort(endpoint.port)) {
      return null;
    }
    return endpoint;
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
}
