import '../../../l10n/app_localizations.dart';
import '../models/dns_settings.dart';
import 'dns_catalog.dart';

/// Локализация каталога DNS-провайдеров, категорий и бейджей.
abstract final class DnsL10n {
  /// Название вкладки категории каталога.
  static String categoryLabel(AppLocalizations l10n, DnsCategory? category) =>
      switch (category) {
        null => l10n.dnsCategoryAll,
        DnsCategory.general => l10n.dnsCategoryGeneral,
        DnsCategory.adblock => l10n.dnsCategoryAdblock,
        DnsCategory.security => l10n.dnsCategorySecurity,
        DnsCategory.family => l10n.dnsCategoryFamily,
        DnsCategory.regional => l10n.dnsCategoryRegional,
        DnsCategory.custom => l10n.dnsCategoryCustom,
      };

  /// Понятное название страны или региона юрисдикции провайдера.
  static String jurisdictionLabel(AppLocalizations l10n, String code) =>
      switch (code.toUpperCase()) {
        'US' => l10n.dnsJurisdictionUs,
        'CH' => l10n.dnsJurisdictionCh,
        'CY' => l10n.dnsJurisdictionCy,
        'CA' => l10n.dnsJurisdictionCa,
        'EU' => l10n.dnsJurisdictionEu,
        'GR' => l10n.dnsJurisdictionGr,
        'RU' => l10n.dnsJurisdictionRu,
        'AT' => l10n.dnsJurisdictionAt,
        'DK' => l10n.dnsJurisdictionDk,
        'DE' => l10n.dnsJurisdictionDe,
        'RU/EU' => l10n.dnsJurisdictionRuEu,
        _ => l10n.dnsJurisdictionOwn,
      };

  /// Короткое название бейджа на плашке провайдера.
  static String badgeLabel(AppLocalizations l10n, DnsBadge badge) =>
      switch (badge) {
        DnsBadge.noLogs => l10n.dnsBadgeNoLogs,
        DnsBadge.adBlock => l10n.dnsBadgeAdBlock,
        DnsBadge.security => l10n.dnsBadgeSecurity,
        DnsBadge.familySafe => l10n.dnsBadgeFamilySafe,
        DnsBadge.fast => l10n.dnsBadgeFast,
        DnsBadge.dnssec => l10n.dnsBadgeDnssec,
        DnsBadge.censorFree => l10n.dnsBadgeCensorFree,
      };

  /// Название варианта внутри бренда.
  static String variantLabel(AppLocalizations l10n, String variantCode) =>
      switch (variantCode) {
        'standard' => l10n.dnsVariantStandard,
        'default' => l10n.dnsVariantDefault,
        'unfiltered' => l10n.dnsVariantUnfiltered,
        'noads' => l10n.dnsVariantAdblock,
        'p0' => l10n.dnsVariantUnfiltered,
        'p1' => l10n.dnsVariantSecurity,
        'p2' => l10n.dnsVariantAdblock,
        'security' => l10n.dnsVariantSecurity,
        'family' => l10n.dnsVariantFamily,
        'adult' => l10n.dnsVariantAdult,
        'secured' => l10n.dnsVariantSecured,
        'ecs' => l10n.dnsVariantEcs,
        'home' => l10n.dnsVariantHome,
        'basic' => l10n.dnsVariantBasic,
        'safe' => l10n.dnsVariantSafe,
        'protective' => l10n.dnsVariantProtective,
        'profile' => l10n.dnsVariantProfile,
        'custom' => l10n.dnsVariantCustom,
        _ => variantCode.toUpperCase(),
      };

  /// Заголовок пресета (`AdGuard DNS · По умолчанию`).
  static String presetFullTitle(AppLocalizations l10n, DnsPreset preset) =>
      preset.isCustom
          ? variantLabel(l10n, preset.variantCode)
          : '${preset.providerBrand} · ${variantLabel(l10n, preset.variantCode)}';

