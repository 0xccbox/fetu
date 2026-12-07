import 'package:dio/dio.dart';
import 'package:fetu/features/subscription/services/subscription_fetcher.dart';
import 'package:fetu/features/subscription/services/subscription_load_pipeline.dart';
import 'package:flutter_test/flutter_test.dart';

const _node = '''
hysteria2://pass-1@mosk.example.com:8447?alpn=h3&sni=germ.example.com#Germany
''';

void main() {
  test('заголовки панели доезжают до дашборда подписки', () async {
    final fetcher = SubscriptionHttpFetcher(
      sleep: (_) async {},
      httpGet: (url, _) async => Response<String>(
        requestOptions: RequestOptions(path: url),
        statusCode: 200,
        data: _node,
        headers: Headers.fromMap({
          'subscription-userinfo': [
            'upload=0; download=500; total=1000; expire=1893456000',
          ],
          'profile-web-page-url': ['https://myvpn.example/me'],
          'x-secret-header': ['must-not-be-kept'],
        }),
      ),
    );

    final fetched = await fetcher.fetch('https://myvpn.example/sub/token12345');
    expect(fetched.panelHeaders.keys, isNot(contains('x-secret-header')));

    final parsed = await SubscriptionLoadPipeline.parse(
      fetched,
      url: 'https://myvpn.example/sub/token12345',
    );
    final dashboard = parsed.subscription.cabinet!.dashboard!;
    expect(dashboard.metrics.single.used, 500);
    expect(dashboard.links.single.url, 'https://myvpn.example/me');
  });

  test('без заголовков кабинет не создаётся', () async {
    final fetcher = SubscriptionHttpFetcher(
      sleep: (_) async {},
      httpGet: (url, _) async => Response<String>(
        requestOptions: RequestOptions(path: url),
        statusCode: 200,
        data: _node,
      ),
    );
    final fetched = await fetcher.fetch('https://myvpn.example/sub/token12345');
    final parsed = await SubscriptionLoadPipeline.parse(
      fetched,
      url: 'https://myvpn.example/sub/token12345',
    );
    expect(parsed.subscription.cabinet, isNull);
  });
}
