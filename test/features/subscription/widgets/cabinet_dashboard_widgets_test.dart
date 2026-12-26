import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/features/subscription/models/cabinet_dashboard.dart';
import 'package:fetu/features/subscription/models/cabinet_shortcut.dart';
import 'package:fetu/features/subscription/services/cabinet_dashboard_tidy.dart';
import 'package:fetu/features/subscription/services/cabinet_link_opener.dart';
import 'package:fetu/features/subscription/widgets/dashboard/cabinet_link_flow.dart';
import 'package:fetu/features/subscription/widgets/dashboard/cabinet_ui_support.dart';
import 'package:fetu/features/subscription/widgets/dashboard/dashboard_message_card.dart';
import 'package:fetu/features/subscription/widgets/dashboard/dashboard_summary_card.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.dark,
  Locale locale = const Locale('ru'),
}) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, content) =>
          AppNoticeHost(child: content ?? const SizedBox.shrink()),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

CabinetDashboard _dashboard() => CabinetDashboard.fromJson({
      'title': {'ru': 'Устройство 8', 'en': 'Device 8'},
      'status': {'code': 'active'},
      'expire_at': '2027-12-07T00:00:00Z',
      'metrics': [
        {'type': 'traffic', 'used_bytes': 1024, 'limit_bytes': 0},
        {'type': 'devices', 'used': 1, 'limit': 5},
        {
          'type': 'text',
          'label': 'Реф. код',
          'value': 'FRIEND123',
          'copy_value': 'FRIEND123',
        },
      ],
      'messages': [
        {'id': 'm', 'title': 'Новости', 'text': 'Текст сообщения'},
      ],
      'links': [
        {
          'label': 'Веб-кабинет',
          'icon': 'site',
          'url': 'https://myvpn.example/me',
        },
        {'label': 'Бот', 'icon': 'bot', 'url': 'https://t.me/myvpn_bot'},
        {
          'label': 'YouTube',
          'icon': 'youtube',
          'url': 'https://youtube.com/@x',
        },
      ],
      'actions': [
        {
          'id': 'renew',
          'type': 'open_url',
          'label': 'Продлить',
          'style': 'primary',
          'url': 'https://myvpn.example/pay',
        },
      ],
    })!;

