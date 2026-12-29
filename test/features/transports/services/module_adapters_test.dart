import 'dart:async';
import 'dart:io';

import 'package:fetu/core/transports/transport_descriptor.dart';
import 'package:fetu/core/transports/transport_module_runtime.dart';
import 'package:fetu/core/transports/transport_registry.dart';
import 'package:fetu/features/transports/services/module_executable_locator.dart';
import 'package:fetu/features/transports/services/module_transport_controller.dart';
import 'package:fetu/features/transports/services/olcrtc_module_adapter.dart';
import 'package:fetu/features/transports/services/stormdns_module_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

const _olcrtcKey =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

TransportModuleContext _context(
  String moduleId,
  Map<String, dynamic> config, {
  List<String> dns = const ['1.1.1.1'],
}) =>
    TransportModuleContext(
      moduleId: moduleId,
      endpoint: const TransportModuleEndpoint(host: '127.0.0.1', port: 18080),
      workDir: '/tmp/fetu-test',
      dnsServers: dns,
      config: config,
    );

class _FakeRuntime implements TransportModuleRuntime {
  final Map<String, TransportModuleStatus> statuses = {};
  final StreamController<TransportModuleStatus> _updates =
      StreamController<TransportModuleStatus>.broadcast();
  final List<Map<String, dynamic>> starts = [];
  final List<String> stopped = [];
  final List<Map<String, dynamic>> launchConfigs = [];
  bool disposed = false;
  bool failStart = false;
  Completer<void>? gate;

  @override
  TransportModuleStatus statusOf(String moduleId) =>
      statuses[moduleId] ??
      TransportModuleStatus(
        moduleId: moduleId,
        state: TransportModuleState.stopped,
      );

  @override
  Stream<TransportModuleStatus> watch(String moduleId) {
    return Stream<TransportModuleStatus>.multi((listener) {
      listener.add(statusOf(moduleId));
      final sub = _updates.stream
          .where((status) => status.moduleId == moduleId)
          .listen(listener.add, onError: listener.addError);
      listener.onCancel = sub.cancel;
    });
  }

  void controllerAdd(String moduleId, TransportModuleStatus status) {
    statuses[moduleId] = status;
    if (!_updates.isClosed) _updates.add(status);
  }

  @override
  Future<TransportModuleEndpoint> start({
    required TransportDescriptor descriptor,
    required Map<String, dynamic> config,
    required List<String> dnsServers,
    required TransportModuleLaunchBuilder buildLaunch,
  }) async {
    starts.add({
      'module': descriptor.id,
      'config': Map<String, dynamic>.from(config),
      'dns': List<String>.from(dnsServers),
    });
    final gate = this.gate;
    if (gate != null) await gate.future;
    if (failStart) {
      throw const TransportModuleException(
        TransportModuleErrorCode.processExited,
        'fake start failed',
      );
    }
    final endpoint = TransportModuleEndpoint(
      host: '127.0.0.1',
      port: 19000 + starts.length,
    );
    final context = TransportModuleContext(
      moduleId: descriptor.id,
      endpoint: endpoint,
      workDir: '/tmp/fetu-test',
      dnsServers: dnsServers,
      config: config,
    );
    final spec = buildLaunch(context);
    launchConfigs.add({
      'executable': spec.executable,
      'arguments': spec.arguments,
      'files': spec.files,
    });
    controllerAdd(
      descriptor.id,
      TransportModuleStatus(
        moduleId: descriptor.id,
        state: TransportModuleState.ready,
        endpoint: endpoint,
      ),
    );
    return endpoint;
  }

  @override
  Future<void> stop(String moduleId) async {
    stopped.add(moduleId);
    controllerAdd(
      moduleId,
      TransportModuleStatus(
        moduleId: moduleId,
        state: TransportModuleState.stopped,
      ),
    );
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _updates.close();
  }
}

