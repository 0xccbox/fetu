/// Тесты дозавершения прерванного полного сброса при старте (аудит A68).
library;

import 'dart:io';

import 'package:fetu/core/storage/pending_reset_marker.dart';
import 'package:fetu/core/storage/pending_reset_resume.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('fetu_resume_reset_');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  PendingResetMarker marker() =>
      PendingResetMarker(directoryProvider: () async => dir);

  test('без метки дозавершение ничего не трогает', () async {
    var cleared = 0;
    final ok = await PendingResetResume.resumeIfNeeded(
      marker: marker(),
      clearLocalStorage: () async => cleared++,
      clearSecureStorage: () async => cleared++,
    );

    expect(ok, isTrue);
    expect(cleared, 0);
  });

  test('с меткой очищает хранилища и убирает метку', () async {
    final m = marker();
    await m.markPending();
    var localCleared = 0;
    var secureCleared = 0;

    final ok = await PendingResetResume.resumeIfNeeded(
      marker: m,
      clearLocalStorage: () async => localCleared++,
      clearSecureStorage: () async => secureCleared++,
    );

    expect(ok, isTrue);
    expect(localCleared, 1);
    expect(secureCleared, 1);
    expect(await m.isPending(), isFalse);
  });

  test('сбой очистки оставляет метку для следующей попытки', () async {
    final m = marker();
    await m.markPending();

    final ok = await PendingResetResume.resumeIfNeeded(
      marker: m,
      clearLocalStorage: () async => throw StateError('disk locked'),
      clearSecureStorage: () async {},
    );

    expect(ok, isFalse);
    expect(await m.isPending(), isTrue);
  });

  test('неподтверждённый автозапуск оставляет метку', () async {
    final m = marker();
    await m.markPending();

    final ok = await PendingResetResume.resumeIfNeeded(
      marker: m,
      clearLocalStorage: () async {},
      clearSecureStorage: () async {},
      disableAutostart: () async => false,
    );

    expect(ok, isFalse);
    expect(await m.isPending(), isTrue);
  });
}
