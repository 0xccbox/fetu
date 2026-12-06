import '../models/dns_settings.dart';

/// Кураторский список DNS-пресетов по базе знаний AdGuard DNS
/// («Known DNS providers») с DoH-адресами, bootstrap IP и cross-provider
/// резервами для безопасного failover без зависимости от одного провайдера.
const List<DnsPreset> kDnsCatalogPresets = [
  // =========================================================================
  // 1. ОБЩИЕ И БЫСТРЫЕ (БЕЗ ФИЛЬТРАЦИИ)
  // =========================================================================
  DnsPreset(
    id: 'cloudflare_standard',
    providerBrand: 'Cloudflare',
    variantCode: 'standard',
    jurisdiction: 'US',
    category: DnsCategory.general,
    badges: [DnsBadge.fast, DnsBadge.noLogs, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://cloudflare-dns.com/dns-query',
      bootstrapIp: '1.1.1.1',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),
  DnsPreset(
    id: 'adguard_unfiltered',
    providerBrand: 'AdGuard DNS',
    variantCode: 'unfiltered',
    jurisdiction: 'CY',
    category: DnsCategory.general,
    badges: [DnsBadge.noLogs, DnsBadge.fast, DnsBadge.censorFree],
    primary: DnsEndpoint(
      rawAddress: 'https://unfiltered.adguard-dns.com/dns-query',
      bootstrapIp: '94.140.14.140',
    ),
    defaultFallbackId: 'cloudflare_standard',
  ),
  DnsPreset(
    id: 'google_dns',
    providerBrand: 'Google DNS',
    variantCode: 'standard',
    jurisdiction: 'US',
    category: DnsCategory.general,
    badges: [DnsBadge.fast, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://dns.google/dns-query',
      bootstrapIp: '8.8.8.8',
    ),
    defaultFallbackId: 'cloudflare_standard',
  ),
  DnsPreset(
    id: 'quad9_unsecured',
    providerBrand: 'Quad9',
    variantCode: 'unfiltered',
    jurisdiction: 'CH',
    category: DnsCategory.general,
    badges: [DnsBadge.noLogs, DnsBadge.censorFree],
    primary: DnsEndpoint(
      rawAddress: 'https://dns10.quad9.net/dns-query',
      bootstrapIp: '9.9.9.10',
    ),
    defaultFallbackId: 'cloudflare_standard',
  ),
  DnsPreset(
    id: 'controld_p0',
    providerBrand: 'Control D',
    variantCode: 'p0',
    jurisdiction: 'CA',
    category: DnsCategory.general,
    badges: [DnsBadge.noLogs, DnsBadge.fast],
    primary: DnsEndpoint(
      rawAddress: 'https://freedns.controld.com/p0',
      bootstrapIp: '76.76.2.0',
    ),
    defaultFallbackId: 'cloudflare_standard',
  ),
  DnsPreset(
    id: 'dns4eu_unfiltered',
    providerBrand: 'DNS4EU',
    variantCode: 'unfiltered',
    jurisdiction: 'EU',
    category: DnsCategory.general,
    badges: [DnsBadge.noLogs, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://unfiltered.joindns4.eu/dns-query',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),

  // =========================================================================
  // 2. БЛОКИРОВКА РЕКЛАМЫ И ТРЕКЕРОВ
  // =========================================================================
  DnsPreset(
    id: 'adguard_default',
    providerBrand: 'AdGuard DNS',
    variantCode: 'default',
    jurisdiction: 'CY',
    category: DnsCategory.adblock,
    badges: [DnsBadge.adBlock, DnsBadge.security, DnsBadge.noLogs],
    primary: DnsEndpoint(
      rawAddress: 'https://dns.adguard-dns.com/dns-query',
      bootstrapIp: '94.140.14.14',
    ),
    defaultFallbackId: 'controld_p2',
  ),
  DnsPreset(
    id: 'controld_p2',
    providerBrand: 'Control D',
    variantCode: 'p2',
    jurisdiction: 'CA',
    category: DnsCategory.adblock,
    badges: [DnsBadge.adBlock, DnsBadge.security, DnsBadge.noLogs],
    primary: DnsEndpoint(
      rawAddress: 'https://freedns.controld.com/p2',
      bootstrapIp: '76.76.2.2',
    ),
    defaultFallbackId: 'adguard_default',
  ),
  DnsPreset(
    id: 'libredns_noads',
    providerBrand: 'LibreDNS',
    variantCode: 'noads',
    jurisdiction: 'GR',
    category: DnsCategory.adblock,
    badges: [DnsBadge.adBlock, DnsBadge.noLogs],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.libredns.gr/noads',
    ),
    defaultFallbackId: 'adguard_default',
  ),
  DnsPreset(
    id: 'dns4eu_noads',
    providerBrand: 'DNS4EU',
    variantCode: 'noads',
    jurisdiction: 'EU',
    category: DnsCategory.adblock,
    badges: [DnsBadge.adBlock, DnsBadge.security, DnsBadge.noLogs],
    primary: DnsEndpoint(
      rawAddress: 'https://noads.joindns4.eu/dns-query',
    ),
    defaultFallbackId: 'adguard_default',
  ),
  DnsPreset(
    id: 'rethinkdns_basic',
    providerBrand: 'RethinkDNS',
    variantCode: 'standard',
    jurisdiction: 'US',
    category: DnsCategory.adblock,
    badges: [DnsBadge.adBlock, DnsBadge.noLogs],
    primary: DnsEndpoint(
      rawAddress: 'https://basic.rethinkdns.com/',
    ),
    defaultFallbackId: 'adguard_default',
  ),

  // =========================================================================
  // 3. ЗАЩИТА ОТ УГРОЗ И ФИШИНГА
  // =========================================================================
  DnsPreset(
    id: 'quad9_recommended',
    providerBrand: 'Quad9',
    variantCode: 'secured',
    jurisdiction: 'CH',
    category: DnsCategory.security,
    badges: [DnsBadge.security, DnsBadge.noLogs, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://dns.quad9.net/dns-query',
      bootstrapIp: '9.9.9.9',
    ),
    defaultFallbackId: 'cloudflare_security',
  ),
  DnsPreset(
    id: 'quad9_ecs',
    providerBrand: 'Quad9',
    variantCode: 'ecs',
    jurisdiction: 'CH',
    category: DnsCategory.security,
    badges: [DnsBadge.security, DnsBadge.fast, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://dns11.quad9.net/dns-query',
      bootstrapIp: '9.9.9.11',
    ),
    defaultFallbackId: 'cloudflare_security',
  ),
  DnsPreset(
    id: 'cloudflare_security',
    providerBrand: 'Cloudflare',
    variantCode: 'security',
    jurisdiction: 'US',
    category: DnsCategory.security,
    badges: [DnsBadge.security, DnsBadge.fast, DnsBadge.noLogs],
    primary: DnsEndpoint(
      rawAddress: 'https://security.cloudflare-dns.com/dns-query',
      bootstrapIp: '1.1.1.2',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),
  DnsPreset(
    id: 'controld_p1',
    providerBrand: 'Control D',
    variantCode: 'p1',
    jurisdiction: 'CA',
    category: DnsCategory.security,
    badges: [DnsBadge.security, DnsBadge.noLogs],
    primary: DnsEndpoint(
      rawAddress: 'https://freedns.controld.com/p1',
      bootstrapIp: '76.76.2.1',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),
  DnsPreset(
    id: 'opendns_home',
    providerBrand: 'Cisco OpenDNS',
    variantCode: 'home',
    jurisdiction: 'US',
    category: DnsCategory.security,
    badges: [DnsBadge.security, DnsBadge.fast],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.opendns.com/dns-query',
      bootstrapIp: '208.67.222.222',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),
  DnsPreset(
    id: 'cleanbrowsing_security',
    providerBrand: 'CleanBrowsing',
    variantCode: 'security',
    jurisdiction: 'US',
    category: DnsCategory.security,
    badges: [DnsBadge.security, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.cleanbrowsing.org/doh/security-filter/',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),
  DnsPreset(
    id: 'dns4eu_protective',
    providerBrand: 'DNS4EU',
    variantCode: 'protective',
    jurisdiction: 'EU',
    category: DnsCategory.security,
    badges: [DnsBadge.security, DnsBadge.noLogs, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://protective.joindns4.eu/dns-query',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),
  DnsPreset(
    id: 'yandex_safe',
    providerBrand: 'Yandex DNS',
    variantCode: 'safe',
    jurisdiction: 'RU',
    category: DnsCategory.security,
    badges: [DnsBadge.security, DnsBadge.fast],
    primary: DnsEndpoint(
      rawAddress: 'https://safe.dot.dns.yandex.net/dns-query',
      bootstrapIp: '77.88.8.88',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),

  // =========================================================================
  // 4. СЕМЕЙНАЯ ЗАЩИТА (ДЕТИ И 18+)
  // =========================================================================
  DnsPreset(
    id: 'adguard_family',
    providerBrand: 'AdGuard DNS',
    variantCode: 'family',
    jurisdiction: 'CY',
    category: DnsCategory.family,
    badges: [DnsBadge.familySafe, DnsBadge.adBlock, DnsBadge.security],
    primary: DnsEndpoint(
      rawAddress: 'https://family.adguard-dns.com/dns-query',
      bootstrapIp: '94.140.14.15',
    ),
    defaultFallbackId: 'cleanbrowsing_family',
  ),
  DnsPreset(
    id: 'cloudflare_family',
    providerBrand: 'Cloudflare',
    variantCode: 'family',
    jurisdiction: 'US',
    category: DnsCategory.family,
    badges: [DnsBadge.familySafe, DnsBadge.security, DnsBadge.fast],
    primary: DnsEndpoint(
      rawAddress: 'https://family.cloudflare-dns.com/dns-query',
      bootstrapIp: '1.1.1.3',
    ),
    defaultFallbackId: 'adguard_family',
  ),
  DnsPreset(
    id: 'cleanbrowsing_family',
    providerBrand: 'CleanBrowsing',
    variantCode: 'family',
    jurisdiction: 'US',
    category: DnsCategory.family,
    badges: [DnsBadge.familySafe, DnsBadge.security],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.cleanbrowsing.org/doh/family-filter/',
    ),
    defaultFallbackId: 'adguard_family',
  ),
  DnsPreset(
    id: 'cleanbrowsing_adult',
    providerBrand: 'CleanBrowsing',
    variantCode: 'adult',
    jurisdiction: 'US',
    category: DnsCategory.family,
    badges: [DnsBadge.familySafe, DnsBadge.security],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.cleanbrowsing.org/doh/adult-filter/',
    ),
    defaultFallbackId: 'cloudflare_family',
  ),
  DnsPreset(
    id: 'controld_family',
    providerBrand: 'Control D',
    variantCode: 'family',
    jurisdiction: 'CA',
    category: DnsCategory.family,
    badges: [DnsBadge.familySafe, DnsBadge.adBlock, DnsBadge.noLogs],
    primary: DnsEndpoint(
      rawAddress: 'https://freedns.controld.com/family',
      bootstrapIp: '76.76.2.4',
    ),
    defaultFallbackId: 'adguard_family',
  ),
  DnsPreset(
    id: 'opendns_family',
    providerBrand: 'Cisco OpenDNS',
    variantCode: 'family',
    jurisdiction: 'US',
    category: DnsCategory.family,
    badges: [DnsBadge.familySafe, DnsBadge.security],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.familyshield.opendns.com/dns-query',
      bootstrapIp: '208.67.222.123',
    ),
    defaultFallbackId: 'cloudflare_family',
  ),
  DnsPreset(
    id: 'yandex_family',
    providerBrand: 'Yandex DNS',
    variantCode: 'family',
    jurisdiction: 'RU',
    category: DnsCategory.family,
    badges: [DnsBadge.familySafe, DnsBadge.security],
    primary: DnsEndpoint(
      rawAddress: 'https://family.dot.dns.yandex.net/dns-query',
      bootstrapIp: '77.88.8.7',
    ),
    defaultFallbackId: 'adguard_family',
  ),

  // =========================================================================
  // 5. НЕЗАВИСИМЫЕ, НКО И РЕГИОНАЛЬНЫЕ
  // =========================================================================
  DnsPreset(
    id: 'digitale_gesellschaft',
    providerBrand: 'Digitale Gesellschaft',
    variantCode: 'ch',
    jurisdiction: 'CH',
    category: DnsCategory.regional,
    badges: [DnsBadge.noLogs, DnsBadge.censorFree, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://dns.digitale-gesellschaft.ch/dns-query',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),
  DnsPreset(
    id: 'applied_privacy',
    providerBrand: 'Applied Privacy',
    variantCode: 'at',
    jurisdiction: 'AT',
    category: DnsCategory.regional,
    badges: [DnsBadge.noLogs, DnsBadge.censorFree, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.applied-privacy.net/query',
    ),
    defaultFallbackId: 'quad9_recommended',
  ),
  DnsPreset(
    id: 'uncensored_dns',
    providerBrand: 'UncensoredDNS',
    variantCode: 'dk',
    jurisdiction: 'DK',
    category: DnsCategory.regional,
    badges: [DnsBadge.noLogs, DnsBadge.censorFree, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://anycast.uncensoreddns.org/dns-query',
    ),
    defaultFallbackId: 'cloudflare_standard',
  ),
  DnsPreset(
    id: 'dns_sb',
    providerBrand: 'DNS.SB',
    variantCode: 'standard',
    jurisdiction: 'DE',
    category: DnsCategory.regional,
    badges: [DnsBadge.noLogs, DnsBadge.censorFree, DnsBadge.dnssec],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.dns.sb/dns-query',
    ),
    defaultFallbackId: 'cloudflare_standard',
  ),
  DnsPreset(
    id: 'libredns_standard',
    providerBrand: 'LibreDNS',
    variantCode: 'standard',
    jurisdiction: 'GR',
    category: DnsCategory.regional,
    badges: [DnsBadge.noLogs, DnsBadge.censorFree],
    primary: DnsEndpoint(
      rawAddress: 'https://doh.libredns.gr/dns-query',
    ),
    defaultFallbackId: 'cloudflare_standard',
  ),
  DnsPreset(
    id: 'yandex_basic',
    providerBrand: 'Yandex DNS',
    variantCode: 'basic',
    jurisdiction: 'RU',
    category: DnsCategory.regional,
    badges: [DnsBadge.fast],
    primary: DnsEndpoint(
      rawAddress: 'https://common.dot.dns.yandex.net/dns-query',
      bootstrapIp: '77.88.8.8',
    ),
    defaultFallbackId: 'cloudflare_standard',
  ),
  DnsPreset(
    id: 'comss_one',
    providerBrand: 'Comss.one DNS',
    variantCode: 'standard',
    jurisdiction: 'RU/EU',
    category: DnsCategory.regional,
    badges: [DnsBadge.adBlock, DnsBadge.security],
    primary: DnsEndpoint(
      rawAddress: 'https://dns.comss.one/dns-query',
    ),
    defaultFallbackId: 'adguard_default',
  ),

  // =========================================================================
  // 6. ПЕРСОНАЛЬНЫЙ И СВОЙ АДРЕС
  // =========================================================================
  DnsPreset(
    id: DnsSettings.nextDnsPresetId,
    providerBrand: 'NextDNS',
    variantCode: 'profile',
    jurisdiction: 'ANY',
    category: DnsCategory.custom,
    badges: [DnsBadge.adBlock, DnsBadge.security],
    primary: DnsEndpoint(
      rawAddress: 'https://dns.nextdns.io/',
    ),
    defaultFallbackId: 'quad9_recommended',
    requiresProfileId: true,
  ),
  DnsPreset(
    id: DnsSettings.customPresetId,
    providerBrand: 'Custom DNS',
    variantCode: 'custom',
    jurisdiction: 'CUSTOM',
    category: DnsCategory.custom,
    badges: [],
    primary: DnsEndpoint(
      rawAddress: 'https://cloudflare-dns.com/dns-query',
      bootstrapIp: '1.1.1.1',
    ),
    defaultFallbackId: 'cloudflare_standard',
    isCustom: true,
  ),
];
