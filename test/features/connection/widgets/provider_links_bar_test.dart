import 'package:fetu/features/connection/widgets/provider_links_bar.dart';
import 'package:fetu/features/subscription/models/subscription_branding.dart';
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
}
