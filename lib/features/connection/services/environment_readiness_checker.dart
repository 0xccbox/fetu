/// Локальная оценка готовности окружения (часовой пояс, язык и тип IP узла).
///
/// Работает полностью офлайн без системных разрешений (Google Play safe).
library;

import 'dart:ui' show PlatformDispatcher;

import '../../settings/models/strict_isolation_settings.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/exit_network_identity.dart';

/// Чистая проверка совпадения часового пояса, языка и метаданных узла.
abstract final class EnvironmentReadinessChecker {
  /// Допустимые смещения UTC (в минутах, включая DST) по странам выхода.
  static const Map<String, List<int>> _countryUtcOffsets = {
    'AD': [60, 120],
    'AE': [240],
    'AL': [60, 120],
    'AM': [240],
    'AR': [-180],
    'AT': [60, 120],
    'AU': [480, 525, 570, 600, 630, 660],
    'AZ': [240],
    'BE': [60, 120],
    'BG': [120, 180],
    'BR': [-300, -240, -180, -120],
    'BY': [180],
    'CA': [-480, -420, -360, -300, -240, -210, -180, -150],
    'CH': [60, 120],
    'CL': [-240, -180],
    'CN': [480],
    'CO': [-300],
    'CY': [120, 180],
    'CZ': [60, 120],
    'DE': [60, 120],
    'DK': [60, 120],
    'EE': [120, 180],
    'ES': [0, 60, 120],
    'FI': [120, 180],
    'FR': [60, 120],
    'GB': [0, 60],
    'UK': [0, 60],
    'GE': [240],
    'GR': [120, 180],
    'HK': [480],
    'HR': [60, 120],
    'HU': [60, 120],
    'ID': [420, 480, 540],
    'IE': [0, 60],
    'IL': [120, 180],
    'IR': [210, 270],
    'IN': [330],
    'IS': [0],
    'IT': [60, 120],
    'JP': [540],
    'KG': [360],
    'KR': [540],
    'KZ': [300, 360],
    'LT': [120, 180],
    'LU': [60, 120],
    'LV': [120, 180],
    'MD': [120, 180],
    'ME': [60, 120],
    'MX': [-480, -420, -360, -300],
    'MY': [480],
    'NL': [60, 120],
    'NO': [60, 120],
    'NZ': [720, 780],
    'PH': [480],
    'PK': [300],
    'PL': [60, 120],
    'PT': [0, 60],
    'RO': [120, 180],
    'RS': [60, 120],
    'RU': [120, 180, 240, 300, 360, 420, 480, 540, 600, 660, 720],
    'SE': [60, 120],
    'SG': [480],
    'SI': [60, 120],
    'SK': [60, 120],
    'TH': [420],
    'TR': [180],
    'TW': [480],
    'UA': [120, 180],
    'US': [-600, -540, -480, -420, -360, -300, -240],
    'UZ': [300],
    'VN': [420],
    'ZA': [120],
  };

  /// Распространённые языки по странам (при наличии нескольких учитываются все).
  static const Map<String, Set<String>> _countryLanguages = {
    'AE': {'ar', 'en'},
    'AM': {'hy', 'ru'},
    'AT': {'de'},
    'AU': {'en'},
    'AZ': {'az', 'ru'},
    'BE': {'nl', 'fr', 'de'},
    'BG': {'bg'},
    'BR': {'pt'},
    'BY': {'be', 'ru'},
    'CA': {'en', 'fr'},
    'CH': {'de', 'fr', 'it'},
    'CN': {'zh'},
    'CZ': {'cs'},
    'DE': {'de'},
    'DK': {'da'},
    'EE': {'et', 'ru'},
    'ES': {'es'},
    'FI': {'fi', 'sv'},
    'FR': {'fr'},
    'GB': {'en'},
    'UK': {'en'},
    'GE': {'ka'},
    'GR': {'el'},
    'HK': {'zh', 'en'},
    'HU': {'hu'},
    'IE': {'en', 'ga'},
    'IL': {'he', 'en'},
    'IR': {'fa', 'en'},
    'IN': {'hi', 'en'},
    'IT': {'it'},
    'JP': {'ja'},
    'KR': {'ko'},
    'KZ': {'kk', 'ru'},
    'LT': {'lt'},
    'LV': {'lv', 'ru'},
    'MD': {'ro', 'ru'},
    'MX': {'es'},
    'NL': {'nl'},
    'NO': {'nb', 'nn', 'no'},
    'NZ': {'en'},
    'PK': {'ur', 'en'},
    'PL': {'pl'},
    'PT': {'pt'},
    'RO': {'ro'},
    'RS': {'sr'},
    'RU': {'ru'},
    'SE': {'sv'},
    'SG': {'en', 'zh', 'ms', 'ta'},
    'TH': {'th'},
    'TR': {'tr'},
    'TW': {'zh'},
    'UA': {'uk', 'ru'},
    'US': {'en', 'es'},
    'UZ': {'uz', 'ru'},
    'VN': {'vi'},
  };

