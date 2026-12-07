import 'package:fetu/core/security/safe_link_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const hosts = ['sub.myvpn.example'];

  group('SafeLinkPolicy.evaluate — отбрасывает опасное', () {
    const bad = <String?>[
      null,
      '',
      '   ',
      'javascript:alert(1)',
      'intent://scan/#Intent;scheme=zxing;end',
      'file:///etc/passwd',
      'data:text/html,<script>1</script>',
      'http://myvpn.example/pay',
      'ftp://myvpn.example',
      'https://user:pass@myvpn.example',
      'https://myvpn.example@evil.com',
      'https://127.0.0.1/admin',
      'https://192.168.1.1/',
      'https://[::1]/',
      'https://localhost/',
      'https://router.local/',
      'https://intranet/',
      'https://exa mple.com/',
      'https://example.com/\u202Egpj.exe',
      'https://example.com/\u200B',
      'tg://sms?to=1',
      'tg://resolve',
      'https://2130706433/',
    ];
    for (final url in bad) {
      test('отклоняет ${url?.replaceAll('\u202E', '<RLO>')}', () {
        expect(SafeLinkPolicy.evaluate(url, trustedHosts: hosts), isNull);
      });
    }

    test('отклоняет не-строку и слишком длинный адрес', () {
      expect(SafeLinkPolicy.evaluate(42), isNull);
      expect(SafeLinkPolicy.evaluate('https://a.com/${'x' * 3000}'), isNull);
    });
  });

  group('SafeLinkPolicy.evaluate — доверие', () {
    test('домен подписки и его поддомены доверенные', () {
      final link = SafeLinkPolicy.evaluate(
        'https://cabinet.myvpn.example/pay',
        trustedHosts: hosts,
      );
      expect(link, isNotNull);
      expect(link!.needsConfirmation, isFalse);
    });

    test('известный мессенджер открывается без подтверждения', () {
      final link = SafeLinkPolicy.evaluate('https://t.me/myvpn_bot');
      expect(link!.needsConfirmation, isFalse);
    });

    test('tg://resolve открывается без подтверждения', () {
      final link = SafeLinkPolicy.evaluate('tg://resolve?domain=myvpn_bot');
      expect(link, isNotNull);
      expect(link!.isTelegramDeepLink, isTrue);
      expect(link.needsConfirmation, isFalse);
    });

    test('чужой домен требует подтверждения и показывает хост', () {
      final link = SafeLinkPolicy.evaluate(
        'https://Other-Site.com/path',
        trustedHosts: hosts,
      );
      expect(link!.needsConfirmation, isTrue);
      expect(link.displayHost, 'other-site.com');
    });

    test('похожий домен не считается доверенным', () {
      final link = SafeLinkPolicy.evaluate(
        'https://myvpn.example.evil.com/',
        trustedHosts: hosts,
      );
      expect(link!.needsConfirmation, isTrue);
    });

    test('поддомен известного сервиса-двойника не доверенный', () {
      final link = SafeLinkPolicy.evaluate('https://t.me.evil.com/x');
      expect(link!.needsConfirmation, isTrue);
    });

    test('бесплатный хостинг доверяется только по точному хосту', () {
      final link = SafeLinkPolicy.evaluate(
        'https://other.github.io/',
        trustedHosts: const ['mine.github.io'],
      );
      expect(link!.needsConfirmation, isTrue);
      final same = SafeLinkPolicy.evaluate(
        'https://mine.github.io/',
        trustedHosts: const ['mine.github.io'],
      );
      expect(same!.needsConfirmation, isFalse);
    });

    test('IDN-домен всегда требует подтверждения', () {
      final link = SafeLinkPolicy.evaluate(
        'https://xn--80ak6aa92e.com/',
        trustedHosts: const ['xn--80ak6aa92e.com'],
      );
      expect(link, isNotNull);
      expect(link!.isInternational, isTrue);
      expect(link.needsConfirmation, isTrue);
    });
  });

  group('SafeLinkPolicy.baseDomain', () {
    test('обычные и составные суффиксы', () {
      expect(SafeLinkPolicy.baseDomain('a.b.example.com'), 'example.com');
      expect(SafeLinkPolicy.baseDomain('shop.example.co.uk'), 'example.co.uk');
      expect(SafeLinkPolicy.baseDomain('example.com'), 'example.com');
    });
  });

  group('SafeLinkPolicy.trustedApiBase', () {
    test('принимает https на домене подписки', () {
      final base = SafeLinkPolicy.trustedApiBase(
        'https://api.myvpn.example/cabinet/v1',
        trustedHosts: hosts,
      );
      expect(base?.host, 'api.myvpn.example');
    });

    test('не отправляет токен на чужой сайт', () {
      expect(
        SafeLinkPolicy.trustedApiBase(
          'https://evil.com/cabinet/v1',
          trustedHosts: hosts,
        ),
        isNull,
      );
    });

    test('известный мессенджер не может быть адресом API', () {
      expect(
        SafeLinkPolicy.trustedApiBase('https://t.me/x', trustedHosts: hosts),
        isNull,
      );
    });

    test('адрес с query отвергается', () {
      expect(
        SafeLinkPolicy.trustedApiBase(
          'https://api.myvpn.example/v1?x=1',
          trustedHosts: hosts,
        ),
        isNull,
      );
    });
  });
}
