import 'package:fetu/app.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/subscription_fixtures.dart';
import 'helpers/test_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Инициализируем тестовые зависимости (без нативных плагинов)
    await setupTestDependencies(
      fetcher: (_) async => asJson(minimalSubscription()),
    );
  });

  tearDownAll(() => GetIt.instance.reset());

  testWidgets('Первый запуск: экран выбора режима → выбор → HomeScreen', (
    tester,
  ) async {
    // Локаль теста — русский (шаблон локализации):
    // WidgetsApp разрешает язык по списку locales платформенного диспатчера.
    TestWidgetsFlutterBinding.instance.platformDispatcher.localesTestValue =
        const [
      Locale('ru', 'RU'),
    ];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

    // Первый кадр уже запускает сверку с нативным VPN. Без ответа остаётся
    // таймер ожидания getStatus, который на CI переживает окончание теста.
    const channel = MethodChannel('com.fetu.app/method_channel');
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <String>[];
    var statusReads = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getStatus') {
        statusReads++;
        return 'disconnected';
      }
      calls.add(call.method);
      if (call.method == 'connect') {
        throw PlatformException(code: 'VPN_CORE_UNAVAILABLE');
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const FetuApp());
    await tester.pumpAndSettle();
    expect(statusReads, greaterThan(0));

    // Один интерфейс: приложение сразу открывает главный экран.
    // В шапке нет названия, до подключения нет «нулевой» телеметрии.
    expect(find.text('Fetu'), findsNothing);
    expect(find.text('Отключено'), findsOneWidget);
    expect(find.text('Серверы пока не добавлены'), findsOneWidget);
    expect(find.textContaining('B/s'), findsNothing);
    expect(GetIt.instance<ConnectionController>().state.name, 'disconnected');

    expect(
      GetIt.instance<SettingsController>().language,
      AppLanguageMode.system,
    );

    // Без подписки форма ввода открыта сразу на главном экране — без второго окна.
    expect(find.text('Добавьте первую подписку'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(calls, isEmpty);

    await tester.enterText(find.byType(TextField), 'invalid-link');
    await tester.pump();
    await tester.tap(find.text('Загрузить'));
    await tester.pumpAndSettle();
    expect(
      find.text('Поддерживаются https:// ссылки'),
      findsOneWidget,
    );

    // Кнопка «+» в шапке при необходимости открывает шторку, которую можно смахнуть.
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.tapAt(const Offset(20, 40));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Отключено'), findsOneWidget);
    expect(GetIt.instance<ConnectionController>().state.name, 'disconnected');
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      final controller = GetIt.instance<SubscriptionController>();
      await controller.addFromUrl('https://provider.example/sub\u0000\u0000');
    });
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      GetIt.instance<SubscriptionController>().subscriptionUrl,
      'https://provider.example/sub',
    );
    expect(GetIt.instance<SubscriptionController>().nodes, hasLength(1));
    expect(calls, isEmpty);

    final connection = GetIt.instance<ConnectionController>();
    final node = GetIt.instance<SubscriptionController>().nodes.single;
    await connection.connectFromSelection(node.toServerNode);
    await tester.pumpAndSettle();
    // Сервис также сообщает Android, что трафик ещё проверяется; проверяем
    // сам вызов подключения, не завязываясь на служебную индикацию.
    expect(calls.where((method) => method == 'connect'), ['connect']);
    expect(
      find.text(
        'Эта сборка Fetu не умеет включать VPN. Установите Fetu из официального источника.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    connection.dispose();
  });
}