void main() {
  group('OlcRtcModuleAdapter', () {
    const adapter = OlcRtcModuleAdapter();

    test('нормализует, валидирует и собирает YAML', () {
      final config = {
        'provider': 'jitsi',
        'room_id': 'https://meet.jit.si/room',
        'key': _olcrtcKey,
        'transport': 'vp8channel',
        'vp8_fps': 30,
      };
      expect(adapter.moduleId, 'olcrtc');
      expect(adapter.isAllowedField('auth_provider'), isTrue);
      expect(adapter.isAllowedField('listen_port'), isFalse);
      final normalized = adapter.normalize(config);
      expect(normalized['transport'], 'vp8channel');
      expect(() => adapter.validate(normalized), returnsNormally);
      final spec = adapter.buildLaunch(
        _context('olcrtc', normalized, dns: const ['8.8.8.8']),
        '/usr/bin/olcrtc',
      );
      expect(spec.executable, '/usr/bin/olcrtc');
      expect(spec.arguments, ['config.yaml']);
      final yaml = spec.files['config.yaml']!;
      expect(yaml, contains('mode: cnc'));
      expect(yaml, contains('host: "127.0.0.1"'));
      expect(yaml, contains('port: 18080'));
      expect(yaml, contains('dns: "8.8.8.8:53"'));
      expect(yaml, contains('fps: 30'));
      expect(spec.files.keys, ['config.yaml']);
    });
  });

  group('StormDnsModuleAdapter', () {
    const adapter = StormDnsModuleAdapter();

    test('собирает TOML и resolver-файл', () {
      final config = {
        'domains': ['v.example.com'],
        'encryption_method': 5,
        'key': 'secret-key',
        'resolvers': ['9.9.9.9'],
      };
      expect(adapter.moduleId, 'stormdns');
      expect(adapter.isAllowedField('dns_servers'), isTrue);
      expect(adapter.isAllowedField('SOCKS5_AUTH'), isFalse);
      final normalized = adapter.normalize(config);
      expect(() => adapter.validate(normalized), returnsNormally);
      final spec = adapter.buildLaunch(
        _context('stormdns', normalized, dns: const ['1.1.1.1']),
        '/usr/bin/stormdns',
      );
      expect(spec.arguments, [
        '--config',
        'client_config.toml',
        '--resolvers',
        'client_resolvers.txt',
      ]);
      expect(spec.files['client_config.toml'], contains('LISTEN_PORT = 18080'));
      expect(spec.files['client_resolvers.txt'], '9.9.9.9\n');
    });
  });

  group('ModuleExecutableResolver', () {
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('fetu-locator-test-');
    });

    tearDown(() {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });

    test('приоритет env FETU_<MODULE>_BIN и FETU_MODULES_DIR', () async {
      final sep = Platform.pathSeparator;
      final envBin = File('${temp.path}${sep}custom-olcrtc')
        ..writeAsStringSync('x');
      final modulesDir = Directory('${temp.path}${sep}modules')..createSync();
      File('${modulesDir.path}${sep}olcrtc').writeAsStringSync('x');
      final moduleBin = File('${modulesDir.path}${sep}stormdns')
        ..writeAsStringSync('x');
      final resolver = ModuleExecutableResolver(
        environment: {
          'FETU_OLCRTC_BIN': envBin.path,
          'FETU_MODULES_DIR': modulesDir.path,
        },
        isAndroid: false,
        searchDirectories: [temp.path],
      );
      expect(await resolver.locate('olcrtc'), envBin.path);
      expect(await resolver.locate('stormdns'), moduleBin.path);
    });

    test('ищет в desktop-каталогах и возвращает null при отсутствии', () async {
      final bin = File('${temp.path}${Platform.pathSeparator}stormdns')
        ..writeAsStringSync('x');
      final resolver = ModuleExecutableResolver(
        environment: const {},
        isAndroid: false,
        searchDirectories: [temp.path],
      );
      expect(await resolver.locate('stormdns'), bin.path);
      expect(await resolver.locate('olcrtc'), isNull);
    });

    test('на Android ищет lib<module>.so в nativeLibraryDir', () async {
      final sep = Platform.pathSeparator;
      final libDir = Directory('${temp.path}${sep}lib')..createSync();
      final lib = File('${libDir.path}${sep}libolcrtc.so')
        ..writeAsStringSync('binary');
      final resolver = ModuleExecutableResolver(
        environment: const {},
        isAndroid: true,
        nativeLibraryDir: () async => libDir.path,
      );
      expect(await resolver.locate('olcrtc'), lib.path);
      expect(await resolver.locate('stormdns'), isNull);
    });

    test('на Android без nativeLibraryDir возвращает null', () async {
      final resolver = ModuleExecutableResolver(
        environment: const {},
        isAndroid: true,
        nativeLibraryDir: () async => null,
      );
      expect(await resolver.locate('olcrtc'), isNull);
    });

    test('на Android игнорирует env и записываемые каталоги', () async {
      final sep = Platform.pathSeparator;
      final writable = File('${temp.path}${sep}libolcrtc.so')
        ..writeAsStringSync('binary');
      final resolver = ModuleExecutableResolver(
        environment: {
          'FETU_OLCRTC_BIN': writable.path,
          'FETU_MODULES_DIR': temp.path,
        },
        isAndroid: true,
        nativeLibraryDir: () async => null,
        searchDirectories: [temp.path],
      );
      expect(await resolver.locate('olcrtc'), isNull);
    });
  });

  group('ModuleTransportController', () {
    late _FakeRuntime runtime;
    late ModuleTransportController controller;
    late List<String> executableCalls;

    TransportDescriptor descriptor(String id) => TransportRegistry.byId(id)!;

    Map<String, dynamic> olcrtcConfig([
      Map<String, dynamic> extra = const {},
    ]) =>
        {
          'provider': 'jitsi',
          'room_id': 'https://meet.jit.si/room',
          'key': _olcrtcKey,
          ...extra,
        };

    setUp(() {
      runtime = _FakeRuntime();
      executableCalls = [];
      controller = ModuleTransportController(
        runtime: runtime,
        locateExecutable: (moduleId) async {
          executableCalls.add(moduleId);
          return '/opt/fetu/modules/$moduleId';
        },
      );
    });

    tearDown(() async {
      await controller.dispose();
    });

    test('запускает модуль, кэширует эндпоинт и переиспользует по конфигу',
        () async {
      final statuses = <TransportModuleStatus>[];
      final sub = controller.statuses.listen(statuses.add);
      final endpoint = await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig(),
        dnsServers: const ['1.1.1.1'],
      );
      expect(endpoint.address, '127.0.0.1:19001');
      expect(controller.endpointFor('olcrtc'), endpoint);
      expect(controller.statusOf('olcrtc').state, TransportModuleState.ready);
      expect(executableCalls, ['olcrtc']);
      expect(runtime.starts, hasLength(1));
      expect(runtime.starts.single['module'], 'olcrtc');
      expect(runtime.starts.single['dns'], ['1.1.1.1']);
      expect(
        runtime.launchConfigs.single['executable'],
        '/opt/fetu/modules/olcrtc',
      );

      final again = await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: {
          'key': _olcrtcKey,
          'room_id': 'https://meet.jit.si/room',
          'provider': 'jitsi',
          'transport': 'datachannel',
          'udp': false,
        },
        dnsServers: const ['1.1.1.1'],
      );
      expect(again, endpoint);
      expect(runtime.starts, hasLength(1));
      await Future<void>.delayed(Duration.zero);
      expect(
        statuses.map((s) => s.state),
        containsAllInOrder([
          TransportModuleState.stopped,
          TransportModuleState.ready,
        ]),
      );
      await sub.cancel();
    });

    test('перезапускает модуль при изменении конфига или DNS', () async {
      final first = await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig(),
        dnsServers: const ['1.1.1.1'],
      );
      final second = await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig({'transport': 'vp8channel'}),
        dnsServers: const ['1.1.1.1'],
      );
      expect(second, isNot(first));
      expect(runtime.starts, hasLength(2));
      final third = await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig({'transport': 'vp8channel'}),
        dnsServers: const ['8.8.8.8'],
      );
      expect(third, isNot(second));
      expect(runtime.starts, hasLength(3));
      expect(runtime.starts.last['dns'], ['8.8.8.8']);
    });

    test('берёт DNS из конфига и дефолт при пустом fallback', () async {
      await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig({
          'dns_servers': ['9.9.9.9', '1.0.0.1'],
        }),
        dnsServers: const [],
      );
      expect(runtime.starts.last['dns'], ['9.9.9.9', '1.0.0.1']);
      await controller.ensureStarted(
        descriptor: descriptor('stormdns'),
        config: {
          'domains': ['v.example.com'],
          'encryption_method': 5,
          'key': 'secret',
          'resolvers': ['8.8.4.4'],
        },
        dnsServers: const [],
      );
      expect(runtime.starts.last['dns'], ['8.8.4.4']);
      await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig({'provider': 'none', 'engine_url': 'https://e'}),
        dnsServers: const [],
      );
      expect(
        runtime.starts.last['dns'],
        ['1.1.1.1', '8.8.8.8', '9.9.9.9'],
      );
    });

    test('отклоняет неизвестные и listen-поля до запуска', () async {
      for (final config in [
        olcrtcConfig({'unknown': 'x'}),
        olcrtcConfig({'listen_port': 1080}),
        olcrtcConfig({'profiles': []}),
      ]) {
        await expectLater(
          controller.ensureStarted(
            descriptor: descriptor('olcrtc'),
            config: config,
            dnsServers: const ['1.1.1.1'],
          ),
          throwsA(
            isA<TransportModuleException>().having(
              (e) => e.code,
              'code',
              TransportModuleErrorCode.invalidConfig,
            ),
          ),
        );
      }
      expect(runtime.starts, isEmpty);
    });

    test('принимает алиасы адаптера, но не поля вне allowlist дескриптора',
        () async {
      final endpoint = await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: {
          'auth_provider': 'jitsi',
          'room': 'room-1',
          'crypto_key': _olcrtcKey,
        },
        dnsServers: const ['1.1.1.1'],
      );
      expect(endpoint.isValid, isTrue);
      final startConfig =
          runtime.starts.single['config'] as Map<String, dynamic>;
      expect(startConfig['provider'], 'jitsi');
      await expectLater(
        controller.ensureStarted(
          descriptor: descriptor('olcrtc'),
          config: olcrtcConfig({'token': 't' * 5000}),
          dnsServers: const ['1.1.1.1'],
        ),
        throwsA(isA<TransportModuleException>()),
      );
    });

    test('сообщает об отсутствии исполняемого файла', () async {
      final missing = ModuleTransportController(
        runtime: runtime,
        locateExecutable: (moduleId) async => null,
      );
      addTearDown(missing.dispose);
      await expectLater(
        missing.ensureStarted(
          descriptor: descriptor('olcrtc'),
          config: olcrtcConfig(),
          dnsServers: const ['1.1.1.1'],
        ),
        throwsA(
          isA<TransportModuleException>().having(
            (e) => e.code,
            'code',
            TransportModuleErrorCode.executableMissing,
          ),
        ),
      );
    });

    test('неизвестный адаптер и неподдерживаемый дескриптор отклоняются',
        () async {
      const custom = TransportDescriptor(
        id: 'unknown-module',
        displayName: 'Unknown',
        backend: TransportBackend.module,
        capabilities: TransportCapabilities(tcp: true, udp: false),
        lifecycle: TransportLifecycleProfile(
          startupBudget: Duration(seconds: 1),
        ),
      );
      await expectLater(
        controller.ensureStarted(
          descriptor: custom,
          config: const {},
          dnsServers: const [],
        ),
        throwsA(
          isA<TransportModuleException>().having(
            (e) => e.code,
            'code',
            TransportModuleErrorCode.unsupported,
          ),
        ),
      );
    });

    test('дедуплицирует параллельный запуск одинакового конфига', () async {
      runtime.gate = Completer<void>();
      final first = controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig(),
        dnsServers: const ['1.1.1.1'],
      );
      final second = controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig(),
        dnsServers: const ['1.1.1.1'],
      );
      await Future<void>.delayed(Duration.zero);
      expect(runtime.starts, hasLength(1));
      runtime.gate!.complete();
      expect(await first, await second);
      expect(runtime.starts, hasLength(1));
    });

    test('параллельный запуск с другим конфигом ждёт старый и стартует новый',
        () async {
      runtime.gate = Completer<void>();
      final first = controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig(),
        dnsServers: const ['1.1.1.1'],
      );
      final second = controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig({'transport': 'vp8channel'}),
        dnsServers: const ['1.1.1.1'],
      );
      await Future<void>.delayed(Duration.zero);
      expect(runtime.starts, hasLength(1));
      runtime.gate!.complete();
      final firstEndpoint = await first;
      final secondEndpoint = await second;
      expect(secondEndpoint, isNot(firstEndpoint));
      expect(runtime.starts, hasLength(2));
    });

    test('stop/stopAll/dispose останавливают модули и закрывают поток',
        () async {
      await controller.ensureStarted(
        descriptor: descriptor('olcrtc'),
        config: olcrtcConfig(),
        dnsServers: const ['1.1.1.1'],
      );
      await controller.ensureStarted(
        descriptor: descriptor('stormdns'),
        config: {
          'domains': ['v.example.com'],
          'encryption_method': 5,
          'key': 'secret',
        },
        dnsServers: const ['1.1.1.1'],
      );
      await controller.stop('olcrtc');
      expect(controller.endpointFor('olcrtc'), isNull);
      expect(runtime.stopped, contains('olcrtc'));
      await controller.stopAll();
      expect(runtime.stopped, containsAll(['olcrtc', 'stormdns']));
      var done = false;
      final sub = controller.statuses.listen((_) {}, onDone: () => done = true);
      await controller.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(runtime.disposed, isTrue);
      expect(done, isTrue);
      await sub.cancel();
    });

    test('ошибка запуска прокидывается и не оставляет активный эндпоинт',
        () async {
      runtime.failStart = true;
      await expectLater(
        controller.ensureStarted(
          descriptor: descriptor('olcrtc'),
          config: olcrtcConfig(),
          dnsServers: const ['1.1.1.1'],
        ),
        throwsA(isA<TransportModuleException>()),
      );
      expect(controller.endpointFor('olcrtc'), isNull);
    });
  });
}
