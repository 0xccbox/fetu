/// Кодек зашифрованного файла-пакета `.fetu` (экспорт/импорт выбранных подписок).
///
/// Формат v2: UTF-8 JSON с `PBKDF2-SHA256` (150 000 итераций, случайная соль),
/// `AES-256-GCM` с привязкой версии, KDF, итераций и режима пароля через `AAD`.
/// Режим `code` нормализует автокод `XXXX-XXXX-XXXX` (регистр, дефисы, пробелы),
/// а режим `pass` сохраняет регистр, пробелы и дефисы пользовательского пароля.
/// Старые файлы v1 продолжают открываться.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../../core/constants/subscription_constants.dart';
import '../models/share_models.dart';
import 'subscription_url_policy.dart';
import 'vpn_subscription_url.dart';

/// Причина отказа при создании или открытии файла `.fetu`.
enum SubscriptionBundleError {
  /// Код/пароль слишком короткий.
  weakPassphrase,

  /// Нечего сохранять или в файле нет допустимых ссылок.
  empty,

  /// Файл не похож на пакет `.fetu` или повреждён.
  invalidFormat,

  /// Размер файла превышает безопасный предел.
  tooLarge,

  /// Неверный код защиты или файл изменён.
  wrongPassphrase,

  /// Параметры шифрования файла вне поддерживаемого диапазона.
  unsupportedParameters,
}

/// Типизированная ошибка работы с пакетом `.fetu`.
class SubscriptionBundleException implements Exception {
  /// Создаёт ошибку.
  const SubscriptionBundleException(this.error);

  /// Код причины.
  final SubscriptionBundleError error;

  @override
  String toString() => 'SubscriptionBundleException($error)';
}

/// Кодирование и расшифровка файлов `.fetu`.
abstract final class SubscriptionBundleCodec {
  /// Идентификатор формата файла.
  static const String formatTag = 'fetu-bundle';

  /// Текущая версия формата конверта.
  static const int formatVersion = 2;

  /// Наименьшее число итераций PBKDF2, которое принимает расшифровка.
  static const int minIterations = 10000;

  /// Наибольшее число итераций PBKDF2, которое принимает расшифровка.
  static const int maxIterations = 300000;

  /// Версии конверта, которые умеет открывать расшифровка.
  static const List<int> supportedVersions = [1, formatVersion];

  /// Алгоритм вывода ключа.
  static const String kdfTag = 'pbkdf2-sha256';

  /// Режим сгенерированного кода (`XXXX-XXXX-XXXX`).
  static const String modeCode = 'code';

  /// Режим пользовательского пароля (сохраняет регистр, пробелы и дефисы).
  static const String modePassphrase = 'pass';

  /// Рекомендуемое расширение файла.
  static const String fileExtension = '.fetu';

  static const int _maxJsonDepth = 16;
  static const String _codeAlphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  static final RegExp _formatFieldPattern = RegExp(
    r'"format"\s*:\s*"fetu-bundle"',
  );

  /// Лёгкая проверка, похож ли текст файла на зашифрованный пакет `.fetu`.
  ///
  /// Не запускает полный `jsonDecode` на потоке UI и распознаёт пакеты до
  /// [SubscriptionConstants.bundleInspectMaxBytes], чтобы слишком большой пакет
  /// дал явную ошибку размера вместо поиска ссылок внутри шифротекста.
  static bool looksLikeBundle(String raw) {
    final trimmed = raw.trimLeft();
    if (!trimmed.startsWith('{') ||
        trimmed.length > SubscriptionConstants.bundleInspectMaxBytes) {
      return false;
    }
    if (!_formatFieldPattern.hasMatch(trimmed)) return false;
    if (utf8.encode(trimmed).length >
        SubscriptionConstants.bundleInspectMaxBytes) {
      return false;
    }
    return hasSafeJsonDepth(trimmed, maxDepth: _maxJsonDepth);
  }

