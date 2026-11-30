/// Глобальный и региональный каталог пакетов маршрутизации [RoutingPack].
///
/// Не привязан к одной стране: поддерживает локальные пакеты для разных
/// регионов мира (RU, TR, IR, CN, KZ, BY, AE, GLOBAL) и глобальные пакеты
/// (реклама, AI-сервисы, стриминг/соцсети).
///
/// Компактные инлайн-правила работают мгновенно офлайн, а провайдеры VPN
/// могут дополнять или заменять их своими `.srs`-наборами в подписке.
library;

import '../../../core/constants/split_tunnel_constants.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';

/// Каталог встроенных региональных и глобальных пакетов Fetu.
class RegionalPackCatalog {
  const RegionalPackCatalog._();

  /// Префикс идентификаторов региональных пакетов.
  static const String regionalPrefix = 'pack:region:';

  /// Идентификатор глобального пакета блокировки рекламы и трекеров.
  static const String adsBlockId = 'pack:global:ads_block';

  /// Идентификатор глобального пакета AI-сервисов.
  static const String aiServicesId = 'pack:global:ai_services';

  /// Идентификатор глобального пакета стриминга и соцсетей.
  static const String streamingMediaId = 'pack:global:streaming_media';

  /// Определяет поддерживаемый регион по коду страны из локали устройства.
  static String detectRegion(String? countryCode) {
    final normalized = countryCode?.trim().toUpperCase() ?? '';
    if (SplitTunnelConstants.supportedRegionCodes.contains(normalized)) {
      return normalized;
    }
    return SplitTunnelConstants.globalRegionCode;
  }

  /// Возвращает региональный direct-пакет для [regionCode] или null для GLOBAL.
  static RoutingPack? regionalPackFor(String regionCode) {
    final code = regionCode.trim().toUpperCase();
    final domains = _regionalDomains[code];
    if (domains == null || domains.isEmpty) return null;
    return _buildPack(
      id: '$regionalPrefix$code',
      action: RuleAction.direct,
      category: RoutingPackCategory.regionalDirect,
      regionCode: code,
      domains: domains,
      enabledByDefault: true,
    );
  }

  /// Глобальные пакеты, доступные в любой стране мира.
  static List<RoutingPack> get globalPacks => List.unmodifiable([
        adsBlockPack,
        aiServicesPack,
        streamingMediaPack,
      ]);

  /// Все пакеты каталога для выбранного региона (региональный + глобальные).
  static List<RoutingPack> packsForRegion(String regionCode) {
    final regional = regionalPackFor(regionCode);
    return List.unmodifiable([
      if (regional != null) regional,
      ...globalPacks,
    ]);
  }

  /// Поиск пакета каталога по [id].
  static RoutingPack? byId(String id) {
    if (id.startsWith(regionalPrefix)) {
      return regionalPackFor(id.substring(regionalPrefix.length));
    }
    for (final pack in globalPacks) {
      if (pack.id == id) return pack;
    }
    return null;
  }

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
      );

  /// Компактные стартовые домены по регионам (работают мгновенно офлайн).
  static const Map<String, List<String>> _regionalDomains = {
    'RU': [
      'ru',
      'xn--p1ai', // .рф
      'su',
      'vk.com',
      'vk.me',
      'userapi.com',
      'ok.ru',
      'ozon.ru',
      'wildberries.ru',
      'sberbank.ru',
      'tbank.ru',
      'tinkoff.ru',
      'gosuslugi.ru',
      'yandex.com',
    ],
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
    String regionCode = SplitTunnelConstants.globalRegionCode,
    bool enabledByDefault = false,
  }) =>
      RoutingPack(
        id: id,
        action: action,
        category: category,
        source: RoutingPackSource.catalog,
        regionCode: regionCode,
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
