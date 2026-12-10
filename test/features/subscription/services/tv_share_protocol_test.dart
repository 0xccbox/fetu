import 'dart:convert';
import 'dart:io';

import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/features/subscription/services/tv_share_protocol.dart';
import 'package:fetu/features/subscription/services/tv_share_transport.dart';
import 'package:fetu/features/subscription/widgets/tv_deep_link_coordinator.dart';
import 'package:fetu/features/subscription/widgets/tv_qr_receive_dialog.dart';
import 'package:fetu/features/subscription/widgets/tv_send_subscription_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
        endpoint.toWebUriString(),
      ]) {
        final parsed = TvShareEndpoint.tryParse(encoded);
        expect(parsed, isNotNull);
        expect(parsed!.host, '192.168.1.42');
        expect(parsed.port, 54321);
        expect(parsed.key, sampleKey);
      }
      expect(endpoint.matchesKey(endpoint.encodedKey), isTrue);
      expect(endpoint.matchesKey('wrong'), isFalse);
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

    test('браузерный HTTP-обмен отдаёт страницу и принимает ссылку по POST',
        () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
      );
      addTearDown(receiver.close);

      final webUri = Uri.parse(receiver.qrPayload);
      final badGet = await _sendRawHttp(
        port: webUri.port,
        request: 'GET ${webUri.path}?k=bad HTTP/1.1\r\n'
            'Host: ${webUri.host}:${webUri.port}\r\n'
            'Connection: close\r\n\r\n',
      );
      expect(badGet.statusCode, 403);

      final getResp = await _sendRawHttp(
        port: webUri.port,
        request: 'GET ${webUri.path}?${webUri.query} HTTP/1.1\r\n'
            'Host: ${webUri.host}:${webUri.port}\r\n'
            'Accept-Language: ru-RU,ru;q=0.9\r\n'
            'Connection: close\r\n\r\n',
      );
      expect(getResp.statusCode, 200);
      expect(getResp.body, contains('Открыть в приложении Fetu'));
      expect(
        getResp.body,
        contains(receiver.endpoint.toUriString().replaceAll('&', '&amp;')),
      );

      final badBody =
          'k=${Uri.encodeQueryComponent(receiver.endpoint.encodedKey)}'
          '&url=${Uri.encodeQueryComponent('ftp://invalid.example/sub')}';
      final badPostResp = await _sendRawHttp(
        port: webUri.port,
        request: 'POST ${webUri.path} HTTP/1.1\r\n'
            'Host: ${webUri.host}:${webUri.port}\r\n'
            'Content-Type: application/x-www-form-urlencoded\r\n'
            'Content-Length: ${utf8.encode(badBody).length}\r\n'
            'Connection: close\r\n\r\n$badBody',
      );
      expect(badPostResp.statusCode, 400);

      final goodBody =
          'k=${Uri.encodeQueryComponent(receiver.endpoint.encodedKey)}'
          '&url=${Uri.encodeQueryComponent('https://subscriptions.example/sub/from-browser')}';
      final postResp = await _sendRawHttp(
        port: webUri.port,
        request: 'POST ${webUri.path} HTTP/1.1\r\n'
            'Host: ${webUri.host}:${webUri.port}\r\n'
            'Content-Type: application/x-www-form-urlencoded\r\n'
            'Content-Length: ${utf8.encode(goodBody).length}\r\n'
            'Connection: close\r\n\r\n$goodBody',
      );
      expect(postResp.statusCode, 200);
      expect(postResp.body, contains('Подписка отправлена'));
      expect(
        await receiver.waitForUrl(),
        'https://subscriptions.example/sub/from-browser',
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

Future<({int statusCode, String body})> _sendRawHttp({
  required int port,
  required String request,
}) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  try {
    socket.add(utf8.encode(request));
    await socket.flush();
    final bytes = <int>[];
    await for (final chunk in socket) {
      bytes.addAll(chunk);
    }
    final raw = utf8.decode(bytes, allowMalformed: true);
    final split = raw.indexOf('\r\n\r\n');
    final head = split >= 0 ? raw.substring(0, split) : raw;
    final body = split >= 0 ? raw.substring(split + 4) : '';
    final statusLine = head.split('\r\n').first;
    final statusCode = int.parse(statusLine.split(' ')[1]);
    return (statusCode: statusCode, body: body);
  } finally {
    await socket.close();
  }
}
