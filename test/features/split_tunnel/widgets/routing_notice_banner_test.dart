import 'package:fetu/features/split_tunnel/widgets/routing_section_parts.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget banner) => MaterialApp(home: Scaffold(body: banner));

void main() {
  testWidgets('подсказка показана спокойно: «информация», а не «ошибка»',
      (tester) async {
    await tester.pumpWidget(
      _host(
        RoutingErrorBanner(
          message: AppLocalizationsRu().splitErrorRulesUnsupportedByCore,
          isNotice: true,
        ),
      ),
    );

    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    expect(
      find.text(AppLocalizationsRu().splitErrorRulesUnsupportedByCore),
      findsOneWidget,
    );
  });

  testWidgets('настоящая ошибка остаётся ошибкой', (tester) async {
    await tester.pumpWidget(
      _host(
        RoutingErrorBanner(
          message: AppLocalizationsRu().splitErrorReloadFailed,
        ),
      ),
    );

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsNothing);
  });
}
