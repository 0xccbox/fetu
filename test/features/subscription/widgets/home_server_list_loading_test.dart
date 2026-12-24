import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/widgets/home_server_list.dart';
import 'package:fetu/features/subscription/widgets/server_list_skeleton.dart';
import 'package:fetu/features/subscription/widgets/servers_empty_state.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host({
  required bool loading,
  required FocusNode focusNode,
  required void Function(SubscriptionNode) onSelected,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: CustomScrollView(
        slivers: [
          HomeServerList(
            subscription: null,
            activeNode: null,
            selectedNode: null,
            firstServerFocus: focusNode,
            sectionAnchor: GlobalKey(),
            loading: loading,
            expired: false,
            restoreFailed: false,
            sessionOnly: false,
            onSelected: onSelected,
            onAdd: () {},
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('во время первичной загрузки нет пустого состояния', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final l10n = lookupAppLocalizations(const Locale('en'));

    await tester.pumpWidget(
      _host(loading: true, focusNode: focus, onSelected: (_) {}),
    );
    await tester.pump();
    expect(find.text(l10n.homeLoadingSubscription), findsOneWidget);
    expect(find.byType(ServerListSkeleton), findsOneWidget);
    expect(find.byType(ServersEmptyState), findsNothing);
    expect(find.text(l10n.homeEmptyTitle), findsNothing);

    await tester.pumpWidget(
      _host(loading: false, focusNode: focus, onSelected: (_) {}),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ServerListSkeleton), findsNothing);
    expect(find.byType(ServersEmptyState), findsOneWidget);
    expect(find.text(l10n.homeEmptyTitle), findsOneWidget);
  });
}
