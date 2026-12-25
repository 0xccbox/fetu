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

  group('SubscriptionUrlRules.extractAllLinks', () {
    test('вытаскивает несколько уникальных HTTPS из сообщения бота', () {
      const text = 'Привет! 👋\n'
          'Основная: https://one.example/sub/a,\n'
          'Дубль: https://one.example/sub/a.\n'
          'Вторая: `https://two.example/sub/b`\n'
          'Небезопасная: http://bad.example/sub\n'
          'Третья: https://three.example/sub/c!';
      expect(
        SubscriptionUrlRules.extractAllLinks(text),
        <String>[
          'https://one.example/sub/a',
          'https://two.example/sub/b',
          'https://three.example/sub/c',
        ],
      );
    });

    test('fetu://import отсеивает соседние ссылки на сайт и документацию', () {
      const text = 'Инструкция: https://docs.example/help\n'
          'Подписка: fetu://import?url=https%3A%2F%2Fsame.example%2Ftok\n'
          'https://same.example/tok';
      expect(
        SubscriptionUrlRules.extractAllLinks(text),
        <String>['https://same.example/tok'],
      );
    });

    test('displayHost возвращает домен без пути и секрета', () {
      expect(
        SubscriptionUrlRules.displayHost('https://vpn.example.com/sub/secret'),
        'vpn.example.com',
      );
    });
  });
}
