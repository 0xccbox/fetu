import 'package:fetu/features/subscription/widgets/add_subscription_sheet.dart';
import 'package:fetu/features/subscription/widgets/subscription_qr_flow.dart';
import 'package:fetu/features/subscription/widgets/subscription_url_form.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
    await tester.pump();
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

  testWidgets('вставка из буфера сразу запускает загрузку в одно нажатие',
      (tester) async {
    mockClipboard('https://sub.example.com/from-clipboard');
    String? returned;
    await _open(tester, (url) => returned = url);

    await tester.tap(find.text('Вставить и загрузить'));
    await tester.pumpAndSettle();

    expect(returned, 'https://sub.example.com/from-clipboard');
  });

  testWidgets('вставка находит ссылку в сообщении бота вокруг текста',
      (tester) async {
    mockClipboard(
      'Ваша подписка готова!\n'
      'https://sub.example.com/from-message\n'
      'Спасибо, что пользуетесь сервисом.',
    );
    String? returned;
    await _open(tester, (url) => returned = url);

    await tester.tap(find.text('Вставить и загрузить'));
    await tester.pumpAndSettle();

    expect(returned, 'https://sub.example.com/from-message');
  });

  testWidgets('вставка понимает ссылку fetu://import из буфера',
      (tester) async {
    mockClipboard(
      'fetu://import?url='
      '${Uri.encodeComponent('https://sub.example.com/from-import-link')}',
    );
    String? returned;
    await _open(tester, (url) => returned = url);

    await tester.tap(find.text('Вставить и загрузить'));
    await tester.pumpAndSettle();

    expect(returned, 'https://sub.example.com/from-import-link');
  });

  testWidgets(
      'при вводе текста кнопка меняется на «Загрузить», а очистка возвращает «Вставить и загрузить»',
      (tester) async {
    mockClipboard(null);
    await _open(tester, (_) {});

    expect(find.text('Вставить и загрузить'), findsOneWidget);
    expect(find.text('Загрузить'), findsNothing);
    expect(find.byTooltip('Очистить'), findsNothing);

    await tester.enterText(
      find.byType(TextField),
      'https://sub.example.com/manual',
    );
    await tester.pumpAndSettle();

    expect(find.text('Вставить и загрузить'), findsNothing);
    expect(find.text('Загрузить'), findsOneWidget);
    expect(find.byTooltip('Очистить'), findsOneWidget);

    await tester.tap(find.byTooltip('Очистить'));
    await tester.pumpAndSettle();

    expect(find.text('Вставить и загрузить'), findsOneWidget);
    expect(find.text('Загрузить'), findsNothing);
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

    await tester.tap(find.text('Вставить и загрузить'));
    await tester.pumpAndSettle();

    expect(find.text('В буфере обмена нет ссылки на подписку'), findsOneWidget);
  });

  testWidgets(
      'если загрузка вставленной ссылки упала, URL остаётся для повтора или очистки',
      (tester) async {
    mockClipboard('https://sub.example.com/failing');
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SubscriptionUrlForm(
              onSubmit: (_) async => 'Сервер недоступен',
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Вставить и загрузить'));
    await tester.pumpAndSettle();

    expect(find.text('https://sub.example.com/failing'), findsOneWidget);
    expect(find.text('Сервер недоступен'), findsOneWidget);
    expect(find.text('Загрузить'), findsOneWidget);
    expect(find.byTooltip('Очистить'), findsOneWidget);
  });

  testWidgets('телефон показывает «Сканировать QR-код» и грузит полученный URL',
      (tester) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SubscriptionUrlForm(
              tvModeOverride: false,
              qrAction: (_, {required tvMode}) async {
                expect(tvMode, isFalse);
                return const SubscriptionQrUrl(
                  'https://sub.example.com/from-qr',
                );
              },
              onSubmit: (url) async {
                submitted = url;
                return null;
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Сканировать QR-код'), findsOneWidget);
    expect(find.text('Принять с телефона по QR'), findsNothing);

    await tester.tap(find.text('Сканировать QR-код'));
    await tester.pumpAndSettle();

    expect(submitted, 'https://sub.example.com/from-qr');
  });

  testWidgets(
      'ТВ/ПК показывает «Принять с телефона по QR» и принимает подписку по QR',
      (tester) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SubscriptionUrlForm(
              tvModeOverride: true,
              qrAction: (_, {required tvMode}) async {
                expect(tvMode, isTrue);
                return const SubscriptionQrUrl(
                  'https://sub.example.com/for-tv',
                );
              },
              onSubmit: (url) async {
                submitted = url;
                return null;
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Принять с телефона по QR'), findsOneWidget);
    expect(find.text('Сканировать QR-код'), findsNothing);

    await tester.tap(find.text('Принять с телефона по QR'));
    await tester.pumpAndSettle();

    expect(submitted, 'https://sub.example.com/for-tv');
  });

  testWidgets(
      'после отправки на ТВ вызывается onSentToTv без локальной загрузки',
      (tester) async {
    var submitted = false;
    var closedAfterTvSend = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SubscriptionUrlForm(
              tvModeOverride: false,
              qrAction: (_, {required tvMode}) async =>
                  const SubscriptionQrSentToTv(),
              onSentToTv: () => closedAfterTvSend = true,
              onSubmit: (_) async {
                submitted = true;
                return null;
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Сканировать QR-код'));
    await tester.pumpAndSettle();

    expect(closedAfterTvSend, isTrue);
    expect(submitted, isFalse);
  });
}
