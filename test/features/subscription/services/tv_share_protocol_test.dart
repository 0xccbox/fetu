import 'dart:io';
import 'dart:typed_data';

import 'package:fetu/features/subscription/services/tv_share_protocol.dart';
import 'package:fetu/features/subscription/services/tv_share_transport.dart';
import 'package:fetu/features/subscription/widgets/tv_qr_receive_dialog.dart';
import 'package:fetu/features/subscription/widgets/tv_send_subscription_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  final sampleKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));

  group('TvShareProtocol', () {
    test('URI кодируется и парсится корректно', () {
      final endpoint = TvShareEndpoint(
        host: '192.168.1.42',
        port: 54321,
        key: sampleKey,
      );
      final encoded = endpoint.toUriString();
      final parsed = TvShareEndpoint.tryParse(encoded);

      expect(parsed, isNotNull);
      expect(parsed!.host, '192.168.1.42');
      expect(parsed.port, 54321);
      expect(parsed.key, sampleKey);
    });

    test('отклоняет некорректные QR-строки', () {
      expect(TvShareEndpoint.tryParse('https://example.com/sub'), isNull);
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

    test('шифрование и расшифровка кадра защищены тегом подлинности', () async {
      const url = 'https://subscriptions.example/sub/hk_secret123';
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
  });

  group('TvShareTransport', () {
    test(
        'локальный loopback-обмен передаёт ссылку на приёмник и закрывает порт',
        () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
      );
      addTearDown(receiver.close);

      final parsed = TvShareEndpoint.tryParse(receiver.qrPayload);
      expect(parsed, isNotNull);

      final waitFuture = receiver.waitForUrl();
      await TvShareSender.sendUrl(
        endpoint: parsed!,
        subscriptionUrl: 'https://subscriptions.example/sub/hk_tv_device',
      );

      expect(
        await waitFuture,
        'https://subscriptions.example/sub/hk_tv_device',
      );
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
          subscriptionUrl: 'https://subscriptions.example/sub/hk_tv_ok',
        );
        await receiver.waitForUrl();
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();

      expect(dialogResult, 'https://subscriptions.example/sub/hk_tv_ok');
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
        'https://subscriptions.example/sub/hk_new_tv',
      );
      await tester.tap(find.text('Отправить на ТВ'));
      await tester.pumpAndSettle();

      expect(sentUrl, 'https://subscriptions.example/sub/hk_new_tv');
      expect(sheetResult, isTrue);
    });
  });
}
