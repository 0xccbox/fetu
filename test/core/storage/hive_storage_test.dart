import 'dart:io';

import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fetu_hive_test_');
    CoreEventLog.instance.resetAll();
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
    CoreEventLog.instance.resetAll();
  });

  test('обычный запуск открывает бокс и сохраняет данные между открытиями',
      () async {
    final first = HiveStorage(
      initHive: () async => Hive.init(tempDir.path),
    );
    await first.init();
    await first.write(key: 'theme', value: 'dark');
    await first.close();

    final second = HiveStorage(
      initHive: () async => Hive.init(tempDir.path),
    );
    await second.init();
    expect(await second.read(key: 'theme'), 'dark');
    await second.close();
  });

  test(
      'сбой открытия бокса НЕ удаляет файл с настройками и пробрасывает ошибку наружу',
      () async {
    final writer = HiveStorage(
      initHive: () async => Hive.init(tempDir.path),
    );
    await writer.init();
    await writer.write(key: 'split_rules', value: 'important-rules');
    await writer.close();

    final boxFile = File('${tempDir.path}/app_storage.hive');
    expect(boxFile.existsSync(), isTrue);
    final bytesBefore = await boxFile.readAsBytes();

    final broken = HiveStorage(
      initHive: () async => Hive.init(tempDir.path),
      openBox: (name) async => throw StateError('corrupted frame at $name'),
    );

    await expectLater(broken.init(), throwsA(isA<StateError>()));
    expect(await boxFile.readAsBytes(), bytesBefore);

    final messages = CoreEventLog.instance.entries.map((e) => e.message);
    expect(messages, contains('storage_open_failed'));
    expect(messages.join(' '), isNot(contains('corrupted frame')));

    // После снятия временной ошибки данные по-прежнему читаются без сброса.
    final recovered = HiveStorage(
      initHive: () async => Hive.init(tempDir.path),
    );
    await recovered.init();
    expect(await recovered.read(key: 'split_rules'), 'important-rules');
    await recovered.close();
  });
}
