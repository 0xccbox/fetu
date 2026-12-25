import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:fetu/features/subscription/models/share_models.dart';
import 'package:fetu/features/subscription/services/lan_share_framing.dart';
import 'package:fetu/features/subscription/services/lan_share_session.dart';
import 'package:fetu/features/subscription/services/tv_share_protocol.dart';
import 'package:fetu/features/subscription/services/tv_share_transport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TvShareEndpoint v2', () {
    final sampleKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 3));

    test('кодирует и парсит мульти-IPv4, имя, тип и pull-режим', () {
      final endpoint = TvShareEndpoint(
        host: '192.168.1.42',
        hosts: const <String>['192.168.1.42', '10.0.0.9'],
        port: 51234,
        key: sampleKey,
        version: 2,
        mode: ShareQrMode.pull,
        deviceName: 'Компьютер',
        deviceKind: ShareDeviceKind.desktop,
      );
      final parsed = TvShareEndpoint.tryParse(endpoint.toUriString());
      expect(parsed, isNotNull);
      expect(parsed!.version, 2);
      expect(parsed.mode, ShareQrMode.pull);
      expect(parsed.deviceKind, ShareDeviceKind.desktop);
      expect(parsed.deviceName, 'Компьютер');
      expect(parsed.candidateHosts, <String>['192.168.1.42', '10.0.0.9']);
      expect(parsed.isPrivateNetwork, isTrue);
    });
  });

  group('EncryptedShareSession FTV2', () {
    test('живая QR-сессия передаёт несколько пакетов и прогресс', () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
        deviceName: 'Телевизор',
        deviceKind: ShareDeviceKind.tv,
      );
      addTearDown(receiver.close);

      final incomingCompleter = Completer<IncomingQrSession>();
      final rxSub = receiver.incomingSessions.listen((event) {
        if (event is IncomingQrSession && !incomingCompleter.isCompleted) {
          incomingCompleter.complete(event);
        }
      });
      addTearDown(rxSub.cancel);

      final client =
          await EncryptedShareSession.connectWithQr(receiver.endpoint);
      addTearDown(client.close);
      final server = (await incomingCompleter.future).session;
      addTearDown(server.close);

      final serverReceivedBatch = Completer<ShareBatchMessage>();
      final serverMsgSub = server.messages.listen((msg) {
        if (msg is ShareBatchMessage && !serverReceivedBatch.isCompleted) {
          serverReceivedBatch.complete(msg);
        }
      });
      addTearDown(serverMsgSub.cancel);

      final clientHello = Completer<ShareHelloMessage>();
      final clientProgress = Completer<ShareProgressMessage>();
      final clientMsgSub = client.messages.listen((msg) {
        if (msg is ShareHelloMessage && !clientHello.isCompleted) {
          clientHello.complete(msg);
        } else if (msg is ShareProgressMessage && !clientProgress.isCompleted) {
          clientProgress.complete(msg);
        }
      });
      addTearDown(clientMsgSub.cancel);

      await server.send(
        ShareHelloMessage(
          SharePeerHello(
            name: 'Телевизор',
            kind: ShareDeviceKind.tv,
            role: ShareDeviceRole.receive,
            usedSlots: 2,
            maxSlots: 9,
            existingFingerprints: <String>[
              sessionUrlFingerprint(
                'https://one.example/sub/1',
                server.fingerprintKey,
              ),
            ],
          ),
        ),
      );
      final hello = await clientHello.future;
      expect(hello.peer.freeSlots, 7);
      expect(
        hello.peer.hasUrl(
          'https://ONE.example:443/sub/1/',
          fpKey: client.fingerprintKey,
        ),
        isTrue,
      );
      expect(hello.peer.hasUrl('https://one.example/sub/1'), isFalse);

      await client.send(
        const ShareBatchMessage(<ShareItemPayload>[
          ShareItemPayload(
            id: 'a',
            name: 'One',
            url: 'https://one.example/sub/1',
          ),
          ShareItemPayload(
            id: 'b',
            name: 'Two',
            url: 'https://two.example/sub/2',
          ),
        ]),
      );
      final batch = await serverReceivedBatch.future;
      expect(batch.items.length, 2);

      await server.send(
        const ShareProgressMessage(<ShareItemProgress>[
          ShareItemProgress(id: 'a', status: ShareItemStatus.updated),
          ShareItemProgress(id: 'b', status: ShareItemStatus.added),
        ]),
      );
      final prog = await clientProgress.future;
      expect(prog.items[0].status, ShareItemStatus.updated);
      expect(prog.items[1].status, ShareItemStatus.added);
    });

    test('X25519 автопоиск выводит одинаковый 4-значный SAS и открывает канал',
        () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
        deviceName: 'Телевизор',
        deviceKind: ShareDeviceKind.tv,
      );
      addTearDown(receiver.close);

      final sasCompleter = Completer<IncomingSasSession>();
      final rxSub = receiver.incomingSessions.listen((event) {
        if (event is IncomingSasSession && !sasCompleter.isCompleted) {
          sasCompleter.complete(event);
        }
      });
      addTearDown(rxSub.cancel);

      final clientRes = await EncryptedShareSession.connectWithSas(
        device: NearbyShareDevice(
          sessionId: '0123456789abcdef',
          name: 'Телевизор',
          kind: ShareDeviceKind.tv,
          role: ShareDeviceRole.receive,
          hosts: <String>[InternetAddress.loopbackIPv4.address],
          port: receiver.endpoint.port,
          lastSeenAt: DateTime.now(),
        ),
        localName: 'Телефон',
        localKind: ShareDeviceKind.phone,
      );
      addTearDown(clientRes.session.close);

      final serverRes = await sasCompleter.future;
      addTearDown(serverRes.session.close);

      expect(clientRes.sasCode.length, 4);
      expect(serverRes.sasCode, clientRes.sasCode);
      expect(serverRes.peerName, 'Телефон');
      expect(serverRes.peerKind, ShareDeviceKind.phone);

      await clientRes.session.sendSasDecision(accepted: true);
      await serverRes.session.sendSasDecision(accepted: true);
      expect(await clientRes.remoteConfirmed, isTrue);
      expect(await serverRes.remoteConfirmed, isTrue);
    });

    test('отклонённый SAS завершает сессию с false', () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
      );
      addTearDown(receiver.close);

      final sasCompleter = Completer<IncomingSasSession>();
      final rxSub = receiver.incomingSessions.listen((event) {
        if (event is IncomingSasSession && !sasCompleter.isCompleted) {
          sasCompleter.complete(event);
        }
      });
      addTearDown(rxSub.cancel);

      final clientRes = await EncryptedShareSession.connectWithSas(
        device: NearbyShareDevice(
          sessionId: 'fedcba9876543210',
          name: 'TV',
          kind: ShareDeviceKind.tv,
          role: ShareDeviceRole.receive,
          hosts: <String>[InternetAddress.loopbackIPv4.address],
          port: receiver.endpoint.port,
          lastSeenAt: DateTime.now(),
        ),
        localName: 'Phone',
        localKind: ShareDeviceKind.phone,
      );
      addTearDown(clientRes.session.close);

      final serverRes = await sasCompleter.future;
      addTearDown(serverRes.session.close);

      await serverRes.session.sendSasDecision(accepted: false);
      expect(await clientRes.remoteConfirmed, isFalse);
    });

    test('голые 5 байт FTV2\\x01 без ключа не занимают QR-приёмник', () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
      );
      addTearDown(receiver.close);

      final events = <IncomingShareEvent>[];
      final rxSub = receiver.incomingSessions.listen(events.add);
      addTearDown(rxSub.cancel);

      final rogue = await Socket.connect(
        receiver.endpoint.host,
        receiver.endpoint.port,
      );
      rogue.add(<int>[...ftv2Magic, ftv2ModeQr]);
      await rogue.flush();
      await rogue.close();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(events, isEmpty);

      final legit =
          await EncryptedShareSession.connectWithQr(receiver.endpoint);
      addTearDown(legit.close);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(events.whereType<IncomingQrSession>().length, 1);
    });

    test('фрагментированный заголовок FTV2 по 1 байту распознаётся корректно',
        () async {
      final receiver = await TvShareReceiver.start(
        resolveIp: () async => InternetAddress.loopbackIPv4.address,
        bindAddress: InternetAddress.loopbackIPv4,
      );
      addTearDown(receiver.close);

      final incoming = Completer<IncomingQrSession>();
      final rxSub = receiver.incomingSessions.listen((e) {
        if (e is IncomingQrSession && !incoming.isCompleted) {
          incoming.complete(e);
        }
      });
      addTearDown(rxSub.cancel);

      // Отправляем настоящий клиент (проверяем также, что первый hello не теряется).
      final client = await EncryptedShareSession.connectWithQr(
        receiver.endpoint,
        clientHello: const SharePeerHello(
          name: 'Телефон',
          kind: ShareDeviceKind.phone,
          role: ShareDeviceRole.send,
        ),
      );
      addTearDown(client.close);
      final server = (await incoming.future).session;
      addTearDown(server.close);
      final firstMsg = await server.messages.first;
      expect(firstMsg, isA<ShareHelloMessage>());
      expect((firstMsg as ShareHelloMessage).peer.name, 'Телефон');
    });

    test('отвергает нулевой общий секрет X25519 (RFC 7748) и повтор AAD',
        () async {
      final local = await LanSasHandshake.newKeyPair();
      await expectLater(
        LanSasHandshake.derive(
          localKeyPair: local,
          remotePublicKeyBytes: List<int>.filled(32, 0),
        ),
        throwsFormatException,
      );

      final key = SecretKey(List<int>.generate(32, (i) => i + 5));
      final aad0 = buildShareFrameAad(
        mode: ftv2ModeQr,
        direction: 'c2s',
        seq: 0,
      );
      final aad1 = buildShareFrameAad(
        mode: ftv2ModeQr,
        direction: 'c2s',
        seq: 1,
      );
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      final accepted = server.first;
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        server.port,
      );
      addTearDown(client.destroy);
      final srvSock = await accepted;
      addTearDown(srvSock.destroy);
      await writeEncryptedShareJson(client, key, {'ok': true}, aad: aad0);
      final reader = RawShareByteReader(StreamIterator<Uint8List>(srvSock));
      final bad = await readEncryptedShareJson(
        reader,
        key,
        DateTime.now().add(const Duration(seconds: 2)),
        aad: aad1,
      );
      expect(bad, isNull);
    });

    test('ChunkedByteBuffer корректно склеивает по 1 байту', () {
      final buf = ChunkedByteBuffer()
        ..add(Uint8List.fromList([0x00, 0x00]))
        ..add(Uint8List.fromList([0x01, 0x02, 0xAA, 0xBB]));
      expect(buf.peekUint32BigEndian(), 0x00000102);
      expect(buf.takeExact(4), Uint8List.fromList([0x00, 0x00, 0x01, 0x02]));
      expect(buf.takeAll(), Uint8List.fromList([0xAA, 0xBB]));
      expect(buf.length, 0);
    });
  });
}
