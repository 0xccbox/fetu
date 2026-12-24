import 'package:fetu/features/settings/widgets/pin_pad.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: SizedBox(width: 300, child: child))),
    );

void main() {
  testWidgets('цифровая клавиатура вводит и стирает цифры', (tester) async {
    var value = '';
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            return PinPad(
              length: value.length,
              onDigit: (digit) => setState(() => value += digit),
              onBackspace: () => setState(
                () => value = value.substring(0, value.length - 1),
              ),
            );
          },
        ),
      ),
    );

    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Введено 0 из 8 цифр'), findsOneWidget);
    await tester.tap(find.text('5'));
    await tester.pump();
    expect(value, '5');
    expect(find.bySemanticsLabel('Введено 1 из 8 цифр'), findsOneWidget);

    final digitSize = tester.getSize(find.text('5'));
    expect(digitSize, isNotNull);
    final button = find.ancestor(
      of: find.text('5'),
      matching: find.byType(TextButton),
    );
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(button).width, greaterThanOrEqualTo(48));

    await tester.tap(find.byTooltip('Стереть цифру'));
    await tester.pump();
    expect(value, isEmpty);
    semantics.dispose();
  });
}
