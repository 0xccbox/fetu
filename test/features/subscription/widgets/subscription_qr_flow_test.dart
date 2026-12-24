import 'package:fetu/features/subscription/widgets/subscription_qr_flow.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveScannedSubscriptionUrl', () {
    const sub = 'https://sub.example.com/token?x=1';

    test('прямая HTTPS-ссылка из QR', () {
      expect(resolveScannedSubscriptionUrl(sub), sub);
    });

    test('QR со ссылкой fetu://import из сайта или бота', () {
      expect(
        resolveScannedSubscriptionUrl(
          'fetu://import?url=${Uri.encodeComponent(sub)}',
        ),
        sub,
      );
    });

    test('небезопасные и чужие ссылки отклоняются', () {
      expect(
        resolveScannedSubscriptionUrl('ftp://sub.example.com/token'),
        isNull,
      );
      expect(
        resolveScannedSubscriptionUrl(
          'fetu://import?url=${Uri.encodeComponent('javascript:alert(1)')}',
        ),
        isNull,
      );
      expect(resolveScannedSubscriptionUrl('просто текст'), isNull);
    });
  });
}
