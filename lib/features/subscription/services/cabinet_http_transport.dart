import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/network/bounded_body_reader.dart';
import '../../../core/network/http_connection_pool.dart';

/// Запрос к API кабинета с Bearer и ограничением на поток ответа.
Future<Response<String>> requestCabinetApi(
  String method,
  Uri url,
  Map<String, String> headers,
  Object? body,
) async {
  final cancel = CancelToken();
  final response =
      await HttpConnectionPool.instance.client.requestUri<ResponseBody>(
    url,
    data: body == null ? null : jsonEncode(body),
    cancelToken: cancel,
    options: Options(
      method: method,
      headers: {
        ...headers,
        if (body != null) 'Content-Type': 'application/json',
      },
      responseType: ResponseType.stream,
      followRedirects: false,
      maxRedirects: 0,
      connectTimeout: CabinetConstants.apiTimeout,
      receiveTimeout: CabinetConstants.apiTimeout,
      sendTimeout: CabinetConstants.apiTimeout,
      validateStatus: (_) => true,
    ),
  );
  final status = response.statusCode ?? 0;
  final stream = response.data;
  String? data;
  if (stream != null) {
    if ((status >= 300 && status < 400) || status >= 500) {
      cancel.cancel();
    } else {
      try {
        data = utf8.decode(
          await readBoundedBody(stream, CabinetConstants.maxApiResponseBytes),
        );
      } on ResponseTooLargeException {
        cancel.cancel();
        rethrow;
      }
    }
  }
  return Response<String>(
    requestOptions: response.requestOptions,
    statusCode: status,
    data: data,
  );
}
