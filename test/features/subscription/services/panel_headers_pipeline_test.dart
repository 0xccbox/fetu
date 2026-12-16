import 'dart:convert';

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

  test('директивы # в теле (plain и base64) заполняют профиль и ссылки',
      () async {
    final body = [
      '#profile-title: base64:${base64.encode(utf8.encode('Capybara VPN'))}',
      '#profile-update-interval: 6',
      '#subscription-userinfo: upload=0; download=0; total=0; expire=1893456000',
      '#profile-web-page-url: https://capy.example/me',
      '#support-url: https://t.me/capy_support',
      '#announce-url: https://t.me/capy_bot',
      '#announce: Обходы внизу\\nВторая строка',
      'vless://550e8400-e29b-41d4-a716-446655440000@127.0.0.1:443#⏳ Осталось: 5 дн.',
      'vless://550e8400-e29b-41d4-a716-446655440000@127.0.0.1:443#Трафик: 10 GB',
      _node,
    ].join('\n');

    final encoded = base64.encode(utf8.encode(body));
    final parsed = await SubscriptionLoadPipeline.parse(
      SubscriptionLoadPipeline.rawResult(encoded),
      url: 'https://capy.example/sub/token12345',
    );

    expect(parsed.subscription.name, 'Capybara VPN');
    expect(parsed.headerIntervalSeconds, 6 * 3600);
    expect(parsed.subscription.nodes.length, 1);
    expect(parsed.subscription.nodes.single.name, 'Germany');
    final dashboard = parsed.subscription.cabinet!.dashboard!;
    expect(dashboard.status?.code, 'active');
    expect(dashboard.links.map((l) => l.id), ['site', 'support', 'bot']);
    expect(
      dashboard.messages.single.text!.resolve('ru'),
      'Обходы внизу\nВторая строка',
    );
  });

  test('сводка профиля из объявления панели убирается, текст остаётся',
      () async {
    final body = [
      '#announce: ⏳ 0 дн. | 👤 8275336760 | 📄 ch7zuqq5\\n'
          '❗ ОБХОДЫ ВНИЗУ\\n⚠️ Обнови подписку',
      _node,
    ].join('\n');
    final encoded = base64.encode(utf8.encode(body));
    final parsed = await SubscriptionLoadPipeline.parse(
      SubscriptionLoadPipeline.rawResult(encoded),
      url: 'https://capy.example/sub/token12345',
    );

    final dashboard = parsed.subscription.cabinet!.dashboard!;
    expect(
      dashboard.messages.single.text!.resolve('ru'),
      '❗ ОБХОДЫ ВНИЗУ\n⚠️ Обнови подписку',
    );
    expect(
      parsed.subscription.providerMessageFor('ru'),
      '❗ ОБХОДЫ ВНИЗУ\n⚠️ Обнови подписку',
    );
  });

  test('HTTP-заголовки приоритетнее #-директив в теле', () async {
    const body = '#profile-title: FromBody\n'
        '#support-url: https://t.me/from_body\n'
        '$_node';
    final fetcher = SubscriptionHttpFetcher(
      sleep: (_) async {},
      httpGet: (url, _) async => Response<String>(
        requestOptions: RequestOptions(path: url),
        statusCode: 200,
        data: body,
        headers: Headers.fromMap({
          'profile-title': ['FromHeader'],
          'announce-url': ['https://t.me/from_header_bot'],
        }),
      ),
    );
    final fetched = await fetcher.fetch('https://myvpn.example/sub/token12345');
    final parsed = await SubscriptionLoadPipeline.parse(
      fetched,
      url: 'https://myvpn.example/sub/token12345',
    );

    expect(parsed.subscription.name, 'FromHeader');
    final dashboard = parsed.subscription.cabinet!.dashboard!;
    expect(
      dashboard.links.map((l) => l.url),
      containsAll([
        'https://t.me/from_body',
        'https://t.me/from_header_bot',
      ]),
    );
  });

  test('JSON v2 с branding/announcements не перезаписывается заголовками',
      () async {
    final jsonBody = jsonEncode({
      'version': 2,
      'name': 'Native Provider',
      'nodes': [
        {
          'id': 'nl-1',
          'name': 'NL',
          'domains': [
            {'address': 'nl.example.com', 'priority': 1, 'type': 'domain'},
          ],
          'protocols': [
            {'type': 'hysteria2', 'port': 443, 'password': 'pw', 'priority': 1},
          ],
        },
      ],
      'branding': {
        'links': {'website': 'https://native.example/'},
      },
      'announcements': [
        {'id': 'a1', 'title': 'Native notice'},
      ],
    });

    final fetcher = SubscriptionHttpFetcher(
      sleep: (_) async {},
      httpGet: (url, _) async => Response<String>(
        requestOptions: RequestOptions(path: url),
        statusCode: 200,
        data: jsonBody,
        headers: Headers.fromMap({
          'profile-web-page-url': ['https://panel.example/me'],
          'announce': ['Header announce'],
        }),
      ),
    );
    final fetched = await fetcher.fetch('https://native.example/sub');
    final parsed = await SubscriptionLoadPipeline.parse(
      fetched,
      url: 'https://native.example/sub',
    );
    expect(parsed.subscription.cabinet?.dashboard, isNull);
    expect(
      parsed.subscription.branding?.websiteUrl,
      'https://native.example/',
    );
    expect(parsed.subscription.cabinet?.announcements, hasLength(1));
  });
}
