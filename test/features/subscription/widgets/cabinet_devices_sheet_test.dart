import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fetu/features/subscription/models/cabinet_api_config.dart';
import 'package:fetu/features/subscription/services/cabinet_api_client.dart';
import 'package:fetu/features/subscription/widgets/dashboard/cabinet_devices_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Response<String> _resp(int status, Object body) => Response<String>(
      requestOptions: RequestOptions(),
      statusCode: status,
      data: jsonEncode(body),
    );

void main() {
  const subUrl = 'https://sub.myvpn.example/sub/tok_ABCDEFGH12345678';
  final config = CabinetApiConfig.fromJson({
    'base_url': 'https://sub.myvpn.example/cabinet/v1',
    'capabilities': [
      'devices.list',
      'devices.rename',
      'devices.remove',
      'devices.issue',
    ],
  })!;

  testWidgets('замена устройства при заполненном тарифе', (tester) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final issueBodies = <Map<String, dynamic>>[];
    final client = CabinetApiClient.create(
      config: config,
      subscriptionUrl: subUrl,
      http: (method, url, headers, body) async {
        if (url.path.endsWith('/devices/issue')) {
          final map = body! as Map<String, dynamic>;
          issueBodies.add(map);
          if (!map.containsKey('replace_device_id')) {
            return _resp(409, {'error': 'no_free_slot'});
          }
          return _resp(200, {
            'subscription_url': 'https://sub.myvpn.example/sub/new_key_123456',
          });
        }
        return _resp(200, {
          'limit': 2,
          'devices': [
            {'id': 'me', 'name': 'Мой телефон', 'current': true},
            {'id': 'tv1', 'name': 'Старый ТВ', 'kind': 'tv'},
          ],
        });
      },
    )!;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showCabinetDevicesSheet(
              context,
              client: client,
              config: config,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Старый ТВ'), findsOneWidget);

    await tester.tap(find.text('Добавить устройство'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Новый ТВ');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    // Предлагается выбрать устройство для замены; текущее в списке отсутствует.
    expect(find.textContaining('Выберите устройство'), findsOneWidget);
    expect(find.text('Мой телефон'), findsOneWidget); // только в списке шторки
    await tester.tap(find.text('Старый ТВ').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Заменить'));
    await tester.pumpAndSettle();

    expect(issueBodies, hasLength(2));
    expect(issueBodies.last['replace_device_id'], 'tv1');
    expect(find.text('Ключ создан'), findsOneWidget);
  });
}
