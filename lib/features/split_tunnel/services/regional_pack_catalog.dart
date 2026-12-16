/// Глобальный и региональный каталог пакетов маршрутизации [RoutingPack].
///
/// Не привязан к одной стране: поддерживает локальные пакеты для разных
/// регионов мира (RU, TR, IR, CN, KZ, BY, AE, GLOBAL) и глобальные пакеты
/// (реклама, обход блокировок, AI-сервисы, стриминг/соцсети).
///
/// Компактные инлайн-правила работают мгновенно офлайн, а доверенные `.srs`
/// геофайлы с зеркалами (`cdn.jsdelivr.net` + `raw.githubusercontent.com`)
/// скачиваются по кнопке в 1 тап через [RuleSetCacheManager] без раздувания APK.
library;

import '../../../core/constants/split_tunnel_constants.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/rule_set_source_spec.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import 'ru_direct_mini_core.dart';

/// Каталог встроенных региональных и глобальных пакетов Fetu.
class RegionalPackCatalog {
  const RegionalPackCatalog._();

  /// Префикс идентификаторов региональных пакетов.
  static const String regionalPrefix = 'pack:region:';

  /// Идентификатор глобального пакета блокировки рекламы и трекеров.
  static const String adsBlockId = 'pack:global:ads_block';

  /// Идентификатор пакета обхода блокировок РКН (RunetFreedom, для региона RU).
  static const String rknUnblockId = 'pack:global:rkn_unblock';

  /// Идентификатор глобального пакета AI-сервисов.
  static const String aiServicesId = 'pack:global:ai_services';

  /// Идентификатор глобального пакета стриминга и соцсетей.
  static const String streamingMediaId = 'pack:global:streaming_media';

  /// Зеркала одного файла на разных CDN: если один недоступен из страны
  /// пользователя, загрузчик молча пробует следующее зеркало.
  static List<String> _ghMirrors(String repoAndRef, String path) => [
        'https://cdn.jsdelivr.net/gh/$repoAndRef/$path',
        'https://fastly.jsdelivr.net/gh/$repoAndRef/$path',
        'https://gcore.jsdelivr.net/gh/$repoAndRef/$path',
        'https://testingcf.jsdelivr.net/gh/$repoAndRef/$path',
        'https://raw.githubusercontent.com/${repoAndRef.replaceFirst('@', '/')}/$path',
      ];

  /// Определяет поддерживаемый регион по коду страны из локали устройства.
  static String detectRegion(String? countryCode) {
    final normalized = countryCode?.trim().toUpperCase() ?? '';
    if (SplitTunnelConstants.supportedRegionCodes.contains(normalized)) {
      return normalized;
    }
    return SplitTunnelConstants.globalRegionCode;
  }

  /// Определяет регион по коду страны, а при его отсутствии/несовпадении
  /// (например, русский интерфейс на устройстве с регионом US) — по языку.
  static String detectRegionFromLocale({
    String? countryCode,
    String? languageCode,
  }) {
    final byCountry = detectRegion(countryCode);
    if (byCountry != SplitTunnelConstants.globalRegionCode) {
      return byCountry;
    }
    return switch (languageCode?.trim().toLowerCase() ?? '') {
      'ru' => 'RU',
      'tr' => 'TR',
      'fa' => 'IR',
      'zh' => 'CN',
      'kk' => 'KZ',
      'be' => 'BY',
      _ => SplitTunnelConstants.globalRegionCode,
    };
  }

  /// Возвращает региональный direct-пакет для [regionCode] или null для GLOBAL.
  static RoutingPack? regionalPackFor(String regionCode) {
    final code = regionCode.trim().toUpperCase();
    final domains = _regionalDomains[code];
    if (domains == null || domains.isEmpty) return null;
    final packId = '$regionalPrefix$code';
    return _buildPack(
      id: packId,
      action: RuleAction.direct,
      category: RoutingPackCategory.regionalDirect,
      regionCode: code,
      domains: domains,
      ruleSetSources: _regionalSourcesFor(code, packId),
      enabledByDefault: true,
    );
  }

  /// Глобальные пакеты, доступные в любой стране мира.
  static List<RoutingPack> get globalPacks => List.unmodifiable([
        adsBlockPack,
        aiServicesPack,
        streamingMediaPack,
      ]);

  /// Все пакеты каталога для выбранного региона (региональный + профильные + глобальные).
  static List<RoutingPack> packsForRegion(String regionCode) {
    final code = regionCode.trim().toUpperCase();
    final regional = regionalPackFor(code);
    return List.unmodifiable([
      if (regional != null) regional,
      if (code == 'RU') rknUnblockPack,
      ...globalPacks,
    ]);
  }

  /// Поиск пакета каталога по [id].
  static RoutingPack? byId(String id) {
    if (id.startsWith(regionalPrefix)) {
      return regionalPackFor(id.substring(regionalPrefix.length));
    }
    if (id == rknUnblockId) return rknUnblockPack;
    for (final pack in globalPacks) {
      if (pack.id == id) return pack;
    }
    return null;
  }

