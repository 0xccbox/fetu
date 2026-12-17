import 'package:fetu/features/connection/widgets/provider_links_bar.dart';
import 'package:fetu/features/subscription/models/provider_cabinet.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_branding.dart';
import 'package:fetu/features/subscription/services/panel_headers_mapper.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProviderLinksBar.forBranding deduplication and Golden Triad', () {
    test(
        'deduplicates identical URLs and keeps only unique items in Golden Triad order',
        () {
      const branding = SubscriptionBranding(
        websiteUrl: 'https://provider.example/family',
        botUrl: 'https://provider.example/bot',
        supportUrl: 'https://provider.example/support',
        telegramUrl:
            'https://provider.example/bot', // Duplicate of botUrl -> should be filtered out!
        customLinks: [
          BrandLink(
            icon: 'link',
            label: 'Кабинет',
            url: 'https://provider.example/family/',
          ), // Duplicate of websiteUrl
          BrandLink(
            icon: 'discord',
            label: 'Discord',
            url: 'https://community.example/invite',
          ), // Unique -> kept
        ],
      );

      final links = ProviderLinksBar.forBranding(branding);

      // Expected: website, bot, support, discord (telegram and duplicate custom link removed)
      expect(links.length, 4);
      expect(links[0].uri.toString(), 'https://provider.example/family');
      expect(links[1].uri.toString(), 'https://provider.example/bot');
      expect(links[2].uri.toString(), 'https://provider.example/support');
      expect(links[3].uri.toString(), 'https://community.example/invite');
    });

    test(
        'политика пропускает HTTPS и Telegram, отклоняет открытый HTTP и локальные хосты',
        () {
      final links = ProviderLinksBar.forBranding(
        const SubscriptionBranding(
          websiteUrl: 'http://provider.example',
          botUrl: 'tg://resolve?domain=example',
          supportUrl: 'https://localhost/help',
          telegramUrl: 'tg://join?invite=example',
          buyUrl: 'https://user@provider.example',
        ),
      );
      expect(links.map((link) => link.uri.toString()), [
        'tg://resolve?domain=example',
        'tg://join?invite=example',
      ]);
    });

    test('clean Golden Triad produces exactly 3 buttons', () {
      const branding = SubscriptionBranding(
        websiteUrl: 'https://provider.example/family',
        botUrl: 'https://provider.example/bot',
        supportUrl: 'https://provider.example/support',
      );

      final links = ProviderLinksBar.forBranding(branding);
      expect(links.length, 3);
    });
  });

  group('ProviderLinksBar.forSubscription', () {
    test(
        'показывает ссылки из заголовков панели в порядке Сайт → Бот → Поддержка',
        () {
      final dashboard = PanelHeadersMapper.dashboardFrom({
        'support-url': 'https://t.me/panel_support',
        'profile-web-page-url': 'https://panel.example/cabinet',
        'announce': 'Новости сервиса',
        'announce-url': 'https://t.me/panel_bot',
      })!;
      final sub = Subscription(
        version: 2,
        name: 'Panel VPN',
        nodes: const [],
        cabinet: const ProviderCabinet().withDashboard(dashboard),
      );

      final l10n = AppLocalizationsRu();
      final links = ProviderLinksBar.forSubscription(sub, languageCode: 'ru');
      expect(links.map((l) => l.label(l10n)), ['Сайт', 'Бот', 'Поддержка']);
      expect(links.map((l) => l.uri.toString()), [
        'https://panel.example/cabinet',
        'https://t.me/panel_bot',
        'https://t.me/panel_support',
      ]);
    });

    test('не дублирует ссылки между branding и cabinet.dashboard', () {
      final dashboard = PanelHeadersMapper.dashboardFrom({
        'profile-web-page-url': 'https://provider.example/family/',
        'support-url': 'https://t.me/provider_support',
      })!;
      final sub = Subscription(
        version: 2,
        name: 'Fetu Provider',
        nodes: const [],
        branding: const SubscriptionBranding(
          websiteUrl: 'https://provider.example/family',
          botUrl: 'https://t.me/provider_bot',
        ),
        cabinet: const ProviderCabinet().withDashboard(dashboard),
      );

      final l10n = AppLocalizationsRu();
      final links = ProviderLinksBar.forSubscription(sub, languageCode: 'ru');
      expect(links.map((l) => l.label(l10n)), ['Сайт', 'Бот', 'Поддержка']);
    });

    test(
        'кастомная ссылка из branding не вытесняет бота и поддержку из кабинета',
        () {
      final dashboard = PanelHeadersMapper.dashboardFrom({
        'support-url': 'https://t.me/provider_support',
        'announce': 'Новости сервиса',
        'announce-url': 'https://t.me/provider_bot',
      })!;
      final sub = Subscription(
        version: 2,
        name: 'Mixed Provider',
        nodes: const [],
        branding: const SubscriptionBranding(
          websiteUrl: 'https://provider.example/site',
          customLinks: [
            BrandLink(
              icon: 'link',
              label: 'Правила',
              url: 'https://provider.example/rules',
            ),
          ],
        ),
        cabinet: const ProviderCabinet().withDashboard(dashboard),
      );

      final l10n = AppLocalizationsRu();
      final links = ProviderLinksBar.forSubscription(sub, languageCode: 'ru');
      expect(
        links.map((l) => l.label(l10n)),
        ['Сайт', 'Бот', 'Поддержка', 'Правила'],
      );
    });
  });

  group('ProviderLinksBar widget', () {
    Widget host(Widget child) => MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: child),
        );

    const longMessage =
        'Service is in beta. We regularly improve VPN stability and check '
        'connection quality. If you have any issue, message us through the '
        'support button so we can help you and investigate what happened '
        'with your connection as quickly as possible. Thank you for staying '
        'with us and helping make the service better every day.';

    testWidgets('длинное сообщение свёрнуто до 3 строк и раскрывается «More»',
        (tester) async {
      await tester
          .pumpWidget(host(const ProviderLinksBar(message: longMessage)));
      await tester.pumpAndSettle();

      final message = find.text(longMessage);
      expect(message, findsOneWidget);
      expect(tester.widget<Text>(message).maxLines, 3);
      expect(find.text('More'), findsOneWidget);
      expect(find.text('Show less'), findsNothing);

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(message).maxLines, isNull);
      expect(find.text('Show less'), findsOneWidget);

      await tester.tap(find.text('Show less'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(message).maxLines, 3);
      expect(find.text('More'), findsOneWidget);
    });

    testWidgets('короткое сообщение показывается целиком без кнопки',
        (tester) async {
      await tester.pumpWidget(
        host(const ProviderLinksBar(message: 'Короткое сообщение')),
      );
      await tester.pumpAndSettle();

      final message = find.text('Короткое сообщение');
      expect(message, findsOneWidget);
      expect(tester.widget<Text>(message).maxLines, isNull);
      expect(find.text('More'), findsNothing);
    });

    testWidgets('смена сообщения провайдера сбрасывает раскрытие',
        (tester) async {
      var message = longMessage;
      late StateSetter setState;
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, set) {
              setState = set;
              return ProviderLinksBar(message: message);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Show less'), findsOneWidget);

      setState(() => message = '$longMessage Updated.');
      await tester.pumpAndSettle();

      expect(find.text('More'), findsOneWidget);
      expect(find.text('Show less'), findsNothing);
      final updated = find.text('$longMessage Updated.');
      expect(tester.widget<Text>(updated).maxLines, 3);
    });
  });
}
