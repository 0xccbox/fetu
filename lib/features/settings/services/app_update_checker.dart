/// Проверка новых версий Fetu через официальный GitHub Releases API.
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/http_connection_pool.dart';
import '../../../core/utils/app_version.dart';

/// Текущий статус проверки обновлений приложения.
enum AppUpdateStatus {
  /// Проверка ещё не запускалась.
  idle,

  /// Выполняется запрос к серверу релизов.
  checking,

  /// Установлена актуальная версия.
  upToDate,

  /// Доступна более новая версия.
  available,

  /// Не удалось проверить обновления (ошибка сети или ответа).
  error,
}

/// Результат проверки новой версии приложения (immutable, AGENTS.md №10).
@immutable
class AppUpdateCheckResult {
  /// Создаёт результат проверки обновлений.
  const AppUpdateCheckResult({
    required this.status,
    this.latestVersion,
    this.releaseUrl,
    this.checkedAt,
  });

  /// Начальное состояние до запуска проверки.
  const AppUpdateCheckResult.idle()
      : status = AppUpdateStatus.idle,
        latestVersion = null,
        releaseUrl = null,
        checkedAt = null;

  /// Итоговый статус проверки.
  final AppUpdateStatus status;

  /// Версия последнего релиза (без ведущей `v`), если известна.
  final String? latestVersion;

  /// Безопасная HTTPS-ссылка на страницу загрузки релиза.
  final String? releaseUrl;

  /// Время завершения проверки.
  final DateTime? checkedAt;
}

/// Загружает метаданные последнего релиза и сравнивает с установленной версией.
class AppUpdateChecker {
  /// Создаёт чекер обновлений на общем HTTP-пуле (правило 3).
  AppUpdateChecker({
    Dio? client,
    String Function()? currentVersionProvider,
    @visibleForTesting Future<Object?> Function(String apiUrl)? fetchJson,
  })  : _client = client ?? HttpConnectionPool.instance.client,
        _currentVersionProvider =
            currentVersionProvider ?? (() => AppVersionResolver.version),
        _fetchJson = fetchJson;

  final Dio _client;
  final String Function() _currentVersionProvider;
  final Future<Object?> Function(String apiUrl)? _fetchJson;

  /// Запрашивает последний релиз с [apiUrl] и сравнивает с текущей версией.
  Future<AppUpdateCheckResult> checkLatest({
    String apiUrl = AppConstants.latestReleaseApiUrl,
  }) async {
    try {
      final Object? data;
      if (_fetchJson != null) {
        data = await _fetchJson(apiUrl);
      } else {
        final response = await _client.get<Object?>(
          apiUrl,
          options: Options(
            headers: const {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
            },
            sendTimeout: AppConstants.updateCheckTimeout,
            receiveTimeout: AppConstants.updateCheckTimeout,
            responseType: ResponseType.json,
          ),
        );
        data = response.data;
      }
      if (data is! Map<Object?, Object?>) {
        return AppUpdateCheckResult(
          status: AppUpdateStatus.error,
          checkedAt: DateTime.now(),
        );
      }
      final rawTag =
          (data['tag_name'] as String?) ?? (data['name'] as String?) ?? '';
      final latestVersion = _normalizeTag(rawTag);
      if (latestVersion == null) {
        return AppUpdateCheckResult(
          status: AppUpdateStatus.error,
          checkedAt: DateTime.now(),
        );
      }
      final current = _currentVersionProvider();
      final hasUpdate =
          AppVersionResolver.isNewerVersion(current, latestVersion);
      final safeUrl = _safeReleaseUrl(data['html_url'] as String?);
      return AppUpdateCheckResult(
        status:
            hasUpdate ? AppUpdateStatus.available : AppUpdateStatus.upToDate,
        latestVersion: latestVersion,
        releaseUrl: safeUrl,
        checkedAt: DateTime.now(),
      );
    } on Object {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.error,
        checkedAt: DateTime.now(),
      );
    }
  }

  static String? _normalizeTag(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final clean = (trimmed.startsWith('v') || trimmed.startsWith('V'))
        ? trimmed.substring(1).trim()
        : trimmed;
    return clean.isEmpty ? null : clean;
  }

  static String _safeReleaseUrl(String? raw) {
    final candidate = raw?.trim();
    if (candidate == null || candidate.isEmpty) {
      return AppConstants.latestReleaseWebUrl;
    }
    final uri = Uri.tryParse(candidate);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.toLowerCase() != 'github.com') {
      return AppConstants.latestReleaseWebUrl;
    }
    return uri.toString();
  }
}
