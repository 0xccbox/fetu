import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/design_system/motion/app_motion.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/settings/widgets/protection_mode_feedback.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_storage.dart';

void main() {
  testWidgets('включение полной защиты коротко подтверждается', (tester) async {
    final settings = SettingsController(
      service: SettingsService(storage: TestStorage()),
    );
    addTearDown(settings.dispose);
    await settings.initialize();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppNoticeHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => applyStrictIsolationWithNotice(
                context,
                settings,
                enabled: true,
                tunnelActive: true,
                change: () => settings.setStrictIsolationEnabled(true),
              ),
              child: const Text('Включить'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Включить'));
    await tester.pumpAndSettle();

    expect(settings.strictIsolationEnabled, isTrue);
    expect(find.text('Полная защита включена'), findsOneWidget);
    expect(
      find.text('Весь интернет идёт через VPN, без исключений'),
      findsOneWidget,
    );

    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets('без VPN полная защита не обещает уже защищённый трафик',
      (tester) async {
    final settings = SettingsController(
      service: SettingsService(storage: TestStorage()),
    );
    addTearDown(settings.dispose);
    await settings.initialize();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppNoticeHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => applyStrictIsolationWithNotice(
                context,
                settings,
                enabled: true,
                tunnelActive: false,
                change: () => settings.setStrictIsolationEnabled(true),
              ),
              child: const Text('Включить'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Включить'));
    await tester.pumpAndSettle();

    expect(settings.strictIsolationEnabled, isTrue);
    expect(find.text('Полная защита включена'), findsOneWidget);
    expect(
      find.text('Защита сработает при подключении VPN.'),
      findsOneWidget,
    );
    expect(
      find.text('Весь интернет идёт через VPN, без исключений'),
      findsNothing,
    );

    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets('неудачная смена защиты не показывает ложный успех',
      (tester) async {
    final settings = SettingsController(
      service: SettingsService(storage: TestStorage()),
      onStrictIsolationApplied: (_) => throw StateError('reload_failed'),
    );
    addTearDown(settings.dispose);
    await settings.initialize();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppNoticeHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => applyStrictIsolationWithNotice(
                context,
                settings,
                enabled: true,
                tunnelActive: false,
                change: () => settings.setStrictIsolationEnabled(true),
              ),
              child: const Text('Включить'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Включить'));
    await tester.pumpAndSettle();

    expect(settings.strictIsolationEnabled, isFalse);
    expect(find.text('Полная защита включена'), findsNothing);
  });
}
