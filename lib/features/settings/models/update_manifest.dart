/// Модель подписанного манифеста обновлений Fetu.
///
/// Манифест — только метаданные: приложение не скачивает APK/exe само, а
/// показывает наличие новой версии и открывает страницу релиза. Поэтому
/// модель не хранит ничего исполняемого, а все ссылки проверяются по белому
/// списку хостов.
library;

import 'dart:convert';

import 'package:meta/meta.dart';

import '../../../core/constants/update_trust_constants.dart';

/// Один файл релиза из `assets[]` манифеста.
@immutable
class UpdateManifestAsset {
  /// Создаёт описание файла.
  const UpdateManifestAsset({
    required this.platform,
    required this.arch,
    required this.file,
    required this.sha256,
    required this.size,
    required this.urls,
  });

  /// Платформа (`android`, `windows`, `linux`, `macos`).
  final String platform;

  /// Архитектура (`arm64`, `x64` и т. п.).
  final String arch;

  /// Имя файла релиза (без каталогов).
  final String file;

  /// Ожидаемый SHA-256 (64 hex-символа в нижнем регистре).
  final String sha256;

  /// Размер файла в байтах.
  final int size;

  /// Допустимые HTTPS-ссылки на файл (GitHub Releases / зеркало jsDelivr).
  final List<String> urls;
}

/// Разобранный и проверенный по формату подписанный манифест.
@immutable
class UpdateManifest {
  /// Создаёт манифест.
  const UpdateManifest({
    required this.schema,
    required this.version,
    required this.releasedAt,
    required this.notesUrl,
    required this.assets,
  });

  /// Версия формата.
  final int schema;

  /// Версия релиза `X.Y.Z`.
  final String version;

  /// Момент публикации в UTC.
  final DateTime releasedAt;

  /// Ссылка на описание релиза (перед открытием проверяется ещё раз).
  final String notesUrl;

  /// Файлы релиза.
  final List<UpdateManifestAsset> assets;

  static final RegExp _versionPattern =
      RegExp(r'^\d+\.\d+\.\d+(?:-[A-Za-z0-9]+(?:[.-][A-Za-z0-9]+)*)?$');
  static final RegExp _utcPattern =
      RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$');
  static final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');
  static final RegExp _fileNamePattern = RegExp(r'^[A-Za-z0-9._-]{1,200}$');

  /// Разбирает точные байты манифеста; `null` — если формат или ссылки
  /// не прошли проверку.
  ///
  /// Подпись здесь не проверяется: это делает [SignedManifestSource] до
  /// разбора, чтобы неподписанный JSON вообще не попадал в модель.
  static UpdateManifest? tryParse(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) return null;
      final schema = decoded['schema'];
      final version = decoded['version'];
      final releasedRaw = decoded['released_at'];
      final notesUrl = decoded['notes_url'];
      final assetsRaw = decoded['assets'];
      if (schema != UpdateTrustConstants.manifestSchema) return null;
      if (version is! String || !_versionPattern.hasMatch(version)) {
        return null;
      }
      if (releasedRaw is! String || !_utcPattern.hasMatch(releasedRaw)) {
        return null;
      }
      final releasedAt = DateTime.tryParse(releasedRaw);
      if (releasedAt == null || !releasedAt.isUtc) return null;
      if (notesUrl is! String ||
          !UpdateTrustConstants.isAllowedReleaseNotesUrl(notesUrl, version)) {
        return null;
      }
      if (assetsRaw is! List || assetsRaw.isEmpty) return null;

      final assets = <UpdateManifestAsset>[];
      for (final raw in assetsRaw) {
        final asset = _parseAsset(raw);
        if (asset == null) return null;
        assets.add(asset);
      }
      return UpdateManifest(
        schema: schema as int,
        version: version,
        releasedAt: releasedAt,
        notesUrl: notesUrl.trim(),
        assets: List<UpdateManifestAsset>.unmodifiable(assets),
      );
    } on Object {
      return null;
    }
  }

  static UpdateManifestAsset? _parseAsset(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final platform = raw['platform'];
    final arch = raw['arch'];
    final file = raw['file'];
    final sha256 = raw['sha256'];
    final size = raw['size'];
    final urlsRaw = raw['urls'];
    if (platform is! String || platform.trim().isEmpty) return null;
    if (arch is! String || arch.trim().isEmpty) return null;
    if (file is! String || !_fileNamePattern.hasMatch(file)) return null;
    if (file == '.' || file == '..') return null;
    if (sha256 is! String || !_sha256Pattern.hasMatch(sha256)) return null;
    if (size is! int || size <= 0) return null;
    if (urlsRaw is! List || urlsRaw.isEmpty) return null;
    final urls = <String>[];
    for (final url in urlsRaw) {
      if (url is! String || !UpdateTrustConstants.isAllowedAssetUrl(url)) {
        return null;
      }
      urls.add(url.trim());
    }
    return UpdateManifestAsset(
      platform: platform.trim(),
      arch: arch.trim(),
      file: file,
      sha256: sha256,
      size: size,
      urls: List<String>.unmodifiable(urls),
    );
  }
}
