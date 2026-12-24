import 'package:fetu/core/app/startup_recovery_app.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/main.dart' show bootstrapFetuApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    CoreEventLog.instance.resetAll();
    await GetIt.instance.reset();
  });

  testWidgets(
      'ошибка сброса кэша настроек не оставляет кнопку восстановления мёртвой',
      (tester) async {
    Widget? launchedApp;
    var setupCalls = 0;
    var resetCalls = 0;

    await bootstrapFetuApp(
      setup: () async {
        setupCalls++;
        if (setupCalls == 1) throw StateError('lock');
      },
      resetStorage: () async {
        resetCalls++;
        throw StateError('disk');
      },
      resetSecureStorage: () async => false,
      appBuilder: (_) => const MaterialApp(home: Text('READY')),
      runAppFn: (app) => launchedApp = app,
    );

    expect(launchedApp, isA<StartupRecoveryApp>());
    await tester.pumpWidget(launchedApp!);
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold)),
    )!;
    await tester.tap(find.text(l10n.startupRecoveryReset));
    await tester.pumpAndSettle();

    expect(resetCalls, 1);
    expect(setupCalls, 2);
    expect(launchedApp, isNot(isA<StartupRecoveryApp>()));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ошибка сброса защищённого хранилища не оставляет подтверждение мёртвым',
      (tester) async {
    Widget? launchedApp;
    var setupCalls = 0;
    var secureResetCalls = 0;

    await bootstrapFetuApp(
      setup: () async {
        setupCalls++;
        if (setupCalls == 1) throw StateError('keystore');
      },
      resetStorage: () async {},
      resetSecureStorage: () async {
        secureResetCalls++;
        throw StateError('keystore busy');
      },
      appBuilder: (_) => const MaterialApp(home: Text('READY')),
      runAppFn: (app) => launchedApp = app,
    );

    expect(launchedApp, isA<StartupRecoveryApp>());
    await tester.pumpWidget(launchedApp!);
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold)),
    )!;
    await tester.ensureVisible(find.text(l10n.subProtectedResetAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.subProtectedResetAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.subProtectedResetConfirm));
    await tester.pumpAndSettle();

    expect(secureResetCalls, 1);
    expect(setupCalls, 2);
    expect(launchedApp, isNot(isA<StartupRecoveryApp>()));
    expect(tester.takeException(), isNull);
  });
}
