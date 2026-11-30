/// Поиск и чтение файла подключения к системной службе Fetu.
library;

import 'dart:convert';
import 'dart:io';

import '../../constants/service_constants.dart';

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
      return ServiceEndpoint(
        port: port,
        token: token,
        version: version is String ? version : '',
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
        '${Platform.pathSeparator}${ServiceConstants.windowsDirName}',
    'macos' => ServiceConstants.macosDir,
    _ => ServiceConstants.linuxDir,
  };
}

/// Читает `service.json`; `null`, если службы нет или файл недоступен.
ServiceEndpoint? readServiceEndpoint({String? directory}) {
  final dir = directory ?? serviceDataDirectory();
  try {
    final file = File('$dir${Platform.pathSeparator}'
        '${ServiceConstants.connectionFileName}');
    if (!file.existsSync()) return null;
    return ServiceEndpoint.tryParse(file.readAsStringSync());
  } on FileSystemException {
    return null;
  }
}
