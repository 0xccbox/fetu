import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fetu/core/constants/cabinet_constants.dart';
import 'package:fetu/features/subscription/controllers/cabinet_settings_controller.dart';
import 'package:fetu/features/subscription/models/cabinet_api_config.dart';
import 'package:fetu/features/subscription/models/cabinet_settings.dart';
import 'package:fetu/features/subscription/services/cabinet_api_client.dart';
import 'package:flutter_test/flutter_test.dart';

Response<String> _resp(int status, Object? body) => Response<String>(
      requestOptions: RequestOptions(),
      statusCode: status,
      data: body == null ? '' : jsonEncode(body),
    );

const _subUrl = 'https://sub.myvpn.example/sub/abcdefghjkmn2p';

Map<String, dynamic> _settingsBody({Object? protection}) => {
      'device': {'id': '1', 'name': 'Мой телефон', 'kind': 'phone'},
      'policy_version': 4,
      'protection': protection,
      'traffic_mode': 'smart',
      'strict_dns': false,
      'protection_available': true,
      'protection_managed': false,
      'max_exception_domains': 500,
    };

Map<String, dynamic> _catalogBody() => {
      'available': true,
      'managed': false,
      'catalog': {
        'revision': '2026-12-30',
        'presets': [
          {
            'id': 'standard',
            'name': 'Базовая',
            'description': 'Реклама и трекеры',
            'risk': 'low',
            'lists': ['hagezi_normal', 'malware'],
            'recommended': true,
          },
          {
            'id': 'family',
            'name': 'Семейная',
            'description': 'Для детей',
            'lists': ['hagezi_normal', 'malware', 'adult'],
            'child': true,
          },
        ],
        'lists': [
          {
            'id': 'hagezi_normal',
            'name': 'HaGeZi Normal',
            'category': 'ads',
            'default_on': true,
            'entries': 100,
          },
          {
            'id': 'malware',
            'name': 'Malware',
            'category': 'malware',
            'mandatory': true,
          },
          {
            'id': 'adult',
            'name': 'Adult',
            'category': 'adult',
            'risk': 'medium',
            'aggressive_default': true,
          },
        ],
      },
    };