void main() {
  test('трафик форматируется в КБ/МБ/ГБ, а не в сырых байтах', () {
    final l10n = lookupAppLocalizations(const Locale('ru'));
    expect(formatCabinetBytes(l10n, 300), '300 Б');
    expect(formatCabinetBytes(l10n, 1024), '1.0 КБ');
    expect(formatCabinetBytes(l10n, 1536), '1.5 КБ');
    expect(formatCabinetBytes(l10n, 95998), '94 КБ');
    expect(formatCabinetBytes(l10n, 20 * 1024 * 1024), '20 МБ');
    expect(formatCabinetBytes(l10n, 3 * 1024 * 1024 * 1024), '3.0 ГБ');
  });

  for (final brightness in Brightness.values) {
    testWidgets('плашка профиля: ${brightness.name}', (tester) async {
      final tapped = <CabinetShortcutKind>[];
      final copied = <String>[];
      await _pump(
        tester,
        DashboardSummaryCard(
          dashboard: _dashboard(),
          fallbackTitle: 'Fallback',
          shortcuts: CabinetDashboardTidy.shortcuts(_dashboard()),
          onShortcut: (s) => tapped.add(s.kind),
          onCopy: copied.add,
        ),
        brightness: brightness,
      );
      expect(find.text('Устройство 8'), findsOneWidget);
      expect(find.text('Активна'), findsOneWidget);
      expect(find.text('1 / 5'), findsOneWidget);
      expect(find.textContaining('безлимит'), findsOneWidget);
      expect(find.text('FRIEND123'), findsOneWidget);

      expect(find.text('Продлить'), findsNothing);
      await tester.tap(find.text('Веб-кабинет'));
      await tester.tap(find.text('FRIEND123'));
      expect(tapped, [CabinetShortcutKind.cabinet]);
      expect(copied, ['FRIEND123']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('язык интерфейса выбирает текст провайдера', (tester) async {
    await _pump(
      tester,
      DashboardSummaryCard(
        dashboard: _dashboard(),
        fallbackTitle: 'Fallback',
        onCopy: (_) {},
      ),
      locale: const Locale('en'),
    );
    expect(find.text('Device 8'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
  });

  test('кнопки плашки: кабинет, поддержка, устройства; оплата и соцсети нет',
      () {
    final shortcuts = CabinetDashboardTidy.shortcuts(
      CabinetDashboard.fromJson({
        'links': [
          {
            'label': 'Оплата',
            'icon': 'card',
            'url': 'https://myvpn.example/pay',
          },
          {
            'label': 'Веб-кабинет',
            'icon': 'site',
            'url': 'https://myvpn.example/me',
          },
          {'label': 'Поддержка', 'icon': 'support', 'url': 'https://t.me/sup'},
          {
            'label': 'Условия',
            'icon': 'terms',
            'url': 'https://myvpn.example/t',
          },
          {
            'label': 'YouTube',
            'icon': 'youtube',
            'url': 'https://youtube.com/@x',
          },
        ],
        'actions': [
          {
            'id': 'renew',
            'type': 'open_url',
            'label': 'Продлить',
            'url': 'https://myvpn.example/me',
          },
          {
            'id': 'devices',
            'type': 'api',
            'label': 'Устройства',
            'capability': 'devices.list',
          },
        ],
      })!,
    );
    expect(
      shortcuts.map((s) => s.kind),
      [
        CabinetShortcutKind.cabinet,
        CabinetShortcutKind.support,
        CabinetShortcutKind.devices,
      ],
    );
    expect(shortcuts.first.url, 'https://myvpn.example/me');
    expect(shortcuts.last.action, isNotNull);
  });

  testWidgets('три кнопки в плашке нажимаются', (tester) async {
    final d = _dashboard();
    final tapped = <CabinetShortcutKind>[];
    await _pump(
      tester,
      DashboardSummaryCard(
        dashboard: d,
        fallbackTitle: 'T',
        shortcuts: CabinetDashboardTidy.shortcuts(d),
        onShortcut: (s) => tapped.add(s.kind),
        onCopy: (_) {},
      ),
    );
    expect(find.text('Веб-кабинет'), findsOneWidget);
    expect(find.text('YouTube'), findsNothing);
    await tester.tap(find.text('Веб-кабинет'));
    expect(tapped, [CabinetShortcutKind.cabinet]);
  });

  testWidgets('сообщение: действие и скрытие', (tester) async {
    final message = _dashboard().messages.single;
    var dismissed = false;
    await _pump(
      tester,
      DashboardMessageCard(
        message: message,
        onDismiss: () => dismissed = true,
        onAction: (_) {},
      ),
    );
    expect(find.text('Текст сообщения'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    expect(dismissed, isTrue);
  });

  testWidgets('статус «active» от провайдера показывается по-человечески',
      (tester) async {
    final d = CabinetDashboard.fromJson({
      'status': {'code': 'active', 'label': 'active'},
    })!;
    await _pump(
      tester,
      DashboardSummaryCard(
        dashboard: d,
        fallbackTitle: 'T',
        onCopy: (_) {},
      ),
    );
    expect(find.text('Активна'), findsOneWidget);
    expect(find.text('active'), findsNothing);
  });

  testWidgets('узкий экран и крупный шрифт: плашка и ярлыки без overflow',
      (tester) async {
    tester.view.physicalSize = const Size(280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final d = CabinetDashboardTidy.forProfile(_dashboard());
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(280, 800),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  DashboardSummaryCard(
                    dashboard: d,
                    fallbackTitle: 'T',
                    onCopy: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('CabinetDashboardTidy', () {
    CabinetDashboard dash() => CabinetDashboard.fromJson({
          'messages': [
            {
              'id': 'm',
              'text': 'Бета-тест',
              'action': {'label': 'Кабинет', 'url': 'https://myvpn.example/'},
            },
            {
              'id': 'n',
              'text': 'Другое',
              'action': {'label': 'Обновить', 'url': 'https://other.example/'},
            },
          ],
          'links': [
            {
              'label': 'Поддержка',
              'icon': 'support',
              'url': 'https://t.me/sup',
            },
            {
              'label': 'Сайт',
              'icon': 'site',
              'url': 'https://myvpn.example/me',
            },
            {
              'label': 'Оплата',
              'icon': 'card',
              'url': 'https://myvpn.example/pay',
            },
          ],
          'actions': [
            {
              'id': 'renew',
              'type': 'open_url',
              'label': 'Продлить',
              'url': 'https://myvpn.example/pay',
            },
          ],
        })!;

    test('ярлык с адресом кнопки убирается, группы идут по порядку', () {
      final t = CabinetDashboardTidy.forProfile(dash());
      expect(t.links.map((l) => l.label.resolve('ru')), ['Сайт', 'Поддержка']);
    });

    test('кнопка сообщения на уже имеющийся сайт убирается', () {
      final t = CabinetDashboardTidy.forProfile(dash());
      expect(t.messages.first.action, isNull);
      expect(t.messages.last.action, isNotNull);
    });
  });

  group('openCabinetLink', () {
    final launched = <Uri>[];
    late CabinetLinkOpener opener;
    setUp(() {
      launched.clear();
      opener = CabinetLinkOpener(
        launcher: (uri) async {
          launched.add(uri);
          return true;
        },
      );
    });

    Future<void> run(WidgetTester tester, String url) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => openCabinetLink(
              context,
              url,
              trustedHosts: const ['sub.myvpn.example'],
              opener: opener,
            ),
            child: const Text('go'),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    testWidgets('доверенный домен открывается сразу', (tester) async {
      await run(tester, 'https://cabinet.myvpn.example/pay');
      expect(launched.single.host, 'cabinet.myvpn.example');
      expect(find.text('Открыть сайт в браузере?'), findsNothing);
    });

    testWidgets('чужой домен: диалог с адресом, «Отмена» не открывает',
        (tester) async {
      await run(tester, 'https://unknown-site.com/x');
      expect(find.text('Открыть сайт в браузере?'), findsOneWidget);
      expect(find.text('unknown-site.com'), findsOneWidget);
      expect(launched, isEmpty);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(launched, isEmpty);
    });

    testWidgets('чужой домен: «Открыть» запускает ссылку', (tester) async {
      await run(tester, 'https://unknown-site.com/x');
      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      expect(launched.single.host, 'unknown-site.com');
    });

    testWidgets('опасная ссылка не запускается и даёт сообщение',
        (tester) async {
      await run(tester, 'javascript:alert(1)');
      expect(launched, isEmpty);
      expect(find.text('Не удалось открыть ссылку'), findsOneWidget);
    });
  });

  testWidgets('плитка группы серверов: остаток, лимит исчерпан, подсказка',
      (tester) async {
    final d = CabinetDashboard.fromJson({
      'metrics': [
        {
          'id': 'magic',
          'type': 'traffic',
          'label': 'Волшебные серверы',
          'hint': 'Для серверов с отдельным лимитом',
          'used_bytes': 3 * 1024 * 1024 * 1024,
          'limit_bytes': 10 * 1024 * 1024 * 1024,
          'node_ids': ['wl-1'],
        },
        {
          'id': 'gone',
          'type': 'traffic',
          'label': 'Резерв',
          'used_bytes': 100,
          'limit_bytes': 100,
        },
      ],
    })!;
    await _pump(
      tester,
      DashboardSummaryCard(
        dashboard: d,
        fallbackTitle: 'T',
        onCopy: (_) {},
      ),
    );
    expect(find.text('Волшебные серверы'), findsOneWidget);
    expect(find.textContaining('Осталось 7.0 ГБ'), findsOneWidget);
    expect(
      find.textContaining('Для серверов с отдельным лимитом'),
      findsOneWidget,
    );
    expect(find.text('Лимит исчерпан'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('под датой окончания показываются оставшиеся дни или истечение',
      (tester) async {
    final future = DateTime.now().add(const Duration(days: 10, hours: 2));
    final activeDash = CabinetDashboard.fromJson({
      'expire_at': future.toUtc().toIso8601String(),
    })!;
    await _pump(
      tester,
      DashboardSummaryCard(
        dashboard: activeDash,
        fallbackTitle: 'T',
        onCopy: (_) {},
      ),
    );
    expect(find.textContaining('осталось'), findsOneWidget);

    final expiredDash = CabinetDashboard.fromJson({
      'expire_at': '2020-01-01T00:00:00Z',
    })!;
    await _pump(
      tester,
      DashboardSummaryCard(
        dashboard: expiredDash,
        fallbackTitle: 'T',
        onCopy: (_) {},
      ),
    );
    expect(find.text('истекла'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
