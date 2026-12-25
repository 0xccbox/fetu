import 'dart:async';

import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/design_system/motion/app_motion.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/widgets/routing_feedback.dart';
import 'package:fetu/features/split_tunnel/widgets/routing_screen.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

void main() {
  testWidgets('смена режима не показывает дублирующую всплывашку',
      (tester) async {
    final controller = SplitTunnelController(
      storage: TestStorage(),
      isVpnActive: () => true,
    );
    addTearDown(controller.dispose);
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
              onPressed: () => applyRoutingModeChange(
                context,
                controller,
                RoutingMode.global,
              ),
              child: const Text('Переключить'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Переключить'));
    await tester.pumpAndSettle();

    expect(controller.mode, RoutingMode.global);
    expect(find.textContaining('Режим «'), findsNothing);
    expect(
      find.text('Открытые страницы и приложения обновите вручную.'),
      findsNothing,
    );
  });

  testWidgets('при подключённом VPN подсказка показана тихой строкой на экране',
      (tester) async {
    var vpnActive = false;
    final controller = SplitTunnelController(
      storage: TestStorage(),
      isVpnActive: () => vpnActive,
    );
    addTearDown(controller.dispose);

    Widget buildApp() => ChangeNotifierProvider<SplitTunnelController>.value(
          value: controller,
          child: MaterialApp(
            locale: const Locale('ru'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) =>
                AppNoticeHost(child: child ?? const SizedBox.shrink()),
            home: const RoutingScreen(showAppsOverride: false),
          ),
        );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    expect(
      find.text('Открытые страницы и приложения обновите вручную.'),
      findsNothing,
    );

    vpnActive = true;
    await controller.setRoutingMode(RoutingMode.global);
    await tester.pumpAndSettle();
    expect(
      find.text('Открытые страницы и приложения обновите вручную.'),
      findsOneWidget,
    );
  });

  testWidgets('ошибка смены режима по-прежнему показывается в AppNoticeHost',
      (tester) async {
    final controller = SplitTunnelController(
      storage: TestStorage(),
      onRulesChanged: () async => throw StateError('reload failed'),
    );
    addTearDown(controller.dispose);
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
              onPressed: () => applyRoutingModeChange(
                context,
                controller,
                RoutingMode.global,
              ),
              child: const Text('Переключить'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Переключить'));
    await tester.pumpAndSettle();

    expect(controller.errorCode, isNotNull);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets('быстрое переключение режимов не оставляет устаревшее окно',
      (tester) async {
    final gate = Completer<void>();
    final controller = SplitTunnelController(
      storage: TestStorage(),
      isVpnActive: () => true,
      onRulesChanged: () => gate.future,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppNoticeHost(child: child ?? const SizedBox.shrink()),
        home: Scaffold(
          body: Column(
            children: [
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => applyRoutingModeChange(
                    context,
                    controller,
                    RoutingMode.global,
                  ),
                  child: const Text('Глобальный'),
                ),
              ),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => applyRoutingModeChange(
                    context,
                    controller,
                    RoutingMode.smart,
                  ),
                  child: const Text('Умный'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('Глобальный'));
    await tester.pump();
    await tester.tap(find.text('Умный'));
    await tester.pump();
    await tester.tap(find.text('Глобальный'));
    await tester.pump();

    gate.complete();
    await tester.pumpAndSettle();
    expect(controller.mode, RoutingMode.global);
    expect(find.textContaining('Режим «'), findsNothing);
  });
}
