import 'package:fetu/features/connection/widgets/provider_links_bar.dart';
import 'package:fetu/features/subscription/models/subscription_branding.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProviderLinksBar.forBranding deduplication and Golden Triad', () {
    test(
        'deduplicates identical URLs and keeps only unique items in Golden Triad order',
        () {
      const branding = SubscriptionBranding(
        websiteUrl: 'https://hisn-shield.pro/family',
        botUrl: 'https://t.me/hisn_sshield_bot',
        supportUrl: 'https://t.me/hisn_support',
        telegramUrl:
            'https://t.me/hisn_sshield_bot', // Duplicate of botUrl -> should be filtered out!
        customLinks: [
          BrandLink(
            icon: 'link',
            label: 'Кабинет',
            url: 'https://hisn-shield.pro/family/',
          ), // Duplicate of websiteUrl
          BrandLink(
            icon: 'discord',
            label: 'Discord',
            url: 'https://discord.gg/example',
          ), // Unique -> kept
        ],
      );

      final links = ProviderLinksBar.forBranding(branding);

      // Expected: website, bot, support, discord (telegram and duplicate custom link removed)
      expect(links.length, 4);
      expect(links[0].uri.toString(), 'https://hisn-shield.pro/family');
      expect(links[1].uri.toString(), 'https://t.me/hisn_sshield_bot');
      expect(links[2].uri.toString(), 'https://t.me/hisn_support');
      expect(links[3].uri.toString(), 'https://discord.gg/example');
    });

    test('clean Golden Triad produces exactly 3 buttons', () {
      const branding = SubscriptionBranding(
        websiteUrl: 'https://hisn-shield.pro/family',
        botUrl: 'https://t.me/hisn_sshield_bot',
        supportUrl: 'https://t.me/hisn_support',
      );

      final links = ProviderLinksBar.forBranding(branding);
      expect(links.length, 3);
    });
  });
}