  /// Все `.srs`-источники каталога для выбранного региона.
  static List<RuleSetSourceSpec> ruleSetSourcesForRegion(String regionCode) => [
        for (final pack in packsForRegion(regionCode))
          ...pack.effectiveRuleSetSources,
      ];

  /// Пакет для RU: обход блокировок РКН (RunetFreedom + RU-blocked GeoIP).
  static RoutingPack get rknUnblockPack => _buildPack(
        id: rknUnblockId,
        action: RuleAction.proxy,
        category: RoutingPackCategory.unblockProxy,
        regionCode: 'RU',
        domains: const [
          'youtube.com',
          'youtu.be',
          'googlevideo.com',
          'instagram.com',
          'facebook.com',
          'x.com',
          'discord.com',
          'rutracker.org',
          'bbc.com',
          'meduza.io',
        ],
        ruleSetSources: [
          RuleSetSourceSpec(
            id: 'cat_rkn_domains',
            packId: rknUnblockId,
            urls: _ghMirrors(
              'runetfreedom/russia-v2ray-rules-dat@release',
              'sing-box/rule-set-geosite/geosite-ru-blocked.srs',
            ),
            action: RuleAction.proxy,
          ),
          RuleSetSourceSpec(
            id: 'cat_rkn_ips',
            packId: rknUnblockId,
            urls: _ghMirrors(
              'runetfreedom/russia-blocked-geoip@release',
              'srs/ru-blocked.srs',
            ),
            action: RuleAction.proxy,
            isIpOnly: true,
          ),
        ],
      );

  /// Глобальный пакет: блокировка рекламы и трекеров.
  static RoutingPack get adsBlockPack => _buildPack(
        id: adsBlockId,
        action: RuleAction.block,
        category: RoutingPackCategory.privacyBlock,
        domains: const [
          'doubleclick.net',
          'googlesyndication.com',
          'google-analytics.com',
          'adservice.google.com',
          'adfox.ru',
          'adriver.ru',
          'criteo.com',
          'scorecardresearch.com',
          'taboola.com',
          'outbrain.com',
          'app-measurement.com',
        ],
        ruleSetSources: [
          RuleSetSourceSpec(
            id: 'cat_ads_all',
            packId: adsBlockId,
            urls: _ghMirrors(
              'SagerNet/sing-geosite@rule-set',
              'geosite-category-ads-all.srs',
            ),
            action: RuleAction.block,
          ),
        ],
      );

  /// Глобальный пакет: AI-сервисы (часто имеют региональные ограничения).
  static RoutingPack get aiServicesPack => _buildPack(
        id: aiServicesId,
        action: RuleAction.proxy,
        category: RoutingPackCategory.globalService,
        domains: const [
          'openai.com',
          'chatgpt.com',
          'oaistatic.com',
          'oaiusercontent.com',
          'anthropic.com',
          'claude.ai',
          'gemini.google.com',
          'aistudio.google.com',
          'perplexity.ai',
          'midjourney.com',
          'copilot.microsoft.com',
        ],
        ruleSetSources: [
          RuleSetSourceSpec(
            id: 'cat_ai_services',
            packId: aiServicesId,
            urls: _ghMirrors(
              'SagerNet/sing-geosite@rule-set',
              'geosite-category-ai-!cn.srs',
            ),
            action: RuleAction.proxy,
          ),
        ],
      );

  /// Глобальный пакет: стриминг, видео и соцсети (с ключевыми CDN).
  static RoutingPack get streamingMediaPack => _buildPack(
        id: streamingMediaId,
        action: RuleAction.proxy,
        category: RoutingPackCategory.globalService,
        domains: const [
          'youtube.com',
          'youtu.be',
          'googlevideo.com',
          'ytimg.com',
          'instagram.com',
          'cdninstagram.com',
          'facebook.com',
          'fbcdn.net',
          'x.com',
          'twitter.com',
          'twimg.com',
          'discord.com',
          'discordapp.com',
          'discord.gg',
          'netflix.com',
          'nflxvideo.net',
          'spotify.com',
        ],
        ruleSetSources: [
          RuleSetSourceSpec(
            id: 'cat_streaming_youtube',
            packId: streamingMediaId,
            urls: _ghMirrors(
              'SagerNet/sing-geosite@rule-set',
              'geosite-youtube.srs',
            ),
            action: RuleAction.proxy,
          ),
          RuleSetSourceSpec(
            id: 'cat_streaming_comm',
            packId: streamingMediaId,
            urls: _ghMirrors(
              'SagerNet/sing-geosite@rule-set',
              'geosite-category-communication.srs',
            ),
            action: RuleAction.proxy,
          ),
        ],
      );

