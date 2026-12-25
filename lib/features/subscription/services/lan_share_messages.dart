/// Типизированные сообщения и направленная криптография живой сессии `FTV2`.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../../core/constants/subscription_constants.dart';
import '../models/share_models.dart';

/// 4-байтная сигнатура живой сессии v2 (`"FTV2"`).
///
/// Не пересекается со старыми кадрами v1 (`[len:4]`), у которых первый байт `0x00`.
const List<int> ftv2Magic = <int>[0x46, 0x54, 0x56, 0x32];

/// Режим рукопожатия v2: общий 32-байтный ключ уже был в QR-коде.
const int ftv2ModeQr = 0x01;

/// Режим рукопожатия v2: эфемерный `X25519` с 4-значным SAS-кодом.
const int ftv2ModeSas = 0x02;

/// Типизированное сообщение внутри зашифрованной живой сессии.
sealed class ShareSessionMessage {
  const ShareSessionMessage();

  /// Сериализует сообщение в JSON-объект для шифрования.
  Map<String, dynamic> toJson();

  /// Разбирает сообщение из расшифрованного JSON (или `null` при мусоре).
  static ShareSessionMessage? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    return switch (raw['t']) {
      'hello' => _parseHello(raw),
      'batch' => _parseBatch(raw),
      'progress' => _parseProgress(raw),
      'close' => const ShareCloseMessage(),
      _ => null,
    };
  }

  static ShareHelloMessage? _parseHello(Map raw) {
    final hello = SharePeerHello.tryFromJson(raw['peer']);
    return hello == null ? null : ShareHelloMessage(hello);
  }

  static ShareBatchMessage? _parseBatch(Map raw) {
    final list = raw['items'];
    if (list is! List) return null;
    final items = <ShareItemPayload>[
      for (final entry in list.take(SubscriptionConstants.tvShareMaxBatchSize))
        if (ShareItemPayload.tryFromJson(entry) case final item?) item,
    ];
    return items.isEmpty ? null : ShareBatchMessage(items);
  }

  static ShareProgressMessage? _parseProgress(Map raw) {
    final list = raw['items'];
    if (list is! List) return null;
    final items = <ShareItemProgress>[
      for (final entry in list.take(SubscriptionConstants.tvShareMaxBatchSize))
        if (ShareItemProgress.tryFromJson(entry) case final item?) item,
    ];
    return items.isEmpty ? null : ShareProgressMessage(items);
  }
}

/// Приветствие со сведениями об устройстве, свободными слотами и отпечатками URL.
final class ShareHelloMessage extends ShareSessionMessage {
  /// Создаёт приветствие.
  const ShareHelloMessage(this.peer);

  /// Данные отправителя приветствия.
  final SharePeerHello peer;

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        't': 'hello',
        'peer': peer.toJson(),
      };
}

/// Пакет выбранных провайдеров (отправляет сторона с галочками).
final class ShareBatchMessage extends ShareSessionMessage {
  /// Создаёт пакет.
  const ShareBatchMessage(this.items);

  /// Список выбранных подписок.
  final List<ShareItemPayload> items;

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        't': 'batch',
        'items': [for (final item in items) item.toJson()],
      };
}

/// Живой статус обработки элементов пакета на принимающей стороне.
final class ShareProgressMessage extends ShareSessionMessage {
  /// Создаёт сообщение статуса.
  const ShareProgressMessage(this.items);

  /// Статусы элементов.
  final List<ShareItemProgress> items;

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        't': 'progress',
        'items': [for (final item in items) item.toJson()],
      };
}

/// Корректное завершение живой сессии.
final class ShareCloseMessage extends ShareSessionMessage {
  /// Создаёт сообщение закрытия.
  const ShareCloseMessage();

  @override
  Map<String, dynamic> toJson() => const <String, dynamic>{'t': 'close'};
}

/// Набор направленных ключей и сессионный ключ отпечатков ссылок.
class DirectionalSessionKeys {
  /// Создаёт ключи живой сессии.
  const DirectionalSessionKeys({
    required this.clientToServerKey,
    required this.serverToClientKey,
    required this.fingerprintKey,
  });

  /// Ключ только для направления клиент → сервер.
  final Uint8List clientToServerKey;

  /// Ключ только для направления сервер → клиент.
  final Uint8List serverToClientKey;

  /// Одноразовый ключ HMAC-SHA256 для несвязываемых отпечатков «Обновится».
  final Uint8List fingerprintKey;
}

