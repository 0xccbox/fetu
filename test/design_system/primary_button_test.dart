import 'package:fetu/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _narrowHost(Widget child, {double width = 272}) => MediaQuery(
      data: const MediaQueryData(
        size: Size(320, 568),
        textScaler: TextScaler.linear(2.0),
      ),
      child: MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

void main() {
  testWidgets('PrimaryButton не переполняется при длинной подписи и шрифте 2×',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _narrowHost(
        PrimaryButton(
          state: ConnectionButtonState.idle,
          label: 'Подключиться к лучшему доступному серверу сейчас',
          onPressed: () {},
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(PrimaryButton)).width,
      lessThanOrEqualTo(320),
    );
  });

  testWidgets(
      'SecondaryButton не переполняется при длинной подписи и шрифте 2×',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _narrowHost(
        SecondaryButton(
          icon: Icons.list_rounded,
          label: 'Выбрать сервер вручную из длинного списка',
          onPressed: () {},
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(SecondaryButton)).width,
      lessThanOrEqualTo(320),
    );
  });

  testWidgets('PrimaryButton в состоянии загрузки остаётся компактной',
      (tester) async {
    await tester.pumpWidget(
      _narrowHost(
        const PrimaryButton(
          state: ConnectionButtonState.loading,
          label: 'Подключение к серверу занимает много времени',
          onPressed: null,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('PrimaryButton показывает рамку фокуса для клавиатуры и D-pad',
      (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: Center(
            child: PrimaryButton(
              state: ConnectionButtonState.idle,
              label: 'Unlock',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    Focus.of(tester.element(find.text('Unlock'))).requestFocus();
    await tester.pump();

    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(FocusHighlightBox),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is DecoratedBox &&
                  widget.position == DecorationPosition.foreground,
            ),
          )
          .first,
    );
    final border = (box.decoration as BoxDecoration).border as Border?;
    expect(border, isNotNull);
    expect(border!.top.width, 2);
    expect(border.top.color, AppColors.brandFor(Brightness.dark));
  });
}
