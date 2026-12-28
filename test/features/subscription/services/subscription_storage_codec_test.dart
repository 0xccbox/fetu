import 'dart:convert';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/features/subscription/services/subscription_storage_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubscriptionStorageCodec — признак проверенной подписи', () {
    test('старая запись с ключом без флага не даёт доверия', () {
      final record = SubscriptionStorageCodec.decodeRecord(
        jsonEncode({
          'url': 'https://provider.example/sub',
          'fallback_urls': ['https://mirror.example/sub'],
          'signature_public_key': 'AAAA',
          'raw': 'vless://x',
        }),
      );

      expect(record, isNotNull);
      expect(record!.signatureVerified, isFalse);
      expect(record.signaturePublicKey, 'AAAA');
      expect(record.fallbackUrls, isEmpty);
    });

    test('явный флаг true с ключом разрешает чужие зеркала', () {
      final record = SubscriptionStorageCodec.decodeRecord(
        jsonEncode({
          'url': 'https://provider.example/sub',
          'fallback_urls': ['https://mirror.example/sub'],
          'signature_public_key': 'AAAA',
          'signature_verified': true,
          'raw': 'vless://x',
        }),
      );

      expect(record!.signatureVerified, isTrue);
      expect(record.fallbackUrls, ['https://mirror.example/sub']);
    });

    test('испорченная оболочка записи даёт FormatException', () {
      expect(
        () => SubscriptionStorageCodec.decodeRecord('{{{broken'),
        throwsFormatException,
      );
    });

    test('запись с нестроковым raw не роняет разбор', () {
      expect(
        SubscriptionStorageCodec.decodeRecord(
          jsonEncode({'url': 'https://provider.example/sub', 'raw': 42}),
        ),
        isNull,
      );
    });

    test('запись без ключа и без флага не даёт права на чужие зеркала', () {
      final record = SubscriptionStorageCodec.decodeRecord(
        jsonEncode({
          'url': 'https://provider.example/sub',
          'fallback_urls': ['https://mirror.example/sub'],
          'raw': 'vless://x',
        }),
      );

      expect(record, isNotNull);
      expect(record!.signatureVerified, isFalse);
    });

    test('явный флаг signature_verified читается из записи', () {
      final record = SubscriptionStorageCodec.decodeRecord(
        jsonEncode({
          'url': 'https://provider.example/sub',
          'signature_public_key': 'AAAA',
          'signature_verified': false,
          'raw': 'vless://x',
        }),
      );

      expect(record, isNotNull);
      expect(record!.signatureVerified, isFalse);
    });

    test('слишком большой raw отклоняется до записи (B30)', () async {
      final written = <String, String>{};
      final storage = _MemoryStorage(written);
      final huge = 'x' * (SubscriptionConstants.subscriptionMaxBodyBytes + 1);

      await expectLater(
        SubscriptionStorageCodec.persistRecord(
          storage,
          url: 'https://provider.example/sub',
          fallbackUrls: const [],
          raw: huge,
        ),
        throwsFormatException,
      );
      expect(written, isEmpty);
    });

    test('extractHosts не берёт http-хост даже в debug (C5)', () {
      final hosts = SubscriptionStorageCodec.extractHosts(const [
        'https://provider.example/sub',
        'http://insecure.example/sub',
      ]);
      expect(hosts, ['provider.example']);
    });

    test('persistRecord сохраняет флаг только когда подпись проверена',
        () async {
      final written = <String, String>{};
      final storage = _MemoryStorage(written);

      await SubscriptionStorageCodec.persistRecord(
        storage,
        url: 'https://provider.example/sub',
        fallbackUrls: const ['https://mirror.example/sub'],
        raw: 'vless://x',
        signaturePublicKey: 'AAAA',
        signatureVerified: true,
      );
      final verified = jsonDecode(
        written[SubscriptionConstants.storageKey]!,
      ) as Map<String, dynamic>;
      expect(verified['signature_verified'], isTrue);

      await SubscriptionStorageCodec.persistRecord(
        storage,
        url: 'https://provider.example/sub',
        fallbackUrls: const [],
        raw: 'vless://x',
        signaturePublicKey: 'AAAA',
      );
      final unverified = jsonDecode(
        written[SubscriptionConstants.storageKey]!,
      ) as Map<String, dynamic>;
      expect(unverified.containsKey('signature_verified'), isFalse);
    });
  });
}

class _MemoryStorage implements KeyValueStorage {
  _MemoryStorage(this.data);

  final Map<String, String> data;

  @override
  Future<String?> read({required String key}) async => data[key];

  @override
  Future<void> write({required String key, required String value}) async {
    data[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    data.remove(key);
  }
}
