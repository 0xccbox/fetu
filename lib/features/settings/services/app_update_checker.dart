/// Проверка новых версий Fetu только по подписанному манифесту.
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/settings_constants.dart';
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
/// Единственный источник — подписанный манифест (GitHub → jsDelivr). Если
/// подпись не подтвердилась ни в одном источнике, возвращается ошибка, а не
/// предложение версии из неподписанного GitHub API и не ложное «обновлений нет».
class AppUpdateChecker {
  /// Создаёт чекер обновлений на общем HTTP-пуле (правило 3).
  ///
  /// [storage] нужен для запоминания `released_at` принятого манифеста между
  /// запусками (защита от отката к старым метаданным).
  AppUpdateChecker({
    Dio? client,
    String Function()? currentVersionProvider,
    SignedManifestSource? signedManifestSource,
    KeyValueStorage? storage,
  })  : _currentVersionProvider =
            currentVersionProvider ?? (() => AppVersionResolver.fullVersion),
        _storage = storage,
        _signedSource = signedManifestSource ??
            SignedManifestSource(
              client: client ?? HttpConnectionPool.instance.client,
            );

  final String Function() _currentVersionProvider;
  final SignedManifestSource _signedSource;
  final KeyValueStorage? _storage;
  DateTime? _lastSeenReleasedAt;

  /// Проверяет последний релиз по подписанному манифесту.
  Future<AppUpdateCheckResult> checkLatest() async {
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

    // Подпись не подтвердилась: честный статус — «не удалось безопасно
    // проверить», не «обновлений нет» и не предложение неподписанной версии.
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
