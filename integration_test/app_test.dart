import 'dart:io';
import 'dart:ui' as ui;

import 'package:fetu/app.dart';
import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/di/service_locator.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/secure_subscription_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/screens/home_screen.dart';
import 'package:fetu/features/connection/widgets/connection_status_panel.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test/helpers/subscription_fixtures.dart';
import '../test/helpers/test_setup.dart';
import '../test/helpers/test_storage.dart';

const _fixtureUrl = 'https://provider.example/sub';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android: прежняя запись переносится в защищённое хранилище',
    (_) async {
      const key = 'fetu.integration.storage.probe';
      const fixture = 'disposable synthetic subscription';
      final legacy = TestStorage();
      final secure = SerializedSecureStorage(
        const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        ),
      );
      final storage = SecureSubscriptionStorage(legacy: legacy, secure: secure);
      addTearDown(() => storage.delete(key: key));
      await legacy.write(key: key, value: fixture);
      expect(await storage.read(key: key), fixture);
      expect(await legacy.read(key: key), isNull);
      expect(await secure.read(key: key), fixture);
    },
    skip: !Platform.isAndroid,
  );

  testWidgets('Android: запуск, форма и список V4, отказ без ядра', (
    tester,
  ) async {
    final frame = GlobalKey();
    tester.platformDispatcher.localesTestValue = const [Locale('ru')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    // Реальный нативный канал, но подписка и настройки только в памяти.
    await setupTestDependencies(
      fetcher: (url) async {
        expect(url, _fixtureUrl);
        return asJson(_previewFixture());
      },
    );
    final services = GetIt.instance;
    final connection = services<ConnectionController>();
    addTearDown(() async {
      connection.dispose();
      await services.reset();
    });
    await services<SettingsController>().setMode(UiExperienceMode.simple);
    await tester.pumpWidget(
      RepaintBoundary(key: frame, child: const FetuApp()),
    );
    await tester.pumpAndSettle();

    // Пустой экран сразу показывает встроенную форму добавления подписки.
    expect(find.text('Добавьте первую подписку'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await _capture(frame, 'home-empty');

    await tester.enterText(find.byType(TextField), _fixtureUrl);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Загрузить'));
    await tester.pumpAndSettle();
    expect(services<SubscriptionController>().nodes, hasLength(5));
    final tiles = find.byType(ServerSelectionTile);
    final scrollable = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.widgetWithText(ServerSelectionTile, 'Paris-01'),
      120,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    final list = tiles.hitTestable();
    expect(list, findsWidgets);
    await _capture(frame, 'server-list');

    final scroll = tester.state<ScrollableState>(scrollable);
    scroll.position.jumpTo(0);
    await tester.pumpAndSettle();
    await _capture(frame, 'home-selected');

    if (Platform.isAndroid &&
        !await VpnMethodChannel.instance.isVpnAvailable()) {
      // Синтетические адреса не передаём сборкам с рабочим ядром.
      // Тап по серверу сам запускает подключение.
      await tester.tap(list.first);
      await tester.pumpAndSettle();
      expect(
        find.text('В этой сборке отсутствует сетевое ядро'),
        findsOneWidget,
      );
      expect(connection.state.isActive, isFalse);
      expect(find.byType(TextField), findsNothing);
      await tester.scrollUntilVisible(
        find.widgetWithText(ServerSelectionTile, 'Paris-01'),
        120,
        scrollable: scrollable,
      );
      expect(find.byType(CompactStatusBar).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Android: окно показывается сразу, сохранённая подписка догружается в фоне',
    (tester) async {
      await GetIt.instance.reset();
      // Сохраняем подписку в реальное защищённое хранилище (как после прошлого запуска).
      final hive = HiveStorage();
      await hive.init();
      final secure = SerializedSecureStorage(
        const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        ),
      );
      final seedStorage = SecureSubscriptionStorage(
        secure: secure,
        legacy: hive,
        compactLegacy: hive.compact,
      );
      final savedFixture = {
        ...minimalSubscription(
          nodes: [_node('berlin', 'Berlin-01', 'DE', 'Берлин')],
        ),
        'name': 'Saved Provider',
      };
      final seed = SubscriptionController(
        storage: seedStorage,
        fetcher: (_) async => asJson(savedFixture),
      );
      await seed.addFromRaw(asJson(savedFixture));
      seed.dispose();
      await hive.close();

      // Реальная сборка DI, как в main(): старт не ждёт чтения подписки.
      await setupDependencies();
      final services = GetIt.instance;
      addTearDown(() async {
        await services.reset(dispose: true);
        final cleanup = HiveStorage();
        await cleanup.init();
        await cleanup.clear();
        await cleanup.close();
        await secure.delete(key: SubscriptionConstants.storageKey);
        await secure.delete(key: SubscriptionConstants.extraIndexKey);
      });
      await services<SettingsController>().setMode(UiExperienceMode.simple);
      final providers = services<ProvidersController>();

      await tester.pumpWidget(const FetuApp());
      await tester.pump();
      expect(find.byType(HomeScreen), findsOneWidget);

      await providers.ready;
      await tester.pumpAndSettle();
      expect(find.text('Berlin-01'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: !Platform.isAndroid,
  );
}

Future<void> _capture(GlobalKey frame, String name) async {
  if (!const bool.fromEnvironment('FETU_CAPTURE_HOME')) return;
  final boundary =
      frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2);
  try {
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = await getTemporaryDirectory();
    await File('${dir.path}/fetu-v4-$name.png')
        .writeAsBytes(png!.buffer.asUint8List());
  } finally {
    image.dispose();
  }
}

Map<String, dynamic> _previewFixture() => {
      ...minimalSubscription(
        nodes: [
          _node('berlin', 'Berlin-01', 'DE', 'Берлин'),
          _node('tokyo', 'Tokyo-01', 'JP', 'Токио'),
          _node('ny', 'New York-01', 'US', 'Нью-Йорк'),
          _node('helsinki', 'Helsinki-01', 'FI', 'Хельсинки'),
          _node('paris', 'Paris-01', 'FR', 'Париж'),
        ],
      ),
      'name': 'Demo Provider',
      'branding': {
        'links': {
          'telegram': 'https://provider.example/telegram',
          'website': 'https://provider.example/',
          'support': 'https://provider.example/help',
        },
      },
    };

Map<String, dynamic> _node(
  String id,
  String name,
  String country,
  String city,
) =>
    {
      ...validNode(id: id),
      'name': name,
      'country': country,
      'city': city,
      'domains': [
        {'address': '$id.example', 'type': 'domain', 'status': 'active'},
      ],
    };
