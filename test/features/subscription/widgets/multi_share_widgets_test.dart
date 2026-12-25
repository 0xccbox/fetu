import 'package:fetu/features/subscription/models/share_models.dart';
import 'package:fetu/features/subscription/widgets/multi_subscription_import_sheet.dart';
import 'package:fetu/features/subscription/widgets/share_device_icon.dart';
import 'package:fetu/features/subscription/widgets/subscription_url_form.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Widget wrap(Widget child) => MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      );

  testWidgets('MultiSubscriptionImportSheet preselects only new subscriptions',
      (tester) async {
    List<String>? picked;
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              picked = await showMultiSubscriptionImportSheet(
                context,
                freeSlots: 6,
                candidates: const <ImportCandidateItem>[
                  ImportCandidateItem(
                    url: 'https://old.example/sub/1',
                    name: 'Old',
                    alreadyAdded: true,
                  ),
                  ImportCandidateItem(
                    url: 'https://new1.example/sub/2',
                    name: 'New One',
                    serverCount: 8,
                  ),
                  ImportCandidateItem(
                    url: 'https://new2.example/sub/3',
                    name: 'New Two',
                  ),
                ],
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Найдено подписок: 3'), findsOneWidget);
    expect(find.text('Свободно мест: 6'), findsOneWidget);
    expect(find.text('Добавить (2)'), findsOneWidget);

    await tester.tap(find.text('New Two'));
    await tester.pumpAndSettle();
    expect(find.text('Добавить (1)'), findsOneWidget);

    await tester.tap(find.text('Добавить (1)'));
    await tester.pumpAndSettle();
    expect(picked, <String>['https://new1.example/sub/2']);
  });

  testWidgets('вставка сообщения с 2+ ссылками открывает чек-лист выбора',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{
          'text': '1) https://one.example/sub/a\n2) https://two.example/sub/b',
        };
      }
      return null;
    });

    List<String>? submitted;
    await tester.pumpWidget(
      wrap(
        Padding(
          padding: const EdgeInsets.all(16),
          child: SubscriptionUrlForm(
            tvModeOverride: false,
            onSubmit: (_) async => null,
            onSubmitMany: (urls) async {
              submitted = urls;
              return null;
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Вставить и загрузить'));
    await tester.pumpAndSettle();

    expect(find.text('Найдено подписок: 2'), findsOneWidget);
    await tester.tap(find.text('Добавить (2)'));
    await tester.pumpAndSettle();
    expect(
      submitted,
      <String>['https://one.example/sub/a', 'https://two.example/sub/b'],
    );
  });

  testWidgets('переключатель роли меняет кнопку камеры на приём по QR',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        Padding(
          padding: const EdgeInsets.all(16),
          child: SubscriptionUrlForm(
            tvModeOverride: false,
            onSubmit: (_) async => null,
          ),
        ),
      ),
    );

    expect(find.text('Сканировать QR-код'), findsOneWidget);
    await tester.tap(find.text('Нет камеры? Показать QR'));
    await tester.pumpAndSettle();
    expect(find.text('Принять с телефона по QR'), findsOneWidget);
  });

  testWidgets('ShareSasCodeView форматирует 4-значный код и вызывает колбэки',
      (tester) async {
    var confirmed = false;
    await tester.pumpWidget(
      wrap(
        Padding(
          padding: const EdgeInsets.all(16),
          child: ShareSasCodeView(
            code: '4829',
            title: 'Сверьте код',
            hint: 'Проверьте цифры',
            confirmLabel: 'Код совпадает',
            cancelLabel: 'Отмена',
            onConfirm: () => confirmed = true,
            onCancel: () {},
          ),
        ),
      ),
    );
    expect(find.text('48  29'), findsOneWidget);
    await tester.tap(find.text('Код совпадает'));
    expect(confirmed, isTrue);
  });
}
