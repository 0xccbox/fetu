import 'package:fetu/features/subscription/widgets/add_subscription_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _open(WidgetTester tester, void Function(String?) onResult) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                onResult(await showAddSubscriptionSheet(context)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  void mockClipboard(String? text) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return text == null ? null : <String, dynamic>{'text': text};
      }
      return null;
    });
  }

  testWidgets('шторка очищает NUL-байты и управляющие символы', (tester) async {
    mockClipboard(null);
    String? returned;
    await _open(tester, (url) => returned = url);

    await tester.enterText(
      find.byType(TextField),
      'https://sub.example.com/token123\u0000\u0000\u200B',
    );
    await tester.tap(find.text('Загрузить'));
    await tester.pumpAndSettle();

    expect(returned, 'https://sub.example.com/token123');
  });

  testWidgets('буфер не читается сам: поле пустое, пока не нажата вставка',
      (tester) async {
    var reads = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        reads++;
        return <String, dynamic>{'text': 'https://sub.example.com/x'};
      }
      return null;
    });
    await _open(tester, (_) {});

    expect(reads, 0);
    expect(find.text('https://sub.example.com/x'), findsNothing);
  });

  testWidgets('вставка из буфера по нажатию и загрузка', (tester) async {
    mockClipboard('https://sub.example.com/from-clipboard');
    String? returned;
    await _open(tester, (url) => returned = url);

    await tester.tap(find.text('Вставить из буфера'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Загрузить'));
    await tester.pumpAndSettle();

    expect(returned, 'https://sub.example.com/from-clipboard');
  });

  testWidgets('шторка прижата к низу экрана', (tester) async {
    mockClipboard(null);
    await _open(tester, (_) {});

    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final sheetBottom = tester.getBottomLeft(find.byType(BottomSheet)).dy;
    expect(sheetBottom, closeTo(screen.height, 1));
  });

  testWidgets('кнопка вставки сообщает, что в буфере нет ссылки',
      (tester) async {
    mockClipboard('просто текст');
    await _open(tester, (_) {});

    await tester.tap(find.text('Вставить из буфера'));
    await tester.pumpAndSettle();

    expect(find.text('В буфере обмена нет ссылки на подписку'), findsOneWidget);
  });
}
