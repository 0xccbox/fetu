import 'dart:async';
import 'dart:convert';

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/core/platform/windows/clash_api_client.dart';
import 'package:fetu/core/platform/windows/windows_core_process.dart';
import 'package:fetu/core/platform/windows/windows_vpn_channel.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeProcess implements CoreProcess {
  _FakeProcess(this.pid);

  @override
  final int pid;
  final _exit = Completer<int>();
  String? config;
  bool killed = false;

  @override
  Future<int> get exitCode => _exit.future;

  @override
  Future<void> writeConfig(String value) async => config = value;

  @override
  void kill() {
    killed = true;
    if (!_exit.isCompleted) _exit.complete(0);
  }

  void crash() => _exit.complete(1);
}

class _FakeClash extends ClashApiClient {
  _FakeClash(this.ready, this.totals, {this.onReset})
      : super(port: 19090, secret: 'x');

  final bool Function() ready;
  final ClashTotals? Function() totals;
  final bool Function()? onReset;

  @override
  Future<bool> isReady() async => ready();

  @override
  Future<ClashTotals?> fetchTotals() async => totals();

  @override
  Future<bool> resetConnections() async => onReset?.call() ?? true;
}

void main() {
  const config = '{"inbounds":[{"type":"tun","tag":"t"}],"outbounds":[]}';
  late List<_FakeProcess> started;
  late bool elevated;
  late String? core;
  late bool ready;
  late ClashTotals? totals;
  late WindowsVpnChannel channel;
  late List<NativeVpnStatus> statuses;

  setUp(() {
    started = [];
    elevated = true;
    core = r'C:\app\sing-box.exe';
    ready = true;
    totals = const ClashTotals(download: 0, upload: 0);
    channel = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => elevated,
      startProcess: (exe, args) async {
        expect(args, ['run', '-c', 'stdin']);
        final process = _FakeProcess(100 + started.length);
        started.add(process);
        return process;
      },
      clashFactory: (port, secret) => _FakeClash(() => ready, () => totals),
      pickPort: () async => 19090,
    );
    statuses = [];
    channel.statusStream.listen(statuses.add);
  });

  tearDown(() => channel.dispose());

  test('isVpnAvailable зависит от наличия sing-box.exe', () async {
    expect(await channel.isVpnAvailable(), isTrue);
    core = null;
    expect(await channel.isVpnAvailable(), isFalse);
  });

  test('connect передаёт конфиг через stdin с Clash API и сообщает статусы',
      () async {
    await channel.connect(config);
    final sent = jsonDecode(started.single.config!) as Map<String, dynamic>;
    expect(
      ((sent['experimental'] as Map)['clash_api']
          as Map)['external_controller'],
      '127.0.0.1:19090',
    );
    await Future<void>.delayed(Duration.zero);
    expect(statuses, [NativeVpnStatus.connecting, NativeVpnStatus.connected]);
    expect(await channel.getStatus(), NativeVpnStatus.connected);
  });

  test('без sing-box.exe — VPN_CORE_UNAVAILABLE', () async {
    core = null;
    await expectLater(
      channel.connect(config),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'VPN_CORE_UNAVAILABLE'),
      ),
    );
    expect(await channel.getStatus(), NativeVpnStatus.error);
    expect(started, isEmpty);
  });

  test('без прав администратора — VPN_ELEVATION_REQUIRED', () async {
    elevated = false;
    await expectLater(
      channel.connect(config),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'VPN_ELEVATION_REQUIRED'),
      ),
    );
    expect(started, isEmpty);
  });

  test('connect сохраняет код ошибки целостности ядра', () async {
    final guarded = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => true,
      startProcess: (exe, args) async => throw const VpnChannelException(
        'Core integrity verification failed',
        code: DiagnosticsConstants.windowsCoreIntegrityError,
      ),
      pickPort: () async => 19090,
    );
    addTearDown(guarded.dispose);

    await expectLater(
      guarded.connect(config),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'VPN_CORE_INTEGRITY_FAILED'),
      ),
    );
    expect(guarded.hasLiveProcess, isFalse);
    expect(await guarded.getStatus(), NativeVpnStatus.error);
  });

  test('reload сохраняет код ошибки целостности и текущий процесс', () async {
    final guarded = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => true,
      startProcess: (exe, args) async {
        final process = _FakeProcess(started.length + 1);
        started.add(process);
        return process;
      },
      checkConfig: (exe, raw) async => throw const VpnChannelException(
        'Core integrity verification failed',
        code: DiagnosticsConstants.windowsCoreIntegrityError,
      ),
      clashFactory: (port, secret) => _FakeClash(() => ready, () => totals),
      pickPort: () async => 19090,
    );
    addTearDown(guarded.dispose);
    await guarded.connect(config);

    await expectLater(
      guarded.reloadConfig(config),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'VPN_CORE_INTEGRITY_FAILED'),
      ),
    );
    expect(started.single.killed, isFalse);
    expect(await guarded.getStatus(), NativeVpnStatus.connected);
  });

  test('повторный connect отклоняется', () async {
    await channel.connect(config);
    await expectLater(
      channel.connect(config),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'ALREADY_CONNECTED'),
      ),
    );
    expect(started, hasLength(1));
  });

  test('disconnect останавливает ядро', () async {
    await channel.connect(config);
    await channel.disconnect();
    expect(started.single.killed, isTrue);
    expect(await channel.getStatus(), NativeVpnStatus.disconnected);
  });

  test('reloadConfig заменяет процесс, не публикуя disconnected', () async {
    await channel.connect(config);
    statuses.clear();
    await channel.reloadConfig(config);
    await Future<void>.delayed(Duration.zero);
    expect(started, hasLength(2));
    expect(started.first.killed, isTrue);
    expect(statuses, isNot(contains(NativeVpnStatus.disconnected)));
    expect(await channel.getStatus(), NativeVpnStatus.connected);
  });

  test('reloadConfig без подключения — NOT_CONNECTED', () async {
    await expectLater(
      channel.reloadConfig(config),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'NOT_CONNECTED'),
      ),
    );
  });

  test('невалидный JSON не запускает ядро', () async {
    await expectLater(
      channel.connect('not json'),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'INVALID_CONFIG'),
      ),
    );
    expect(started, isEmpty);
  });

  test('неожиданное завершение ядра даёт error и событие', () async {
    final errors = <String>[];
    channel.errorStream.listen(errors.add);
    await channel.connect(config);
    started.single.crash();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(errors, isNotEmpty);
    expect(await channel.getStatus(), NativeVpnStatus.error);
  });

  test('ядро, не ставшее готовым, останавливается и даёт CORE_START_FAILED',
      () async {
    final quick = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => true,
      startProcess: (exe, args) async {
        final process = _FakeProcess(7);
        started.add(process);
        return process;
      },
      clashFactory: (port, secret) => _FakeClash(() => false, () => totals),
      pickPort: () async => 1,
      startTimeout: const Duration(milliseconds: 100),
    );
    addTearDown(quick.dispose);
    await expectLater(
      quick.connect(config),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'CORE_START_FAILED'),
      ),
    );
    expect(started.single.killed, isTrue);
    expect(await quick.getStatus(), NativeVpnStatus.error);
  });

  test('метрики считают скорость по разнице счётчиков Clash API', () async {
    var step = 0;
    final fast = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => true,
      startProcess: (exe, args) async => _FakeProcess(9),
      clashFactory: (port, secret) => _FakeClash(
        () => true,
        () => ClashTotals(download: 1000 * (++step), upload: 100 * step),
      ),
      pickPort: () async => 1,
    );
    addTearDown(fast.dispose);
    await fast.connect(config);
    final metrics = await fast.metricsStream.skip(1).first;
    expect(metrics.downloadBytes, greaterThan(0));
    expect(metrics.downloadSpeed, greaterThan(0));
  });

  test('предварительная проверка отклоняет битый reload без разрыва туннеля',
      () async {
    var rejectCheck = false;
    final guarded = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => true,
      checkConfig: (exe, raw) async => !rejectCheck,
      startProcess: (exe, args) async {
        final process = _FakeProcess(started.length + 1);
        started.add(process);
        return process;
      },
      clashFactory: (port, secret) => _FakeClash(
        () => true,
        () => const ClashTotals(download: 0, upload: 0),
      ),
      pickPort: () async => 19090,
    );
    addTearDown(guarded.dispose);

    await guarded.connect(config);
    rejectCheck = true;

    await expectLater(
      () => guarded.reloadConfig(config),
      throwsA(
        isA<VpnChannelException>()
            .having((e) => e.code, 'code', 'INVALID_CONFIG'),
      ),
    );
    expect(started.single.killed, isFalse);
    expect(await guarded.getStatus(), NativeVpnStatus.connected);
  });

  test('при сбое запуска нового ядра reload откатывается на прежний конфиг',
      () async {
    var failSecondStart = false;
    final rolled = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => true,
      checkConfig: (exe, raw) async => true,
      startProcess: (exe, args) async {
        if (failSecondStart) {
          failSecondStart = false;
          throw const VpnChannelException(
            'start failed',
            code: WindowsVpnErrorCodes.startFailed,
          );
        }
        final process = _FakeProcess(started.length + 1);
        started.add(process);
        return process;
      },
      clashFactory: (port, secret) => _FakeClash(
        () => true,
        () => const ClashTotals(download: 0, upload: 0),
      ),
      pickPort: () async => 19090,
    );
    addTearDown(rolled.dispose);

    await rolled.connect(config);
    failSecondStart = true;

    await expectLater(
      () => rolled.reloadConfig(config),
      throwsA(isA<VpnChannelException>()),
    );
    expect(started, hasLength(2));
    expect(await rolled.getStatus(), NativeVpnStatus.connected);
  });

  test(
      'пробуждение сбрасывает сокеты при живом ядре и перезапускает при зависшем',
      () async {
    var resetCalls = 0;
    var clashHealthy = true;
    final powerChannel = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => true,
      checkConfig: (exe, raw) async => true,
      startProcess: (exe, args) async {
        final process = _FakeProcess(started.length + 1);
        started.add(process);
        return process;
      },
      clashFactory: (port, secret) => _FakeClash(
        () => clashHealthy,
        () => const ClashTotals(download: 0, upload: 0),
        onReset: () {
          resetCalls++;
          return clashHealthy;
        },
      ),
      pickPort: () async => 19090,
    );
    addTearDown(powerChannel.dispose);

    await powerChannel.connect(config);
    await powerChannel.onSystemSuspend();
    await powerChannel.onSystemResume();
    expect(resetCalls, 1);
    expect(started, hasLength(1));

    clashHealthy = false;
    await powerChannel.onSystemSuspend();
    clashHealthy = true;
    // Сначала падает reset (переопределим на один сбой).
    var failOnce = true;
    final restarting = WindowsVpnChannel(
      locateCore: () => core,
      isElevated: () => true,
      checkConfig: (exe, raw) async => true,
      startProcess: (exe, args) async {
        final process = _FakeProcess(started.length + 1);
        started.add(process);
        return process;
      },
      clashFactory: (port, secret) => _FakeClash(
        () => true,
        () => const ClashTotals(download: 0, upload: 0),
        onReset: () {
          if (failOnce) {
            failOnce = false;
            return false;
          }
          return true;
        },
      ),
      pickPort: () async => 19090,
    );
    addTearDown(restarting.dispose);

    final countBefore = started.length;
    await restarting.connect(config);
    await restarting.onSystemSuspend();
    await restarting.onSystemResume();
    expect(started.length - countBefore, 2);
    expect(await restarting.getStatus(), NativeVpnStatus.connected);
  });
}
