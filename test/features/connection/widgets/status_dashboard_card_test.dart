// Тесты карточки статуса: этапы подключения, кнопка «Повторить» для
// исправимых ошибок и «Понятно» для ошибок-подсказок.

import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart' as vpn;
import 'package:fetu/features/connection/widgets/connection_status_view.dart';
import 'package:fetu/features/connection/widgets/status_dashboard_card.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(StatusDashboardCard card) => MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SizedBox(
          width: 390,
          child: Align(
            alignment: Alignment.topCenter,
            child: card,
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

void main() {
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
    expect(find.text('Защищаем соединение'), findsOneWidget);
  });
}