  /// Оценивает готовность окружения на основе настроек, узла и выхода туннеля.
  static EnvironmentReadiness evaluate({
    required StrictIsolationSettings settings,
    String? serverCountryCode,
    ExitNetworkIdentity? exitIdentity,
    bool isPinned = false,
    SubscriptionNode? subscriptionNode,
    int? deviceTimezoneOffsetMinutes,
    String? deviceLanguageCode,
    bool killSwitchSupported = true,
  }) {
    final offset =
        deviceTimezoneOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes;
    final lang =
        (deviceLanguageCode ?? PlatformDispatcher.instance.locale.languageCode)
            .trim()
            .toLowerCase();
    final country = _normalizeCountry(
      exitIdentity?.countryCode ?? serverCountryCode,
    );

    final tzOffsets = country == null ? null : _countryUtcOffsets[country];
    final langs = country == null ? null : _countryLanguages[country];

    return EnvironmentReadiness(
      exitIdentity: exitIdentity,
      isPinned: isPinned,
      expectedCountryCode: country,
      deviceTimezoneOffsetMinutes: offset,
      deviceLanguageCode: lang.isEmpty ? 'en' : lang,
      timezoneMatches: tzOffsets?.contains(offset),
      languageMatches: langs?.contains(lang),
      nodeIpKind: resolveNodeIpKind(subscriptionNode),
      strictRulesActive: settings.enabled,
      killSwitchForced: settings.enabled,
      killSwitchSupported: killSwitchSupported,
      lanBlocked: settings.enabled && settings.blockLan,
    );
  }

  /// Определяет тип IP узла по полям `ipType` и `badges` подписки.
  static NodeIpKind resolveNodeIpKind(SubscriptionNode? node) {
    if (node == null) return NodeIpKind.unknown;
    final tokens = <String>[
      if (node.ipType != null) node.ipType!,
      ...node.badges,
    ];
    for (final raw in tokens) {
      final lower = raw.trim().toLowerCase();
      if (lower.isEmpty) continue;
      if (lower.contains('residen') ||
          lower.contains('home') ||
          lower.contains('домаш')) {
        return NodeIpKind.residential;
      }
      if (lower == 'isp' ||
          lower.contains('isp_') ||
          lower.contains('_isp') ||
          lower.contains('mobile') ||
          lower.contains('lte')) {
        return NodeIpKind.isp;
      }
      if (lower.contains('datacenter') ||
          _dcTokenPattern.hasMatch(lower) ||
          lower.contains('vps') ||
          lower.contains('hosting')) {
        return NodeIpKind.datacenter;
      }
    }
    return NodeIpKind.unknown;
  }

  static final RegExp _dcTokenPattern = RegExp(r'(^|[^a-z0-9])dc([^a-z0-9]|$)');

  static String? _normalizeCountry(String? raw) {
    if (raw == null) return null;
    final clean = raw.trim().toUpperCase();
    if (clean.length != 2 || clean == '??' || clean == 'XX') return null;
    return clean;
  }
}
