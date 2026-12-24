import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/widgets/home_server_list.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/subscription_fixtures.dart';

Widget _host({bool divider = true}) {
  final map = minimalSubscription(
    nodes: [
      {...validNode(id: 'berlin'), 'name': 'Berlin-01', 'country': 'DE'},
    ],
  );
  map['name'] = 'Capybara VPN';
  final subscription = Subscription.fromJson(map);
  final focus = FocusNode();
  addTearDown(focus.dispose);

  return MaterialApp(
    locale: const Locale('ru'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: CustomScrollView(
        slivers: [
          HomeServerList(
            subscription: subscription,
            activeNode: null,
            selectedNode: null,
            firstServerFocus: focus,
            sectionAnchor: GlobalKey(),
            loading: false,
            expired: false,
            restoreFailed: false,
            sessionOnly: false,
            showSectionDivider: divider,
            providerInfo: const Text('Объявление провайдера'),
            onSelected: (_) {},
            onAdd: () {},
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('название провайдера идёт выше его сообщения', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    final title = tester.getTopLeft(find.text('Capybara VPN'));
    final message = tester.getTopLeft(find.text('Объявление провайдера'));
    expect(title.dy, lessThan(message.dy));
    expect(find.byType(Divider), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('у первой секции разделителя нет', (tester) async {
    await tester.pumpWidget(_host(divider: false));
    await tester.pumpAndSettle();

    expect(find.byType(Divider), findsNothing);
  });
}
