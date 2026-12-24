import 'dart:async';

import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/design_system/motion/app_motion.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/widgets/routing_feedback.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_storage.dart';

void main() {
  testWidgets(
      'смена режима показывает подтверждение и подсказку обновить страницы',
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
    expect(find.text('Режим «Всё через VPN» включён'), findsOneWidget);
    expect(
      find.text('Открытые страницы и приложения обновите вручную.'),
      findsOneWidget,
    );

    await tester.pump(AppMotion.noticeLifetime);
    await tester.pump(AppMotion.standard);
  });

  testWidgets(
      'повторный выбор уже включённого режима не показывает уведомление',
      (tester) async {
    final controller = SplitTunnelController(storage: TestStorage());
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
                RoutingMode.smart,
              ),
              child: const Text('Переключить'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Переключить'));
    await tester.pumpAndSettle();
    expect(controller.mode, RoutingMode.smart);
    expect(find.textContaining('Режим «'), findsNothing);
  });

  testWidgets(
      'без подключённого VPN подтверждение не просит обновлять страницы',
      (tester) async {
    final controller = SplitTunnelController(storage: TestStorage());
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
    expect(find.text('Режим «Всё через VPN» включён'), findsOneWidget);
    expect(find.text('Весь интернет под защитой'), findsNothing);
    expect(
      find.text('Открытые страницы и приложения обновите вручную.'),
      findsNothing,
    );
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'быстрый повторный выбор и возврат к прежнему режиму не показывают устаревшее подтверждение',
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
    expect(controller.mode, RoutingMode.global);
    await tester.tap(find.text('Умный'));
    await tester.pump();
    expect(controller.mode, RoutingMode.smart);
    await tester.tap(find.text('Глобальный'));
    await tester.pump();
    expect(controller.mode, RoutingMode.global);

    gate.complete();
    await tester.pumpAndSettle();

    expect(find.text('Режим «Всё, кроме местного» включён'), findsNothing);
    expect(find.text('Режим «Всё через VPN» включён'), findsOneWidget);
    await tester.pump(AppMotion.noticeLifetime);
    await tester.pumpAndSettle();
  });
}
