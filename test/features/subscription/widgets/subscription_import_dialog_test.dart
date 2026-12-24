import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/features/subscription/widgets/tv_deep_link_coordinator.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(TvDeepLinkCoordinator, GlobalKey<NavigatorState>)> pumpApp(
    WidgetTester tester,
  ) async {
    const channel = MethodChannel('test/import_deep_link');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final navKey = GlobalKey<NavigatorState>();
    final deepLink = DeepLinkChannel(channel: channel);
    final coordinator =
        TvDeepLinkCoordinator(channel: deepLink, navigatorKey: navKey);
    addTearDown(() async {
      await coordinator.dispose();
      deepLink.dispose();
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
    return (coordinator, navKey);
  }

  testWidgets('ссылка fetu://import сначала спрашивает, откуда подписка',
      (tester) async {
    final (coordinator, _) = await pumpApp(tester);
    final pending = coordinator.handleUri(
      'fetu://import?url=${Uri.encodeComponent('https://subscriptions.example:8443/sub/example-secret?token=example-query')}',
    );
    await tester.pumpAndSettle();

    expect(find.text('Добавить подписку?'), findsOneWidget);
    expect(
      find.textContaining('https://subscriptions.example:8443'),
      findsOneWidget,
    );
    expect(find.textContaining('example-secret'), findsNothing);
    expect(find.textContaining('example-query'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).autofocus,
      isFalse,
    );

    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    await pending;
    await coordinator.handleUri(
      'fetu://import?url=${Uri.encodeComponent('https://second.example/sub')}',
    );
    await tester.pumpAndSettle();
    expect(find.text('Добавить подписку?'), findsNothing);
  });

  testWidgets('чужая схема или небезопасный адрес диалог не открывают',
      (tester) async {
    final (coordinator, _) = await pumpApp(tester);
    await coordinator.handleUri('fetu://import?url=javascript%3Aalert(1)');
    await coordinator.handleUri('https://example.com/');
    await tester.pumpAndSettle();
    expect(find.text('Добавить подписку?'), findsNothing);
  });
}
