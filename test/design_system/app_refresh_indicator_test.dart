import 'package:fetu/design_system/components/app_refresh_indicator.dart';
import 'package:fetu/design_system/layout/app_scroll_behavior.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
  });
}
