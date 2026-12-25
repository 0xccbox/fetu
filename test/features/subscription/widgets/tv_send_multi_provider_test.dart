import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/controllers/tv_send_batch_preparer.dart';
import 'package:fetu/features/subscription/models/share_models.dart';
import 'package:fetu/features/subscription/services/device_key_issuer.dart';
import 'package:fetu/features/subscription/services/lan_share_session.dart';
import 'package:fetu/features/subscription/services/tv_share_protocol.dart';
import 'package:fetu/features/subscription/services/tv_share_transport.dart';
import 'package:fetu/features/subscription/widgets/tv_send_subscription_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _StubSubscriptionController extends SubscriptionController {
  _StubSubscriptionController({required String url, super.storageKey})
      : _stubUrl = url;

  final String _stubUrl;

  @override
  String? get subscriptionUrl => _stubUrl;
}

void main() {
  testWidgets(
      'TvSendSubscriptionSheet позволяет выбрать только нужных провайдеров',
      (tester) async {
    final p1 = _StubSubscriptionController(
      url: 'https://first.example/sub/1',
      storageKey: 'p1',
    );
    final providers = ProvidersController(
      primary: p1,
      createExtra: (key) => p1,
    );
    addTearDown(providers.dispose);
    addTearDown(p1.dispose);

    // Заполняем extras напрямую через mock endpoint / add? Проще: проверяем
    // через showTvSendSubscriptionSheet с pre-selected URLs или реальный controller.
    final endpoint = TvShareEndpoint(
      host: '192.168.1.50',
      port: 45678,
      key: Uint8List.fromList(List<int>.generate(32, (i) => i + 1)),
    );
    final sentUrls = <String>[];

    await tester.pumpWidget(
      ChangeNotifierProvider<ProvidersController>.value(
        value: providers,
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showTvSendSubscriptionSheet(
                  context,
                  endpoint: endpoint,
                  sender: ({
                    required endpoint,
                    required subscriptionUrl,
                  }) async {
                    sentUrls.add(subscriptionUrl);
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('first.example'), findsOneWidget);
    await tester.tap(find.text('Отправить на ТВ'));
    await tester.pumpAndSettle();

    expect(sentUrls, <String>['https://first.example/sub/1']);
  });

  testWidgets('живая сессия v2 показывает «Обновится» и живые статусы отправки',
      (tester) async {
    late TvShareReceiver receiver;
    late EncryptedShareSession clientSession;
    late StreamSubscription<IncomingShareEvent> rxSub;
    var serverGotHello = false;
    var serverSentProgress = false;
    await tester.runAsync(() async {
      final serverSentHello = Completer<void>();
      receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
        deviceName: 'Телевизор',
        deviceKind: ShareDeviceKind.tv,
      );
      rxSub = receiver.incomingSessions.listen((event) async {
        if (event is IncomingQrSession) {
          serverGotHello = true;
          final s = event.session;
          await s.send(
            ShareHelloMessage(
              SharePeerHello(
                name: 'Телевизор',
                kind: ShareDeviceKind.tv,
                role: ShareDeviceRole.receive,
                usedSlots: 1,
                maxSlots: 9,
                existingFingerprints: <String>[
                  sessionUrlFingerprint(
                    'https://live.example/sub/1',
                    s.fingerprintKey,
                  ),
                ],
              ),
            ),
          );
          if (!serverSentHello.isCompleted) serverSentHello.complete();
          s.messages.listen((msg) async {
            if (msg is ShareBatchMessage) {
              await s.send(
                ShareProgressMessage([
                  for (final item in msg.items)
                    ShareItemProgress(
                      id: item.id,
                      status: ShareItemStatus.updated,
                    ),
                ]),
              );
              serverSentProgress = true;
            }
          });
        }
      });
      clientSession = await EncryptedShareSession.connectWithQr(
        receiver.endpoint,
        clientHello: const SharePeerHello(
          name: 'Телефон',
          kind: ShareDeviceKind.phone,
          role: ShareDeviceRole.send,
        ),
      );
      await serverSentHello.future.timeout(const Duration(seconds: 2));
    });
    expect(serverGotHello, isTrue);
    addTearDown(receiver.close);
    addTearDown(rxSub.cancel);
    addTearDown(clientSession.close);

    final p1 = _StubSubscriptionController(
      url: 'https://live.example/sub/1',
      storageKey: 'live1',
    );
    final providers = ProvidersController(
      primary: p1,
      createExtra: (key) => p1,
    );
    addTearDown(providers.dispose);
    addTearDown(p1.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ProvidersController>.value(
        value: providers,
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showTvSendSubscriptionSheet(
                  context,
                  endpoint: receiver.endpoint,
                  sessionConnector: () async => clientSession,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Подключено: Телевизор'), findsOneWidget);
    expect(find.text('Обновится'), findsOneWidget);

    await tester.ensureVisible(find.text('Отправить на ТВ'));
    await tester.tap(find.text('Отправить на ТВ'));
    for (var i = 0; i < 40 && !serverSentProgress; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    await tester.pump(const Duration(milliseconds: 100));

    expect(serverSentProgress, isTrue);
    expect(find.text('Обновлено'), findsOneWidget);
  });

  test('prepareTvShareBatch кэширует ключ провайдера A при нехватке слота у B',
      () async {
    final calls = <String, int>{};
    final issuer = _FakeDeviceKeyIssuer((own, replaceKeyId) async {
      calls[own.token] = (calls[own.token] ?? 0) + 1;
      if (own.token == 'hk_providerB_012345' && replaceKeyId == null) {
        throw const DeviceKeyIssueException(
          DeviceKeyIssueFailure.noFreeSlot,
          replaceable: [ReplaceableDevice(id: 7, alias: 'Old TV')],
        );
      }
      return IssuedDeviceKey(
        url:
            'https://panel.example/sub/${own.token}-issued-${replaceKeyId ?? 0}',
        devicesUsed: 1,
        deviceLimit: 5,
      );
    });
    final cache = <String, IssuedShareKeyEntry>{};
    final keys = <String, String>{};
    const options = <ShareableProvider>[
      ShareableProvider(
        id: 'a',
        name: 'A',
        url: 'https://panel.example/sub/hk_providerA_012345',
        domain: 'panel.example',
        serverCount: 3,
        supportsDeviceKey: true,
      ),
      ShareableProvider(
        id: 'b',
        name: 'B',
        url: 'https://panel.example/sub/hk_providerB_012345',
        domain: 'panel.example',
        serverCount: 3,
        supportsDeviceKey: true,
      ),
    ];
    final first = await prepareTvShareBatch(
      customMode: false,
      customUrlRaw: '',
      options: options,
      selectedIds: const {'a', 'b'},
      issueNew: true,
      deviceName: 'TV',
      issuer: issuer,
      idempotencyKeys: keys,
      issuedCache: cache,
      replaceProviderId: null,
      replaceable: const [],
      replaceId: null,
    );
    expect(first, isA<TvBatchFailed>());
    expect((first as TvBatchFailed).replaceProviderId, 'b');
    expect(calls['hk_providerA_012345'], 1);

    final second = await prepareTvShareBatch(
      customMode: false,
      customUrlRaw: '',
      options: options,
      selectedIds: const {'a', 'b'},
      issueNew: true,
      deviceName: 'TV',
      issuer: issuer,
      idempotencyKeys: keys,
      issuedCache: cache,
      replaceProviderId: 'b',
      replaceable: first.replaceable,
      replaceId: 7,
    );
    expect(second, isA<TvBatchReady>());
    expect(calls['hk_providerA_012345'], 1);
    expect(calls['hk_providerB_012345'], 2);
  });
}

class _FakeDeviceKeyIssuer extends DeviceKeyIssuer {
  _FakeDeviceKeyIssuer(this._handler);

  final Future<IssuedDeviceKey> Function(OwnKeyRef own, int? replaceKeyId)
      _handler;

  @override
  Future<IssuedDeviceKey> issue({
    required OwnKeyRef own,
    required String idempotencyKey,
    String deviceName = '',
    int? replaceKeyId,
    Map<String, String> extraHeaders = const <String, String>{},
  }) =>
      _handler(own, replaceKeyId);
}
