/// Проверка новых версий Fetu: подписанный манифест, затем запасной GitHub API.
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/settings_constants.dart';
import '../../../core/network/bounded_body_reader.dart';
import '../../../core/network/http_connection_pool.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../../core/utils/app_version.dart';
import '../models/update_manifest.dart';
import 'signed_manifest_source.dart';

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

/// Откуда получены сведения о новой версии.
enum AppUpdateCheckSource {
  /// Подписанный манифест: подпись, схема и ссылки проверены.
  signedManifest,

  /// Запасной старый путь через GitHub Releases API: только версия и
  /// страница релиза, без доверия к скачиваемым файлам.
  releasePageFallback,

  /// Проверка не удалась.
  none,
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
    this.source = AppUpdateCheckSource.none,
    this.manifest,
  });

  /// Начальное состояние до запуска проверки.
  const AppUpdateCheckResult.idle()
      : status = AppUpdateStatus.idle,
        latestVersion = null,
        releaseUrl = null,
        checkedAt = null,
        source = AppUpdateCheckSource.none,
        manifest = null;

  /// Итоговый статус проверки.
  final AppUpdateStatus status;

  /// Версия последнего релиза (без ведущей `v`), если известна.
  final String? latestVersion;

  /// Безопасная HTTPS-ссылка на страницу загрузки релиза.
  final String? releaseUrl;

  /// Время завершения проверки.
  final DateTime? checkedAt;

  /// Источник сведений о версии.
  final AppUpdateCheckSource source;

  /// Проверенный подписанный манифест (если получен и проверен).
  final UpdateManifest? manifest;
}

/// Загружает метаданные последнего релиза и сравнивает с установленной версией.
///
/// Сначала проверяется подписанный манифест (GitHub → jsDelivr). Старый путь
/// через GitHub Releases API остаётся только запасным: он умеет сказать лишь
/// «есть новая версия, откройте страницу», но не «обновлений нет». Если не
/// подтвердилась ни одна подпись и старый путь ничего не показал, возвращается
/// ошибка, а не ложное «установлена последняя версия».
class AppUpdateChecker {
  /// Создаёт чекер обновлений на общем HTTP-пуле (правило 3).
  ///
  /// [storage] нужен для запоминания `released_at` принятого манифеста между
  /// запусками (защита от отката к старым метаданным).
  AppUpdateChecker({
    Dio? client,
    String Function()? currentVersionProvider,
    @visibleForTesting Future<Object?> Function(String apiUrl)? fetchJson,
    SignedManifestSource? signedManifestSource,
    KeyValueStorage? storage,
  })  : _client = client ?? HttpConnectionPool.instance.client,
        _currentVersionProvider =
            currentVersionProvider ?? (() => AppVersionResolver.version),
        _fetchJson = fetchJson,
        _storage = storage,
        _signedSource = signedManifestSource ??
            SignedManifestSource(
              client: client ?? HttpConnectionPool.instance.client,
            );

  final Dio _client;
  final String Function() _currentVersionProvider;
  final Future<Object?> Function(String apiUrl)? _fetchJson;
  final SignedManifestSource _signedSource;
  final KeyValueStorage? _storage;
  DateTime? _lastSeenReleasedAt;

