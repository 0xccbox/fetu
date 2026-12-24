/// Загрузка и проверка подписанного манифеста обновлений Fetu.
///
/// Источники по порядку: файл релиза на GitHub → зеркало jsDelivr (ветка
/// `update-feed`). Подпись — Ed25519 над точными байтами `update-manifest.json`
/// (`update-manifest.sig`, 64 сырых байта). Неверная подпись, схема, откат
/// версии или чужая ссылка отбрасывают источник; следующий источник пробуется
/// заново. Если не прошёл ни один — возвращается `null`, и вызывающий код не
/// имеет права говорить «обновлений нет».
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/update_trust_constants.dart';
import '../../../core/network/bounded_body_reader.dart';
import '../../../core/network/http_connection_pool.dart';
import '../../../core/utils/app_version.dart';
import '../models/update_manifest.dart';

/// Загружает сырые байты по URL с жёстким пределом размера.
///
/// `null` — сеть недоступна, ответ не 2xx или превышен лимит.
typedef ManifestBytesFetcher = Future<Uint8List?> Function(
  String url,
  int maxBytes,
);

/// Пара ссылок одного источника: сам манифест и его подпись.
class UpdateManifestEndpoint {
  /// Создаёт источник.
  const UpdateManifestEndpoint({
    required this.manifestUrl,
    required this.signatureUrl,
  });

  /// Ссылка на `update-manifest.json`.
  final String manifestUrl;

  /// Ссылка на `update-manifest.sig`.
  final String signatureUrl;
}

/// Проверенный подписанный манифест ищется по очереди в доверенных источниках.
class SignedManifestSource {
  /// Создаёт источник; для тестов можно подменить загрузку байтов и ключи.
  SignedManifestSource({
    Dio? client,
    ManifestBytesFetcher? fetchBytes,
    List<UpdateManifestEndpoint> endpoints = defaultEndpoints,
    List<String> publicKeysBase64 = UpdateTrustConstants.publicKeysBase64,
  })  : _client = client ?? HttpConnectionPool.instance.client,
        _fetchBytes = fetchBytes,
        _endpoints = endpoints,
        _publicKeysBase64 = publicKeysBase64;

  /// Официальные источники в порядке приоритета.
  static const List<UpdateManifestEndpoint> defaultEndpoints =
      <UpdateManifestEndpoint>[
    UpdateManifestEndpoint(
      manifestUrl: 'https://github.com/0xccbox/fetu/releases/latest/download/'
          '${UpdateTrustConstants.manifestFileName}',
      signatureUrl: 'https://github.com/0xccbox/fetu/releases/latest/download/'
          '${UpdateTrustConstants.signatureFileName}',
    ),
    UpdateManifestEndpoint(
      manifestUrl: 'https://cdn.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
          '${UpdateTrustConstants.manifestFileName}',
      signatureUrl: 'https://cdn.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
          '${UpdateTrustConstants.signatureFileName}',
    ),
    UpdateManifestEndpoint(
      manifestUrl: 'https://fastly.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
          '${UpdateTrustConstants.manifestFileName}',
      signatureUrl: 'https://fastly.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
          '${UpdateTrustConstants.signatureFileName}',
    ),
    UpdateManifestEndpoint(
      manifestUrl: 'https://gcore.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
          '${UpdateTrustConstants.manifestFileName}',
      signatureUrl: 'https://gcore.jsdelivr.net/gh/0xccbox/fetu@update-feed/'
          '${UpdateTrustConstants.signatureFileName}',
    ),
    UpdateManifestEndpoint(
      manifestUrl: 'https://raw.githubusercontent.com/0xccbox/fetu/'
          'update-feed/${UpdateTrustConstants.manifestFileName}',
      signatureUrl: 'https://raw.githubusercontent.com/0xccbox/fetu/'
          'update-feed/${UpdateTrustConstants.signatureFileName}',
    ),
  ];

  final Dio _client;
  final ManifestBytesFetcher? _fetchBytes;
  final List<UpdateManifestEndpoint> _endpoints;
  final List<String> _publicKeysBase64;

  /// Ищет проверенный манифест, подходящий для [currentVersion].
  ///
  /// Откат запрещён: версия манифеста не может быть старше установленной, а
  /// `released_at` — старше уже виденного [lastSeenReleasedAt].
  Future<UpdateManifest?> fetchLatest({
    required String currentVersion,
    DateTime? lastSeenReleasedAt,
  }) async {
    for (final endpoint in _endpoints) {
      final manifest = await _verifyEndpoint(
        endpoint,
        currentVersion: currentVersion,
        lastSeenReleasedAt: lastSeenReleasedAt,
      );
      if (manifest != null) return manifest;
    }
    return null;
  }

  Future<UpdateManifest?> _verifyEndpoint(
    UpdateManifestEndpoint endpoint, {
    required String currentVersion,
    required DateTime? lastSeenReleasedAt,
  }) async {
    final manifestBytes = await _fetch(
      endpoint.manifestUrl,
      UpdateTrustConstants.maxManifestBytes,
    );
    if (manifestBytes == null ||
        manifestBytes.isEmpty ||
        manifestBytes.length > UpdateTrustConstants.maxManifestBytes) {
      return null;
    }
    final signatureBytes = await _fetch(
      endpoint.signatureUrl,
      UpdateTrustConstants.maxSignatureBytes,
    );
    if (signatureBytes == null ||
        signatureBytes.length != _ed25519SignatureLength ||
        signatureBytes.length > UpdateTrustConstants.maxSignatureBytes) {
      return null;
    }
    if (!await _signatureMatches(manifestBytes, signatureBytes)) return null;

    final manifest = UpdateManifest.tryParse(manifestBytes);
    if (manifest == null) return null;
    // Манифест старше установленной версии — откат, источник не годится.
    if (AppVersionResolver.isNewerVersion(manifest.version, currentVersion)) {
      return null;
    }
    if (lastSeenReleasedAt != null &&
        manifest.releasedAt.isBefore(lastSeenReleasedAt)) {
      return null;
    }
    return manifest;
  }

  static const int _ed25519SignatureLength = 64;

  Future<Uint8List?> _fetch(String url, int maxBytes) async {
    final custom = _fetchBytes;
    if (custom != null) {
      try {
        return await custom(url, maxBytes);
      } on Object {
        return null;
      }
    }
    final cancel = CancelToken();
    try {
      final response = await _client.get<ResponseBody>(
        url,
        cancelToken: cancel,
        options: Options(
          followRedirects: true,
          sendTimeout: AppConstants.updateCheckTimeout,
          receiveTimeout: AppConstants.updateCheckTimeout,
          responseType: ResponseType.stream,
        ),
      );
      final body = response.data;
      if (body == null) return null;
      return await readBoundedBody(body, maxBytes)
          .timeout(AppConstants.updateCheckTimeout);
    } on Object {
      return null;
    } finally {
      cancel.cancel();
    }
  }

  Future<bool> _signatureMatches(List<int> message, List<int> signature) async {
    if (signature.length != _ed25519SignatureLength) return false;
    final algorithm = Ed25519();
    for (final encodedKey in _publicKeysBase64) {
      try {
        final keyBytes = base64Decode(encodedKey.trim());
        if (keyBytes.length != 32) continue;
        final publicKey = SimplePublicKey(
          keyBytes,
          type: KeyPairType.ed25519,
        );
        final verified = await algorithm.verify(
          message,
          signature: Signature(signature, publicKey: publicKey),
        );
        if (verified) return true;
      } on Object {
        // Кривой ключ или подпись просто не подходит; пробуем следующий ключ.
      }
    }
    return false;
  }
}
