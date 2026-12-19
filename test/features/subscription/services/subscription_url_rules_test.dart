import 'package:fetu/features/subscription/services/subscription_url_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubscriptionUrlRules.extractLink', () {
    test('ссылка целиком', () {
      expect(
        SubscriptionUrlRules.extractLink('https://sub.example/feed'),
        'https://sub.example/feed',
      );
    });

    test('ссылка внутри текста и с конечной точкой', () {
      expect(
        SubscriptionUrlRules.extractLink(
          'Ваша ссылка: https://sub.example/feed?a=1. Спасибо!',
        ),
        'https://sub.example/feed?a=1',
      );
    });

    test('URL в начале файла с текстом на следующей строке не склеивается', () {
      expect(
        SubscriptionUrlRules.extractLink(
          'https://sub.example/feed\nпояснение без ссылки',
        ),
        'https://sub.example/feed',
      );
    });

    test('ссылка fetu://import из файла', () {
      expect(
        SubscriptionUrlRules.extractLink(
          'fetu://import?url=https%3A%2F%2Fsub.example%2Fabc',
        ),
        'https://sub.example/abc',
      );
    });

    test('http, логин в URL и отсутствие ссылки отклоняются', () {
      expect(
        SubscriptionUrlRules.extractLink('http://sub.example/feed'),
        isNull,
      );
      expect(
        SubscriptionUrlRules.extractLink('https://user:pass@sub.example/feed'),
        isNull,
      );
      expect(
        SubscriptionUrlRules.extractLink('просто текст без ссылки'),
        isNull,
      );
      expect(SubscriptionUrlRules.extractLink(''), isNull);
    });
  });
}