  /// Проверяет последний релиз: подписанный манифест, затем запасной API.
  Future<AppUpdateCheckResult> checkLatest({
    String apiUrl = AppConstants.latestReleaseApiUrl,
  }) async {
    final checkedAt = DateTime.now();
    final current = _currentVersionProvider();

    final lastSeen = await _readLastSeen();
    final manifest = await _signedSource.fetchLatest(
      currentVersion: current,
      lastSeenReleasedAt: lastSeen,
    );
    if (manifest != null) {
      await _rememberReleasedAt(manifest.releasedAt, lastSeen);
      final hasUpdate =
          AppVersionResolver.isNewerVersion(current, manifest.version);
      return AppUpdateCheckResult(
        status:
            hasUpdate ? AppUpdateStatus.available : AppUpdateStatus.upToDate,
        latestVersion: manifest.version,
        releaseUrl: _safeReleaseUrl(manifest.notesUrl, manifest.version),
        checkedAt: checkedAt,
        source: AppUpdateCheckSource.signedManifest,
        manifest: manifest,
      );
    }

    final legacy = await _legacyNewerVersion(apiUrl);
    if (legacy != null) {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.available,
        latestVersion: legacy.version,
        releaseUrl: legacy.url,
        checkedAt: checkedAt,
        source: AppUpdateCheckSource.releasePageFallback,
      );
    }
    // Подпись не подтверждена, и старый путь не показал новую версию:
    // честный статус — «не удалось безопасно проверить», не «обновлений нет».
    return AppUpdateCheckResult(
      status: AppUpdateStatus.error,
      checkedAt: checkedAt,
    );
  }

  /// Запоминает `released_at` только как максимум (откат запрещён).
  Future<void> _rememberReleasedAt(
    DateTime releasedAt,
    DateTime? lastSeen,
  ) async {
    final next = releasedAt.toUtc();
    if (lastSeen != null && !next.isAfter(lastSeen)) return;
    _lastSeenReleasedAt = next;
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.write(
        key: SettingsConstants.updateSeenReleasedAtStorageKey,
        value: next.toIso8601String(),
      );
    } on Object {
      // Не смогли сохранить защиту от отката — не ломаем саму проверку.
    }
  }

  Future<DateTime?> _readLastSeen() async {
    final storage = _storage;
    if (storage == null) return _lastSeenReleasedAt;
    try {
      final raw = await storage.read(
        key: SettingsConstants.updateSeenReleasedAtStorageKey,
      );
      final parsed = raw == null ? null : DateTime.tryParse(raw);
      if (parsed != null && parsed.isUtc) {
        final known = _lastSeenReleasedAt;
        if (known == null || parsed.isAfter(known)) {
          _lastSeenReleasedAt = parsed;
        }
      }
    } on Object {
      // Хранилище недоступно — работаем с тем, что уже видели в этой сессии.
    }
    return _lastSeenReleasedAt;
  }

  /// Запасной путь: только «есть более новая версия» и ссылка на страницу.
  Future<({String version, String url})?> _legacyNewerVersion(
    String apiUrl,
  ) async {
    try {
      final Object? data;
      if (_fetchJson != null) {
        data = await _fetchJson(apiUrl);
      } else {
        data = await _fetchReleaseMetadata(apiUrl);
      }
      if (data is! Map<Object?, Object?>) return null;
      final rawTag =
          (data['tag_name'] as String?) ?? (data['name'] as String?) ?? '';
      final latestVersion = _normalizeTag(rawTag);
      if (latestVersion == null) return null;
      final current = _currentVersionProvider();
      if (!AppVersionResolver.isNewerVersion(current, latestVersion)) {
        return null;
      }
      final safeUrl =
          _safeReleaseUrl(data['html_url'] as String?, latestVersion);
      return (version: latestVersion, url: safeUrl);
    } on Object {
      return null;
    }
  }

  Future<Object?> _fetchReleaseMetadata(String apiUrl) async {
    final cancel = CancelToken();
    try {
      final response = await _client.get<ResponseBody>(
        apiUrl,
        cancelToken: cancel,
        options: Options(
          headers: const {
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2022-11-28',
          },
          followRedirects: false,
          sendTimeout: AppConstants.updateCheckTimeout,
          receiveTimeout: AppConstants.updateCheckTimeout,
          responseType: ResponseType.stream,
        ),
      );
      final stream = response.data;
      if (stream == null) return null;
      final bytes = await readBoundedBody(
        stream,
        AppConstants.updateResponseMaxBytes,
      ).timeout(AppConstants.updateCheckTimeout);
      return jsonDecode(utf8.decode(bytes));
    } finally {
      cancel.cancel();
    }
  }

  static final _versionPattern = RegExp(r'^v?(\d+\.\d+\.\d+)$');

  static String? _normalizeTag(String raw) =>
      _versionPattern.firstMatch(raw.trim())?.group(1);

  static String _safeReleaseUrl(String? raw, String version) {
    final uri = Uri.tryParse(raw?.trim() ?? '');
    if (uri == null ||
        !uri.isScheme('https') ||
        uri.host != 'github.com' ||
        uri.port != 443 ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path != '/0xccbox/fetu/releases/tag/v$version') {
      return AppConstants.latestReleaseWebUrl;
    }
    return uri.toString();
  }
}
