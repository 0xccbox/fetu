import 'package:fetu/core/app/data_disclosure_dialog.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/features/subscription/widgets/subscription_import_dialog.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_storage.dart';

void main() {
  late TestStorage storage;
  late DataDisclosurePreferences preferences;

  setUp(() async {
    storage = TestStorage();
    preferences = DataDisclosurePreferences(storage);
    await preferences.initialize();
    sl.registerSingleton<DataDisclosurePreferences>(preferences);
  });

  tearDown(() async {
    await sl.unregister<DataDisclosurePreferences>();
  });

  Future<void> pumpAction(
    WidgetTester tester, {
    required Future<bool> Function(BuildContext context) action,
    required List<bool> results,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                key: const Key('trigger'),
                onPressed: () async => results.add(await action(context)),
                child: const Text('Открыть'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> trigger(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('trigger')));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'пояснение подписки появляется по действию, отказ не запоминается',
      (tester) async {
    final results = <bool>[];
    await pumpAction(
      tester,
      action: (context) =>
          confirmDataDisclosure(context, DataDisclosure.subscription),
      results: results,
    );

    expect(find.byType(AlertDialog), findsNothing);
    expect(results, isEmpty);
    await trigger(tester);
    expect(find.text('Данные для подписки'), findsOneWidget);
    expect(
      find.textContaining('случайный идентификатор установки'),
      findsOneWidget,
    );
    expect(find.text('Политика конфиденциальности'), findsOneWidget);
    expect(results, isEmpty);

    await press(tester, 'Отмена');
    expect(results, [false]);
    expect(preferences.isAccepted(DataDisclosure.subscription), isFalse);
    expect(find.byType(AlertDialog), findsNothing);

    await trigger(tester);
    expect(find.text('Данные для подписки'), findsOneWidget);
    await press(tester, 'Разрешить');
    expect(results, [false, true]);
    expect(preferences.isAccepted(DataDisclosure.subscription), isTrue);
    expect(preferences.isAccepted(DataDisclosure.vpn), isFalse);

    await trigger(tester);
    expect(results, [false, true, true]);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets(
    'пояснение VPN на Android требует отдельного подтверждения',
    (tester) async {
      await preferences.accept(DataDisclosure.subscription);
      final results = <bool>[];
      await pumpAction(
        tester,
        action: confirmAndroidVpnDisclosure,
        results: results,
      );

      expect(find.byType(AlertDialog), findsNothing);
      await trigger(tester);
      expect(find.text('Как работает VPN'), findsOneWidget);
      expect(find.textContaining('Провайдер видит IP-адрес'), findsOneWidget);
      expect(find.text('Политика конфиденциальности'), findsOneWidget);
      expect(results, isEmpty);

      await press(tester, 'Отмена');
      expect(results, [false]);
      expect(preferences.isAccepted(DataDisclosure.vpn), isFalse);
      await trigger(tester);
      expect(find.text('Как работает VPN'), findsOneWidget);
      await press(tester, 'Продолжить');
      expect(results, [false, true]);
      expect(preferences.isAccepted(DataDisclosure.vpn), isTrue);
      expect(preferences.isAccepted(DataDisclosure.subscription), isTrue);

      await trigger(tester);
      expect(results, [false, true, true]);
      expect(find.byType(AlertDialog), findsNothing);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'на другой платформе подтверждение Android VPN не запрашивается',
    (tester) async {
      final results = <bool>[];
      await pumpAction(
        tester,
        action: confirmAndroidVpnDisclosure,
        results: results,
      );

      await trigger(tester);
      expect(results, [true]);
      expect(find.byType(AlertDialog), findsNothing);
      expect(preferences.isAccepted(DataDisclosure.vpn), isFalse);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  test('подтверждения сохраняются в хранилище независимо друг от друга',
      () async {
    expect(preferences.isAccepted(DataDisclosure.subscription), isFalse);
    expect(preferences.isAccepted(DataDisclosure.vpn), isFalse);
    await preferences.accept(DataDisclosure.subscription);

    final restored = DataDisclosurePreferences(storage);
    await restored.initialize();
    expect(restored.isAccepted(DataDisclosure.subscription), isTrue);
    expect(restored.isAccepted(DataDisclosure.vpn), isFalse);
    await restored.accept(DataDisclosure.vpn);

    final restarted = DataDisclosurePreferences(storage);
    await restarted.initialize();
    expect(restarted.isAccepted(DataDisclosure.subscription), isTrue);
    expect(restarted.isAccepted(DataDisclosure.vpn), isTrue);
  });

  testWidgets('импорт объединяет пояснение и подтверждение источника подписки',
      (tester) async {
    final results = <bool>[];
    await pumpAction(
      tester,
      action: (context) => showSubscriptionImportDialog(
        context,
        url: 'https://provider.example.com/sub',
      ),
      results: results,
    );
    expect(find.byType(AlertDialog), findsNothing);
    await trigger(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Добавить подписку?'), findsOneWidget);
    expect(find.textContaining('https://provider.example.com'), findsOneWidget);
    expect(
      find.textContaining('случайный идентификатор установки'),
      findsOneWidget,
    );
    expect(find.text('Политика конфиденциальности'), findsOneWidget);
    expect(results, isEmpty);

    await press(tester, 'Отмена');
    expect(results, [false]);
    expect(preferences.isAccepted(DataDisclosure.subscription), isFalse);
    await trigger(tester);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(results, [false, true]);
    expect(preferences.isAccepted(DataDisclosure.subscription), isTrue);
    expect(find.byType(AlertDialog), findsNothing);

    await trigger(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('https://provider.example.com'), findsOneWidget);
    expect(
      find.textContaining('случайный идентификатор установки'),
      findsNothing,
    );
    expect(find.text('Политика конфиденциальности'), findsNothing);
    await press(tester, 'Отмена');
    expect(results, [false, true, false]);
  });
}
