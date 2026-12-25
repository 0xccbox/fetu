// Тесты карточки статуса: этапы подключения, кнопка «Повторить» для
// исправимых ошибок и «Понятно» для ошибок-подсказок.

import 'package:fetu/design_system/components/app_animated_text.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_metrics.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/widgets/connection_error_actions.dart';
import 'package:fetu/features/connection/widgets/connection_status_view.dart';
import 'package:fetu/features/connection/widgets/home_header_geometry.dart';
import 'package:fetu/features/connection/widgets/status_dashboard_card.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(
  StatusDashboardCard card, {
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
            child: SizedBox(
              width: width,
              child: Align(
                alignment: Alignment.topCenter,
                child: card,
              ),
            ),
          ),
        ),
      ),
    );

ConnectionStatusView _view({
  required vpn.ConnectionState state,
  ConnectionError? error,
  bool preparing = false,
}) =>
    ConnectionStatusView(
      state: state,
      error: error,
      switching: false,
      preparing: preparing,
      duration: 0,
      download: 0,
      upload: 0,
      ping: null,
    );

ConnectionStatusView _activeView({
  int duration = 45,
  int download = 4096,
  int upload = 2048,
  int totalTraffic = 0,
}) =>
    ConnectionStatusView(
      state: vpn.ConnectionState.connected,
      error: null,
      switching: false,
      duration: duration,
      download: download,
      upload: upload,
      totalTraffic: totalTraffic,
      ping: null,
    );

