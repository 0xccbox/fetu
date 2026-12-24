import 'dart:async';

import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const android = PlatformCapabilities(PlatformKind.android);
  const channel = MethodChannel('test/sensitive');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late bool failProtection;
  late bool failCopy;

  setUp(() {
    calls = [];
    failProtection = false;
    failCopy = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'setSensitiveContent' &&
          call.arguments == true &&
          failProtection) {
        throw PlatformException(code: 'UNAVAILABLE');
      }
      if (call.method == 'copySensitiveText' && failCopy) {
        throw PlatformException(code: 'UNAVAILABLE');
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> disposeTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('ошибка установки защиты больше не оставляет пустой экран',
      (tester) async {
    failProtection = true;
    await tester.pumpWidget(
      const MaterialApp(
        home: SensitiveContent(
          capabilities: android,
          channel: channel,
          child: Text('Секретный экран'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Секретный экран'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  });

  testWidgets('после сбоя защиты следующий экран повторяет попытку и работает',
      (tester) async {
    failProtection = true;
    await tester.pumpWidget(
      const MaterialApp(
        home: SensitiveContent(
          capabilities: android,
          channel: channel,
          child: Text('Первый'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Первый'), findsOneWidget);
    await disposeTree(tester);

    failProtection = false;
    calls.clear();
    await tester.pumpWidget(
      const MaterialApp(
        home: SensitiveContent(
          capabilities: android,
          channel: channel,
          child: Text('Второй'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Второй'), findsOneWidget);
    expect(
      calls.where(
        (call) =>
            call.method == 'setSensitiveContent' && call.arguments == true,
      ),
      hasLength(1),
    );
    await disposeTree(tester);
  });

  testWidgets('успешная установка защиты скрывает содержимое до готовности',
      (tester) async {
    final gate = Completer<void>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'setSensitiveContent' && call.arguments == true) {
        await gate.future;
      }
      return null;
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: SensitiveContent(
          capabilities: android,
          channel: channel,
          child: Text('Защищено'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Защищено'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Защищено'), findsOneWidget);
    await disposeTree(tester);
  });

  testWidgets(
      'копирование секрета откатывается на обычный буфер при сбое канала',
      (tester) async {
    final platformCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });

    failCopy = true;
    await copySensitiveText(
      'secret-token',
      capabilities: android,
      channel: channel,
    );
    expect(platformCalls, hasLength(1));
    expect(platformCalls.single.method, 'Clipboard.setData');
    expect(
      (platformCalls.single.arguments as Map<Object?, Object?>)['text'],
      'secret-token',
    );

    platformCalls.clear();
    failCopy = false;
    calls.clear();
    await copySensitiveText(
      'secret-token',
      capabilities: android,
      channel: channel,
    );
    expect(platformCalls, isEmpty);
    expect(calls.single.method, 'copySensitiveText');
    expect(calls.single.arguments, 'secret-token');
  });
}
