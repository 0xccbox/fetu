import 'package:fetu/design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Probe {
  final controller = TextEditingController(text: 'abc');
  final fieldFocus = FocusNode();
  final leftFocus = FocusNode();
  final rightFocus = FocusNode();

  void dispose() {
    controller.dispose();
    fieldFocus.dispose();
    leftFocus.dispose();
    rightFocus.dispose();
  }
}

Widget _host({
  required TextDirection direction,
  required TextEditingController controller,
  required FocusNode fieldFocus,
  required FocusNode leftFocus,
  required FocusNode rightFocus,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Row(
        textDirection: TextDirection.ltr,
        children: [
          ElevatedButton(
            focusNode: leftFocus,
            onPressed: () {},
            child: const Text('Left'),
          ),
          Expanded(
            child: Directionality(
              textDirection: direction,
              child: DpadSingleLineFieldScope(
                controller: controller,
                child: TextField(
                  controller: controller,
                  focusNode: fieldFocus,
                ),
              ),
            ),
          ),
          ElevatedButton(
            focusNode: rightFocus,
            onPressed: () {},
            child: const Text('Right'),
          ),
        ],
      ),
    ),
  );
}

Future<_Probe> _pumpAt(
  WidgetTester tester, {
  required TextDirection direction,
  required int offset,
}) async {
  final probe = _Probe();
  probe.controller.selection = TextSelection.collapsed(offset: offset);
  await tester.pumpWidget(
    _host(
      direction: direction,
      controller: probe.controller,
      fieldFocus: probe.fieldFocus,
      leftFocus: probe.leftFocus,
      rightFocus: probe.rightFocus,
    ),
  );
  probe.fieldFocus.requestFocus();
  await tester.pump();
  expect(probe.fieldFocus.hasFocus, isTrue);
  return probe;
}

void main() {
  testWidgets('LTR: с конца строки ArrowRight выводит фокус вправо',
      (tester) async {
    final probe =
        await _pumpAt(tester, direction: TextDirection.ltr, offset: 3);
    addTearDown(probe.dispose);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(probe.rightFocus.hasFocus, isTrue);
  });

  testWidgets('LTR: с начала строки ArrowLeft выводит фокус влево',
      (tester) async {
    final probe =
        await _pumpAt(tester, direction: TextDirection.ltr, offset: 0);
    addTearDown(probe.dispose);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(probe.leftFocus.hasFocus, isTrue);
  });

  testWidgets('RTL: конец строки слева — ArrowLeft выводит фокус влево',
      (tester) async {
    final probe =
        await _pumpAt(tester, direction: TextDirection.rtl, offset: 3);
    addTearDown(probe.dispose);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(probe.leftFocus.hasFocus, isTrue);
  });

  testWidgets('RTL: начало строки справа — ArrowRight выводит фокус вправо',
      (tester) async {
    final probe =
        await _pumpAt(tester, direction: TextDirection.rtl, offset: 0);
    addTearDown(probe.dispose);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(probe.rightFocus.hasFocus, isTrue);
  });

  testWidgets('внутри строки стрелки не выводят фокус из поля', (tester) async {
    final probe =
        await _pumpAt(tester, direction: TextDirection.rtl, offset: 1);
    addTearDown(probe.dispose);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(probe.fieldFocus.hasFocus, isTrue);
    expect(probe.rightFocus.hasFocus, isFalse);
  });
}
