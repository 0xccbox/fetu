import 'package:fetu/features/subscription/models/cabinet_dashboard.dart';
import 'package:fetu/features/subscription/models/cabinet_metric.dart';
import 'package:fetu/features/subscription/models/cabinet_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalizedText', () {
    test('строка и карта языков', () {
      expect(
        LocalizedText.parse('Привет', maxLength: 20)!.resolve('en'),
        'Привет',
      );
      final text = LocalizedText.parse(
        {'ru': 'Привет', 'en': 'Hello', 'xx-bad!': 'z'},
        maxLength: 20,
      )!;
      expect(text.resolve('ru'), 'Привет');
      expect(text.resolve('en-US'), 'Hello');
      expect(text.resolve('de'), 'Hello'); // запасной язык — en
      expect(text.values.containsKey('xx-bad!'), isFalse);
    });

    test('вырезает невидимые и bidi-символы, режет длину', () {
      final text = LocalizedText.parse(
        'a\u202Eb\u200Bc\u0007d',
        maxLength: 10,
      )!;
      expect(text.resolve('ru'), 'abcd');
      final long = LocalizedText.parse('x' * 50, maxLength: 10)!;
      expect(long.resolve('ru').length, 10);
    });

    test('не-текст и пустое значение дают null', () {
      expect(LocalizedText.parse(5, maxLength: 10), isNull);
      expect(LocalizedText.parse('  \u200B ', maxLength: 10), isNull);
      expect(LocalizedText.parse(<String, String>{}, maxLength: 10), isNull);
    });
  });

  group('CabinetDashboard.fromJson', () {
    final full = <String, dynamic>{
      'schema': 1,
      'title': 'Устройство 8',
      'status': {'code': 'active', 'label': 'Активна'},
      'expire_at': '2027-12-07T00:00:00Z',
      'metrics': [
        {
          'id': 'traffic',
          'type': 'traffic',
          'used_bytes': 10,
          'limit_bytes': 100,
        },
        {'id': 'devices', 'type': 'devices', 'used': 1, 'limit': 5},
        {
          'id': 'balance',
          'type': 'text',
          'label': 'Баланс',
          'value': '450 ₽',
          'copy_value': 'X1',
        },
        {'id': 'bad', 'type': 'unknown'},
      ],
      'messages': [
        {
          'id': 'm1',
          'placement': ['home'],
          'title': 'Привет',
          'text': 'Текст',
          'action': {'label': 'Кабинет', 'url': 'https://myvpn.example/'},
        },
        {'id': 'm2', 'text': ''},
      ],
      'links': [
        {
          'id': 'site',
          'icon': 'site',
          'label': 'Кабинет',
          'url': 'https://myvpn.example/',
        },
        {'label': 'Дубль', 'url': 'https://myvpn.example'},
        {'label': 'Плохой', 'url': 'javascript:alert(1)'},
        {'label': 'Бот', 'icon': 'bot', 'url': 'https://t.me/myvpn_bot'},
      ],
      'actions': [
        {
          'id': 'renew',
          'type': 'open_url',
          'label': 'Продлить',
          'style': 'primary',
          'url': 'https://myvpn.example/pay',
        },
        {'type': 'open_url', 'label': 'Плохо', 'url': 'http://x.com'},
        {'type': 'api', 'label': 'Устройства', 'capability': 'devices.list'},
        {'type': 'api', 'label': 'Опасно', 'capability': 'payments.pay'},
        {'type': 'shell', 'label': 'rm'},
      ],
      'api': {
        'base_url': 'https://myvpn.example/cabinet/v1/',
        'capabilities': ['devices.list', 'devices.hack'],
      },
    };

    test('разбирает корректное и отбрасывает некорректное', () {
      final d = CabinetDashboard.fromJson(full)!;
      expect(d.metrics.map((m) => m.id), ['traffic', 'devices', 'balance']);
      expect(d.metrics[2].copyValue, 'X1');
      expect(d.messages.map((m) => m.id), ['m1']);
      expect(d.messages.single.placements, {'home'});
      expect(d.messages.single.action, isNotNull);
      expect(d.links.map((l) => l.id), ['site', 'link-3']);
      expect(d.links.last.group, 'cabinet');
      expect(d.actions.map((a) => a.id), ['renew', 'action-2']);
      expect(d.actions.first.primary, isTrue);
      expect(d.actions.last.capability, 'devices.list');
      expect(d.api!.capabilities, {'devices.list'});
      expect(d.api!.baseUrl, 'https://myvpn.example/cabinet/v1');
      expect(d.status!.tone, CabinetTone.success);
    });

    test('toJson → fromJson сохраняет содержимое', () {
      final d = CabinetDashboard.fromJson(full)!;
      final again = CabinetDashboard.fromJson(d.toJson())!;
      expect(again.toJson(), d.toJson());
    });

    test('лимиты количества элементов', () {
      final d = CabinetDashboard.fromJson({
        'links': [
          for (var i = 0; i < 40; i++)
            {'label': 'L$i', 'url': 'https://site$i.example.com/'},
        ],
        'metrics': [
          for (var i = 0; i < 40; i++)
            {'id': 'm$i', 'type': 'text', 'value': 'v'},
        ],
      })!;
      expect(d.links.length, 16);
      expect(d.metrics.length, 8);
    });

    test('мусор не ломает разбор', () {
      expect(CabinetDashboard.fromJson('x'), isNull);
      expect(CabinetDashboard.fromJson(<String, dynamic>{}), isNull);
      final d = CabinetDashboard.fromJson({
        'title': 5,
        'metrics': 'x',
        'links': [
          1,
          null,
          'a',
          {'url': 5, 'label': 5},
        ],
        'messages': {'a': 1},
        'actions': [
          {'type': 'open_url', 'label': 'a', 'url': 5},
        ],
        'api': 'x',
        'status': 5,
        'expire_at': 7,
      });
      expect(d, isNull);
    });

    test('сообщения: истёкшие не показываются, placement по умолчанию — оба',
        () {
      final d = CabinetDashboard.fromJson({
        'messages': [
          {'id': 'a', 'text': 'T'},
          {'id': 'b', 'text': 'T', 'expires_at': '2000-01-01T00:00:00Z'},
          {'id': 'c', 'text': 'T', 'placement': 'profile'},
        ],
      })!;
      expect(d.messagesFor('home').map((m) => m.id), ['a']);
      expect(d.messagesFor('profile').map((m) => m.id), ['a', 'c']);
    });
  });

  group('Отдельный трафик группы серверов', () {
    final dashboard = CabinetDashboard.fromJson({
      'metrics': [
        {
          'id': 'total',
          'type': 'traffic',
          'used_bytes': 5,
          'limit_bytes': 0,
        },
        {
          'id': 'magic',
          'type': 'traffic',
          'label': 'Волшебные серверы',
          'icon': 'magic',
          'hint': {
            'ru': 'Для серверов с отдельным лимитом',
            'en': 'Separate quota',
          },
          'used_bytes': 3 * 1024 * 1024 * 1024,
          'limit_bytes': 10 * 1024 * 1024 * 1024,
          'node_ids': ['wl-1', 'wl-1', 'wl-2', 'bad id!', 5],
        },
        {
          'id': 'empty',
          'type': 'traffic',
          'used_bytes': 10,
          'limit_bytes': 10,
          'node_ids': ['full-1'],
        },
        {
          'id': 'unlimited',
          'type': 'traffic',
          'used_bytes': 1,
          'limit_bytes': 0,
          'node_ids': ['free-1'],
        },
      ],
    })!;

    test('node_ids очищаются, дубли и мусор отбрасываются', () {
      final magic = dashboard.metrics.firstWhere((m) => m.id == 'magic');
      expect(magic.nodeIds, ['wl-1', 'wl-2']);
      expect(magic.hint!.resolve('en'), 'Separate quota');
      expect(magic.remaining, 7 * 1024 * 1024 * 1024);
      expect(magic.isExhausted, isFalse);
    });

    test('toJson → fromJson сохраняет группу', () {
      final again = CabinetDashboard.fromJson(dashboard.toJson())!;
      expect(
        again.metrics.firstWhere((m) => m.id == 'magic').nodeIds,
        ['wl-1', 'wl-2'],
      );
    });

    test('hint сохраняется у любой плитки', () {
      final d = CabinetDashboard.fromJson({
        'metrics': [
          {'type': 'devices', 'used': 1, 'limit': 2, 'hint': 'H1'},
          {'type': 'text', 'value': 'v', 'hint': 'H2'},
        ],
      })!;
      expect(d.metrics.map((m) => m.hint?.resolve('ru')), ['H1', 'H2']);
    });
  });
}
