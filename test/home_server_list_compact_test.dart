import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/widgets/connection_status_view.dart';
import 'package:fetu/features/connection/widgets/smart_selection_button.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/widgets/server_entry.dart';
import 'package:fetu/features/subscription/widgets/server_selection_tile.dart';
import 'package:fetu/features/subscription/widgets/subscription_last_updated_text.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'helpers/home_test_harness.dart';
import 'helpers/subscription_fixtures.dart';

Map<String, dynamic> _smartFixture() => {
      ...minimalSubscription(
        nodes: [
          {
            ...validNode(id: 'node-a'),
            'name': 'Узел А',
            'country': 'CA',
            'protocols': [
              {
                'type': 'hysteria2',
                'address': '198.51.100.1',
                'port': 443,
                'credentials': {'password': 'secret'},
              },
              {
                'type': 'vless',
                'address': '198.51.100.2',
                'port': 443,
                'credentials': {'uuid': '11111111-1111-1111-1111-111111111111'},
              },
            ],
          },
          {...validNode(id: 'node-b'), 'name': 'Узел Б', 'country': 'JP'},
        ],
      ),
      'name': 'Демо-провайдер',
      'features': {
        'smart_selection': {'enabled': true},
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('formatSubscriptionUpdatedAgo корректно склоняет RU/EN интервалы', () {
    final now = DateTime(2026, 12, 6, 17, 30);
    final ru = lookupAppLocalizations(const Locale('ru'));
    final en = lookupAppLocalizations(const Locale('en'));

    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(seconds: 20)),
        now: now,
      ),
      'Обновлено только что',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(minutes: 1)),
        now: now,
      ),
      'Обновлено минуту назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(minutes: 5)),
        now: now,
      ),
      'Обновлено 5 минут назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(minutes: 21)),
        now: now,
      ),
      'Обновлено 21 минуту назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(minutes: 30)),
        now: now,
      ),
      'Обновлено 30 минут назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(hours: 1)),
        now: now,
      ),
      'Обновлено час назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(hours: 3)),
        now: now,
      ),
      'Обновлено 3 часа назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(hours: 5)),
        now: now,
      ),
      'Обновлено 5 часов назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(days: 1)),
        now: now,
      ),
      'Обновлено вчера',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(days: 3)),
        now: now,
      ),
      'Обновлено 3 дня назад',
    );

    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(seconds: 10)),
        now: now,
      ),
      'Updated just now',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(minutes: 1)),
        now: now,
      ),
      'Updated 1 minute ago',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(minutes: 30)),
        now: now,
      ),
      'Updated 30 minutes ago',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(hours: 1)),
        now: now,
      ),
      'Updated 1 hour ago',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(hours: 3)),
        now: now,
      ),
      'Updated 3 hours ago',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(days: 1)),
        now: now,
      ),
      'Updated yesterday',
    );

    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(minutes: 5)),
        now: now,
        compact: true,
      ),
      'Обновлено 5 мин назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(hours: 3)),
        now: now,
        compact: true,
      ),
      'Обновлено 3 ч назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        ru,
        now.subtract(const Duration(days: 2)),
        now: now,
        compact: true,
      ),
      'Обновлено 2 дн назад',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(minutes: 5)),
        now: now,
        compact: true,
      ),
      'Updated 5 min ago',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(hours: 3)),
        now: now,
        compact: true,
      ),
      'Updated 3 hr ago',
    );
    expect(
      formatSubscriptionUpdatedAgo(
        en,
        now.subtract(const Duration(days: 2)),
        now: now,
        compact: true,
      ),
      'Updated 2d ago',
    );
  });

  testWidgets('SubscriptionLastUpdatedText обновляется точно по границам минут',
      (
    tester,
  ) async {
    final updatedAt = DateTime(2026, 12, 6, 17, 0);
    var now = updatedAt.add(const Duration(seconds: 20));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SubscriptionLastUpdatedText(
            updatedAt: updatedAt,
            clock: () => now,
          ),
        ),
      ),
    );
    expect(find.text('Обновлено только что'), findsOneWidget);

    // Через 40с (плюс 50мс запаса) наступает ровно 1 минута — подпись сразу меняется.
    now = updatedAt.add(const Duration(minutes: 1, milliseconds: 50));
    await tester.pump(const Duration(seconds: 40, milliseconds: 50));
    expect(find.text('Обновлено минуту назад'), findsOneWidget);

    now = updatedAt.add(const Duration(minutes: 2, milliseconds: 50));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Обновлено 2 минуты назад'), findsOneWidget);
  });

  testWidgets(
      'компактный список, малый зазор под умным выбором и время обновления под именем подписки',
      (tester) async {
    await setUpHomeDependencies();
    await GetIt.instance<SettingsController>()
        .setMode(UiExperienceMode.advanced);
    await bootHome(
      tester,
      const Size(390, 820),
      locale: const Locale('ru'),
      subscription: _smartFixture(),
    );

    final titleFinder = find.text('Демо-провайдер');
    final updatedFinder = find.text('Обновлено только что');
    expect(titleFinder, findsOneWidget);
    expect(updatedFinder, findsOneWidget);
    expect(
      tester.getTopLeft(updatedFinder).dy,
      greaterThan(tester.getBottomLeft(titleFinder).dy - 1),
    );
    expect(
      tester.getTopLeft(updatedFinder).dy,
      lessThan(tester.getTopLeft(find.byType(SmartSelectionButton)).dy),
    );

    final smartRect = tester.getRect(find.byType(SmartSelectionButton));
    final firstServerRect = tester.getRect(serverRow('Узел А'));
    final gap = firstServerRect.top - smartRect.bottom;
    expect(gap, inInclusiveRange(0.0, 8.0));

    expect(firstServerRect.height, inInclusiveRange(48.0, 56.0));
    final secondServerRect = tester.getRect(serverRow('Узел Б'));
    expect(secondServerRect.height, inInclusiveRange(48.0, 56.0));

    // Кнопка «+» остаётся только в верхней панели, напротив названия подписки её нет.
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.add_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
      'SmartSelectionButton без галочки справа и строка не прыгает при переключении',
      (tester) async {
    final node = SubscriptionNode.fromJson(
      {...validNode(id: 'node-a'), 'name': 'Узел А', 'country': 'CA'},
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(
            children: [
              SmartSelectionButton(
                isSelected: true,
                activeServerName: 'Узел Б',
                onTap: () {},
              ),
              ServerSelectionTile(
                node: node,
                active: false,
                selected: false,
                busy: false,
                trailing: const Text('AnyTLS'),
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(SmartSelectionButton),
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsNothing,
    );

    final idleTrailingLeft = tester.getTopLeft(find.text('AnyTLS')).dx;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(
            children: [
              SmartSelectionButton(
                isSelected: true,
                activeServerName: 'Узел Б',
                onTap: () {},
              ),
              ServerSelectionTile(
                node: node,
                active: false,
                selected: false,
                busy: true,
                trailing: const Text('AnyTLS'),
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.getTopLeft(find.text('AnyTLS')).dx, idleTrailingLeft);
    expect(
      find.descendant(
        of: find.byType(ServerSelectionTile),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
  });

  test('статус подключения использует бренд-зелёный цвет вместо оранжевого',
      () {
    expect(AppColors.statusConnecting, AppColors.brand);
    expect(StatusTone.progress.color(lightTheme), AppColors.brandOnLight);
    expect(StatusTone.progress.color(darkTheme), AppColors.brand);
  });

  testWidgets(
      'узкий экран 320 dp при масштабе текста 2.0x не даёт переполнений у одноканальной и мультиканальной строк',
      (tester) async {
    final multi = SubscriptionNode.fromJson(const {
      'id': 'multi',
      'name': '🇩🇪 Очень длинное имя сервера',
      'country': 'DE',
      'domains': [
        {'address': 'de.example', 'type': 'domain', 'status': 'active'},
      ],
      'protocols': [
        {
          'type': 'vless',
          'port': 443,
          'credentials': {'uuid': 'u1', 'transport': 'httpupgrade'},
          'reality': {'public_key': 'k1'},
        },
        {
          'type': 'hysteria2',
          'port': 8443,
          'credentials': {'password': 'pw'},
        },
      ],
    });
    final single = SubscriptionNode.fromJson(const {
      'id': 'single',
      'name': '🇳🇱 ОБХОД №99 Длинный',
      'country': 'NL',
      'domains': [
        {'address': 'nl.example', 'type': 'domain', 'status': 'active'},
      ],
      'protocols': [
        {
          'type': 'vless',
          'port': 443,
          'credentials': {'uuid': 'u1', 'transport': 'httpupgrade'},
          'reality': {'public_key': 'k1'},
        },
      ],
    });

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 288,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ServerEntry(
                      node: multi,
                      active: false,
                      selected: false,
                      channels: multi.channels,
                      selectedChannel: multi.channels.last,
                      onChannelSelected: (_) {},
                      onTap: () {},
                    ),
                    ServerEntry(
                      node: single,
                      active: true,
                      selected: true,
                      channels: single.channels,
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Reality HTTPUpgrade'), findsWidgets);
  });
}