/// Результат вычисления ключей `X25519` + `HKDF-SHA256` для автопоиска рядом.
class SasKeyDerivation {
  /// Создаёт результат.
  const SasKeyDerivation({required this.keys, required this.sasCode});

  /// Направленные 32-байтные ключи `AES-256-GCM` и ключ отпечатков.
  final DirectionalSessionKeys keys;

  /// Короткий 4-значный код проверки (`0000`–`9999`), одинаковый на обеих сторонах.
  final String sasCode;
}

/// Криптографические примитивы рукопожатия `X25519` и направленного `HKDF`.
abstract final class LanSasHandshake {
  static final X25519 _x25519 = X25519();
  static final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final Hkdf _sasHkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 4);

  /// Выводит независимые ключи `c2s`, `s2c` и `fp` из общего 32-байтного ключа QR.
  static Future<DirectionalSessionKeys> deriveFromSharedKey(
    List<int> sharedKeyBytes,
  ) =>
      _deriveDirectional(SecretKey(sharedKeyBytes), const <int>[]);

  /// Генерирует эфемерную пару ключей `X25519`.
  static Future<SimpleKeyPair> newKeyPair() => _x25519.newKeyPair();

  /// Выводит направленные ключи и 4-значный код проверки из двух публичных ключей.
  ///
  /// Проверяет длину ключа и отвергает вырожденный нулевой общий секрет RFC 7748
  /// (защита от подстановки точек малого порядка на кривой Curve25519).
  static Future<SasKeyDerivation> derive({
    required SimpleKeyPair localKeyPair,
    required List<int> remotePublicKeyBytes,
  }) async {
    if (remotePublicKeyBytes.length != 32) {
      throw const FormatException('Invalid X25519 public key length');
    }
    final localPub = (await localKeyPair.extractPublicKey()).bytes;
    final remotePub = SimplePublicKey(
      remotePublicKeyBytes,
      type: KeyPairType.x25519,
    );
    final shared = await _x25519.sharedSecretKey(
      keyPair: localKeyPair,
      remotePublicKey: remotePub,
    );
    final sharedBytes = await shared.extractBytes();
    var nonZero = 0;
    for (final byte in sharedBytes) {
      nonZero |= byte;
    }
    if (nonZero == 0) {
      throw const FormatException('Rejected all-zero X25519 shared secret');
    }
    // Сортируем оба публичных ключа: порядок даёт одинаковую соль у клиента и сервера.
    final pairBytes = _lexCompare(localPub, remotePublicKeyBytes) <= 0
        ? <int>[...localPub, ...remotePublicKeyBytes]
        : <int>[...remotePublicKeyBytes, ...localPub];
    final keys = await _deriveDirectional(shared, pairBytes);
    final sasObj = await _sasHkdf.deriveKey(
      secretKey: shared,
      nonce: pairBytes,
      info: utf8.encode('fetu-lan-v2-sas'),
    );
    final sasBytes = await sasObj.extractBytes();
    final value = ByteData.sublistView(Uint8List.fromList(sasBytes))
        .getUint32(0, Endian.big);
    final code = (value % 10000).toString().padLeft(4, '0');
    return SasKeyDerivation(keys: keys, sasCode: code);
  }

  static Future<DirectionalSessionKeys> _deriveDirectional(
    SecretKey shared,
    List<int> salt,
  ) async {
    final c2s = await _hkdf.deriveKey(
      secretKey: shared,
      nonce: salt,
      info: utf8.encode('fetu-lan-v2-c2s'),
    );
    final s2c = await _hkdf.deriveKey(
      secretKey: shared,
      nonce: salt,
      info: utf8.encode('fetu-lan-v2-s2c'),
    );
    final fp = await _hkdf.deriveKey(
      secretKey: shared,
      nonce: salt,
      info: utf8.encode('fetu-lan-v2-fp'),
    );
    return DirectionalSessionKeys(
      clientToServerKey: Uint8List.fromList(await c2s.extractBytes()),
      serverToClientKey: Uint8List.fromList(await s2c.extractBytes()),
      fingerprintKey: Uint8List.fromList(await fp.extractBytes()),
    );
  }

  static int _lexCompare(List<int> a, List<int> b) {
    final len = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      if (a[i] != b[i]) return a[i] - b[i];
    }
    return a.length - b.length;
  }
}
