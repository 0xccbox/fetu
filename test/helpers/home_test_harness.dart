import 'package:fetu/app.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/connection/widgets/compact_connect_button.dart';
import 'package:fetu/features/connection/widgets/connection_button.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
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
}) async {
  await setupTestDependencies(
    tcpProbe: tcpProbe,
    fetcher: fetcher,
    smartSelectHandler: smartSelectHandler,
  );
  await GetIt.instance<SettingsController>().setMode(UiExperienceMode.simple);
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
  }) async {
    attemptedNode = node;
    throw const VpnChannelException(
      'Unavailable',
      code: 'VPN_CORE_UNAVAILABLE',
    );
  }
}

/// Название действия основной кнопки: полной или компактной, смотря что видно.
String connectionLabel(WidgetTester tester) {
  final full = find.byType(ConnectionButton);
  if (full.hitTestable().evaluate().isNotEmpty) {
    return tester.widget<ConnectionButton>(full).label;
  }
  return tester
      .widget<CompactConnectButton>(find.byType(CompactConnectButton))
      .label;
}

/// Вертикальный скролл содержимого экрана, без формы и сообщений об ошибках.
Finder get verticalScrollable => find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axis == Axis.vertical,
      ),
    );
