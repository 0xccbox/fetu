import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/services/dns_catalog.dart';
import 'package:fetu/features/settings/services/dns_resolution_service.dart';
import 'package:fetu/features/subscription/models/subscription_dns.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DnsCatalog', () {
    test('содержит полный набор уникальных пресетов по категориям', () {
      expect(DnsCatalog.presets.length, greaterThanOrEqualTo(30));

      final ids = <String>{};
      for (final preset in DnsCatalog.presets) {
        expect(ids.add(preset.id), isTrue, reason: 'Дубль id: ${preset.id}');
        if (!preset.requiresProfileId && !preset.isCustom) {
          expect(
            DnsEndpoint.tryParse(preset.primary.rawAddress),
            isNotNull,
            reason: 'Невалидный endpoint у ${preset.id}',
          );
        }
      }

      for (final category in DnsCategory.values) {
        expect(DnsCatalog.forCategory(category), isNotEmpty);
      }
    });

    test('automaticFallbackFor всегда возвращает другого провайдера', () {
      for (final preset in DnsCatalog.presets) {
        final fallback = DnsCatalog.automaticFallbackFor(preset.id);
        expect(fallback.id, isNot(preset.id));
        if (!preset.requiresProfileId && !preset.isCustom) {
          expect(fallback.primary.rawAddress, isNot(preset.primary.rawAddress));
        }
      }
    });

    test('nextDnsEndpoint валидирует profile ID', () {
      expect(DnsCatalog.nextDnsEndpoint(null), isNull);
      expect(DnsCatalog.nextDnsEndpoint('ab'), isNull);
      expect(DnsCatalog.nextDnsEndpoint('bad/id'), isNull);
      expect(
        DnsCatalog.nextDnsEndpoint('a1b2c3')?.rawAddress,
        'https://dns.nextdns.io/a1b2c3',
      );
    });
  });

  group('DnsEndpoint.tryParse & DnsSettings', () {
    test('принимает DoH/DoT/DoQ/IP и отклоняет небезопасный http', () {
      expect(
        DnsEndpoint.tryParse('https://dns.quad9.net/dns-query'),
        isNotNull,
      );
      expect(DnsEndpoint.tryParse('tls://dns.adguard-dns.com'), isNotNull);
      expect(DnsEndpoint.tryParse('quic://dns.adguard-dns.com'), isNotNull);
      expect(
        DnsEndpoint.tryParse('h3://cloudflare-dns.com/dns-query'),
        isNotNull,
      );
      expect(DnsEndpoint.tryParse('9.9.9.9')?.bootstrapIp, '9.9.9.9');
      expect(DnsEndpoint.tryParse('2606:4700:4700::1111'), isNotNull);

      expect(DnsEndpoint.tryParse('http://1.1.1.1/dns-query'), isNull);
      expect(DnsEndpoint.tryParse('not a valid address'), isNull);
      expect(DnsEndpoint.tryParse(''), isNull);
    });

    test('сохраняет и восстанавливает настройки из JSON без потерь', () {
      const original = DnsSettings(
        presetId: DnsSettings.customPresetId,
        preferenceMode: DnsPreferenceMode.alwaysSelected,
        customAddress: 'https://doh.dns.sb/dns-query',
        nextDnsProfileId: 'fetu99',
        fallbackPresetId: 'quad9_recommended',
      );

      final restored = DnsSettings.fromJsonString(original.toJsonString());
      expect(restored, original);
    });
  });

  group('DnsSettings: устойчивость к повреждённому JSON', () {
    test('битое поле не сбрасывает остальные валидные настройки', () {
      final restored = DnsSettings.fromJsonString(
        '{"preset_id":123,"preference_mode":7,'
        '"custom_address":"https://doh.dns.sb/dns-query",'
        '"nextdns_profile_id":"fetu99",'
        '"fallback_preset_id":"quad9_recommended"}',
      );

      expect(restored.presetId, DnsSettings.defaultPresetId);
      expect(restored.preferenceMode, DnsPreferenceMode.subscriptionFirst);
      expect(restored.customAddress, 'https://doh.dns.sb/dns-query');
      expect(restored.nextDnsProfileId, 'fetu99');
      expect(restored.fallbackPresetId, 'quad9_recommended');
    });

    test('неизвестные и неполные ID пресетов нормализуются безопасно', () {
      final unknown = DnsSettings.fromJsonString(
        '{"preset_id":"removed_provider","preference_mode":"always_selected",'
        '"fallback_preset_id":"unknown_fallback"}',
      );
      expect(unknown.presetId, DnsSettings.defaultPresetId);
      expect(unknown.preferenceMode, DnsPreferenceMode.alwaysSelected);
      expect(unknown.fallbackPresetId, isNull);

      final brokenNextDns = DnsSettings.fromJsonString(
        '{"preset_id":"nextdns_custom","nextdns_profile_id":"bad/id",'
        '"fallback_preset_id":"nextdns_custom"}',
      );
      expect(brokenNextDns.presetId, DnsSettings.defaultPresetId);
      expect(brokenNextDns.nextDnsProfileId, isNull);
      expect(brokenNextDns.fallbackPresetId, isNull);

      final brokenCustom = DnsSettings.fromJsonString(
        '{"preset_id":"custom","custom_address":"http://1.1.1.1/dns-query"}',
      );
      expect(brokenCustom.presetId, DnsSettings.defaultPresetId);
      expect(brokenCustom.customAddress, isNull);
    });
  });

  group('DnsResolutionService — приоритет с подписками и резерв', () {
    const subDns = SubscriptionDnsConfig(
      primary: 'https://dns.provider.example/dns-query',
      fallback: 'https://dns.quad9.net/dns-query',
      label: 'Provider DNS',
    );

    test('режим subscriptionFirst применяет DNS подписки без конфликта', () {
      const settings = DnsSettings(
        presetId: 'adguard_default',
        preferenceMode: DnsPreferenceMode.subscriptionFirst,
      );

      final resolved = DnsResolutionService.resolve(
        settings: settings,
        subscriptionDns: subDns,
      );

      expect(resolved.source, DnsEffectiveSource.subscription);
      expect(resolved.primary.rawAddress, subDns.primary);
      expect(resolved.fallback?.rawAddress, subDns.fallback);
      expect(resolved.subscriptionHasDns, isTrue);
      expect(resolved.isOverridingSubscription, isFalse);
      expect(resolved.subscriptionDnsLabel, 'Provider DNS');
    });

    test('если в подписке нет fallback, подбирается независимый резерв', () {
      const singleSubDns = SubscriptionDnsConfig(
        primary: 'https://cloudflare-dns.com/dns-query',
      );
      const settings = DnsSettings(
        presetId: 'adguard_default',
        preferenceMode: DnsPreferenceMode.subscriptionFirst,
      );

      final resolved = DnsResolutionService.resolve(
        settings: settings,
        subscriptionDns: singleSubDns,
      );

      expect(resolved.primary.rawAddress, singleSubDns.primary);
      expect(resolved.fallback, isNotNull);
      expect(resolved.fallback!.rawAddress, isNot(singleSubDns.primary));
    });

    test('режим alwaysSelected принудительно перекрывает DNS подписки', () {
      const settings = DnsSettings(
        presetId: 'adguard_family',
        preferenceMode: DnsPreferenceMode.alwaysSelected,
      );

      final resolved = DnsResolutionService.resolve(
        settings: settings,
        subscriptionDns: subDns,
      );

      expect(resolved.source, DnsEffectiveSource.userPreset);
      expect(
        resolved.primary.rawAddress,
        'https://family.adguard-dns.com/dns-query',
      );
      expect(resolved.subscriptionHasDns, isTrue);
      expect(resolved.isOverridingSubscription, isTrue);
    });

    test('NextDNS и Custom DNS формируют корректный endpoint и fallback', () {
      const nextSettings = DnsSettings(
        presetId: DnsSettings.nextDnsPresetId,
        nextDnsProfileId: 'cafe42',
        preferenceMode: DnsPreferenceMode.alwaysSelected,
      );
      final nextResolved = DnsResolutionService.resolve(settings: nextSettings);
      expect(nextResolved.source, DnsEffectiveSource.userNextDns);
      expect(nextResolved.primary.rawAddress, 'https://dns.nextdns.io/cafe42');
      expect(nextResolved.fallback, isNotNull);

      const customSettings = DnsSettings(
        presetId: DnsSettings.customPresetId,
        customAddress: 'tls://dns.example.org:853',
        preferenceMode: DnsPreferenceMode.alwaysSelected,
      );
      final customResolved =
          DnsResolutionService.resolve(settings: customSettings);
      expect(customResolved.source, DnsEffectiveSource.userCustom);
      expect(customResolved.primary.rawAddress, 'tls://dns.example.org:853');
      expect(customResolved.fallback, isNotNull);
    });
  });
}
