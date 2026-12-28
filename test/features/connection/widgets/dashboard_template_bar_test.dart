import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/design_system/components/app_refresh_indicator.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/protection_template.dart';
import 'package:fetu/features/connection/widgets/connection_status_view.dart';
import 'package:fetu/features/connection/widgets/dashboard_template_bar.dart';
import 'package:fetu/features/connection/widgets/home_header_geometry.dart';
import 'package:fetu/features/connection/widgets/home_mobile_scroll.dart';
import 'package:fetu/features/connection/widgets/status_dashboard_card.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/widgets/protection_popover.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_setup.dart';
import '../../../helpers/vpn_channel_stub.dart';

Widget _host(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double width = 390,
  double textScale = 1.0,
}) =>
    MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 780),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: width,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );

const _activeView = ConnectionStatusView(
  state: vpn.ConnectionState.connected,
  error: null,
  switching: false,
  duration: 125,
  download: 12582912,
  upload: 6291456,
  totalTraffic: 987654321,
  ping: 42,
);

const _offView = ConnectionStatusView(
  state: vpn.ConnectionState.disconnected,
  error: null,
  switching: false,
  duration: 0,
  download: 0,
  upload: 0,
  ping: null,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('три микрокапсулы показывают выбор и переключаются тапом',
      (tester) async {
    ProtectionTemplate? picked;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _activeView,
          activeTemplate: ProtectionTemplate.smart,
          onSelectTemplate: (value) => picked = value,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Местные напрямую'), findsOneWidget);
    expect(find.text('Максимум'), findsOneWidget);
    expect(find.text('Мой список'), findsOneWidget);

    // Центральный «Максимум» стоит строго по центру карточки под «Защищено»
    // и визуально крупнее боковых крыльев.
    final cardRect = tester.getRect(find.byType(StatusDashboardCard));
    final maxCenter = tester.getCenter(find.text('Максимум')).dx;
    expect(maxCenter, moreOrLessEquals(cardRect.center.dx, epsilon: 0.5));
    final centerCapsuleRect =
        tester.getRect(find.byKey(const Key('template_bar_center_capsule')));
    final wingTrackRect =
        tester.getRect(find.byKey(const Key('template_bar_wing_track')));
    expect(centerCapsuleRect.height, greaterThan(wingTrackRect.height));
    final maxTextRect = tester.getRect(find.text('Максимум'));
    expect(maxTextRect.top, greaterThanOrEqualTo(centerCapsuleRect.top));
    expect(maxTextRect.bottom, lessThanOrEqualTo(centerCapsuleRect.bottom));

    expect(tester.getSize(find.text('Максимум')).height, greaterThan(0));
    final maxPill = find.ancestor(
      of: find.text('Максимум'),
      matching: find.byType(InkWell),
    );
    expect(tester.getSize(maxPill).height, greaterThanOrEqualTo(48));

    await tester.tap(find.text('Максимум'));
    expect(picked, ProtectionTemplate.maximum);

    await tester.tap(find.text('Мой список'));
    expect(picked, ProtectionTemplate.selective);
  });

  testWidgets('горизонтальный свайп переключает шаблоны и не зацикливается',
      (tester) async {
    final picks = <ProtectionTemplate>[];
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _offView,
          activeTemplate: ProtectionTemplate.smart,
          onSelectTemplate: picks.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Вправо из «Кроме местного» -> «Максимум».
    await tester.drag(find.byType(StatusDashboardCard), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(picks, [ProtectionTemplate.maximum]);

    // Влево из «Кроме местного» -> остаёмся на краю.
    picks.clear();
    await tester.drag(find.byType(StatusDashboardCard), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(picks, isEmpty);
  });

  testWidgets('свайп в RTL зеркально следует за пальцем', (tester) async {
    final picks = <ProtectionTemplate>[];
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _offView,
          activeTemplate: ProtectionTemplate.smart,
          onSelectTemplate: picks.add,
        ),
        direction: TextDirection.rtl,
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(StatusDashboardCard), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(picks, [ProtectionTemplate.maximum]);
  });

  testWidgets('стрелки перемещают фокус, Enter включает выбранный шаблон',
      (tester) async {
    final picks = <ProtectionTemplate>[];
    await tester.pumpWidget(
      _host(
        DashboardTemplateBar(
          activeTemplate: ProtectionTemplate.smart,
          tunnelActive: true,
          onSelect: picks.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    Focus.of(tester.element(find.text('Местные напрямую'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();

    // Перемещение фокуса стрелкой не должно само включать полную защиту.
    expect(picks, isEmpty);
    expect(
      Focus.of(tester.element(find.text('Максимум'))).hasPrimaryFocus,
      isTrue,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(picks, [ProtectionTemplate.maximum]);
  });

  testWidgets('кнопка «Отмена» не перекрывается зоной нажатия полосы шаблонов',
      (tester) async {
    var cancelled = 0;
    final picks = <ProtectionTemplate>[];
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: const ConnectionStatusView(
            state: vpn.ConnectionState.connecting,
            error: null,
            switching: false,
            duration: 0,
            download: 0,
            upload: 0,
            ping: null,
          ),
          onCancelConnecting: () => cancelled++,
          activeTemplate: ProtectionTemplate.smart,
          onSelectTemplate: picks.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cancelPill = find.byKey(const Key('status_cancel_connecting'));
    final bar = find.byType(DashboardTemplateBar);
    expect(
      tester.getRect(cancelPill).bottom,
      lessThanOrEqualTo(tester.getRect(bar).top),
    );

    await tester.tap(cancelPill);
    expect(cancelled, 1);
    expect(picks, isEmpty);
  });

  testWidgets('320dp + textScaler 2.0: нет overflow с полосой шаблонов',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const views = [
      _activeView,
      _offView,
      ConnectionStatusView(
        state: vpn.ConnectionState.error,
        error: ConnectionError.connectFailed,
        switching: false,
        duration: 0,
        download: 0,
        upload: 0,
        ping: null,
      ),
    ];

    for (final view in views) {
      await tester.pumpWidget(
        _host(
          StatusDashboardCard(
            view: view,
            activeTemplate: ProtectionTemplate.maximum,
            onSelectTemplate: (_) {},
          ),
          width: 320,
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // При 320dp + textScaler 2.0 текст не выходит за границы своих капсул.
    final centerCapsuleRect =
        tester.getRect(find.byKey(const Key('template_bar_center_capsule')));
    final wingTrackRect =
        tester.getRect(find.byKey(const Key('template_bar_wing_track')));
    final maxTextRect = tester.getRect(find.text('Максимум'));
    expect(maxTextRect.top, greaterThanOrEqualTo(centerCapsuleRect.top));
    expect(maxTextRect.bottom, lessThanOrEqualTo(centerCapsuleRect.bottom));
    final smartTextRect = tester.getRect(find.text('Местные напрямую'));
    expect(smartTextRect.top, greaterThanOrEqualTo(wingTrackRect.top));
    expect(smartTextRect.bottom, lessThanOrEqualTo(wingTrackRect.bottom));

    for (final t in [0.0, 0.2, 0.5, 1.0]) {
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              final geo = HomeHeaderGeometry.of(
                context,
                showsError: false,
                showsTemplates: true,
              );
              return SizedBox(
                height: geo.expanded,
                child: CollapsingStatusCard(
                  view: _activeView,
                  t: t,
                  showsTemplates: true,
                  activeTemplate: ProtectionTemplate.smart,
                ),
              );
            },
          ),
          width: 320,
          textScale: 2.0,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('меню щита не дублирует Полную защиту, Маршрут и Сценарии',
      (tester) async {
    stubDisconnectedVpnChannel(tester);
    await setupTestDependencies();
    addTearDown(() async => sl.reset());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsController>.value(
            value: sl<SettingsController>(),
          ),
          ChangeNotifierProvider<StrictIsolationCoordinator>.value(
            value: sl<StrictIsolationCoordinator>(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showProtectionPopover(context),
                  child: const Text('Щит'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Щит'));
    await tester.pumpAndSettle();

    expect(find.text('Защита от утечек'), findsOneWidget);
    expect(find.text('Следить за адресом'), findsOneWidget);
    expect(find.text('Скрыть от устройств в Wi-Fi'), findsOneWidget);
    expect(find.text('Дополнительно'), findsNothing);
    expect(find.text('Новые адреса (IPv6)'), findsNothing);
    expect(find.text('Если Fetu закроет телефон'), findsNothing);
    expect(find.text('Системная защита Android'), findsNothing);
    expect(find.text('Полная защита'), findsNothing);
    expect(find.text('Защита работает, но есть замечания'), findsNothing);
    expect(find.text('Маршрут защиты'), findsNothing);
    expect(find.text('Сценарии'), findsNothing);
  });

  testWidgets('пауза защиты живёт внутри дашборда с нашими капсулами',
      (tester) async {
    var continued = 0;
    var opened = 0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: const ConnectionStatusView(
            state: vpn.ConnectionState.error,
            error: ConnectionError.killSwitchActive,
            switching: false,
            ipMismatch: true,
            duration: 0,
            download: 0,
            upload: 0,
            ping: null,
          ),
          pauseRoute: 'RU (1.2.•.4) → NL (5.6.•.8)',
          pauseMessage: 'Адрес сменился — интернет на паузе.',
          pausePrimaryLabel: 'Продолжить',
          pausePrimaryIcon: Icons.check_rounded,
          onPausePrimary: () => continued++,
          pauseSecondaryLabel: 'Открыть сеть',
          pauseSecondaryIcon: Icons.lock_open_rounded,
          onPauseSecondary: () => opened++,
          activeTemplate: ProtectionTemplate.maximum,
          onSelectTemplate: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('На паузе'), findsOneWidget);
    expect(find.text('Ошибка'), findsNothing);
    expect(find.text('RU (1.2.•.4) → NL (5.6.•.8)'), findsOneWidget);
    expect(find.text('Адрес сменился — интернет на паузе.'), findsOneWidget);

    // Обе кнопки равной ширины и симметричны относительно центра карточки.
    final cardCenterX =
        tester.getRect(find.byType(StatusDashboardCard)).center.dx;
    final primaryRect = tester.getRect(
      find.ancestor(
        of: find.text('Продолжить'),
        matching: find.byType(InkWell),
      ),
    );
    final secondaryRect = tester.getRect(
      find.ancestor(
        of: find.text('Открыть сеть'),
        matching: find.byType(InkWell),
      ),
    );
    expect(
      primaryRect.width,
      moreOrLessEquals(secondaryRect.width, epsilon: 1),
    );
    expect(
      (cardCenterX - primaryRect.right),
      moreOrLessEquals(secondaryRect.left - cardCenterX, epsilon: 1),
    );

    await tester.tap(find.text('Продолжить'));
    await tester.tap(find.text('Открыть сеть'));
    expect(continued, 1);
    expect(opened, 1);

    // Проверка узкого экрана 320dp с крупным шрифтом 2.0x — без overflow.
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: const ConnectionStatusView(
            state: vpn.ConnectionState.error,
            error: ConnectionError.killSwitchActive,
            switching: false,
            ipMismatch: true,
            duration: 0,
            download: 0,
            upload: 0,
            ping: null,
          ),
          pauseRoute: 'RU (46.191.•.47) → PL (31.76.•.252)',
          pauseMessage: 'Адрес сменился — интернет на паузе.',
          pausePrimaryLabel: 'Продолжить',
          pausePrimaryIcon: Icons.check_rounded,
          onPausePrimary: () {},
          pauseSecondaryLabel: 'Открыть сеть',
          pauseSecondaryIcon: Icons.lock_open_rounded,
          onPauseSecondary: () {},
          activeTemplate: ProtectionTemplate.maximum,
          onSelectTemplate: (_) {},
        ),
        width: 320,
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'свайп по единой капсуле внутри CustomScrollView и AppRefreshIndicator работает и тянет через 2 слота',
      (tester) async {
    final picks = <ProtectionTemplate>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 780,
            child: AppRefreshIndicator(
              onRefresh: () async {},
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: StatusDashboardCard(
                        view: _offView,
                        activeTemplate: ProtectionTemplate.smart,
                        onSelectTemplate: picks.add,
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => SizedBox(height: 60, child: Text('row $i')),
                      childCount: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Короткий свайп вправо прямо по капсуле (со слабым наклоном) -> «Максимум».
    await tester.drag(find.byType(DashboardTemplateBar), const Offset(52, 6));
    await tester.pumpAndSettle();
    expect(picks, [ProtectionTemplate.maximum]);

    // Протяжка через всю капсулу слева направо -> сразу «Мой список».
    picks.clear();
    final barRect = tester.getRect(find.byType(DashboardTemplateBar));
    await tester.dragFrom(
      Offset(barRect.left + 40, barRect.center.dy),
      Offset(barRect.width - 80, 0),
    );
    await tester.pumpAndSettle();
    expect(picks, [ProtectionTemplate.selective]);
  });

  testWidgets('свайп поверх списка серверов в HomeMobileScroll меняет режим',
      (tester) async {
    stubDisconnectedVpnChannel(tester);
    await setupTestDependencies();
    final templates = sl<ProtectionTemplateController>();
    addTearDown(() async => sl.reset());

    await templates.select(ProtectionTemplate.smart);
    expect(templates.active, ProtectionTemplate.smart);

    final scrollCtrl = ScrollController();
    addTearDown(scrollCtrl.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ProtectionTemplateController>.value(
        value: templates,
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => SizedBox(
                width: 390,
                height: 780,
                child: HomeMobileScroll(
                  controller: scrollCtrl,
                  onRefresh: () async {},
                  pinned: false,
                  header: HomeHeaderGeometry.of(
                    context,
                    showsError: false,
                    showsTemplates: true,
                  ),
                  expandedPanel: const SizedBox(height: 120),
                  compactBar: const SizedBox(height: 44),
                  hasTemplates: true,
                  activeTemplate: templates.active,
                  banner: const SizedBox.shrink(),
                  lists: [
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => SizedBox(
                          height: 64,
                          child: Center(child: Text('Сервер $i')),
                        ),
                        childCount: 8,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Горизонтальный свайп вправо прямо поверх списка серверов -> «Максимум».
    await tester.drag(find.text('Сервер 2'), const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(templates.active, ProtectionTemplate.maximum);
  });
}
