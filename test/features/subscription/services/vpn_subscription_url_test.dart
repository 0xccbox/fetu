import 'dart:convert';
import 'dart:typed_data';

import 'package:fetu/features/subscription/services/vpn_subscription_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VpnSubscriptionUrl.sanitizeUrl', () {
    test('удаляет NUL-байты, управляющие и невидимые символы', () {
      expect(
        VpnSubscriptionUrl.sanitizeUrl(
          '  https://sub.example.com/token123\u0000\u0000\r\n\u200B\uFEFF  ',
        ),
        'https://sub.example.com/token123',
      );
    });
  });

  group('VpnSubscriptionUrl.decodeBase64', () {
    test('понимает urlsafe и стандартный base64 с паддингом и без', () {
      final bytes = Uint8List.fromList([1, 2, 250, 251, 252, 253, 254]);

      final standard = base64.encode(bytes);
      final urlsafePadded = base64Url.encode(bytes);
      final urlsafeNoPad = urlsafePadded.replaceAll('=', '');

      expect(VpnSubscriptionUrl.decodeBase64(standard), bytes);
      expect(VpnSubscriptionUrl.decodeBase64(urlsafePadded), bytes);
      expect(VpnSubscriptionUrl.decodeBase64(urlsafeNoPad), bytes);
    });

    test('мусор даёт исключение', () {
      expect(
        () => VpnSubscriptionUrl.decodeBase64('!!!not-base64!!!'),
        throwsA(isA<VpnSubscriptionUrlException>()),
      );
    });
  });
}