void main() {
  testWidgets('тик таймера и скоростей обновляет значения сразу, без затухания',
      (tester) async {
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _activeView(duration: 45, upload: 2048, download: 4096),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final oldTimer = ConnectionMetrics.formatDurationCompact(45);
    final oldUpload = ConnectionMetrics.formatSpeed(2048);
    final oldDownload = ConnectionMetrics.formatSpeed(4096);
    expect(find.text(oldTimer), findsOneWidget);
    // Значения телеметрии — обычный текст без кроссфейда: секундный тик
    // не должен мигать и «прыгать».
    for (final value in [oldTimer, oldUpload, oldDownload]) {
      expect(
        find.ancestor(
          of: find.text(value),
          matching: find.byType(AppAnimatedText),
        ),
        findsNothing,
      );
    }

    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _activeView(
            duration: 46,
            upload: 512 * 1024,
            download: 12 * 1024 * 1024,
          ),
        ),
      ),
    );
    await tester.pump();

    // Старые значения исчезают в первом же кадре, новые видны сразу.
    expect(find.text(oldTimer), findsNothing);
    expect(find.text(oldUpload), findsNothing);
    expect(find.text(oldDownload), findsNothing);
    expect(
      find.text(ConnectionMetrics.formatDurationCompact(46)),
      findsOneWidget,
    );
    expect(
      find.text(ConnectionMetrics.formatSpeed(512 * 1024)),
      findsOneWidget,
    );
    expect(
      find.text(ConnectionMetrics.formatSpeed(12 * 1024 * 1024)),
      findsOneWidget,
    );
  });

  testWidgets(
      'смена скоростей на узком экране не меняет размер и положение цифр',
      (tester) async {
    const narrowWidth = 320.0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _activeView(upload: 0, download: 0),
        ),
        width: narrowWidth,
      ),
    );
    await tester.pumpAndSettle();

    final zero = ConnectionMetrics.formatSpeed(0);
    final slow = ConnectionMetrics.formatSpeed(500 * 1024);
    final fast = ConnectionMetrics.formatSpeed(999 * 1024 * 1024);
    expect(find.text(zero), findsNWidgets(2));
    final zeroRects = [
      for (var i = 0; i < 2; i++) tester.getRect(find.text(zero).at(i)),
    ];

    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _activeView(upload: 500 * 1024, download: 999 * 1024 * 1024),
        ),
        width: narrowWidth,
      ),
    );
    await tester.pump();

    final slowRect = tester.getRect(find.text(slow));
    final fastRect = tester.getRect(find.text(fast));
    // Масштаб слота стабилен: высота и центр значения не зависят от длины
    // числа, поэтому смена скорости не «прыгает».
    expect(slowRect.height, closeTo(zeroRects[0].height, 0.01));
    expect(fastRect.height, closeTo(zeroRects[1].height, 0.01));
    expect(slowRect.center.dx, closeTo(zeroRects[0].center.dx, 0.01));
    expect(fastRect.center.dx, closeTo(zeroRects[1].center.dx, 0.01));
  });

  testWidgets(
      'строка трафика под таймером: иконка и значение вплотную по центру',
      (tester) async {
    for (final traffic in [512 * 1024, 15 * 1024 * 1024]) {
      await tester.pumpWidget(
        _host(
          StatusDashboardCard(
            view: _activeView(duration: 45, totalTraffic: traffic),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final timerRect = tester.getRect(
        find.text(ConnectionMetrics.formatDurationCompact(45)),
      );
      final iconRect = tester.getRect(find.byIcon(Icons.swap_vert_rounded));
      final trafficRect = tester.getRect(
        find.text(ConnectionMetrics.formatTrafficMbGb(traffic)),
      );

      // Стрелка стоит вплотную к значению, без пустоты от резерва ширины.
      expect(trafficRect.left - iconRect.right, inInclusiveRange(0, 6));
      // Пара «стрелка + значение» центрирована под таймером.
      expect(
        (iconRect.left + trafficRect.right) / 2,
        closeTo(timerRect.center.dx, 1.0),
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('ошибка подключения показывает «Повторить» и вызывает retry',
      (tester) async {
    var retried = 0;
    var dismissed = 0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.connectFailed,
          ),
          onRetry: () => retried++,
          onDismissError: () => dismissed++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Повторить'), findsOneWidget);
    expect(find.text('Понятно'), findsNothing);
    await tester.tap(find.text('Повторить'));
    expect(retried, 1);
    expect(dismissed, 0);
  });

  testWidgets('ошибка-подсказка показывает «Понятно» и закрывается',
      (tester) async {
    var retried = 0;
    var dismissed = 0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.elevationRequired,
          ),
          onRetry: () => retried++,
          onDismissError: () => dismissed++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Понятно'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
    await tester.tap(find.text('Понятно'));
    expect(dismissed, 1);
    expect(retried, 0);
  });

  testWidgets('Kill Switch не предлагает закрыть ошибку', (tester) async {
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.killSwitchActive,
          ),
          onRetry: () {},
          onDismissError: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Повторить'), findsNothing);
    expect(find.text('Понятно'), findsNothing);
    expect(find.text('Ещё'), findsNothing);
    expect(find.text('Открыть сеть'), findsNothing);
  });

  testWidgets('Kill Switch с обработчиком показывает «Открыть сеть»',
      (tester) async {
    var unlocked = 0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.killSwitchActive,
          ),
          onRetry: () {},
          onDismissError: () {},
          onUnlockKillSwitch: () => unlocked++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Открыть сеть'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
    expect(find.text('Понятно'), findsNothing);
    expect(find.text('Ещё'), findsNothing);
    await tester.tap(find.text('Открыть сеть'));
    expect(unlocked, 1);
  });

  testWidgets(
      'ошибка с починкой и повтором показывает «Починить» и «Ещё» с шторкой',
      (tester) async {
    var retried = 0;
    var fixed = 0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.connectFailed,
          ),
          onRetry: () => retried++,
          onFix: () => fixed++,
        ),
        width: 320,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Починить'), findsOneWidget);
    expect(find.text('Ещё'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
    await tester.tap(find.text('Починить'));
    expect(fixed, 1);
    expect(retried, 0);

    await tester.tap(find.text('Ещё'));
    await tester.pumpAndSettle();
    expect(find.text('Что можно сделать'), findsOneWidget);
    expect(find.text('Починить автоматически'), findsOneWidget);
    expect(find.text('Повторить попытку'), findsOneWidget);
    await tester.tap(find.text('Повторить попытку'));
    await tester.pumpAndSettle();
    expect(retried, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switchFailed показывает «Понятно» и проверку серверов в «Ещё»',
      (tester) async {
    var checked = 0;
    var dismissed = 0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.switchFailed,
          ),
          onDismissError: () => dismissed++,
          onCheckServers: () => checked++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Понятно'), findsOneWidget);
    expect(find.text('Ещё'), findsOneWidget);
    await tester.tap(find.text('Ещё'));
    await tester.pumpAndSettle();
    expect(find.text('Понятно, закрыть'), findsOneWidget);
    expect(find.text('Проверить все серверы'), findsOneWidget);
    await tester.tap(find.text('Проверить все серверы'));
    await tester.pumpAndSettle();
    expect(checked, 1);
    expect(dismissed, 0);
  });

  testWidgets('при fixBusy кнопки «Починить» и «Ещё» недоступны',
      (tester) async {
    var fixed = 0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.connectFailed,
          ),
          onRetry: () {},
          onFix: () => fixed++,
          onCheckServers: () {},
          fixBusy: true,
        ),
      ),
    );
    await tester.pump();

    final fixSem = tester.widget<Semantics>(
      find
          .ancestor(
            of: find.text('Починить'),
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.button == true,
            ),
          )
          .first,
    );
    final moreSem = tester.widget<Semantics>(
      find
          .ancestor(
            of: find.text('Ещё'),
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.button == true,
            ),
          )
          .first,
    );
    expect(fixSem.properties.enabled, isFalse);
    expect(fixSem.properties.onTap, isNull);
    expect(moreSem.properties.enabled, isFalse);
    expect(moreSem.properties.onTap, isNull);
    expect(fixed, 0);
  });

  testWidgets('без обработчика починки кнопки «Починить» нет', (tester) async {
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.connectFailed,
          ),
          onRetry: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Починить'), findsNothing);
  });

  testWidgets('этапы подготовки и защиты сменяют заголовок', (tester) async {
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.disconnected,
            preparing: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Готовим подключение'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(state: vpn.ConnectionState.connecting),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Подключаемся…'), findsOneWidget);
  });

  testWidgets('при live-переключении статус говорит «Переключаем сервер»',
      (tester) async {
    const view = ConnectionStatusView(
      state: vpn.ConnectionState.connected,
      error: null,
      switching: true,
      duration: 45,
      download: 4096,
      upload: 2048,
      ping: null,
    );

    await tester.pumpWidget(_host(const StatusDashboardCard(view: view)));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Переключаем сервер'), findsOneWidget);
    expect(find.text('Защищено'), findsNothing);
    expect(view.tone, StatusTone.progress);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ограничение оператора показывает янтарный статус и шторку всех действий',
      (tester) async {
    var checked = 0;
    await tester.pumpWidget(
      _host(
        StatusDashboardCard(
          view: _view(
            state: vpn.ConnectionState.error,
            error: ConnectionError.operatorRestricted,
          ),
          onRetry: () {},
          onDismissError: () {},
          onFix: () {},
          onCheckServers: () => checked++,
        ),
        width: 320,
        textScale: 2,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ограничение'), findsOneWidget);
    expect(find.text('Починить'), findsOneWidget);
    expect(find.text('Ещё'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
    expect(find.text('Проверить серверы'), findsNothing);
    expect(find.text('Понятно'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Ещё'));
    await tester.pumpAndSettle();
    expect(find.text('Починить автоматически'), findsOneWidget);
    expect(find.text('Повторить попытку'), findsOneWidget);
    expect(find.text('Проверить все серверы'), findsOneWidget);
    expect(
      find.text('Подсветит живые серверы зелёной точкой'),
      findsOneWidget,
    );
    final checkSem = tester.widget<Semantics>(
      find
          .ancestor(
            of: find.text('Проверить все серверы'),
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.button == true,
            ),
          )
          .first,
    );
    expect(checkSem.properties.enabled, isTrue);
    await tester.tap(find.text('Проверить все серверы'));
    await tester.pumpAndSettle();
    expect(checked, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'высота шапки ошибки вмещает сообщение и кнопки при любом масштабе',
      (tester) async {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0), (280.0, 2.2)]) {
      for (final error in [
        ConnectionError.connectFailed,
        ConnectionError.operatorRestricted,
        ConnectionError.killSwitchActive,
      ]) {
        final view = _view(
          state: vpn.ConnectionState.error,
          error: error,
        );
        final offer = ConnectionErrorOffer.of(
          error: error,
          canRetry: true,
          canDismiss: true,
          canFix: true,
          canCheckServers: true,
          canUnlockKillSwitch: true,
        );
        await tester.pumpWidget(
          _GeometryHost(
            width: width,
            textScale: scale,
            view: view,
            error: error,
            offer: offer,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'w=$width s=$scale error=$error',
        );
        if (error == ConnectionError.killSwitchActive) {
          expect(find.text('Открыть сеть'), findsOneWidget);
          expect(find.text('Ещё'), findsNothing);
        } else {
          expect(find.text('Починить'), findsOneWidget);
          expect(find.text('Ещё'), findsOneWidget);
        }
      }
    }
  });
}

class _GeometryHost extends StatelessWidget {
  const _GeometryHost({
    required this.width,
    required this.textScale,
    required this.view,
    required this.error,
    required this.offer,
  });

  final double width;
  final double textScale;
  final ConnectionStatusView view;
  final ConnectionError error;
  final ConnectionErrorOffer offer;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) {
            final themed = MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: Builder(
                builder: (context) {
                  final l10n = AppLocalizations.of(context)!;
                  final message = switch (error) {
                    ConnectionError.operatorRestricted =>
                      l10n.connectionErrorOperatorRestricted,
                    ConnectionError.killSwitchActive =>
                      l10n.connectionErrorKillSwitchActive,
                    _ => l10n.connectionErrorConnectFailed,
                  };
                  final geo = HomeHeaderGeometry.of(
                    context,
                    showsError: true,
                    errorOffer: offer,
                    errorMessage: message,
                    width: width,
                  );
                  return SizedBox(
                    width: width,
                    height: geo.expanded,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                      child: StatusDashboardCard(
                        view: view,
                        onRetry: offer.retry ? () {} : null,
                        onDismissError: offer.dismiss ? () {} : null,
                        onFix: offer.fix ? () {} : null,
                        onCheckServers: offer.checkServers ? () {} : null,
                        onUnlockKillSwitch:
                            offer.unlockKillSwitch ? () {} : null,
                      ),
                    ),
                  );
                },
              ),
            );
            return themed;
          },
        ),
      ),
    );
  }
}