  static List<RuleSetSourceSpec> _regionalSourcesFor(
    String code,
    String packId,
  ) {
    final lower = code.toLowerCase();
    return switch (code) {
      'RU' => [
          RuleSetSourceSpec(
            id: 'cat_ru_sites',
            packId: packId,
            urls: _ghMirrors(
              'SagerNet/sing-geosite@rule-set',
              'geosite-category-ru.srs',
            ),
            action: RuleAction.direct,
          ),
          RuleSetSourceSpec(
            id: 'cat_ru_whitelist',
            packId: packId,
            urls: _ghMirrors(
              'hydraponique/roscomvpn-geosite@release',
              'sing-box/whitelist.srs',
            ),
            action: RuleAction.direct,
          ),
          RuleSetSourceSpec(
            id: 'cat_ru_ips',
            packId: packId,
            urls: _ghMirrors(
              'SagerNet/sing-geoip@rule-set',
              'geoip-ru.srs',
            ),
            action: RuleAction.direct,
            isIpOnly: true,
          ),
          RuleSetSourceSpec(
            id: 'cat_ru_roscomvpn_ips',
            packId: packId,
            urls: _ghMirrors(
              'hydraponique/roscomvpn-geoip@release',
              'sing-box/direct.srs',
            ),
            action: RuleAction.direct,
            isIpOnly: true,
          ),
        ],
      'IR' => [
          RuleSetSourceSpec(
            id: 'cat_ir_sites',
            packId: packId,
            urls: _ghMirrors(
              'SagerNet/sing-geosite@rule-set',
              'geosite-category-ir.srs',
            ),
            action: RuleAction.direct,
          ),
          RuleSetSourceSpec(
            id: 'cat_ir_ips',
            packId: packId,
            urls: _ghMirrors(
              'SagerNet/sing-geoip@rule-set',
              'geoip-ir.srs',
            ),
            action: RuleAction.direct,
            isIpOnly: true,
          ),
        ],
      'CN' => [
          RuleSetSourceSpec(
            id: 'cat_cn_sites',
            packId: packId,
            urls: _ghMirrors(
              'SagerNet/sing-geosite@rule-set',
              'geosite-cn.srs',
            ),
            action: RuleAction.direct,
          ),
          RuleSetSourceSpec(
            id: 'cat_cn_ips',
            packId: packId,
            urls: _ghMirrors(
              'SagerNet/sing-geoip@rule-set',
              'geoip-cn.srs',
            ),
            action: RuleAction.direct,
            isIpOnly: true,
          ),
        ],
      'TR' || 'KZ' || 'BY' || 'AE' => [
          RuleSetSourceSpec(
            id: 'cat_${lower}_ips',
            packId: packId,
            urls: _ghMirrors(
              'SagerNet/sing-geoip@rule-set',
              'geoip-$lower.srs',
            ),
            action: RuleAction.direct,
            isIpOnly: true,
          ),
        ],
      _ => const <RuleSetSourceSpec>[],
    };
  }

  /// Компактные стартовые домены по регионам (работают мгновенно офлайн).
  ///
  /// Для RU используется мини-ядро из [ruDirectMiniCoreDomains] без широких
  /// зон `.ru`/`.su`, чтобы заблокированные внутри страны ресурсы не уходили
  /// напрямую; полный охват даёт `.srs`-список, докачиваемый через VPN.
  static const Map<String, List<String>> _regionalDomains = {
    'RU': ruDirectMiniCoreDomains,
    'TR': [
      'tr',
      'turkiye.gov.tr',
      'trendyol.com',
      'hepsiburada.com',
      'garantibbva.com.tr',
      'isbank.com.tr',
      'ziraatbank.com.tr',
      'akbank.com',
      'sahibinden.com',
    ],
    'IR': [
      'ir',
      'digikala.com',
      'snapp.ir',
      'aparat.com',
      'shaparak.ir',
      'bmi.ir',
      'bankmellat.ir',
    ],
    'CN': [
      'cn',
      'baidu.com',
      'qq.com',
      'weixin.qq.com',
      'taobao.com',
      'tmall.com',
      'jd.com',
      'alipay.com',
      'bilibili.com',
      '163.com',
    ],
    'KZ': [
      'kz',
      'kaspi.kz',
      'egov.kz',
      'halykbank.kz',
      'kolesa.kz',
      'krisha.kz',
    ],
    'BY': [
      'by',
      'xn--90ais', // .бел
      'belarusbank.by',
      'onliner.by',
      'kufar.by',
      '21vek.by',
    ],
    'AE': [
      'ae',
      'u.ae',
      'emiratesnbd.com',
      'adcb.com',
      'noon.com',
      'dubizzle.com',
      'etisalat.ae',
    ],
  };

  static RoutingPack _buildPack({
    required String id,
    required RuleAction action,
    required RoutingPackCategory category,
    required List<String> domains,
    List<RuleSetSourceSpec> ruleSetSources = const <RuleSetSourceSpec>[],
    String regionCode = SplitTunnelConstants.globalRegionCode,
    bool enabledByDefault = false,
  }) =>
      RoutingPack(
        id: id,
        action: action,
        category: category,
        source: RoutingPackSource.catalog,
        regionCode: regionCode,
        ruleSetSources: List.unmodifiable(ruleSetSources),
        enabledByDefault: enabledByDefault,
        inlineRules: List.unmodifiable([
          for (final domain in domains)
            SplitRule(
              id: '$id:$domain',
              type: RuleType.domainSuffix,
              pattern: domain,
              action: action,
              builtin: true,
            ),
        ]),
      );
}
