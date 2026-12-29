import 'dart:async';
import 'dart:io';

import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/transports/transport_descriptor.dart';
import 'package:fetu/core/transports/transport_module_runtime.dart';
import 'package:fetu/features/transports/services/local_process_module_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeProcess implements ModuleProcess {
  @override
  int get pid => 4242;

  final StreamController<List<int>> _stdout = StreamController<List<int>>();
  final StreamController<List<int>> _stderr = StreamController<List<int>>();
  final Completer<int> _exit = Completer<int>();

  bool killed = false;
  int? exitCodeValue;

  @override
  Stream<List<int>> get stdout => _stdout.stream;

  @override
  Stream<List<int>> get stderr => _stderr.stream;

  @override
  Future<int> get exitCode => _exit.future;

  void emitOut(String text) => _stdout.add(text.codeUnits);

  void emitErr(String text) => _stderr.add(text.codeUnits);

  void exit(int code) {
    if (_exit.isCompleted) return;
    exitCodeValue = code;
    _exit.complete(code);
    _stdout.close();
    _stderr.close();
  }

  @override
  Future<void> kill() async {
    killed = true;
    exit(0);
  }
}

TransportDescriptor _descriptor({
  TransportBackend backend = TransportBackend.module,
  bool supported = true,
  Duration startupBudget = const Duration(seconds: 1),
  Duration readyProbeTimeout = const Duration(milliseconds: 200),
  Set<String>? allowedFields,
  Set<String> redactKeys = const {'key'},
}) =>
    TransportDescriptor(
      id: 'demo-module',
      displayName: 'Demo module',
      backend: backend,
      moduleId: 'demo-module',
      supported: supported,
      defaultPriority: 20,
      capabilities: const TransportCapabilities(tcp: true, udp: false),
      lifecycle: TransportLifecycleProfile(
        startupBudget: startupBudget,
        readyProbeTimeout: readyProbeTimeout,
        autoSelectable: false,
      ),
      safety: TransportSafetyPolicy(
        allowedConfigFields: allowedFields,
        redactKeys: redactKeys,
      ),
      platforms: const {
        PlatformKind.android,
        PlatformKind.ios,
        PlatformKind.macos,
        PlatformKind.windows,
        PlatformKind.linux,
      },
    );

TransportModuleLaunchSpec _launchSpec(TransportModuleContext context) =>
    TransportModuleLaunchSpec(
      executable: '/bin/true',
      arguments: ['--port', '${context.endpoint.port}'],
      files: {
        'config.yaml': 'port: ${context.endpoint.port}\n',
        'dns.txt': context.dnsServers.join('\n'),
      },
    );

