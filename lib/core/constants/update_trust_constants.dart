/// Доверие к подписанным метаданным обновлений Fetu.
///
/// Формат `update-manifest.json` и подпись `update-manifest.sig` описаны в
/// `docs/reference/БЕЗОПАСНОСТЬ.md`. Публичные ключи — Ed25519 (32 байта,
/// base64); приватный ключ в репозиторий не попадает.
library;

/// Константы проверки подписанного манифеста обновлений.
abstract final class UpdateTrustConstants {
  /// Поддерживаемая версия схемы манифеста (`schema`).
  static const int manifestSchema = 1;

  /// Имя файла подписанного манифеста в релизе.
  static const String manifestFileName = 'update-manifest.json';

  /// Имя файла отдельной подписи (Ed25519 над точными байтами манифеста).
  static const String signatureFileName = 'update-manifest.sig';

  /// Доверенные публичные ключи Ed25519: текущий и запасной для ротации.
  ///
  /// Сгенерированы отдельно от Android-ключа подписи приложения.
  /// Приватные seed не являются частью репозитория: текущий лежит в GitHub
  /// Secret `UPDATE_SIGNING_KEY`, оба — только в офлайн-копии владельца.
  /// Приватный ключ запасной пары нужен только для ротации.
  static const List<String> publicKeysBase64 = <String>[
    'FvgcnuyfuewTTiXJsj2qBjZqxOvhNhDkdM3qM+6KIdk=',
    '8W7je5Pcm9UJMtGoBoEEVkDwCNM1v9BduT8SFSSM7bk=',
  ];

  /// Максимальный размер файла манифеста (байт).
  static const int maxManifestBytes = 64 * 1024;

  /// Максимальный размер файла подписи (байт); сама подпись — 64 байта.
  static const int maxSignatureBytes = 1024;

  /// Префикс допустимых ссылок на файлы релиза на GitHub.
  static const String _githubDownloadPrefix =
      'https://github.com/0xccbox/fetu/releases/download/';

  /// Проверяет, что ссылка на файл из `assets[].urls` ведёт на официальный
  /// GitHub-релиз Fetu или на зеркало jsDelivr этого репозитория.
  static bool isAllowedAssetUrl(String raw) {
    final uri = _parseHttps(raw);
    if (uri == null || uri.hasQuery || uri.hasFragment) return false;
    if (uri.host == 'github.com') {
      return raw.trim().startsWith(_githubDownloadPrefix) &&
          uri.path.startsWith('/0xccbox/fetu/releases/download/') &&
          uri.path.length > '/0xccbox/fetu/releases/download/'.length;
    }
    if (uri.host == 'cdn.jsdelivr.net') {
      const mirror = '/gh/0xccbox/fetu@';
      return uri.path.startsWith(mirror) &&
          uri.path.length > mirror.length &&
          uri.path.contains('/');
    }
    return false;
  }

  /// Проверяет, что `notes_url` ведёт на страницу релиза этой версии Fetu
  /// на GitHub (без query, fragment, логина и сторонних портов).
  static bool isAllowedReleaseNotesUrl(String raw, String version) {
    final uri = _parseHttps(raw);
    if (uri == null || uri.hasQuery || uri.hasFragment) return false;
    return uri.host == 'github.com' &&
        uri.path == '/0xccbox/fetu/releases/tag/v$version';
  }

  /// Разбирает HTTPS-ссылку без логина/пароля и нестандартного порта.
  static Uri? _parseHttps(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || !uri.isScheme('https')) return null;
    if (uri.userInfo.isNotEmpty) return null;
    if (uri.hasPort && uri.port != 443) return null;
    if (uri.host.isEmpty) return null;
    return uri;
  }
}
