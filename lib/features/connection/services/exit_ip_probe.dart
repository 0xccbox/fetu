/// Определяет фактический внешний IP и страну выхода строго через туннель.
///
/// Использует общий [HttpConnectionPool] (AGENTS.md, правило 3) с отключённым
/// keep-alive, чтобы не переиспользовать старые сокеты до смены маршрута.
/// Сырые IP-адреса не записываются в логи (правило 16).
library;

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

import '../../../core/constants/strict_isolation_constants.dart';
import '../../../core/network/http_connection_pool.dart';
import '../models/exit_network_identity.dart';

/// Инъектируемая реализация запроса trace-ответа (для модульных тестов).
typedef ExitTraceFetcher = Future<String?> Function(Uri url, Duration timeout);

/// Сервис проверки внешнего адреса и кода страны через активный туннель.
class ExitIpProbe {
  /// Создаёт зонд выходного IP.
  ExitIpProbe({
    @visibleForTesting ExitTraceFetcher? traceFetcher,
    List<Uri>? urls,
  })  : _traceFetcher = traceFetcher ?? _fetchViaPool,
        _urls = urls ??
            [
              for (final raw in StrictIsolationConstants.exitTraceUrls)
                Uri.parse(raw),
            ];

  final ExitTraceFetcher _traceFetcher;
  final List<Uri> _urls;

  /// Запрашивает внешний IP и страну; возвращает `null`, если сеть недоступна.
  Future<ExitNetworkIdentity?> probe({Duration? timeout}) async {
    final effectiveTimeout =
        timeout ?? StrictIsolationConstants.exitProbeTimeout;
    for (final url in _urls) {
      final raw = await _traceFetcher(url, effectiveTimeout);
      final parsed = parseTraceResponse(raw);
      if (parsed != null) return parsed;
    }
    return null;
  }

  /// Разбирает ответ Cloudflare `/cdn-cgi/trace` в [ExitNetworkIdentity].
  @visibleForTesting
  static ExitNetworkIdentity? parseTraceResponse(String? body) {
    if (body == null || body.trim().isEmpty) return null;
    String? ip;
    String? loc;
    for (final line in body.split('\n')) {
      final idx = line.indexOf('=');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).trim();
      final value = line.substring(idx + 1).trim();
      if (key == 'ip' && value.isNotEmpty) {
        ip = value;
      } else if (key == 'loc' && value.isNotEmpty) {
        loc = value.toUpperCase();
      }
    }
    if (ip == null || loc == null || !_isValidCountryCode(loc)) {
      return null;
    }
    if (!_looksLikeIp(ip)) return null;
    return ExitNetworkIdentity(
      ip: ip,
      countryCode: loc,
      checkedAt: DateTime.now(),
    );
  }

  static bool _isValidCountryCode(String code) =>
      code.length == 2 &&
      code != 'XX' &&
      code != 'T1' &&
      RegExp(r'^[A-Z]{2}$').hasMatch(code);

  static bool _looksLikeIp(String value) =>
      InternetAddress.tryParse(value) != null;

  static Future<String?> _fetchViaPool(Uri url, Duration timeout) async {
    try {
      final response = await HttpConnectionPool.instance.client.getUri<String>(
        url,
        options: Options(
          responseType: ResponseType.plain,
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
          persistentConnection: false,
          headers: const {'Connection': 'close'},
          validateStatus: (status) => status == 200,
        ),
      );
      return response.data;
    } on DioException {
      return null;
    }
  }
}