void main() {
  late Directory workRoot;

  setUp(() {
    workRoot = Directory.systemTemp.createTempSync('fetu-module-test-');
  });

  tearDown(() {
    if (workRoot.existsSync()) workRoot.deleteSync(recursive: true);
  });

  group('LocalProcessModuleRuntime', () {
    test('запускает модуль, пишет конфиг и отдаёт loopback-эндпоинт', () async {
      final process = _FakeProcess();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10808,
        processStarter: (spec, workDir) async {
          expect(spec.arguments, ['--port', '10808']);
          expect(
            File('$workDir/config.yaml').readAsStringSync(),
            'port: 10808\n',
          );
          expect(File('$workDir/dns.txt').readAsStringSync(), '1.1.1.1');
          return process;
        },
        socksProbe: (endpoint, timeout) async {
          expect(endpoint.address, '127.0.0.1:10808');
        },
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      TransportModuleContext? captured;
      final endpoint = await runtime.start(
        descriptor: _descriptor(),
        config: {'key': 'secret-key', 'room_id': 'room-1'},
        dnsServers: const ['1.1.1.1'],
        buildLaunch: (context) {
          captured = context;
          return _launchSpec(context);
        },
      );

      expect(endpoint.address, '127.0.0.1:10808');
      expect(captured?.workDir, startsWith(workRoot.path));
      expect(runtime.statusOf('demo-module').state, TransportModuleState.ready);
      expect(runtime.statusOf('demo-module').pid, 4242);

      await runtime.stop('demo-module');
      expect(process.killed, isTrue);
      expect(
        runtime.statusOf('demo-module').state,
        TransportModuleState.stopped,
      );
      expect(Directory(captured!.workDir).existsSync(), isFalse);
    });

    test('ждёт готовности SOCKS5 и проходит состояния starting→warming→ready',
        () async {
      final process = _FakeProcess();
      var attempts = 0;
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10809,
        processStarter: (spec, workDir) async => process,
        socksProbe: (endpoint, timeout) async {
          attempts++;
          if (attempts < 3) {
            throw const SocketException('not ready');
          }
        },
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      final states = <TransportModuleState>[];
      final subscription = runtime.watch('demo-module').listen(
            (status) => states.add(status.state),
          );
      final endpoint = await runtime.start(
        descriptor: _descriptor(),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await subscription.cancel();

      expect(endpoint.port, 10809);
      expect(attempts, 3);
      expect(
        states,
        containsAllInOrder([
          TransportModuleState.stopped,
          TransportModuleState.starting,
          TransportModuleState.warming,
          TransportModuleState.ready,
        ]),
      );
    });

    test('падение процесса до готовности даёт processExited и не ждёт бюджет',
        () async {
      final process = _FakeProcess();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10810,
        processStarter: (spec, workDir) async {
          unawaited(
            Future<void>.microtask(() {
              process.emitErr('fatal: key=secret-key invalid');
              process.exit(7);
            }),
          );
          return process;
        },
        socksProbe: (endpoint, timeout) async {
          throw const SocketException('not ready');
        },
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      await expectLater(
        runtime.start(
          descriptor: _descriptor(),
          config: {'key': 'secret-key'},
          dnsServers: const [],
          buildLaunch: _launchSpec,
        ),
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.processExited,
          ),
        ),
      );
      final status = runtime.statusOf('demo-module');
      expect(status.state, TransportModuleState.failed);
      expect(status.errorCode, TransportModuleErrorCode.processExited);
      expect(status.logTail, contains('fatal: key=*** invalid'));
      expect(status.logTail, isNot(contains('secret-key')));
    });

    test('таймаут старта убивает процесс и возвращает startupTimeout',
        () async {
      final process = _FakeProcess();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10811,
        processStarter: (spec, workDir) async => process,
        socksProbe: (endpoint, timeout) async {
          throw const SocketException('never ready');
        },
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      await expectLater(
        runtime.start(
          descriptor: _descriptor(
            startupBudget: const Duration(milliseconds: 60),
            readyProbeTimeout: const Duration(milliseconds: 20),
          ),
          config: const {},
          dnsServers: const [],
          buildLaunch: _launchSpec,
        ),
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.startupTimeout,
          ),
        ),
      );
      expect(process.killed, isTrue);
      final status = runtime.statusOf('demo-module');
      expect(status.state, TransportModuleState.failed);
      expect(status.errorCode, TransportModuleErrorCode.startupTimeout);
    });

    test('смерть модуля после ready переводит статус в failed', () async {
      final process = _FakeProcess();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10812,
        processStarter: (spec, workDir) async => process,
        socksProbe: (endpoint, timeout) async {},
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      await runtime.start(
        descriptor: _descriptor(),
        config: {'key': 'secret-key'},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      process.emitOut('session key=secret-key dropped');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      process.exit(1);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final status = runtime.statusOf('demo-module');
      expect(status.state, TransportModuleState.failed);
      expect(status.errorCode, TransportModuleErrorCode.processExited);
      expect(status.logTail, contains('session key=*** dropped'));
      expect(status.logTail, isNot(contains('secret-key')));
    });

    test('отклоняет неподдерживаемый транспорт, плохой конфиг и path traversal',
        () async {
      var started = 0;
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10813,
        processStarter: (spec, workDir) async {
          started++;
          return _FakeProcess();
        },
        socksProbe: (endpoint, timeout) async {},
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      for (final descriptor in [
        _descriptor(backend: TransportBackend.core),
        _descriptor(supported: false),
      ]) {
        await expectLater(
          runtime.start(
            descriptor: descriptor,
            config: const {},
            dnsServers: const [],
            buildLaunch: _launchSpec,
          ),
          throwsA(
            isA<TransportModuleException>().having(
              (error) => error.code,
              'code',
              TransportModuleErrorCode.unsupported,
            ),
          ),
        );
      }

      await expectLater(
        runtime.start(
          descriptor: _descriptor(allowedFields: {'room_id'}),
          config: {'room_id': 'r', 'listen_port': 1080},
          dnsServers: const [],
          buildLaunch: _launchSpec,
        ),
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.invalidConfig,
          ),
        ),
      );

      await expectLater(
        runtime.start(
          descriptor: _descriptor(),
          config: const {},
          dnsServers: const [],
          buildLaunch: (context) => const TransportModuleLaunchSpec(
            executable: '/bin/true',
            files: {'../escape.txt': 'bad'},
          ),
        ),
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.invalidConfig,
          ),
        ),
      );
      expect(started, 0);
      expect(
        workRoot.listSync(),
        isEmpty,
        reason: 'рабочая директория должна очищаться после ошибок',
      );
    });

    test('секрет, разделённый между чанками лога, редактируется целиком',
        () async {
      final process = _FakeProcess();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10815,
        processStarter: (spec, workDir) async => process,
        socksProbe: (endpoint, timeout) async {},
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      await runtime.start(
        descriptor: _descriptor(),
        config: {'key': 'secret-key'},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      process.emitOut('session key=secret-');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(
        runtime.statusOf('demo-module').logTail,
        isNot(contains('secret-')),
      );
      process.emitOut('key done');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      process.exit(1);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final status = runtime.statusOf('demo-module');
      expect(status.logTail, contains('session key=*** done'));
      expect(status.logTail, isNot(contains('secret-')));
      expect(status.logTail, isNot(contains('secret-key')));
    });

    test('stop во время запуска отменяет запуск и убивает процесс', () async {
      final process = _FakeProcess();
      final starterEntered = Completer<void>();
      final releaseStarter = Completer<void>();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10816,
        processStarter: (spec, workDir) async {
          starterEntered.complete();
          await releaseStarter.future;
          return process;
        },
        socksProbe: (endpoint, timeout) async {},
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      final startFuture = runtime.start(
        descriptor: _descriptor(),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      final startExpectation = expectLater(
        startFuture,
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.stopped,
          ),
        ),
      );
      await starterEntered.future;
      final stopFuture = runtime.stop('demo-module');
      releaseStarter.complete();
      await stopFuture;
      await startExpectation;

      expect(process.killed, isTrue);
      expect(
        runtime.statusOf('demo-module').state,
        TransportModuleState.stopped,
      );
      expect(workRoot.listSync(), isEmpty);
    });

    test('stop во время ожидания SOCKS5 убивает sidecar и завершает запуск',
        () async {
      final process = _FakeProcess();
      final probeEntered = Completer<void>();
      final releaseProbe = Completer<void>();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10817,
        processStarter: (spec, workDir) async => process,
        socksProbe: (endpoint, timeout) async {
          if (!probeEntered.isCompleted) probeEntered.complete();
          await releaseProbe.future;
        },
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      final startFuture = runtime.start(
        descriptor: _descriptor(),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      final startExpectation = expectLater(
        startFuture,
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.stopped,
          ),
        ),
      );
      await probeEntered.future;
      expect(
        runtime.statusOf('demo-module').state,
        TransportModuleState.warming,
      );
      await runtime.stop('demo-module');
      expect(process.killed, isTrue);
      expect(
        runtime.statusOf('demo-module').state,
        TransportModuleState.stopped,
      );
      releaseProbe.complete();
      await startExpectation;
      expect(workRoot.listSync(), isEmpty);
    });

    test('параллельный start отменяет предыдущий запуск без утечки процессов',
        () async {
      final processes = <_FakeProcess>[];
      final firstStarted = Completer<void>();
      final releaseFirst = Completer<void>();
      var starts = 0;
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10818 + starts,
        processStarter: (spec, workDir) async {
          starts++;
          final process = _FakeProcess();
          processes.add(process);
          if (starts == 1) {
            firstStarted.complete();
            await releaseFirst.future;
          }
          return process;
        },
        socksProbe: (endpoint, timeout) async {},
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(runtime.dispose);

      final first = runtime.start(
        descriptor: _descriptor(),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      final firstExpectation = expectLater(
        first,
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.stopped,
          ),
        ),
      );
      await firstStarted.future;
      final second = runtime.start(
        descriptor: _descriptor(),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      releaseFirst.complete();
      await firstExpectation;
      final endpoint = await second;

      expect(endpoint.address, startsWith('127.0.0.1:'));
      expect(processes, hasLength(2));
      expect(processes.first.killed, isTrue);
      expect(processes.last.killed, isFalse);
      expect(runtime.statusOf('demo-module').state, TransportModuleState.ready);
      expect(workRoot.listSync(), hasLength(1));
    });

    test('dispose во время запуска отменяет запуск и убивает процесс',
        () async {
      final process = _FakeProcess();
      final starterEntered = Completer<void>();
      final releaseStarter = Completer<void>();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10819,
        processStarter: (spec, workDir) async {
          starterEntered.complete();
          await releaseStarter.future;
          return process;
        },
        socksProbe: (endpoint, timeout) async {},
        pollInterval: const Duration(milliseconds: 5),
      );

      final startFuture = runtime.start(
        descriptor: _descriptor(),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      final startExpectation = expectLater(
        startFuture,
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.stopped,
          ),
        ),
      );
      await starterEntered.future;
      final disposeFuture = runtime.dispose();
      releaseStarter.complete();
      await disposeFuture;
      await startExpectation;

      expect(process.killed, isTrue);
      expect(
        runtime.statusOf('demo-module').state,
        TransportModuleState.stopped,
      );
      expect(workRoot.listSync(), isEmpty);
    });

    test('реальный SOCKS5-зонд принимает handshake локального сервера',
        () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final serverDone = Completer<void>();
      server.listen((client) {
        client.listen(
          (data) {
            if (data.length >= 3) {
              client.add(const [0x05, 0x00]);
            }
          },
          onDone: () {
            if (!serverDone.isCompleted) serverDone.complete();
          },
        );
      });
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => server.port,
        processStarter: (spec, workDir) async => _FakeProcess(),
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(() async {
        await runtime.dispose();
        await server.close();
      });

      final endpoint = await runtime.start(
        descriptor: _descriptor(
          startupBudget: const Duration(seconds: 2),
          readyProbeTimeout: const Duration(milliseconds: 500),
        ),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      expect(endpoint.port, server.port);
      expect(runtime.statusOf('demo-module').state, TransportModuleState.ready);
    });

    test('реальный SOCKS5-зонд принимает ответ, разделённый на чанки',
        () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((client) {
        client.done.catchError((_) {});
        var replied = false;
        client.listen(
          (data) {
            if (replied || data.length < 3) return;
            replied = true;
            client.add(const [0x05]);
            Future<void>.delayed(const Duration(milliseconds: 30), () {
              try {
                client.add(const [0x00]);
              } catch (_) {
                // Клиент уже закрыл соединение после получения ответа.
              }
            });
          },
          onError: (_) {},
          onDone: () {},
        );
      });
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => server.port,
        processStarter: (spec, workDir) async => _FakeProcess(),
        pollInterval: const Duration(milliseconds: 5),
      );
      addTearDown(() async {
        await runtime.dispose();
        await server.close();
      });

      final endpoint = await runtime.start(
        descriptor: _descriptor(
          startupBudget: const Duration(seconds: 2),
          readyProbeTimeout: const Duration(milliseconds: 500),
        ),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      expect(endpoint.port, server.port);
      expect(runtime.statusOf('demo-module').state, TransportModuleState.ready);
    });

    test('dispose останавливает активные модули', () async {
      final process = _FakeProcess();
      final runtime = LocalProcessModuleRuntime(
        workRoot: workRoot,
        portAllocator: () async => 10814,
        processStarter: (spec, workDir) async => process,
        socksProbe: (endpoint, timeout) async {},
        pollInterval: const Duration(milliseconds: 5),
      );

      await runtime.start(
        descriptor: _descriptor(),
        config: const {},
        dnsServers: const [],
        buildLaunch: _launchSpec,
      );
      await runtime.dispose();
      expect(process.killed, isTrue);
      expect(
        runtime.statusOf('demo-module').state,
        TransportModuleState.stopped,
      );
    });
  });
}
