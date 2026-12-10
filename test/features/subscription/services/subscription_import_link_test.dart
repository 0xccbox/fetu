import 'package:fetu/features/subscription/services/subscription_import_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubscriptionImportLink', () {
    const sub = 'https://subscriptions.example/sub/sample?x=1&y=2';

    test('собранная ссылка разбирается обратно в тот же адрес', () {
      final link = SubscriptionImportLink.build(sub);
      expect(link, startsWith('fetu://import?url='));
      expect(SubscriptionImportLink.tryParse(link), sub);
    });

    test('регистр схемы и пробелы вокруг ссылки не мешают', () {
      expect(
        SubscriptionImportLink.tryParse(
          '  FETU://import?url=${Uri.encodeComponent(sub)}  ',
        ),
        sub,
      );
    });

    test('чужие и небезопасные ссылки отклоняются', () {
      expect(SubscriptionImportLink.tryParse('fetu://tv?h=192.0.2.1'), isNull);
      expect(SubscriptionImportLink.tryParse('fetu://import'), isNull);
      expect(SubscriptionImportLink.tryParse('fetu://import?url='), isNull);
      expect(SubscriptionImportLink.tryParse('fetu://import?url=%FF'), isNull);
      expect(
        SubscriptionImportLink.tryParse(
          'fetu://import?url=${Uri.encodeComponent('ftp://x/sub')}',
        ),
        isNull,
      );
      expect(
        SubscriptionImportLink.tryParse(
          'fetu://import?url=${Uri.encodeComponent('javascript:alert(1)')}',
        ),
        isNull,
      );
      for (final url in [
        'http://panel.example/sub',
        'https://user@panel.example/sub',
        'https://panel.example:999999999999999999999999999/sub',
      ]) {
        expect(
          SubscriptionImportLink.tryParse(SubscriptionImportLink.build(url)),
          isNull,
        );
      }
      expect(SubscriptionImportLink.tryParse('https://example.com'), isNull);
    });
  });
}
