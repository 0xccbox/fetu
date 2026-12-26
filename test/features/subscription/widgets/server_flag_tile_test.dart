import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/servers/models/server_health.dart';
import 'package:fetu/features/subscription/widgets/server_flag_tile.dart';
import 'package:fetu/features/subscription/widgets/server_health_dot.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  testWidgets(
      'плитка флага имеет капсульную форму и без заливки на выбранной строке',
      (tester) async {
    await tester.pumpWidget(_host(const ServerFlagTile(country: 'NL')));
    await tester.pumpAndSettle();

    final idleBox = tester
        .widget<AnimatedContainer>(find.byType(AnimatedContainer))
        .decoration! as BoxDecoration;
    expect(idleBox.borderRadius, BorderRadius.circular(12));
    expect(idleBox.color, isNot(equals(AppColors.transparent)));

    await tester.pumpWidget(
      _host(const ServerFlagTile(country: 'NL', highlighted: true)),
    );
    await tester.pumpAndSettle();

    final activeBox = tester
        .widget<AnimatedContainer>(find.byType(AnimatedContainer))
        .decoration! as BoxDecoration;
    expect(activeBox.borderRadius, BorderRadius.circular(12));
    expect(activeBox.color, equals(AppColors.transparent));
  });

  testWidgets('точка доступности расположена в верхнем левом углу флага (LTR)',
      (tester) async {
    final result = ServerHealthResult(
      state: ServerHealthState.reachable,
      checkedAt: DateTime(2026),
    );
    await tester.pumpWidget(
      _host(ServerFlagTile(country: 'NL', health: result)),
    );
    await tester.pumpAndSettle();

    final tileRect = tester.getRect(find.byType(ServerFlagTile));
    final dotRect = tester.getRect(find.byType(ServerHealthDot));
    expect(dotRect.center.dx, lessThan(tileRect.center.dx));
    expect(dotRect.center.dy, lessThan(tileRect.center.dy));
  });
}
