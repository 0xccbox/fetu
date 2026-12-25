import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/services/regional_pack_catalog.dart';
import 'package:fetu/features/split_tunnel/widgets/routing_screen.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

void main() {
  testWidgets('карточка «Россия — открывать напрямую» включается и выключается',
      (tester) async {
    final split = SplitTunnelController(
      storage: TestStorage(),
      initialRegionCode: 'RU',
    );
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      split.dispose();
    });
    await tester.pumpWidget(
      ChangeNotifierProvider<SplitTunnelController>.value(
        value: split,
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RoutingScreen(showAppsOverride: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pack = RegionalPackCatalog.regionalPackFor('RU')!;
    expect(find.text('Россия — открывать напрямую'), findsOneWidget);
    // Технические имена файлов скрыты по умолчанию в «Дополнительно», чтобы
    // не перегружать экран маршрутизации.
    expect(find.textContaining('geosite-category-ru.srs'), findsNothing);
    expect(split.isPackEnabled(pack), isTrue);

    await tester.tap(find.text('Дополнительно'));
    await tester.pumpAndSettle();
    expect(find.textContaining('geosite-category-ru.srs'), findsOneWidget);
    expect(find.textContaining('whitelist.srs'), findsOneWidget);
    expect(find.textContaining('SagerNet/sing-geosite'), findsOneWidget);

    await tester.tap(find.text('Россия — открывать напрямую'));
    await tester.pumpAndSettle();
    expect(split.isPackEnabled(pack), isFalse);
    expect(split.bypassRussianApps, isFalse);
    // Старая отдельная карточка приложений больше не дублирует тумблер.
    expect(find.text('Российские приложения — без VPN'), findsNothing);

    // В режиме «Всё через VPN» переключатель не нужен и скрыт.
    await split.setRoutingMode(RoutingMode.global);
    await tester.pumpAndSettle();
    expect(find.text('Россия — открывать напрямую'), findsNothing);
  });
}
