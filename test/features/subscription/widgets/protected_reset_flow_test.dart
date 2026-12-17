import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/subscription_actions.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

void main() {
  testWidgets('сброс защищённого хранилища требует подтверждения',
      (tester) async {
    final storage = TestStorage();
    final primary = SubscriptionController(storage: storage);
    var resets = 0;
    final providers = ProvidersController(
      primary: primary,
      storage: storage,
      createExtra: (_) => SubscriptionController(storage: storage),
      onResetProtectedStorage: () async {
        resets++;
        return true;
      },
    );
    addTearDown(() {
      providers.dispose();
      primary.dispose();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<ProvidersController>.value(
        value: providers,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('ru'), Locale('en')],
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => resetProtectedStorageFlow(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Reset secure storage?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(resets, 0);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset storage'));
    await tester.pumpAndSettle();
    expect(resets, 1);
    expect(
      find.text('Secure storage cleared. Add your subscription again.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