  /// Проверяет, что JSON не содержит аномально глубокой вложенности (DoS).
  static bool hasSafeJsonDepth(String raw, {int maxDepth = _maxJsonDepth}) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var i = 0; i < raw.length; i++) {
      final ch = raw.codeUnitAt(i);
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == 0x5C /* \ */) {
          escaped = true;
        } else if (ch == 0x22 /* " */) {
          inString = false;
        }
        continue;
      }
      if (ch == 0x22 /* " */) {
        inString = true;
      } else if (ch == 0x7B /* { */ || ch == 0x5B /* [ */) {
        depth++;
        if (depth > maxDepth) return false;
      } else if (ch == 0x7D /* } */ || ch == 0x5D /* ] */) {
        depth--;
        if (depth < 0) return false;
      }
    }
    return !inString && depth == 0;
  }

  /// Проверяет, поддерживает ли расшифровка число итераций [iterations].
  static bool isSupportedIterations(int iterations) =>
      iterations >= minIterations && iterations <= maxIterations;

  /// Генерирует стойкий 12-символьный код защиты (~60 бит энтропии).
  static String generateNumericCode([Random? random]) {
    final rng = random ?? Random.secure();
    final buf = StringBuffer();
    for (var i = 0; i < SubscriptionConstants.bundleGeneratedCodeLength; i++) {
      buf.write(_codeAlphabet[rng.nextInt(_codeAlphabet.length)]);
    }
    return buf.toString();
  }

  /// Нормализует автокод защиты: убирает пробелы, дефисы и невидимые символы.
  static String normalizePassphrase(String raw) => raw
      .replaceAll(RegExp(r'[\s\-\u00A0\u200B-\u200F\u2060\uFEFF]+'), '')
      .toUpperCase();

  /// Очищает пользовательский пароль, сохраняя регистр, дефисы и внутренние пробелы.
  static String cleanCustomPassphrase(String raw) => raw
      .replaceAll(RegExp(r'[\u200B-\u200F\u2060\uFEFF]'), '')
      .replaceAll('\u00A0', ' ')
      .trim();

  /// Форматирует 12-символьный код как `XXXX-XXXX-XXXX` для удобного ввода.
  static String formatCodeForDisplay(String code) {
    final clean = normalizePassphrase(code);
    if (clean.length == 12) {
      return '${clean.substring(0, 4)}-${clean.substring(4, 8)}-${clean.substring(8)}';
    }
    return clean;
  }

  static List<int> _headerAad(int version, int iterations, String mode) =>
      version <= 1
          ? utf8.encode('$formatTag|1|$kdfTag|$iterations')
          : utf8.encode('$formatTag|$version|$kdfTag|$iterations|$mode');

  /// Шифрует выбранные подписки в текст файла `.fetu`.
  static Future<String> encrypt({
    required List<ShareItemPayload> items,
    required String passphrase,
    bool isGeneratedCode = true,
    int iterations = SubscriptionConstants.bundlePbkdf2Iterations,
    DateTime? now,
  }) async {
    if (!isSupportedIterations(iterations)) {
      throw const SubscriptionBundleException(
        SubscriptionBundleError.unsupportedParameters,
      );
    }
    final mode = isGeneratedCode ? modeCode : modePassphrase;
    final cleanPass = isGeneratedCode
        ? normalizePassphrase(passphrase)
        : cleanCustomPassphrase(passphrase);
    if (cleanPass.runes.length <
        SubscriptionConstants.bundleMinPassphraseLength) {
      throw const SubscriptionBundleException(
        SubscriptionBundleError.weakPassphrase,
      );
    }
    final sanitized = <Map<String, dynamic>>[];
    final seenUrls = <String>{};
    for (final item in items.take(SubscriptionConstants.tvShareMaxBatchSize)) {
      final url = VpnSubscriptionUrl.sanitizeUrl(item.url);
      if (!SubscriptionUrlPolicy.isAllowed(url)) continue;
      if (!seenUrls.add(canonicalSubscriptionUrl(url))) continue;
      sanitized.add(<String, dynamic>{
        'id': sanitizeShareLabel(item.id, maxRunes: 64),
        'name': sanitizeShareLabel(item.name, maxRunes: 40),
        'url': url,
        'servers': item.serverCount.clamp(0, 10000),
      });
    }
    if (sanitized.isEmpty) {
      throw const SubscriptionBundleException(SubscriptionBundleError.empty);
    }
    final createdAt = (now ?? DateTime.now()).toUtc().toIso8601String();
    final plainBytes = utf8.encode(
      jsonEncode(<String, dynamic>{
        'v': formatVersion,
        'created_at': createdAt,
        'items': sanitized,
      }),
    );
    if (plainBytes.length > SubscriptionConstants.bundleMaxBytes ~/ 2) {
      throw const SubscriptionBundleException(SubscriptionBundleError.tooLarge);
    }
    final rng = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List<int>.generate(12, (_) => rng.nextInt(256)),
    );
    final aad = _headerAad(formatVersion, iterations, mode);
    final encrypted = await Isolate.run(
      () => _encryptInIsolate(
        plainBytes,
        cleanPass,
        salt,
        nonce,
        iterations,
        aad,
      ),
    );
    final envelope = jsonEncode(<String, dynamic>{
      'format': formatTag,
      'v': formatVersion,
      'mode': mode,
      'kdf': kdfTag,
      'iter': iterations,
      'salt': _b64UrlNoPad(salt),
      'nonce': _b64UrlNoPad(nonce),
      'ct': _b64UrlNoPad(encrypted.cipherText),
      'mac': _b64UrlNoPad(encrypted.mac),
    });
    if (utf8.encode(envelope).length > SubscriptionConstants.bundleMaxBytes) {
      throw const SubscriptionBundleException(SubscriptionBundleError.tooLarge);
    }
    return envelope;
  }

  /// Расшифровывает содержимое файла `.fetu` в отдельном isolate.
  static Future<DecryptedSubscriptionBundle> decrypt({
    required String raw,
    required String passphrase,
  }) async {
    if (raw.length > SubscriptionConstants.bundleMaxBytes ||
        utf8.encode(raw).length > SubscriptionConstants.bundleMaxBytes) {
      throw const SubscriptionBundleException(SubscriptionBundleError.tooLarge);
    }
    final trimmed = raw.trim();
    if (!hasSafeJsonDepth(trimmed, maxDepth: _maxJsonDepth)) {
      throw const SubscriptionBundleException(
        SubscriptionBundleError.invalidFormat,
      );
    }
    final result = await Isolate.run(
      () => _parseAndDecryptInIsolate(trimmed, passphrase),
    );
    if (result.error != null) throw SubscriptionBundleException(result.error!);
    final payload = result.payload!;
    final rawItems = payload['items'];
    if (rawItems is! List) {
      throw const SubscriptionBundleException(
        SubscriptionBundleError.invalidFormat,
      );
    }
    final items = <ShareItemPayload>[];
    final seenUrls = <String>{};
    for (final rawItem
        in rawItems.take(SubscriptionConstants.tvShareMaxBatchSize)) {
      final parsed = ShareItemPayload.tryFromJson(rawItem);
      if (parsed == null ||
          !seenUrls.add(canonicalSubscriptionUrl(parsed.url))) {
        continue;
      }
      items.add(parsed);
    }
    if (items.isEmpty) {
      throw const SubscriptionBundleException(SubscriptionBundleError.empty);
    }
    final createdAtRaw = payload['created_at'];
    final createdAt = createdAtRaw is String
        ? DateTime.tryParse(createdAtRaw) ?? DateTime.now()
        : DateTime.now();
    return DecryptedSubscriptionBundle(items: items, createdAt: createdAt);
  }

  static String _b64UrlNoPad(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');

  static Uint8List? _tryDecodeB64Url(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    try {
      return VpnSubscriptionUrl.decodeBase64(raw);
    } on VpnSubscriptionUrlException {
      return null;
    } on FormatException {
      return null;
    }
  }
}

