/// Потоковое чтение HTTP-ответа с жёстким лимитом размера.
///
/// Защита от OOM/ANR: тело не буферизуется целиком, а обрывается, как только
/// превышает [maxBytes]; `Content-Length` проверяется до чтения тела
/// (аудит безопасности 2026-12-07, H-2/H-6).
library;

import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Ответ сервера превысил допустимый размер.
class ResponseTooLargeException implements Exception {
  /// Создаёт исключение с лимитом [maxBytes].
  const ResponseTooLargeException(this.maxBytes);

  /// Превышенный лимит в байтах.
  final int maxBytes;

  @override
  String toString() => 'ResponseTooLargeException(max=$maxBytes)';
}

/// Читает тело [body] не более [maxBytes] байт.
///
/// Throws: [ResponseTooLargeException], если `Content-Length` или фактическое
/// число принятых байт больше лимита.
Future<Uint8List> readBoundedBody(ResponseBody body, int maxBytes) async {
  final declared = int.tryParse(
    body.headers[Headers.contentLengthHeader]?.firstOrNull ?? '',
  );
  if (declared != null && declared > maxBytes) {
    throw ResponseTooLargeException(maxBytes);
  }
  final builder = BytesBuilder(copy: false);
  await for (final chunk in body.stream) {
    builder.add(chunk);
    if (builder.length > maxBytes) {
      throw ResponseTooLargeException(maxBytes);
    }
  }
  return builder.takeBytes();
}
