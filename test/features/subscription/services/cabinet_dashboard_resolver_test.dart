import 'dart:convert';

import 'package:fetu/features/subscription/models/cabinet_metric.dart';
import 'package:fetu/features/subscription/models/provider_cabinet.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/services/cabinet_dashboard_resolver.dart';
import 'package:fetu/features/subscription/services/cabinet_dashboard_tidy.dart';
import 'package:fetu/features/subscription/services/panel_headers_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _base(Map<String, dynamic> extra) => {
      'version': 2,
      'name': 'MyVPN',
      'nodes': <dynamic>[],
      ...extra,
    };

void main() {
  group('PanelHeadersMapper', () {
    test('трафик, срок, ссылки и base64-объявление', () {
      final d = PanelHeadersMapper.dashboardFrom({
        'subscription-userinfo':
            'upload=100; download=200; total=1000; expire=1893456000',
        'profile-web-page-url': 'https://myvpn.example/me',
        'support-url': 'javascript:alert(1)',
        'announce': 'base64:${base64.encode(utf8.encode('Привет\nмир'))}',
      })!;
      final traffic = d.metrics.single;
      expect(traffic.type, CabinetMetricType.traffic);
      expect(traffic.used, 300);
      expect(traffic.limit, 1000);
      expect(d.expireAt!.year, 2030);
      expect(d.links.map((l) => l.id), ['site']);
      expect(d.messages.single.text!.resolve('ru'), 'Привет\nмир');
    });

    test('пустые и мусорные заголовки дают null', () {
      expect(PanelHeadersMapper.dashboardFrom({}), isNull);
      expect(
        PanelHeadersMapper.dashboardFrom({
          'subscription-userinfo': 'garbage',
          'announce': 'base64:!!!',
        }),
        isNull,
      );
    });

    test('expire=0 — бессрочно, дата не ставится', () {
      final d = PanelHeadersMapper.dashboardFrom({
        'subscription-userinfo': 'upload=0; download=5; total=0; expire=0',
      })!;
      expect(d.expireAt, isNull);
      expect(d.metrics.single.limit, 0);
      expect(d.status?.code, 'active');
    });

    test(
        'боты, announce-url, миллисекунды, статус expired/limited и ссылки в announce',
        () {
      final expired = PanelHeadersMapper.dashboardFrom({
        'profile-title': 'My%20Panel%20VPN',
        'subscription-userinfo':
            'upload=0; download=0; total=0; expire=1577836800000',
        'profile-web-page-url': 'https://t.me/my_panel_bot?start=1',
        'announce':
            'Новости сервиса\\nЧат: https://t.me/my_panel_chat и https://example.com/pay?text=Hello%20World',
        'announce-url': 'https://myvpn.example/cabinet',
      })!;
      expect(expired.title!.resolve('ru'), 'My Panel VPN');
      expect(expired.expireAt!.toUtc().year, 2020);
      expect(expired.status?.code, 'expired');
      expect(expired.metrics.single.used, 0);
      expect(
        expired.links.map((l) => l.id),
        ['bot', 'site', 'telegram', 'announce-inline-3'],
      );
      expect(
        expired.links.last.url,
        'https://example.com/pay?text=Hello%20World',
      );
      expect(
        expired.messages.single.text!.resolve('ru'),
        'Новости сервиса\nЧат: https://t.me/my_panel_chat и https://example.com/pay?text=Hello%20World',
      );
      expect(
        expired.messages.single.action?.url,
        'https://myvpn.example/cabinet',
      );

      final limited = PanelHeadersMapper.dashboardFrom({
        'subscription-userinfo': 'upload=600; download=500; total=1000',
      })!;
      expect(limited.status?.code, 'limited');

      final huge = PanelHeadersMapper.dashboardFrom({
        'subscription-userinfo': 'upload=1e30; download=100; total=1000',
      })!;
      expect(huge.metrics.single.used, 100);
    });
  });

  group('CabinetDashboardResolver', () {
    test('явный cabinet приоритетнее legacy', () {
      final s = Subscription.fromJson(
        _base({
          'cabinet': {'title': 'Новый'},
          'account': {'plan_name': 'Старый', 'status': 'active'},
        }),
      );
      final d = CabinetDashboardResolver.resolve(s);
      expect(d.title!.resolve('ru'), 'Новый');
    });

    test('legacy account → статус, трафик, устройства, кнопки; баланс скрыт',
        () {
      final s = Subscription.fromJson(
        _base({
          'account': {
            'plan_name': 'Pro',
            'status': 'active',
            'traffic': {'used_bytes': 1, 'limit_bytes': 0},
            'devices': {
              'current_count': 1,
              'max_limit': 5,
              'manage_url': 'https://myvpn.example/devices',
            },
            'billing': {
              'balance_formatted': '450 ₽',
              'renew_url': 'https://myvpn.example/pay',
            },
          },
          'announcements': [
            {'id': 'a1', 'type': 'warning', 'title': 'Внимание'},
          ],
          'branding': {
            'links': {
              'website': 'https://myvpn.example',
              'bot': 'https://t.me/myvpn_bot',
              'custom': [
                {
                  'icon': 'youtube',
                  'label': 'YT',
                  'url': 'https://youtube.com/@x',
                },
                {'icon': 'x', 'label': 'Bad', 'url': 'javascript:1'},
              ],
            },
          },
        }),
      );
      final d = CabinetDashboardResolver.resolve(s);
      expect(d.title!.resolve('ru'), 'Pro');
      expect(d.status!.code, 'active');
      expect(d.metrics.map((m) => m.type), [
        CabinetMetricType.traffic,
        CabinetMetricType.devices,
      ]);
      expect(d.metrics.any((m) => m.value?.resolve('ru') == '450 ₽'), isFalse);
      expect(d.actions.map((a) => a.id), ['devices', 'renew']);
      expect(d.actions.last.primary, isTrue);
      expect(d.messages.single.tone, CabinetTone.warning);
      expect(d.links.map((l) => l.id), ['site', 'bot', 'custom-0']);
    });

    test('явный cabinet без ссылок получает ссылки из branding', () {
      final s = Subscription.fromJson(
        _base({
          'cabinet': {'title': 'T'},
          'branding': {
            'links': {'website': 'https://myvpn.example'},
          },
        }),
      );
      expect(CabinetDashboardResolver.resolve(s).links.single.id, 'site');
    });

    test('истёкший аккаунт получает статус expired', () {
      final s = Subscription.fromJson(
        _base({
          'account': {
            'plan_name': 'Pro',
            'status': 'active',
            'expire_at': '2000-01-01T00:00:00Z',
          },
        }),
      );
      final d = CabinetDashboardResolver.resolve(s);
      expect(d.status!.code, 'expired');
      expect(d.status!.tone, CabinetTone.danger);
    });

    test('истёкший expire_at переводит активный cabinet.status в expired', () {
      final s = Subscription.fromJson(
        _base({
          'cabinet': {
            'status': {'code': 'active', 'tone': 'success'},
            'expire_at': '2000-01-01T00:00:00Z',
          },
        }),
      );
      final d = CabinetDashboardResolver.resolve(s);
      expect(d.status!.code, 'expired');
      expect(d.status!.tone, CabinetTone.danger);
    });
  });

  group('Subscription + cabinet', () {
    test('providerMessageFor берёт сообщение для home на языке интерфейса', () {
      final s = Subscription.fromJson(
        _base({
          'cabinet': {
            'messages': [
              {
                'id': 'h',
                'placement': 'home',
                'text': {'ru': 'Привет', 'en': 'Hello'},
              },
            ],
          },
        }),
      );
      expect(s.providerMessageFor('en'), 'Hello');
      expect(s.providerMessageFor('ru'), 'Привет');
    });

    test('сообщение только для profile не попадает на главный экран', () {
      final s = Subscription.fromJson(
        _base({
          'cabinet': {
            'messages': [
              {'id': 'p', 'placement': 'profile', 'text': 'Секрет профиля'},
            ],
          },
          'branding': {'message': 'Главная'},
        }),
      );
      expect(s.providerMessageFor('ru'), 'Главная');
    });

    test('сводка профиля из сохранённого объявления не показывается', () {
      final s = Subscription.fromJson(
        _base({
          'cabinet': {
            'messages': [
              {
                'id': 'panel-announce',
                'text': '⏳ 0 дн. | 👤 8275336760 | 📄 ch7zuqq5\n❗ Обходы',
              },
            ],
          },
        }),
      );
      expect(s.providerMessageFor('ru'), '❗ Обходы');
      final cleaned = CabinetDashboardTidy.forProfile(
        CabinetDashboardResolver.resolve(s),
      );
      expect(cleaned.messages.single.text!.resolve('ru'), '❗ Обходы');
    });

    test('toJson → fromJson сохраняет cabinet', () {
      final s = Subscription.fromJson(
        _base({
          'cabinet': {
            'title': 'T',
            'links': [
              {'label': 'Сайт', 'url': 'https://myvpn.example'},
            ],
          },
        }),
      );
      final again = Subscription.fromJson(s.toJson());
      expect(
        again.cabinet!.dashboard!.links.single.url,
        'https://myvpn.example',
      );
    });

    test('withCabinet/withDashboard подменяют только кабинет', () {
      final s = Subscription.fromJson(_base({}));
      final d = PanelHeadersMapper.dashboardFrom(
        {'announce': 'Привет'},
      )!;
      final s2 = s.withCabinet(const ProviderCabinet().withDashboard(d));
      expect(s2.name, s.name);
      expect(s2.providerMessageFor('ru'), 'Привет');
    });
  });
}