void main() {
  final config = CabinetApiConfig.fromJson({
    'base_url': 'https://sub.myvpn.example/cabinet/v1',
    'capabilities': [
      'devices.list',
      'devices.settings',
      'protection.catalog',
    ],
  })!;

  group('ProtectionSettings', () {
    final catalog = ProtectionCatalog.fromJson(
      _catalogBody()['catalog'] as Map<String, dynamic>,
    );

    test('разбор защиты из ответа settings', () {
      final s = ProtectionSettings.fromJson({
        'preset': 'standard',
        'lists': ['hagezi_normal', 'malware'],
        'lists_set': true,
        'ads_level': 'normal',
        'child': false,
        'allow_domains': ['Example.COM', '+.shop.example', 'bad domain', 'x'],
        'block_domains': ['ads.example.org'],
      })!;
      expect(s.preset, 'standard');
      expect(s.lists, ['hagezi_normal', 'malware']);
      expect(s.listsSet, isTrue);
      expect(s.allowDomains, ['example.com', 'shop.example']);
      expect(s.blockDomains, ['ads.example.org']);
      expect(ProtectionSettings.fromJson(null), isNull);
    });

    test('эффективные списки по умолчанию: обязательные и default_on', () {
      const s = ProtectionSettings();
      expect(s.effectiveLists(catalog), ['hagezi_normal', 'malware']);
      expect(s.isConfigured, isFalse);
    });

    test('пресет применяется и сохраняет домены-исключения', () {
      const current = ProtectionSettings(
        preset: 'standard',
        lists: ['hagezi_normal', 'malware'],
        listsSet: true,
        allowDomains: ['keep.example'],
      );
      final next = current.withPreset('family', catalog);
      expect(next.preset, 'family');
      expect(next.listsSet, isTrue);
      expect(next.child, isTrue);
      expect(next.lists, ['adult', 'hagezi_normal', 'malware']);
      expect(next.allowDomains, ['keep.example']);
      expect(next.adsLevel, 'aggressive');
    });

    test('переключение списка пересчитывает пресет и ads_level', () {
      final base = const ProtectionSettings(
        preset: 'standard',
        lists: ['hagezi_normal', 'malware'],
        listsSet: true,
      ).toggleList('adult', catalog);
      expect(base.lists, ['adult', 'hagezi_normal', 'malware']);
      expect(base.preset, 'family');
      expect(base.child, isTrue);
      expect(base.adsLevel, 'aggressive');
      final back = base.toggleList('adult', catalog);
      expect(back.preset, 'standard');
      expect(back.child, isFalse);
      expect(back.adsLevel, 'normal');
    });

    test('toJson отдаёт только поля настроек', () {
      const s = ProtectionSettings(
        preset: 'standard',
        lists: ['a'],
        listsSet: true,
        adsLevel: 'normal',
        allowDomains: ['x.example'],
      );
      expect(s.toJson()['preset'], 'standard');
      expect(s.toJson()['lists_set'], isTrue);
      expect(s.toJson()['allow_domains'], ['x.example']);
      expect(s.toJson().containsKey('device'), isFalse);
    });
  });

  group('CabinetSettings API', () {
    late List<Map<String, Object?>> calls;

    CabinetApiClient clientWith(Object? Function(Response<String>?) next) {
      calls = [];
      return CabinetApiClient.create(
        config: config,
        subscriptionUrl: _subUrl,
        http: (method, url, headers, body) async {
          final r = next(null);
          calls.add({
            'method': method,
            'path': url.path,
            'auth': headers['Authorization'],
            'body': body,
          });
          return r is Response<String> ? r : _resp(200, r);
        },
      )!;
    }

    test('getDeviceSettings читает защиту, режим и строгий DNS', () async {
      final client = clientWith(
        (_) => _settingsBody(
          protection: {
            'preset': 'standard',
            'lists': ['hagezi_normal', 'malware'],
            'lists_set': true,
            'ads_level': 'normal',
            'child': false,
            'allow_domains': <String>[],
            'block_domains': <String>[],
          },
        ),
      );
      final s = await client.getDeviceSettings('1');
      expect(calls.single['method'], 'GET');
      expect(calls.single['path'], '/cabinet/v1/devices/1/settings');
      expect(calls.single['auth'], 'Bearer abcdefghjkmn2p');
      expect(s.device.name, 'Мой телефон');
      expect(s.trafficMode, 'smart');
      expect(s.strictDns, isFalse);
      expect(s.protectionAvailable, isTrue);
      expect(s.protection?.preset, 'standard');
      expect(s.policyVersion, 4);
    });

    test('updateDeviceSettings шлёт PATCH только с переданными полями',
        () async {
      final client = clientWith((_) => _settingsBody());
      const protection = ProtectionSettings(
        preset: 'standard',
        lists: ['hagezi_normal', 'malware'],
        listsSet: true,
      );
      await client.updateDeviceSettings(
        '1',
        protection: protection,
        strictDns: true,
      );
      final call = calls.single;
      expect(call['method'], 'PATCH');
      expect(call['path'], '/cabinet/v1/devices/1/settings');
      final body = call['body'] as Map<String, dynamic>;
      expect(body['protection'], protection.toJson());
      expect(body['strict_dns'], isTrue);
      expect(body.containsKey('traffic_mode'), isFalse);
    });

    test('updateDeviceSettings без полей не ходит в сеть', () async {
      final client = clientWith((_) => _settingsBody());
      await expectLater(
        client.updateDeviceSettings('1'),
        throwsA(isA<CabinetApiException>()),
      );
      expect(calls, isEmpty);
    });

    test('protectionCatalog разбирает каталог', () async {
      final client = clientWith((_) => _catalogBody());
      final cat = await client.protectionCatalog();
      expect(calls.single['path'], '/cabinet/v1/protection/catalog');
      expect(cat.available, isTrue);
      expect(cat.managed, isFalse);
      expect(cat.catalog?.presets.map((p) => p.id), ['standard', 'family']);
      expect(cat.catalog?.lists[1].mandatory, isTrue);
    });

    test('ошибки защиты классифицируются по коду ответа', () async {
      final managed = clientWith(
        (_) => _resp(403, {'error': 'protection_managed_by_admin'}),
      );
      await expectLater(
        managed.updateDeviceSettings('1', strictDns: true),
        throwsA(
          isA<CabinetApiException>().having(
            (e) => e.failure,
            'failure',
            CabinetApiFailure.managedByAdmin,
          ),
        ),
      );
      final list = clientWith(
        (_) => _resp(403, {'error': 'protection_list_not_allowed'}),
      );
      await expectLater(
        list.updateDeviceSettings('1', strictDns: true),
        throwsA(
          isA<CabinetApiException>().having(
            (e) => e.failure,
            'failure',
            CabinetApiFailure.listNotAllowed,
          ),
        ),
      );
    });
  });

  group('CabinetSettingsController', () {
    test('загрузка, выбор пресета, сохранение и смена режимов', () async {
      final client = CabinetApiClient.create(
        config: config,
        subscriptionUrl: _subUrl,
        http: (method, url, headers, body) async {
          if (method == 'GET' && url.path.endsWith('/catalog')) {
            return _resp(200, _catalogBody());
          }
          if (method == 'PATCH') {
            final b = body as Map<String, dynamic>;
            final cur = _settingsBody(
              protection: {
                'preset': 'standard',
                'lists': ['hagezi_normal', 'malware'],
                'lists_set': true,
                'ads_level': 'normal',
                'child': false,
                'allow_domains': <String>[],
                'block_domains': <String>[],
              },
            );
            if (b.containsKey('traffic_mode')) {
              cur['traffic_mode'] = b['traffic_mode'];
            }
            if (b.containsKey('strict_dns')) {
              cur['strict_dns'] = b['strict_dns'];
            }
            if (b.containsKey('protection')) {
              cur['protection'] = b['protection'];
            }
            return _resp(200, cur);
          }
          return _resp(
            200,
            _settingsBody(
              protection: {
                'preset': 'standard',
                'lists': ['hagezi_normal', 'malware'],
                'lists_set': true,
                'ads_level': 'normal',
                'child': false,
                'allow_domains': <String>[],
                'block_domains': <String>[],
              },
            ),
          );
        },
      )!;
      final c = CabinetSettingsController(client, deviceId: '1');
      await c.load();
      expect(c.settings?.device.name, 'Мой телефон');
      expect(c.catalog?.presets.length, 2);
      expect(c.hasDraftChanges, isFalse);

      c.selectPreset('family');
      expect(c.hasDraftChanges, isTrue);
      expect(c.draft?.preset, 'family');
      c.discardDraft();
      expect(c.hasDraftChanges, isFalse);

      c.selectPreset('family');
      await c.saveProtection();
      expect(c.hasDraftChanges, isFalse);
      expect(c.settings?.protection?.preset, 'family');
      expect(c.settings?.protection?.child, isTrue);

      await c.setTrafficMode('full');
      expect(c.settings?.trafficMode, 'full');
      await c.setStrictDns(true);
      expect(c.settings?.strictDns, isTrue);
      c.dispose();
    });

    test('ошибка сохранения сохраняет черновик', () async {
      final client = CabinetApiClient.create(
        config: config,
        subscriptionUrl: _subUrl,
        http: (method, url, headers, body) async {
          if (method == 'PATCH') {
            return _resp(403, {'error': 'protection_list_not_allowed'});
          }
          if (url.path.endsWith('/catalog')) {
            return _resp(200, _catalogBody());
          }
          return _resp(200, _settingsBody());
        },
      )!;
      final c = CabinetSettingsController(client, deviceId: '1');
      await c.load();
      c.selectPreset('standard');
      await c.saveProtection();
      expect(c.failure, CabinetApiFailure.listNotAllowed);
      expect(c.hasDraftChanges, isTrue);
      c.dispose();
    });

    test('каталог недоступен — настройки всё равно загружены', () async {
      final client = CabinetApiClient.create(
        config: config,
        subscriptionUrl: _subUrl,
        http: (method, url, headers, body) async {
          if (url.path.endsWith('/catalog')) return _resp(404, null);
          return _resp(200, _settingsBody());
        },
      )!;
      final c = CabinetSettingsController(client, deviceId: '1');
      await c.load();
      expect(c.settings, isNotNull);
      expect(c.catalog, isNull);
      expect(c.failure, isNull);
      c.dispose();
    });
  });

  test('новые возможности принимаются только из белого списка', () {
    final cfg = CabinetApiConfig.fromJson({
      'base_url': 'https://sub.myvpn.example/cabinet/v1',
      'capabilities': ['devices.settings', 'protection.catalog', 'evil.thing'],
    })!;
    expect(cfg.canManageSettings, isTrue);
    expect(cfg.canReadProtectionCatalog, isTrue);
    expect(cfg.capabilities, {'devices.settings', 'protection.catalog'});
    expect(CabinetConstants.capabilities.contains('devices.settings'), isTrue);
  });
}
