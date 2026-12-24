import 'dart:async';

import 'package:fetu/core/app/app_messenger.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
        const FetuSensitiveContent(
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
        const FetuSensitiveContent(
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
        const FetuSensitiveContent(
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
        const FetuSensitiveContent(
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
      'при сбое нативного копирования на Android секрет не попадает в обычный буфер, а пользователь видит ошибку',
      (tester) async {
    final platformCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });

    failCopy = true;
    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: appScaffoldMessengerKey,
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                await copySensitiveText(
                  'secret-token',
                  capabilities: android,
                  channel: channel,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Скопировано')),
                  );
                }
              },
              child: const Text('copy'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('copy'));
    await tester.pumpAndSettle();

    expect(
      platformCalls.where((call) => call.method == 'Clipboard.setData'),
      isEmpty,
    );
    expect(find.text('Скопировано'), findsNothing);
    expect(
      find.text(AppLocalizationsRu().sensitiveContentCopyFailed),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await disposeTree(tester);

    failCopy = false;
    calls.clear();
    await copySensitiveText(
      'secret-token',
      capabilities: android,
      channel: channel,
    );
    expect(
      platformCalls.where((call) => call.method == 'Clipboard.setData'),
      isEmpty,
    );
    expect(calls.single.method, 'copySensitiveText');
    expect(calls.single.arguments, 'secret-token');
  });

  testWidgets('сбой нативного копирования без корневого мессенджера не бросает',
      (tester) async {
    failCopy = true;
    await copySensitiveText(
      'secret-token',
      capabilities: android,
      channel: channel,
    );
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.takeException(), isNull);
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
