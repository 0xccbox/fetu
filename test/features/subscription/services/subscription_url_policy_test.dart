import 'package:fetu/features/subscription/services/subscription_url_policy.dart';
import 'package:fetu/features/subscription/services/subscription_url_rules.dart';
import 'package:fetu/features/subscription/services/tv_share_protocol.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

TvShareEndpoint _endpoint(String host) =>
    TvShareEndpoint(host: host, port: 8443, key: Uint8List(32));

void main() {
  group('SubscriptionUrlPolicy', () {
    test('vpn:// и http:// не допускаются как подписка/набор правил', () {
      expect(
        SubscriptionUrlPolicy.isAllowed('vpn://subscribe?data=a&sig=b'),
        isFalse,
      );
      expect(
        SubscriptionUrlPolicy.isSecureHttps('http://a.example/x.srs'),
        isFalse,
      );
      expect(
        SubscriptionUrlPolicy.isSecureHttps('https://a.example/x.srs'),
        isTrue,
      );
      expect(
        SubscriptionUrlPolicy.isSecureHttps('https://u:p@a.example/x'),
        isFalse,
      );
    });

    test('обе проверки отклоняют userinfo и недопустимые порты', () {
      for (final url in [
        'https://user@panel.example/sub',
        'https://user:pass@panel.example/sub',
        'https://panel.example:0/sub',
        'https://panel.example:65536/sub',
        'https://panel.example:999999999999999999999999999/sub',
      ]) {
        expect(SubscriptionUrlPolicy.isAllowed(url), isFalse);
        expect(SubscriptionUrlPolicy.isSecureHttps(url), isFalse);
      }
    });

    test('гомографы и punycode считаются подозрительными', () {
      expect(SubscriptionUrlPolicy.isLookalikeHost('example.com'), isFalse);
      expect(SubscriptionUrlPolicy.isLookalikeHost('\u0430pple.com'), isTrue);
      expect(SubscriptionUrlPolicy.isLookalikeHost('xn--pple-43d.com'), isTrue);
    });

    test('fetu://import в тексте приоритетнее прочих HTTPS-ссылок', () {
      final link = SubscriptionUrlPolicy.isAllowed(
        'https://sub.example.com/feed',
      );
      expect(link, isTrue);
      final raw = 'Поддержка: https://support.example.com\n'
          'Добавить: fetu://import?url='
          '${Uri.encodeComponent('https://sub.example.com/feed')}';
      expect(
        SubscriptionUrlRules.extractLink(raw),
        'https://sub.example.com/feed',
      );
    });
  });

  group('TvShareEndpoint.isPrivateNetwork', () {
    test('частные адреса распознаются', () {
      for (final h in ['192.168.1.5', '10.0.0.2', '172.16.3.4', '172.31.0.1']) {
        expect(_endpoint(h).isPrivateNetwork, isTrue, reason: h);
      }
    });

    test('публичные адреса — нет', () {
      for (final h in ['203.0.113.9', '172.32.0.1', '8.8.8.8']) {
        expect(_endpoint(h).isPrivateNetwork, isFalse, reason: h);
      }
      expect(_endpoint('203.0.113.9').displayAddress, '203.0.113.9:8443');
    });
  });
}
