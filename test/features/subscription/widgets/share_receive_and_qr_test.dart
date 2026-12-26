import 'dart:async';
import 'dart:io';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/subscription/models/share_countries.dart';
import 'package:fetu/features/subscription/models/share_models.dart';
import 'package:fetu/features/subscription/services/lan_share_session.dart';
import 'package:fetu/features/subscription/services/subscription_storage_codec.dart';
import 'package:fetu/features/subscription/services/tv_share_transport.dart';
import 'package:fetu/features/subscription/widgets/share_country_preview.dart';
import 'package:fetu/features/subscription/widgets/share_pull_qr_dialog.dart';
import 'package:fetu/features/subscription/widgets/subscription_actions.dart';
import 'package:fetu/features/subscription/widgets/tv_qr_receive_dialog.dart';
import 'package:fetu/features/subscription/widgets/tv_send_subscription_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('share countries & backward compatibility', () {
    test('sanitizeShareCountries оставляет только уникальные ISO-2 коды', () {
      final result = sanitizeShareCountries([
        'de',
        '192.168.1.1',
        'NL',
        'DE',
        'germany',
        '',
        null,
        'fi',
        'lv',
        'jp',
        'us',
        'gb',
        'fr',
        'kz',
        'sg',
        'se',
        'no',
        'pl',
      ]);
      expect(result.length, 12);
      expect(result.first, 'DE');
      expect(result, containsAll(<String>['DE', 'NL', 'FI', 'LV']));
      expect(result, isNot(contains('192.168.1.1')));
    });

    test(
        'ShareItemPayload сохраняет и читает countries, совместим со старым JSON',
        () {
      const payload = ShareItemPayload(
        id: 'p1',
        name: 'Hisn Shield',
        url: 'https://hisnlink.lol/sub/token123',
        serverCount: 4,
        countries: <String>['DE', 'NL'],
      );
      final decoded = ShareItemPayload.tryFromJson(payload.toJson());
      expect(decoded, isNotNull);
      expect(decoded!.countries, <String>['DE', 'NL']);

      final legacy = ShareItemPayload.tryFromJson(<String, dynamic>{
        'id': 'p2',
        'name': 'Legacy',
        'url': 'https://example.com/sub/abc',
        'servers': 2,
      });
      expect(legacy, isNotNull);
      expect(legacy!.countries, isEmpty);
    });
  });

  group('confirmIncomingSubscriptionBatch', () {
    late DataDisclosurePreferences prefs;

    setUp(() async {
      prefs = DataDisclosurePreferences(TestStorage());
      await prefs.initialize();
      await prefs.accept(DataDisclosure.subscription);
      sl.registerSingleton<DataDisclosurePreferences>(prefs);
    });

    tearDown(() async {
      await sl.unregister<DataDisclosurePreferences>();
    });

    testWidgets(
        'скрывает обычный домен, показывает имя и страны; предупреждает о подделке',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => confirmIncomingSubscriptionBatch(
                      context,
                      sourceLabel: 'Телефон',
                      items: const [
                        ShareItemPayload(
                          id: 'ok',
                          name: 'Hisn Shield',
                          url: 'https://hisnlink.lol/sub/test',
                          serverCount: 4,
                          countries: ['DE', 'NL'],
                        ),
                      ],
                    ),
                    child: const Text('open-normal'),
                  ),
                  TextButton(
                    onPressed: () => confirmIncomingSubscriptionBatch(
                      context,
                      sourceLabel: 'Телефон',
                      items: const [
                        ShareItemPayload(
                          id: 'bad',
                          name: 'Fake',
                          url: 'https://xn--pple-43d.com/sub/test',
                          serverCount: 1,
                        ),
                      ],
                    ),
                    child: const Text('open-lookalike'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open-normal'));
      await tester.pumpAndSettle();
      expect(find.text('Hisn Shield'), findsOneWidget);
      expect(find.text('Германия'), findsOneWidget);
      expect(find.text('Нидерланды'), findsOneWidget);
      expect(find.textContaining('hisnlink.lol'), findsNothing);
      expect(find.textContaining('https://'), findsNothing);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('open-lookalike'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Подозрительный домен'), findsOneWidget);
      expect(find.textContaining('xn--pple-43d.com'), findsOneWidget);
    });
  });

  group('device-aware send sheet & compact QR dialogs', () {
    testWidgets('шторка отправки показывает заголовок для компьютера',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showTvSendSubscriptionSheet(
                  context,
                  sessionConnector: () =>
                      Completer<EncryptedShareSession>().future,
                  nearbyDevice: NearbyShareDevice(
                    sessionId: 's1',
                    name: 'Компьютер',
                    kind: ShareDeviceKind.desktop,
                    role: ShareDeviceRole.receive,
                    hosts: const ['192.168.1.25'],
                    port: 45455,
                    lastSeenAt: DateTime.now(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pump();
      expect(find.text('Отправить на компьютер'), findsOneWidget);
      expect(find.text('Отправить на телевизор'), findsNothing);
      expect(find.textContaining('Свободно мест'), findsNothing);
      expect(find.textContaining('Выдать отдельный ключ'), findsNothing);
      expect(find.textContaining('Отправить другую ссылку'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('QR-диалоги помещаются горизонтально на экране ТВ 1280×720',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      late TvShareReceiver rx1;
      late TvShareReceiver rx2;
      await tester.runAsync(() async {
        rx1 = await TvShareReceiver.start(
          resolveIp: () async => InternetAddress.loopbackIPv4.address,
          bindAddress: InternetAddress.loopbackIPv4,
        );
        rx2 = await TvShareReceiver.start(
          resolveIp: () async => InternetAddress.loopbackIPv4.address,
          bindAddress: InternetAddress.loopbackIPv4,
        );
      });
      addTearDown(rx1.close);
      addTearDown(rx2.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => showTvQrReceiveDialog(
                      context,
                      starter: () async => rx1,
                    ),
                    child: const Text('open-rx'),
                  ),
                  TextButton(
                    onPressed: () => showSharePullQrDialog(
                      context,
                      items: const [
                        ShareItemPayload(
                          id: 'p1',
                          name: 'Hisn Shield',
                          url: 'https://hisnlink.lol/sub/test',
                          serverCount: 4,
                        ),
                      ],
                      starter: () async => rx2,
                    ),
                    child: const Text('open-pull'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open-rx'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(QrImageView), findsOneWidget);
      final rxQrRect = tester.getRect(find.byType(QrImageView));
      final rxTitleRect = tester.getRect(find.text('Принять с телефона по QR'));
      expect(rxQrRect.right, lessThan(rxTitleRect.left));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('open-pull'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(QrImageView), findsOneWidget);
      final pullQrRect = tester.getRect(find.byType(QrImageView));
      final pullTitleRect = tester.getRect(find.text('Раздача подписок'));
      expect(pullQrRect.right, lessThan(pullTitleRect.left));
      expect(tester.takeException(), isNull);
    });
  });

  group('readRawWithRetry', () {
    setUp(() => CoreEventLog.instance.resetAll());

    test('успешно восстанавливается со второй попытки после таймаута',
        () async {
      var calls = 0;
      final storage = _FlakyStorage(() async {
        calls++;
        if (calls == 1) throw TimeoutException('slow keystore');
        return '{"raw":"ok"}';
      });
      final value = await SubscriptionStorageCodec.readRawWithRetry(
        storage,
        key: 'k',
      );
      expect(value, '{"raw":"ok"}');
      expect(calls, 2);
      expect(CoreEventLog.instance.entries, isEmpty);
    });

    test('пишет обезличенный код при повторном таймауте', () async {
      final storage = _FlakyStorage(() async {
        throw TimeoutException('secret-path-do-not-log');
      });
      await expectLater(
        SubscriptionStorageCodec.readRawWithRetry(storage, key: 'k'),
        throwsA(isA<TimeoutException>()),
      );
      expect(
        CoreEventLog.instance.entries.map((e) => e.message),
        contains('subscription_read_timeout'),
      );
      expect(
        CoreEventLog.instance.entries.every(
          (e) => !e.message.contains('secret-path'),
        ),
        isTrue,
      );
    });

    test('пишет subscription_read_failed при не-таймаут ошибке', () async {
      final storage = _FlakyStorage(() async {
        throw StateError('keystore-unavailable');
      });
      await expectLater(
        SubscriptionStorageCodec.readRawWithRetry(storage, key: 'k'),
        throwsA(isA<StateError>()),
      );
      expect(
        CoreEventLog.instance.entries.map((e) => e.message),
        contains('subscription_read_failed'),
      );
    });
  });

  group('ShareCountryPreview', () {
    testWidgets('узкий экран 320px и RTL (ar): +N без переполнения',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShareCountryPreview(
                  countries: ['DE', 'NL', 'FI', 'LV', 'JP'],
                  serverCount: 5,
                ),
                ShareCountryPreview(
                  countries: [],
                  serverCount: 3,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('+2'), findsOneWidget);
      final plusDir = Directionality.of(tester.element(find.text('+2')));
      expect(plusDir, TextDirection.ltr);
      expect(tester.takeException(), isNull);
    });
  });
}

class _FlakyStorage extends TestStorage {
  _FlakyStorage(this._onRead);

  final Future<String?> Function() _onRead;

  @override
  Future<String?> read({required String key}) => _onRead();
}
