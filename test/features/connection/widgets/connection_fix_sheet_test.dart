import 'dart:async';

import 'package:fetu/core/di/modules/connection_fix_coordinator.dart';
import 'package:fetu/features/connection/widgets/connection_fix_sheet.dart';
import 'package:fetu/features/connection/widgets/fix_connection_button.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/services/connection_fixer.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('кнопка «Починить»: семантика и цель нажатия 48 dp',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(Center(child: FixConnectionButton(onPressed: () => taps++))),
    );
    expect(find.text('Починить'), findsOneWidget);
    final size = tester.getSize(find.byType(FixConnectionButton));
    expect(size.height, greaterThanOrEqualTo(48));
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Починить'), findsWidgets);
    handle.dispose();
    await tester.tap(find.text('Починить'));
    expect(taps, 1);
  });

  testWidgets('шторка показывает каждый этап, отмену и итог отмены',
      (tester) async {
    final gate = Completer<bool>();
    final coordinator = ConnectionFixCoordinator(
      fixer: ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.none,
        switchToNextProtocol: (_) => gate.future,
        switchToAlternativeDns: (_) async => false,
      ),
    );
    addTearDown(coordinator.dispose);
    unawaited(coordinator.start());
    await tester.pumpWidget(
      _host(ConnectionFixSheet(coordinator: coordinator)),
    );
    await tester.pump();

    expect(find.text('Чиним подключение'), findsOneWidget);
    expect(
      find.text('Проверяем, не ограничил ли оператор доступ'),
      findsOneWidget,
    );
    expect(find.text('Пробуем другой протокол'), findsOneWidget);
    expect(find.text('Пробуем другой DNS'), findsOneWidget);
    expect(find.text('Отмена'), findsOneWidget);

    await tester.tap(find.text('Отмена'));
    await tester.pump();
    expect(find.text('Отменяем…'), findsOneWidget);

    gate.complete(false);
    await tester.pump();
    await tester.pump();
    expect(find.text('Починку отменили.'), findsOneWidget);
    expect(find.text('Готово'), findsOneWidget);
  });

  testWidgets('шторка сообщает, что подключение починено', (tester) async {
    final coordinator = ConnectionFixCoordinator(
      fixer: ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.none,
        switchToNextProtocol: (_) async => true,
        switchToAlternativeDns: (_) async => false,
      ),
    );
    addTearDown(coordinator.dispose);
    unawaited(coordinator.start());
    await tester.pumpWidget(
      _host(ConnectionFixSheet(coordinator: coordinator)),
    );
    await tester.pump();
    await tester.pump();

    expect(
      find.text('Получилось: переключились на другой протокол.'),
      findsOneWidget,
    );
  });

  testWidgets('«белый список» объясняет, что починить из приложения нечего',
      (tester) async {
    final coordinator = ConnectionFixCoordinator(
      fixer: ConnectionFixer(
        assessRestriction: () async => NetworkRestriction.operatorWhitelist,
        switchToNextProtocol: (_) async => true,
        switchToAlternativeDns: (_) async => false,
      ),
    );
    addTearDown(coordinator.dispose);
    unawaited(coordinator.start());
    await tester.pumpWidget(
      _host(ConnectionFixSheet(coordinator: coordinator)),
    );
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Оператор сейчас пропускает'), findsOneWidget);
  });
}