Future<({Uint8List cipherText, Uint8List mac})> _encryptInIsolate(
  List<int> plainBytes,
  String passphrase,
  Uint8List salt,
  Uint8List nonce,
  int iterations,
  List<int> aad,
) async {
  final pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: 256,
  );
  final key = await pbkdf2.deriveKey(
    secretKey: SecretKey(utf8.encode(passphrase)),
    nonce: salt,
  );
  final aes = AesGcm.with256bits();
  final box = await aes.encrypt(
    plainBytes,
    secretKey: key,
    nonce: nonce,
    aad: aad,
  );
  return (
    cipherText: Uint8List.fromList(box.cipherText),
    mac: Uint8List.fromList(box.mac.bytes),
  );
}

Future<({SubscriptionBundleError? error, Map<String, dynamic>? payload})>
    _parseAndDecryptInIsolate(
  String raw,
  String passphrase,
) async {
  final Map<String, dynamic> map;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return (error: SubscriptionBundleError.invalidFormat, payload: null);
    }
    map = decoded;
  } catch (_) {
    return (error: SubscriptionBundleError.invalidFormat, payload: null);
  }
  final version = map['v'];
  final validVersion =
      version == 1 || version == SubscriptionBundleCodec.formatVersion;
  if (map['format'] != SubscriptionBundleCodec.formatTag ||
      !validVersion ||
      map['kdf'] != SubscriptionBundleCodec.kdfTag) {
    return (error: SubscriptionBundleError.invalidFormat, payload: null);
  }
  final mode = version == 1 ? SubscriptionBundleCodec.modeCode : map['mode'];
  if (mode != SubscriptionBundleCodec.modeCode &&
      mode != SubscriptionBundleCodec.modePassphrase) {
    return (error: SubscriptionBundleError.invalidFormat, payload: null);
  }
  final cleanPass = mode == SubscriptionBundleCodec.modePassphrase
      ? SubscriptionBundleCodec.cleanCustomPassphrase(passphrase)
      : SubscriptionBundleCodec.normalizePassphrase(passphrase);
  if (cleanPass.runes.length <
      SubscriptionConstants.bundleMinPassphraseLength) {
    return (error: SubscriptionBundleError.weakPassphrase, payload: null);
  }
  final iterations = map['iter'];
  if (iterations is! int) {
    return (error: SubscriptionBundleError.invalidFormat, payload: null);
  }
  if (!SubscriptionBundleCodec.isSupportedIterations(iterations)) {
    return (
      error: SubscriptionBundleError.unsupportedParameters,
      payload: null,
    );
  }
  final salt = SubscriptionBundleCodec._tryDecodeB64Url(map['salt']);
  final nonce = SubscriptionBundleCodec._tryDecodeB64Url(map['nonce']);
  final ct = SubscriptionBundleCodec._tryDecodeB64Url(map['ct']);
  final mac = SubscriptionBundleCodec._tryDecodeB64Url(map['mac']);
  if (salt == null ||
      salt.length < 16 ||
      salt.length > 64 ||
      nonce == null ||
      nonce.length != 12 ||
      ct == null ||
      ct.isEmpty ||
      mac == null ||
      mac.length != 16) {
    return (error: SubscriptionBundleError.invalidFormat, payload: null);
  }
  final aad = SubscriptionBundleCodec._headerAad(
    version as int,
    iterations,
    mode as String,
  );
  final List<int> clearBytes;
  try {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(cleanPass)),
      nonce: salt,
    );
    clearBytes = await AesGcm.with256bits().decrypt(
      SecretBox(ct, nonce: nonce, mac: Mac(mac)),
      secretKey: key,
      aad: aad,
    );
  } catch (_) {
    return (error: SubscriptionBundleError.wrongPassphrase, payload: null);
  }
  try {
    final clearText = utf8.decode(clearBytes);
    if (!SubscriptionBundleCodec.hasSafeJsonDepth(clearText)) {
      return (error: SubscriptionBundleError.invalidFormat, payload: null);
    }
    final decoded = jsonDecode(clearText);
    if (decoded is! Map<String, dynamic>) {
      return (error: SubscriptionBundleError.invalidFormat, payload: null);
    }
    return (error: null, payload: decoded);
  } catch (_) {
    return (error: SubscriptionBundleError.invalidFormat, payload: null);
  }
}