  /// Короткое имя активного DNS для информационного баннера.
  static String activeShortLabel(
    AppLocalizations l10n,
    ResolvedDnsConfig resolved,
  ) =>
      switch (resolved.source) {
        DnsEffectiveSource.subscription =>
          resolved.subscriptionDnsLabel ?? l10n.dnsProviderFromSubscription,
        DnsEffectiveSource.userCustom => resolved.primary.displayHost,
        DnsEffectiveSource.userNextDns => 'NextDNS', // l10n:ignore: бренд
        DnsEffectiveSource.userPreset =>
          '${resolved.activePreset.providerBrand} (${variantLabel(l10n, resolved.activePreset.variantCode)})',
      };

  /// Компактное имя активного DNS для пилюли в списке настроек.
  static String pillShortLabel(
    AppLocalizations l10n,
    ResolvedDnsConfig resolved,
  ) =>
      switch (resolved.source) {
        DnsEffectiveSource.subscription =>
          resolved.subscriptionDnsLabel ?? l10n.dnsProviderFromSubscription,
        DnsEffectiveSource.userCustom => resolved.primary.displayHost,
        DnsEffectiveSource.userNextDns => 'NextDNS', // l10n:ignore: бренд
        DnsEffectiveSource.userPreset => resolved.activePreset.providerBrand,
      };

  /// Понятное имя DNS-сервера для UI: бренд провайдера вместо сырого хоста.
  static String endpointName(AppLocalizations l10n, DnsEndpoint endpoint) {
    final host = endpoint.displayHost.toLowerCase();
    for (final preset in DnsCatalog.presets) {
      if (preset.primary.displayHost.toLowerCase() == host) {
        return preset.providerBrand;
      }
    }
    return endpoint.displayHost;
  }

  /// Человеческое объяснение конкретного пресета из каталога AdGuard KB.
  static String presetDescription(AppLocalizations l10n, String presetId) =>
      switch (presetId) {
        'cloudflare_standard' => l10n.dnsDescCloudflareStandard,
        'adguard_unfiltered' => l10n.dnsDescAdguardUnfiltered,
        'google_dns' => l10n.dnsDescGoogleDns,
        'quad9_unsecured' => l10n.dnsDescQuad9Unsecured,
        'controld_p0' => l10n.dnsDescControlDP0,
        'dns4eu_unfiltered' => l10n.dnsDescDns4EuUnfiltered,
        'adguard_default' => l10n.dnsDescAdguardDefault,
        'controld_p2' => l10n.dnsDescControlDP2,
        'libredns_noads' => l10n.dnsDescLibreDnsNoads,
        'dns4eu_noads' => l10n.dnsDescDns4EuNoads,
        'rethinkdns_basic' => l10n.dnsDescRethinkDns,
        'quad9_recommended' => l10n.dnsDescQuad9Secured,
        'quad9_ecs' => l10n.dnsDescQuad9Ecs,
        'cloudflare_security' => l10n.dnsDescCloudflareSecurity,
        'controld_p1' => l10n.dnsDescControlDP1,
        'opendns_home' => l10n.dnsDescOpenDnsHome,
        'cleanbrowsing_security' => l10n.dnsDescCleanBrowsingSecurity,
        'dns4eu_protective' => l10n.dnsDescDns4EuProtective,
        'yandex_safe' => l10n.dnsDescYandexSafe,
        'adguard_family' => l10n.dnsDescAdguardFamily,
        'cloudflare_family' => l10n.dnsDescCloudflareFamily,
        'cleanbrowsing_family' => l10n.dnsDescCleanBrowsingFamily,
        'cleanbrowsing_adult' => l10n.dnsDescCleanBrowsingAdult,
        'controld_family' => l10n.dnsDescControlDFamily,
        'opendns_family' => l10n.dnsDescOpenDnsFamily,
        'yandex_family' => l10n.dnsDescYandexFamily,
        'digitale_gesellschaft' => l10n.dnsDescDigitaleGesellschaft,
        'applied_privacy' => l10n.dnsDescAppliedPrivacy,
        'uncensored_dns' => l10n.dnsDescUncensoredDns,
        'dns_sb' => l10n.dnsDescDnsSb,
        'libredns_standard' => l10n.dnsDescLibreDnsStandard,
        'yandex_basic' => l10n.dnsDescYandexBasic,
        'comss_one' => l10n.dnsDescComssOne,
        DnsSettings.nextDnsPresetId => l10n.dnsDescNextDns,
        DnsSettings.customPresetId => l10n.dnsDescCustom,
        _ => l10n.dnsDescCloudflareStandard,
      };
}
