/// Проверка Ed25519-подписи тела подписки (JSON v2).
///
/// Провайдер присылает публичный ключ в `update.signature_public_key`, а
/// подпись — в HTTP-заголовке `X-Fetu-Signature` (base64 от 64 байт Ed25519
/// над точными UTF-8 байтами тела ответа). При первом получении ключ
/// закрепляется (TOFU); последующие обновления обязаны быть подписаны уже
/// доверенным ключом, в том числе при ротации ключа.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../../../core/utils/protocol_value_normalizer.dart';
import 'subscription_parser.dart';

/// Проверяет подпись подписки и управляет доверием к публичному ключу.
abstract final class SubscriptionSignatureVerifier {
  /// HTTP-заголовок с base64-подписью тела ответа.
  static const String signatureHeaderName = 'x-fetu-signature';

  static const int _ed25519SignatureLength = 64;
  static const int _ed25519PublicKeyLength = 32;
  static const List<int> _ed25519SpkiPrefix = [
    0x30,
    0x2a,
    0x30,
    0x05,
    0x06,
    0x03,
    0x2b,
    0x65,
    0x70,
    0x03,
    0x21,
    0x00,
  ];

  /// Проверяет [body] по [signatureBase64].
  ///
  /// [trustedPublicKeyBase64] — ключ из сохранённой (Last-Known-Good) подписки.
  /// [offeredPublicKeyBase64] — ключ из нового ответа (`update.signature_public_key`).
  ///
  /// Правила:
  /// - ключа и подписи нет — легаси-подписка без проверки (возвращает `false`);
  /// - ключ появился впервые без заголовка — ключ не закрепляется (возвращает
  ///   `false`), чтобы не сломать ручной импорт и старые подписки;
  /// - ключ появился впервые с заголовком — подпись проверяется этим ключом
  ///   (TOFU, возвращает `true`);
  /// - ключ уже закреплён — подпись обязательна и проверяется доверенным ключом;
  ///   новый ключ в теле допустим только вместе с подписью старым ключом.
  ///
  /// Возвращает `true`, только если подпись проверена (ключ можно закреплять).
  /// Throws [SubscriptionParseException] с [SubscriptionParseErrorKind.signature].
  static Future<bool> verify({
    required String body,
    required String? signatureBase64,
    String? trustedPublicKeyBase64,
    String? offeredPublicKeyBase64,
  }) async {
    final trusted = ProtocolValueNormalizer.nonEmptyString(
      trustedPublicKeyBase64,
    );
    final offered = ProtocolValueNormalizer.nonEmptyString(
      offeredPublicKeyBase64,
    );
    final signature = ProtocolValueNormalizer.nonEmptyString(signatureBase64);

    if (trusted == null && offered == null) {
      if (signature != null) {
        throw _signatureError(
          'Есть подпись, но update.signature_public_key не задан',
        );
      }
      return false;
    }
    if (signature == null) {
      if (trusted == null) return false;
      throw _signatureError(
        'Подписанная подписка пришла без заголовка '
        '${SubscriptionSignatureVerifier.signatureHeaderName}',
        SubscriptionParseErrorKind.signatureMissing,
      );
    }

    // Проверяем формат предложенного ключа даже если подпись сверяется
    // старым доверенным ключом: иначе битый ключ попадёт в сохранённую запись.
    if (offered != null) _decodePublicKey(offered);
    final keyBytes = _decodePublicKey(trusted ?? offered!);
    final signatureBytes = _decodeSignature(signature);
    bool verified;
    try {
      verified = await Ed25519().verify(
        utf8.encode(body),
        signature: Signature(
          signatureBytes,
          publicKey: SimplePublicKey(
            keyBytes,
            type: KeyPairType.ed25519,
          ),
        ),
      );
    } on Object {
      throw _signatureError('Не удалось проверить подпись подписки');
    }
    if (!verified) {
      throw _signatureError('Подпись подписки не совпадает с телом ответа');
    }
    return true;
  }

  static List<int> _decodePublicKey(String raw) {
    var encoded = raw.trim();
    if (encoded.contains('-----BEGIN')) {
      encoded = encoded
          .split(RegExp(r'\r?\n'))
          .where((line) => !line.trim().startsWith('-----'))
          .join();
    }
    encoded = encoded.replaceAll(RegExp(r'\s+'), '');
    final List<int> bytes;
    try {
      bytes = base64Decode(base64.normalize(encoded));
    } on Object {
      throw _signatureError('Публичный ключ подписи не является base64');
    }
    if (bytes.length == _ed25519PublicKeyLength) return bytes;
    if (bytes.length == _ed25519SpkiPrefix.length + _ed25519PublicKeyLength &&
        _hasPrefix(bytes, _ed25519SpkiPrefix)) {
      return bytes.sublist(_ed25519SpkiPrefix.length);
    }
    throw _signatureError(
      'Публичный ключ подписи должен быть Ed25519 (32 байта)',
    );
  }

  static List<int> _decodeSignature(String raw) {
    final encoded = raw.replaceAll(RegExp(r'\s+'), '');
    final List<int> bytes;
    try {
      bytes = base64Decode(base64.normalize(encoded));
    } on Object {
      throw _signatureError('Подпись подписки не является base64');
    }
    if (bytes.length != _ed25519SignatureLength) {
      throw _signatureError('Подпись подписки должна быть длиной 64 байта');
    }
    return bytes;
  }

  static bool _hasPrefix(List<int> bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }

  static SubscriptionParseException _signatureError(
    String message, [
    SubscriptionParseErrorKind kind = SubscriptionParseErrorKind.signature,
  ]) =>
      SubscriptionParseException(message, kind);
}
