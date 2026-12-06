import 'package:fetu/app.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/connection_status_panel.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'subscription_fixtures.dart';
import 'test_setup.dart';

const _channel = MethodChannel('com.fetu.app/method_channel');

/// Готовит зависимости для главного экрана без реальных сетевых запросов.
Future<void> setUpHomeDependencies({
  TcpPingProbe? tcpProbe,
  SubscriptionFetcher? fetcher,
  SmartSelectApiHandler? smartSelectHandler,
  bool showConnectHint = false,
}) async {
  await setupTestDependencies(
    tcpProbe: tcpProbe,
    fetcher: fetcher,
    smartSelectHandler: smartSelectHandler,
  );
  final settings = GetIt.instance<SettingsController>();
  await settings.setMode(UiExperienceMode.simple);
  // Одноразовая подсказка сдвигает список: в тестах раскладки она скрыта.
  if (!showConnectHint) await settings.markConnectHintSeen();
}

/// Запускает главный экран с указанным размером, локалью и подпиской.
Future<void> bootHome(
  WidgetTester tester,
  Size size, {
  Locale locale = const Locale('en'),
  Map<String, dynamic>? subscription,
  VpnConnectionService? service,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.localesTestValue = [locale];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, (call) async {
    expect(call.method, 'getStatus');
    return 'disconnected';
  });
  addTearDown(() async {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearLocalesTestValue();
    messenger.setMockMethodCallHandler(_channel, null);
    await GetIt.instance.reset();
  });
  // Парсер запускает Isolate, а контроллер — периодический таймер.
  final connection = await tester.runAsync(() async {
    if (subscription != null) {
      await GetIt.instance<SubscriptionController>()
          .addFromRaw(asJson(subscription));
    }
    final services = GetIt.instance;
    if (service != null) {
      await services.unregister<ConnectionController>();
      final controller = ConnectionController(service);
      services.registerSingleton(controller);
      return controller;
    }
    return services<ConnectionController>();
  });
  addTearDown(() => connection?.dispose());
  await tester.pumpWidget(const FetuApp());
  await tester.pumpAndSettle();
}

/// Имитирует сборку без сетевого ядра и сохраняет запрошенный узел.
class RejectedHomeSession extends VpnConnectionService {
  /// Создаёт заглушку без нативного канала.
  RejectedHomeSession() : super(mode: VpnServiceMode.mock);

  /// Последняя попытка подключения.
  ServerNode? attemptedNode;

  @override
  Future<void> connect(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    attemptedNode = node;
    throw const VpnChannelException(
      'Unavailable',
      code: 'VPN_CORE_UNAVAILABLE',
    );
  }
}

/// Строка сервера по названию.
Finder serverRow(String name) => find.widgetWithText(ServerSelectionTile, name);

/// Развёрнутая шапка со статусом защиты.
Finder get statusPanel => find.byType(ConnectionStatusPanel);

/// Компактная закреплённая полоса, видимая после прокрутки.
Finder get compactBar => find.byType(CompactStatusBar);

/// Нажимает строку сервера, при необходимости прокрутив список до неё.
Future<void> tapServer(WidgetTester tester, String name) async {
  final row = serverRow(name);
  await tester.scrollUntilVisible(
    row,
    120,
    scrollable: verticalScrollable,
  );
  await tester.pumpAndSettle();
  await tester.tap(row.hitTestable());
}

/// Ждёт завершения mock-подключения (таймер 2 с) и анимаций.
Future<void> settleConnection(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

/// Вертикальный скролл содержимого экрана, без формы и сообщений об ошибках.
Finder get verticalScrollable => find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axis == Axis.vertical,
      ),
    );
