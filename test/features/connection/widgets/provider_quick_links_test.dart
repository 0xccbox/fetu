import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/widgets/provider_links_bar.dart';
import 'package:fetu/features/connection/widgets/provider_quick_links.dart';
import 'package:fetu/features/subscription/models/subscription_branding.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Ширина тестового экрана по умолчанию — 800, центр по X — 400.
const _screenCenterX = 400.0;

Widget _host(Widget child) => MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

List<ProviderLink> _allFiveLinks() => ProviderLinksBar.forBranding(
      const SubscriptionBranding(
        websiteUrl: 'https://provider.example/site',
        botUrl: 'https://t.me/example_bot',
        supportUrl: 'https://t.me/example_support',
        telegramUrl: 'https://t.me/example_channel',
        customLinks: [
          BrandLink(
            icon: 'link',
            label: 'Правила',
            url: 'https://provider.example/rules',
          ),
        ],
      ),
    );

void main() {
  testWidgets('показывает только три важные ссылки и не рисует меню «Ещё»',
      (tester) async {
    final links = _allFiveLinks();
    expect(links.length, 5);

    await tester.pumpWidget(_host(ProviderQuickLinks(links: links)));
    await tester.pumpAndSettle();

    expect(find.text('Сайт'), findsOneWidget);
    expect(find.text('Бот'), findsOneWidget);
    expect(find.text('Поддержка'), findsOneWidget);
    expect(find.text('Telegram'), findsNothing);
    expect(find.text('Правила'), findsNothing);
    expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);
    expect(find.byType(PopupMenuButton<ProviderLink>), findsNothing);
    expect(find.byType(AnimatedContainer), findsNWidgets(3));

    // Три капсулы стоят симметрично относительно центра и равной ширины.
    final first = tester.getRect(find.byType(AnimatedContainer).at(0));
    final second = tester.getRect(find.byType(AnimatedContainer).at(1));
    final last = tester.getRect(find.byType(AnimatedContainer).at(2));
    expect(first.width, moreOrLessEquals(second.width, epsilon: 0.5));
    expect(second.width, moreOrLessEquals(last.width, epsilon: 0.5));
    expect(
      (first.left + last.right) / 2,
      moreOrLessEquals(_screenCenterX, epsilon: 0.5),
    );
  });

  testWidgets('одна ссылка показывается ровно по центру, а не с краю',
      (tester) async {
    final links = ProviderLinksBar.forBranding(
      const SubscriptionBranding(websiteUrl: 'https://provider.example/site'),
    );

    await tester.pumpWidget(_host(ProviderQuickLinks(links: links)));
    await tester.pumpAndSettle();

    final capsule = tester.getRect(find.byType(AnimatedContainer));
    expect(capsule.center.dx, moreOrLessEquals(_screenCenterX, epsilon: 0.5));
  });

  testWidgets('две ссылки стоят по центру симметричной парой', (tester) async {
    final links = ProviderLinksBar.forBranding(
      const SubscriptionBranding(
        websiteUrl: 'https://provider.example/site',
        supportUrl: 'https://t.me/example_support',
      ),
    );

    await tester.pumpWidget(_host(ProviderQuickLinks(links: links)));
    await tester.pumpAndSettle();

    final capsules = find.byType(AnimatedContainer);
    expect(capsules, findsNWidgets(2));
    final first = tester.getRect(capsules.at(0));
    final second = tester.getRect(capsules.at(1));
    expect(first.right, lessThanOrEqualTo(second.left));
    expect(first.left, moreOrLessEquals(800 - second.right, epsilon: 0.5));
    expect(
      (first.left + second.right) / 2,
      moreOrLessEquals(_screenCenterX, epsilon: 0.5),
    );
  });

  testWidgets('подсветка нажатия остаётся внутри капсулы, без серого ореола',
      (tester) async {
    final links = ProviderLinksBar.forBranding(
      const SubscriptionBranding(websiteUrl: 'https://provider.example/site'),
    );

    await tester.pumpWidget(_host(ProviderQuickLinks(links: links)));
    await tester.pumpAndSettle();

    final ink = tester.widget<InkWell>(find.byType(InkWell));
    for (final state in const {
      WidgetState.hovered,
      WidgetState.pressed,
      WidgetState.focused,
    }) {
      expect(ink.overlayColor?.resolve({state}), AppColors.transparent);
    }
    expect(ink.customBorder, isA<StadiumBorder>());

    Color capsuleColor() => (tester
            .widget<AnimatedContainer>(find.byType(AnimatedContainer))
            .decoration! as ShapeDecoration)
        .color!;

    final idle = capsuleColor();
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Сайт')));
    await tester.pump();
    await tester.pump(AppMotion.standard);
    final pressed = capsuleColor();
    expect(pressed, isNot(equals(idle)));
    expect(
      (tester
              .widget<AnimatedContainer>(find.byType(AnimatedContainer))
              .decoration! as ShapeDecoration)
          .shape,
      isA<StadiumBorder>(),
    );

    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(capsuleColor(), equals(idle));
  });
}
