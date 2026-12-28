import 'dart:convert';
import 'dart:math';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/platform/subscription_file_channel.dart';
import 'package:fetu/features/subscription/models/share_models.dart';
import 'package:fetu/features/subscription/services/subscription_bundle_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubscriptionBundleCodec', () {
    final sampleItems = <ShareItemPayload>[
      const ShareItemPayload(
        id: 'p1',
        name: 'Hisn',
        url: 'https://hisn.example/sub/token1',
        serverCount: 12,
      ),
      const ShareItemPayload(
        id: 'p2',
        name: 'Backup',
        url: 'https://backup.example/sub/token2',
        serverCount: 4,
      ),
    ];

    test('шифрует и расшифровывает пакет стойким 12-символьным кодом',
        () async {
      final code = SubscriptionBundleCodec.generateNumericCode(Random(42));
      expect(code.length, 12);
      final displayed = SubscriptionBundleCodec.formatCodeForDisplay(code);
      expect(displayed.length, 14); // XXXX-XXXX-XXXX

      final encoded = await SubscriptionBundleCodec.encrypt(
        items: sampleItems,
        passphrase: displayed,
        iterations: 10000,
      );
      expect(SubscriptionBundleCodec.looksLikeBundle(encoded), isTrue);
      expect(encoded.contains('hisn.example'), isFalse);

      final unlocked = await SubscriptionBundleCodec.decrypt(
        raw: encoded,
        passphrase: code.toLowerCase(),
      );
      expect(unlocked.items.length, 2);
      expect(unlocked.items[0].name, 'Hisn');
      expect(unlocked.items[0].url, 'https://hisn.example/sub/token1');
      expect(unlocked.items[1].serverCount, 4);
    });

    test('итерации вне диапазона: понятная ошибка, границы приняты (A45)',
        () async {
      expect(SubscriptionBundleCodec.isSupportedIterations(10000), isTrue);
      expect(SubscriptionBundleCodec.isSupportedIterations(300000), isTrue);
      expect(SubscriptionBundleCodec.isSupportedIterations(9999), isFalse);
      expect(SubscriptionBundleCodec.isSupportedIterations(300001), isFalse);

      await expectLater(
        SubscriptionBundleCodec.encrypt(
          items: sampleItems,
          passphrase: 'ABCD-EFGH-JKLM',
          iterations: 9999,
        ),
        throwsA(
          isA<SubscriptionBundleException>().having(
            (e) => e.error,
            'error',
            SubscriptionBundleError.unsupportedParameters,
          ),
        ),
      );

      // Подменяем iter в готовом конверте: расшифровка не должна молча
      // считать файл «повреждённым» без причины.
      final encoded = await SubscriptionBundleCodec.encrypt(
        items: sampleItems,
        passphrase: 'ABCD-EFGH-JKLM',
        iterations: 10000,
      );
      final map = jsonDecode(encoded) as Map<String, dynamic>;
      map['iter'] = 5000;
      await expectLater(
        SubscriptionBundleCodec.decrypt(
          raw: jsonEncode(map),
          passphrase: 'ABCD-EFGH-JKLM',
        ),
        throwsA(
          isA<SubscriptionBundleException>().having(
            (e) => e.error,
            'error',
            SubscriptionBundleError.unsupportedParameters,
          ),
        ),
      );
    });

    test('отклоняет неверный код и подменённые заголовки/MAC (AAD)', () async {
      final encoded = await SubscriptionBundleCodec.encrypt(
        items: sampleItems,
        passphrase: 'ABCD-EFGH-JKLM',
        iterations: 10000,
      );
      await expectLater(
        SubscriptionBundleCodec.decrypt(
          raw: encoded,
          passphrase: 'WXYZ-2345-6789',
        ),
        throwsA(
          isA<SubscriptionBundleException>().having(
            (e) => e.error,
            'error',
            SubscriptionBundleError.wrongPassphrase,
          ),
        ),
      );

      final map = jsonDecode(encoded) as Map<String, dynamic>;
      map['mac'] = base64UrlEncode(List<int>.filled(16, 7)).replaceAll('=', '');
      await expectLater(
        SubscriptionBundleCodec.decrypt(
          raw: jsonEncode(map),
          passphrase: 'ABCD-EFGH-JKLM',
        ),
        throwsA(
          isA<SubscriptionBundleException>().having(
            (e) => e.error,
            'error',
            SubscriptionBundleError.wrongPassphrase,
          ),
        ),
      );
    });

    test('отклоняет слабый код и небезопасные ссылки', () async {
      await expectLater(
        SubscriptionBundleCodec.encrypt(
          items: sampleItems,
          passphrase: '123456',
          iterations: 10000,
        ),
        throwsA(
          isA<SubscriptionBundleException>().having(
            (e) => e.error,
            'error',
            SubscriptionBundleError.weakPassphrase,
          ),
        ),
      );
      await expectLater(
        SubscriptionBundleCodec.encrypt(
          items: const <ShareItemPayload>[
            ShareItemPayload(id: 'bad', name: 'Bad', url: 'ftp://x.test/sub'),
          ],
          passphrase: 'ABCD-EFGH-JKLM',
          iterations: 10000,
        ),
        throwsA(
          isA<SubscriptionBundleException>().having(
            (e) => e.error,
            'error',
            SubscriptionBundleError.empty,
          ),
        ),
      );
    });

    test('пользовательский пароль сохраняет регистр, пробелы и дефисы',
        () async {
      final encoded = await SubscriptionBundleCodec.encrypt(
        items: sampleItems,
        passphrase: 'My-Secret Pass',
        isGeneratedCode: false,
        iterations: 10000,
      );
      await expectLater(
        SubscriptionBundleCodec.decrypt(
          raw: encoded,
          passphrase: 'my-secret pass',
        ),
        throwsA(
          isA<SubscriptionBundleException>().having(
            (e) => e.error,
            'error',
            SubscriptionBundleError.wrongPassphrase,
          ),
        ),
      );
      final unlocked = await SubscriptionBundleCodec.decrypt(
        raw: encoded,
        passphrase: 'My-Secret Pass',
      );
      expect(unlocked.items.length, 2);
    });

    test('отклоняет глубокий JSON (DoS) и ловит размер 256-512 КБ', () async {
      final nested = '${'[' * 20}${']' * 20}';
      expect(SubscriptionBundleCodec.hasSafeJsonDepth(nested), isFalse);
      final huge =
          '{"format":"fetu-bundle","pad":"${'A' * (SubscriptionConstants.bundleMaxBytes + 1024)}"}';
      expect(SubscriptionBundleCodec.looksLikeBundle(huge), isTrue);
      await expectLater(
        SubscriptionBundleCodec.decrypt(
          raw: huge,
          passphrase: 'ABCD-EFGH-JKLM',
        ),
        throwsA(
          isA<SubscriptionBundleException>().having(
            (e) => e.error,
            'error',
            SubscriptionBundleError.tooLarge,
          ),
        ),
      );
    });

    test('safeSubscriptionBundleFileName защищает от имён устройств Windows',
        () {
      expect(safeSubscriptionBundleFileName('CON'), 'fetu-CON.fetu');
      expect(safeSubscriptionBundleFileName('NUL.fetu'), 'fetu-NUL.fetu');
      expect(
        safeSubscriptionBundleFileName('COM1.txt.fetu'),
        'fetu-COM1.txt.fetu',
      );
    });
  });
}
