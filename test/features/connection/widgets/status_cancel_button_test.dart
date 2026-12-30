// Тесты кнопки «Отмена» на карточке статуса во время подключения.

import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/models/protection_template.dart';
import 'package:fetu/features/connection/widgets/connection_status_view.dart';
import 'package:fetu/features/connection/widgets/dashboard_template_bar.dart';
import 'package:fetu/features/connection/widgets/home_header_geometry.dart';
import 'package:fetu/features/connection/widgets/status_dashboard_card.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _connecting = ConnectionStatusView(
  state: vpn.ConnectionState.connecting,
  error: null,
  switching: false,
  duration: 0,
  download: 0,
  upload: 0,
  ping: null,
);

const _preparing = ConnectionStatusView(
  state: vpn.ConnectionState.disconnected,
  error: null,
  switching: false,
  preparing: true,
  duration: 0,
  download: 0,
  upload: 0,
  ping: null,
);

const _connected = ConnectionStatusView(
  state: vpn.ConnectionState.connected,
  error: null,
  switching: false,
  duration: 45,
  download: 4096,
  upload: 2048,
  ping: null,
);

/// Карточка в рамке реальной шапки: высота берётся из [HomeHeaderGeometry].
Widget _host(
  ConnectionStatusView view, {
  VoidCallback? onCancel,
  double width = 390,
  double textScale = 1,
}) =>
    MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: Builder(
              builder: (context) {
                final geo = HomeHeaderGeometry.of(
                  context,
                  showsError: false,
                  width: width,
                );
                return SizedBox(
                  width: width,
                  height: geo.expanded,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: StatusDashboardCard(
                      view: view,
                      onCancelConnecting: onCancel,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

void main() {
  final cancel = find.byKey(const Key('status_cancel_connecting'));

  testWidgets('во время подключения есть «Отмена» и она вызывает обработчик',
      (tester) async {
    var cancelled = 0;
    await tester.pumpWidget(_host(_connecting, onCancel: () => cancelled++));
    await tester.pumpAndSettle();

    expect(cancel, findsOneWidget);
    expect(find.text('Отмена'), findsOneWidget);
    await tester.tap(cancel);
    expect(cancelled, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('во время подготовки маршрута тоже есть «Отмена»',
      (tester) async {
    var cancelled = 0;
    await tester.pumpWidget(_host(_preparing, onCancel: () => cancelled++));
    await tester.pumpAndSettle();

    expect(cancel, findsOneWidget);
    await tester.tap(cancel);
    expect(cancelled, 1);
  });

  testWidgets('без обработчика кнопки нет', (tester) async {
    await tester.pumpWidget(_host(_connecting));
    await tester.pumpAndSettle();

    expect(cancel, findsNothing);
  });

  testWidgets('на активном туннеле «Отмены» нет', (tester) async {
    await tester.pumpWidget(_host(_connected, onCancel: () {}));
    await tester.pumpAndSettle();

    expect(cancel, findsNothing);
  });

  testWidgets('зона нажатия кнопки не меньше 48 dp', (tester) async {
    await tester.pumpWidget(_host(_connecting, onCancel: () {}));
    await tester.pumpAndSettle();

    final size = tester.getSize(cancel);
    expect(size.height, greaterThanOrEqualTo(48));
  });

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('320 dp, масштаб текста $scale: без переполнения и в шапке',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final view in [_connecting, _preparing]) {
        await tester.pumpWidget(
          _host(view, onCancel: () {}, width: 320, textScale: scale),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(cancel, findsOneWidget);
        final header = tester.getSize(find.byType(SizedBox).first).height;
        final button = tester.getRect(cancel);
        expect(
          button.bottom,
          lessThanOrEqualTo(header + 0.5),
          reason: 'кнопка должна помещаться в высоту шапки',
        );
      }
    });
  }

  testWidgets(
      'во время переключения сервера нет «Отмена» и текста про проверку',
      (tester) async {
    const switching = ConnectionStatusView(
      state: vpn.ConnectionState.connecting,
      error: null,
      switching: true,
      duration: 0,
      download: 0,
      upload: 0,
      ping: null,
    );
    await tester.pumpWidget(_host(switching, onCancel: () {}));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Переключаем сервер'), findsOneWidget);
    expect(cancel, findsNothing);
    expect(
      find.textContaining('Защита не прерывается'),
      findsNothing,
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'подсказка и «Отмена» не перекрываются верхним бейджем и полосой шаблонов',
      (tester) async {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 1.5)]) {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                ),
                child: Builder(
                  builder: (context) {
                    final geo = HomeHeaderGeometry.of(
                      context,
                      showsError: false,
                      showsTemplates: true,
                      width: width,
                    );
                    return SizedBox(
                      width: width,
                      height: geo.expanded,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: StatusDashboardCard(
                          view: _connecting,
                          onCancelConnecting: () {},
                          activeTemplate: ProtectionTemplate.maximum,
                          onSelectTemplate: (_) {},
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badgeRect = tester.getRect(find.text('Подключаемся…'));
      final hintRect = tester.getRect(
        find.text('Обычно пара секунд. Другой сервер можно выбрать сразу.'),
      );
      final cancelRect = tester.getRect(cancel);
      final barRect = tester.getRect(find.byType(DashboardTemplateBar));

      expect(
        badgeRect.bottom,
        lessThanOrEqualTo(hintRect.top),
        reason: 'w=$width s=$scale',
      );
      expect(
        badgeRect.bottom,
        lessThanOrEqualTo(cancelRect.top),
        reason: 'w=$width s=$scale',
      );
      expect(
        hintRect.bottom,
        lessThanOrEqualTo(barRect.top),
        reason: 'w=$width s=$scale',
      );
      expect(
        cancelRect.bottom,
        lessThanOrEqualTo(barRect.top),
        reason: 'w=$width s=$scale',
      );
      if (scale <= 1.2 && width >= 312) {
        expect(hintRect.right, lessThanOrEqualTo(cancelRect.left));
      }
      expect(tester.takeException(), isNull, reason: 'w=$width s=$scale');
    }
  });
}
