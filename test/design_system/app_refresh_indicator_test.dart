import 'dart:async';

import 'package:fetu/design_system/components/app_refresh_indicator.dart';
import 'package:fetu/design_system/layout/app_scroll_behavior.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('вибрация срабатывает один раз на пороге и запускает обновление',
      (tester) async {
    final haptics = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: AppRefreshIndicator(
            onRefresh: () async => refreshed++,
            child: ListView.builder(
              itemCount: 20,
              itemBuilder: (_, index) => SizedBox(
                height: 48,
                child: Text('Строка $index'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.fling(
      find.byType(ListView),
      const Offset(0, 500),
      1000,
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(haptics, hasLength(1));
    expect(haptics.single, 'HapticFeedbackType.lightImpact');
    expect(refreshed, 1);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('колебания у порога не дают вторую вибрацию в одном жесте',
      (tester) async {
    final haptics = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: AppRefreshIndicator(
            onRefresh: () async => refreshed++,
            child: ListView.builder(
              itemCount: 20,
              itemBuilder: (_, index) => SizedBox(
                height: 48,
                child: Text('Строка $index'),
              ),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await gesture.moveBy(const Offset(0, 220));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -120));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 180));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pumpAndSettle();

    expect(haptics, hasLength(1));
    expect(refreshed, 1);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('жест из середины списка не вибрирует и не обновляет',
      (tester) async {
    final haptics = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: AppRefreshIndicator(
            onRefresh: () async => refreshed++,
            child: ListView.builder(
              itemCount: 20,
              itemBuilder: (_, index) => SizedBox(
                height: 48,
                child: Text('Строка $index'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    haptics.clear();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await gesture.moveBy(const Offset(0, 500));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(haptics, isEmpty);
    expect(refreshed, 0);
  });

  testWidgets('ниже порога вибрации нет, следующий жест снова вибрирует',
      (tester) async {
    final haptics = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: AppRefreshIndicator(
            onRefresh: () async => refreshed++,
            child: ListView.builder(
              itemCount: 20,
              itemBuilder: (_, index) => SizedBox(
                height: 48,
                child: Text('Строка $index'),
              ),
            ),
          ),
        ),
      ),
    );
    // Тот же порог, что у Material RefreshIndicator: 0.25 / 1.5 высоты.
    final threshold =
        tester.getSize(find.byType(RefreshIndicator)).height * 0.25 / 1.5;

    Future<void> pull(double distance) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ListView)),
      );
      await gesture.moveBy(Offset(0, distance));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
    }

    await pull(threshold - 20);
    expect(haptics, isEmpty);
    expect(refreshed, 0);

    await pull(threshold + 40);
    expect(haptics, hasLength(1));
    expect(refreshed, 1);

    await pull(threshold + 40);
    expect(haptics, hasLength(2));
    expect(refreshed, 2);
  });

  testWidgets('завершение обновления после удаления экрана не оставляет таймер',
      (tester) async {
    final gate = Completer<void>();
    var started = false;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: AppRefreshIndicator(
            onRefresh: () async {
              started = true;
              await gate.future;
            },
            child: ListView.builder(
              itemCount: 20,
              itemBuilder: (_, index) => SizedBox(
                height: 48,
                child: Text('Строка $index'),
              ),
            ),
          ),
        ),
      ),
    );
    final threshold =
        tester.getSize(find.byType(RefreshIndicator)).height * 0.25 / 1.5;

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    await gesture.moveBy(Offset(0, threshold + 40));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(started, isTrue);

    // Экран закрывается, пока обновление ещё в полёте.
    await tester.pumpWidget(const SizedBox.shrink());
    gate.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('пока обновление выполняется, повторная протяжка не вибрирует',
      (tester) async {
    final haptics = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final gate = Completer<void>();
    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: AppRefreshIndicator(
            onRefresh: () async {
              refreshed++;
              await gate.future;
            },
            child: ListView.builder(
              itemCount: 20,
              itemBuilder: (_, index) => SizedBox(
                height: 48,
                child: Text('Строка $index'),
              ),
            ),
          ),
        ),
      ),
    );
    final threshold =
        tester.getSize(find.byType(RefreshIndicator)).height * 0.25 / 1.5;

    Future<void> startPull() async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ListView)),
      );
      await gesture.moveBy(Offset(0, threshold + 40));
      await tester.pump();
      await gesture.up();
      await tester.pump();
    }

    await startPull();
    await tester.pump(const Duration(milliseconds: 400));
    expect(haptics, hasLength(1));
    expect(refreshed, 1);

    haptics.clear();
    await startPull();
    await tester.pump(const Duration(milliseconds: 200));
    expect(haptics, isEmpty);
    expect(refreshed, 1);

    gate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Сразу после завершения Future индикатор ещё доигрывает done.
    haptics.clear();
    await startPull();
    await tester.pump();
    expect(haptics, isEmpty);
    expect(refreshed, 1);
    await tester.pumpAndSettle();

    // Ждём, пока спадёт защитная пауза.
    await tester.pump(const Duration(milliseconds: 600));
    haptics.clear();
    await startPull();
    await tester.pumpAndSettle();
    expect(haptics, hasLength(1));
    expect(refreshed, 2);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
