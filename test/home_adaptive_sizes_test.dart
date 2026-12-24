// Главный экран не должен переполняться (overflow) ни на одном размере окна:
// от узкого окна Windows до 4K-монитора и ТВ. Любой RenderFlex overflow
// фреймворк превращает в исключение теста.

import 'package:fetu/features/connection/widgets/connection_status_panel.dart';
import 'package:fetu/features/connection/widgets/home_wide_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sizes = <String, Size>{
    'узкое окно Windows 360x480': Size(360, 480),
    'телефон 390x820': Size(390, 820),
    'телефон в ландшафте 820x390': Size(820, 390),
    'планшет 800x1280': Size(800, 1280),
    'окно Windows 1100x720': Size(1100, 720),
    'Full HD 1920x1080': Size(1920, 1080),
    '4K 3840x2160': Size(3840, 2160),
  };

  for (final entry in sizes.entries) {
    testWidgets('главный экран без переполнения: ${entry.key}', (tester) async {
      await setUpHomeDependencies();
      await bootHome(tester, entry.value, subscription: fullSubscription());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(ConnectionStatusPanel), findsWidgets);
      // Широкая раскладка включается от 600dp и выше.
      expect(
        find.byType(HomeWideRow),
        entry.value.width > 600 ? findsOneWidget : findsNothing,
      );
    });
  }
}
