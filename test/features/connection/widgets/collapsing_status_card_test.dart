import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/widgets/connection_status_view.dart';
import 'package:fetu/features/connection/widgets/home_header_geometry.dart';
import 'package:fetu/features/connection/widgets/status_dashboard_card.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _view = ConnectionStatusView(
  state: vpn.ConnectionState.connected,
  error: null,
  switching: false,
  duration: 3725,
  download: 12582912,
  upload: 6291456,
  totalTraffic: 987654321,
  ping: 42,
);

Widget _host(double width, double scale, double t) => MediaQuery(
      data: MediaQueryData(
        size: Size(width, 640),
        textScaler: TextScaler.linear(scale),
      ),
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ru'), Locale('en')],
        locale: const Locale('ru'),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              final geo = HomeHeaderGeometry.of(context, showsError: false);
              final height = geo.expanded - (geo.expanded - geo.compact) * t;
              return Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: width,
                  height: height,
                  child: CollapsingStatusCard(view: _view, t: t),
                ),
              );
            },
          ),
        ),
      ),
    );

void main() {
  testWidgets('CollapsingStatusCard: без overflow на всём пути сворачивания', (
    tester,
  ) async {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0), (280.0, 2.2)]) {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      for (final t in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]) {
        await tester.pumpWidget(_host(width, scale, t));
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: 'w=$width s=$scale t=$t',
        );
      }
    }
  });

  testWidgets('CollapsingStatusCard: трафик собран со стрелкой по центру',
      (tester) async {
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    const traffic = 512 * 1024;
    const view = ConnectionStatusView(
      state: vpn.ConnectionState.connected,
      error: null,
      switching: false,
      duration: 3725,
      download: 12582912,
      upload: 6291456,
      totalTraffic: traffic,
      ping: 42,
    );
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(390, 640)),
        child: MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('ru'), Locale('en')],
          locale: Locale('ru'),
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 640,
              child: CollapsingStatusCard(view: view, t: 0),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final timerRect = tester.getRect(
      find.text(ConnectionMetrics.formatDurationCompact(3725)),
    );
    final iconRect = tester.getRect(find.byIcon(Icons.swap_vert_rounded));
    final trafficRect = tester.getRect(
      find.text(ConnectionMetrics.formatTrafficMbGb(traffic)),
    );
    expect(trafficRect.left - iconRect.right, inInclusiveRange(0, 6));
    expect(
      (iconRect.left + trafficRect.right) / 2,
      closeTo(timerRect.center.dx, 1.0),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('CollapsingStatusCard: свёрнутая карточка уже и ниже развёрнутой',
      (tester) async {
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    Future<Size> cardSize(double t) async {
      await tester.pumpWidget(_host(390, 1, t));
      await tester.pump();
      return tester.getSize(
        find
            .descendant(
              of: find.byType(CollapsingStatusCard),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
    }

    final open = await cardSize(0);
    final closed = await cardSize(1);
    expect(closed.width, lessThan(open.width));
    expect(closed.height, lessThan(open.height));
    // Время остаётся видимым, боковые показатели исчезают.
    expect(
      find.text(ConnectionMetrics.formatDurationCompact(3725)),
      findsOneWidget,
    );
  });
}
