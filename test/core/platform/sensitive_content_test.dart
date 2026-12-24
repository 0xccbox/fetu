import 'dart:async';

import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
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

  Widget app(Widget home) => MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      );

  testWidgets('ошибка защиты скрывает содержимое и позволяет повторить',
      (tester) async {
    failProtection = true;
    await tester.pumpWidget(
      app(
        const SensitiveContent(
          capabilities: android,
          channel: channel,
          child: Text('Секретный экран'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Секретный экран'), findsNothing);
    expect(
      find.text(AppLocalizationsRu().sensitiveContentUnavailable),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    failProtection = false;
    await tester.tap(find.text(AppLocalizationsRu().sensitiveContentRetry));
    await tester.pumpAndSettle();

    expect(find.text('Секретный экран'), findsOneWidget);
    expect(
      calls.where(
        (call) =>
            call.method == 'setSensitiveContent' && call.arguments == true,
      ),
      hasLength(2),
    );
    await disposeTree(tester);
  });

  testWidgets('после сбоя защиты следующий экран повторяет попытку и работает',
      (tester) async {
    failProtection = true;
    await tester.pumpWidget(
      app(
        const SensitiveContent(
          capabilities: android,
          channel: channel,
          child: Text('Первый'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Первый'), findsNothing);
    await disposeTree(tester);

    failProtection = false;
    calls.clear();
    await tester.pumpWidget(
      app(
        const SensitiveContent(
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
      app(
        const SensitiveContent(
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
      'при сбое нативного копирования на Android секрет не попадает в обычный буфер',
      (tester) async {
    final platformCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });

    failCopy = true;
    await expectLater(
      copySensitiveText(
        'secret-token',
        capabilities: android,
        channel: channel,
      ),
      throwsA(isA<PlatformException>()),
    );
    expect(platformCalls, isEmpty);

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

  testWidgets('на платформе без sensitive content копирование идёт в буфер',
      (tester) async {
    final platformCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });

    await copySensitiveText(
      'secret-token',
      capabilities: const PlatformCapabilities(PlatformKind.windows),
      channel: channel,
    );
    expect(calls, isEmpty);
    expect(platformCalls, hasLength(1));
    expect(platformCalls.single.method, 'Clipboard.setData');
    expect(
      (platformCalls.single.arguments as Map<Object?, Object?>)['text'],
      'secret-token',
    );
  });
}
