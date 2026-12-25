import 'dart:convert';
import 'dart:io';

import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/features/subscription/services/tv_share_protocol.dart';
import 'package:fetu/features/subscription/services/tv_share_transport.dart';
import 'package:fetu/features/subscription/widgets/tv_deep_link_coordinator.dart';
import 'package:fetu/features/subscription/widgets/tv_qr_receive_dialog.dart';
import 'package:fetu/features/subscription/widgets/tv_send_subscription_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  final sampleKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));

  group('TvShareProtocol', () {
    test('URI кодируется и парсится корректно (fetu:// и http://)', () {
      final endpoint = TvShareEndpoint(
        host: '192.168.1.42',
        port: 54321,
        key: sampleKey,
      );
      for (final encoded in [
        endpoint.toUriString(),
        'http://${endpoint.displayAddress}/tv?k=${endpoint.encodedKey}',
      ]) {
        final parsed = TvShareEndpoint.tryParse(encoded);
        expect(parsed, isNotNull);
        expect(parsed!.host, '192.168.1.42');
        expect(parsed.port, 54321);
        expect(parsed.key, sampleKey);
      }
    });

    test('отклоняет некорректные QR-строки', () {
      expect(TvShareEndpoint.tryParse('https://example.com/sub'), isNull);
      expect(
        TvShareEndpoint.tryParse(
          'http://192.168.1.1/tv?k=${base64UrlEncode(sampleKey)}',
        ),
        isNull,
      );
      expect(
        TvShareEndpoint.tryParse('fetu://tv?h=not-ip&p=5000&k=abc'),
        isNull,
      );
      expect(
        TvShareEndpoint.tryParse('fetu://tv?h=192.168.1.1&p=70000&k=abc'),
        isNull,
      );
      expect(
        TvShareEndpoint.tryParse('fetu://tv?h=192.168.1.1&p=5000&k=short'),
        isNull,
      );
    });

    test('старый HTTP QR с переполнением порта отклоняется без исключения', () {
      final key = base64UrlEncode(sampleKey);
      expect(
        TvShareEndpoint.tryParse(
          'http://192.168.1.1:9999999999999999999999/tv?k=$key',
        ),
        isNull,
      );
    });

    test('шифрование и расшифровка кадра защищены тегом подлинности', () async {
      const url = 'https://subscriptions.example/sub/sample-encrypted';
      final frame = await TvShareProtocol.encodeFrame(url, sampleKey);
      final payload = Uint8List.sublistView(frame, 4);

      expect(await TvShareProtocol.decodePayload(payload, sampleKey), url);

      // Чужой ключ не проходит проверку MAC.
      final wrongKey = Uint8List.fromList(List<int>.filled(32, 9));
      expect(await TvShareProtocol.decodePayload(payload, wrongKey), isNull);

      // Порча байта шифротекста отклоняется.
      final tampered = Uint8List.fromList(payload);
      tampered[tampered.length - 1] ^= 0xFF;
      expect(await TvShareProtocol.decodePayload(tampered, sampleKey), isNull);
    });

    test('отклоняет небезопасную схему URL внутри кадра', () async {
      expect(
        () => TvShareProtocol.encodeFrame(
          'ftp://insecure.example/sub',
          sampleKey,
        ),
        throwsFormatException,
      );
      expect(
        () => TvShareProtocol.encodeFrame('file:///etc/passwd', sampleKey),
        throwsFormatException,
      );
    });

    test('строгая проверка RFC1918, смешанный hs-список и emoji в имени', () {
      expect(TvShareEndpoint.isPrivateIpv4('10.0.0.1'), isTrue);
      expect(TvShareEndpoint.isPrivateIpv4('172.16.0.1'), isTrue);
      expect(TvShareEndpoint.isPrivateIpv4('172.31.255.254'), isTrue);
      expect(TvShareEndpoint.isPrivateIpv4('192.168.1.10'), isTrue);
      expect(TvShareEndpoint.isPrivateIpv4('127.0.0.1'), isFalse);
      expect(TvShareEndpoint.isPrivateIpv4('169.254.10.2'), isFalse);
      expect(TvShareEndpoint.isPrivateIpv4('0.0.0.0'), isFalse);
      expect(TvShareEndpoint.isPrivateIpv4('224.0.0.1'), isFalse);
      expect(TvShareEndpoint.isPrivateIpv4('192.168.01.1'), isFalse);

      final mixed = TvShareEndpoint(
        host: '192.168.1.2',
        hosts: const <String>['192.168.1.2', '8.8.8.8'],
        port: 45678,
        key: sampleKey,
        version: 2,
        deviceName: '${'🔐' * 20}TV',
      );
      expect(mixed.isPrivateNetwork, isFalse);
      expect(mixed.nonPrivateHosts, <String>['8.8.8.8']);
      expect(mixed.allHostsDisplay, contains('8.8.8.8'));
      final parsed = TvShareEndpoint.tryParse(mixed.toUriString());
      expect(parsed, isNotNull);
      expect(parsed!.deviceName.runes.length, lessThanOrEqualTo(32));
    });

    test('отбрасывает сотовые 10.x и деприоритизирует VPN-адаптеры', () {
      final ranked = TvShareReceiver.rankLanIpv4Candidates([
        (interfaceName: 'rmnet_data0', address: '10.123.45.67'),
        (interfaceName: 'fetu0', address: '10.0.0.2'),
        (interfaceName: 'wg0', address: '10.8.0.2'),
        (interfaceName: 'wlan0', address: '192.168.1.44'),
        (interfaceName: 'public0', address: '203.0.113.9'),
      ]);
      expect(ranked, isNot(contains('10.123.45.67')));
      expect(ranked, isNot(contains('203.0.113.9')));
      expect(ranked.first, '192.168.1.44');
    });

    test('приёмник v2 по умолчанию отклоняет устаревший кадр v1', () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
      );
      addTearDown(receiver.close);
      await expectLater(
        TvShareSender.sendUrl(
          endpoint: receiver.endpoint,
          subscriptionUrl: 'https://subscriptions.example/sub/v1-blocked',
        ),
        throwsA(
          isA<TvShareException>().having(
            (e) => e.kind,
            'kind',
            TvShareErrorKind.rejected,
          ),
        ),
      );
    });
  });

  group('TvShareTransport', () {
    test(
        'локальный loopback-обмен передаёт ссылку на приёмник и закрывает порт',
        () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
        allowLegacyV1: true,
      );
      addTearDown(receiver.close);

      expect(Uri.parse(receiver.qrPayload).scheme, 'fetu');
      final parsed = TvShareEndpoint.tryParse(receiver.qrPayload);
      expect(parsed, isNotNull);

      final waitFuture = receiver.waitForUrl();
      await TvShareSender.sendUrl(
        endpoint: parsed!,
        subscriptionUrl: 'https://subscriptions.example/sub/sample-device',
      );

      expect(
        await waitFuture,
        'https://subscriptions.example/sub/sample-device',
      );
    });

    test('выбирает реальный Wi-Fi/Ethernet интерфейс вместо виртуальных', () {
      final picked = TvShareReceiver.pickBestLanIpv4([
        (interfaceName: 'vEthernet (WSL)', address: '172.24.16.1'),
        (interfaceName: 'VirtualBox Host-Only', address: '192.168.56.1'),
        (interfaceName: 'Wi-Fi', address: '192.168.1.45'),
      ]);
      expect(picked, '192.168.1.45');
    });

    test('HTTP не публикует форму или ключ и не заменяет шифрованную передачу',
        () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        allowLegacyV1: true,
      );
      addTearDown(receiver.close);
      for (final method in ['GET', 'POST']) {
        final socket = await Socket.connect(
          receiver.endpoint.host,
          receiver.endpoint.port,
        );
        addTearDown(socket.destroy);
        socket.add(
          ascii.encode('$method /tv HTTP/1.1\r\nHost: localhost\r\n\r\n'),
        );
        await socket.flush();
        final response = await socket.first;
        expect(response, [TvShareProtocol.ackRejected]);
      }
      const url = 'https://subscriptions.example/sub/sample-device';
      await TvShareSender.sendUrl(
        endpoint: receiver.endpoint,
        subscriptionUrl: url,
      );
      expect(await receiver.waitForUrl(), url);
    });
  });

  group('TV QR UI', () {
    testWidgets('TvQrReceiveDialog рисует QR-код и отдаёт полученный URL',
        (tester) async {
      late TvShareReceiver receiver;
      String? dialogResult;

      await tester.runAsync(() async {
        receiver = await TvShareReceiver.start(
          resolveIp: () async => InternetAddress.loopbackIPv4.address,
          bindAddress: InternetAddress.loopbackIPv4,
          allowLegacyV1: true,
        );
      });
      addTearDown(receiver.close);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  dialogResult = await showTvQrReceiveDialog(
                    context,
                    starter: () async => receiver,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Ожидаем подписку с телефона…'), findsOneWidget);

      await tester.runAsync(() async {
        await TvShareSender.sendUrl(
          endpoint: receiver.endpoint,
          subscriptionUrl: 'https://subscriptions.example/sub/sample-qr',
        );
        await receiver.waitForUrl();
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();

      expect(dialogResult, 'https://subscriptions.example/sub/sample-qr');
    });

    testWidgets('TvSendSubscriptionSheet отправляет введённый ключ на ТВ',
        (tester) async {
      final endpoint = TvShareEndpoint(
        host: '192.168.1.50',
        port: 45678,
        key: sampleKey,
      );
      String? sentUrl;
      bool? sheetResult;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  sheetResult = await showTvSendSubscriptionSheet(
                    context,
                    endpoint: endpoint,
                    sender: ({
                      required endpoint,
                      required subscriptionUrl,
                    }) async {
                      sentUrl = subscriptionUrl;
                    },
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'https://subscriptions.example/sub/sample-send',
      );
      await tester.tap(find.text('Отправить на ТВ'));
      await tester.pumpAndSettle();

      expect(sentUrl, 'https://subscriptions.example/sub/sample-send');
      expect(sheetResult, isTrue);
    });

    testWidgets('TvDeepLinkCoordinator открывает шторку по fetu://tv deep-link',
        (tester) async {
      const channel = MethodChannel('test/deep_link');
      final endpoint = TvShareEndpoint(
        host: '192.168.1.50',
        port: 45678,
        key: sampleKey,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'consumePendingDeepLink') {
          return endpoint.toUriString();
        }
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final navKey = GlobalKey<NavigatorState>();
      final deepLinkChannel = DeepLinkChannel(channel: channel);
      final coordinator = TvDeepLinkCoordinator(
        channel: deepLinkChannel,
        navigatorKey: navKey,
      );
      addTearDown(() async {
        await coordinator.dispose();
        deepLinkChannel.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      await coordinator.start();
      await tester.pumpAndSettle();

      expect(find.byType(TvSendSubscriptionSheet), findsOneWidget);
      expect(find.text('Отправить на ТВ'), findsOneWidget);
    });
  });
}
