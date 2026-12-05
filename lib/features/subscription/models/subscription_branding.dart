/// White-label брендинг провайдера (`branding` контракта v2).
library;

import 'package:meta/meta.dart';

/// Настройки умного выбора сервера из `features.smart_selection`.
@immutable
class SmartSelectionConfig {
  /// Создаёт настройки умного выбора.
  const SmartSelectionConfig({
    this.enabled,
    this.url,
    this.hideNodeIds = const <String>[],
    this.timeout,
    this.cacheTtl,
  });

  /// Явно включён ли умный выбор (`features.smart_selection.enabled`).
  final bool? enabled;

  /// Endpoint внешнего микросервиса провайдера (`url`).
  final String? url;

  /// Идентификаторы заглушек «Автопилот», скрываемых в ручном списке.
  final List<String> hideNodeIds;

  /// Таймаут запроса к микросервису (если задан провайдером, 1..10 с).
  final Duration? timeout;

  /// Время жизни локального кэша ответа микросервиса (0 = без кэша).
  final Duration? cacheTtl;

  /// Извлекает настройки умного выбора из блока `features` подписки/брендинга.
  static SmartSelectionConfig? tryFromFeatures(Map<String, dynamic> features) {
    final smart = features['smart_selection'];
    final legacyUrl = (features['smart_selection_url'] as String?)?.trim();
    if (smart is Map<String, dynamic>) {
      final timeoutMs = (smart['timeout_ms'] as num?)?.toInt();
      final cacheSec = (smart['cache_ttl_sec'] as num?)?.toInt();
      return SmartSelectionConfig(
        enabled: smart['enabled'] as bool? ?? true,
        url: (smart['url'] as String?)?.trim() ?? legacyUrl,
        hideNodeIds: List.unmodifiable([
          for (final id in (smart['hide_node_ids'] as List? ?? const []))
            if (id is String && id.trim().isNotEmpty) id.trim(),
        ]),
        timeout: timeoutMs == null
            ? null
            : Duration(milliseconds: timeoutMs.clamp(1000, 10000)),
        cacheTtl: cacheSec == null
            ? null
            : Duration(seconds: cacheSec.clamp(0, 3600)),
      );
    }
    if (smart is bool) {
      return SmartSelectionConfig(enabled: smart, url: legacyUrl);
    }
    if (legacyUrl != null && legacyUrl.isNotEmpty) {
      return SmartSelectionConfig(url: legacyUrl);
    }
    return null;
  }

  /// Сериализует настройки обратно в `features.smart_selection`.
  Map<String, dynamic> toFeaturesJson() => {
        if (hideNodeIds.isNotEmpty || timeout != null || cacheTtl != null)
          'smart_selection': {
            'enabled': enabled ?? true,
            if (url != null) 'url': url,
            if (hideNodeIds.isNotEmpty) 'hide_node_ids': hideNodeIds,
            if (timeout != null) 'timeout_ms': timeout!.inMilliseconds,
            if (cacheTtl != null) 'cache_ttl_sec': cacheTtl!.inSeconds,
          }
        else ...{
          if (enabled != null) 'smart_selection': enabled,
          if (url != null) 'smart_selection_url': url,
        },
      };
}

/// Кастомная ссылка провайдера.
@immutable
class BrandLink {
  /// Создаёт ссылку.
  const BrandLink({required this.icon, required this.label, required this.url});

  /// Имя иконки (контрактное: `discord`, `telegram`...).
  final String icon;

  /// Отображаемая метка.
  final String label;

  /// URL.
  final String url;

  /// Восстанавливает ссылку из JSON.
  factory BrandLink.fromJson(Map<String, dynamic> json) => BrandLink(
        icon: json['icon'] as String? ?? 'link',
        label: json['label'] as String? ?? '',
        url: json['url'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'icon': icon,
        'label': label,
        'url': url,
      };
}

/// Брендинг провайдера: имя, лого, ссылки, юридические URL.
@immutable
class SubscriptionBranding {
  /// Создаёт блок брендинга.
  const SubscriptionBranding({
    this.appName,
    this.companyName,
    this.description,
    this.message,
    this.logoUrl,
    this.logoDarkUrl,
    this.colors = const <String, String>{},
    this.telegramUrl,
    this.botUrl,
    this.websiteUrl,
    this.supportUrl,
    this.buyUrl,
    this.customLinks = const <BrandLink>[],
    this.termsUrl,
    this.privacyUrl,
    this.smartSelectionEnabled,
    this.smartSelectionUrl,
    this.smartSelectionHiddenNodeIds = const <String>[],
  });

  /// Название приложения провайдера.
  final String? appName;

  /// Название компании.
  final String? companyName;

  /// Описание провайдера.
  final String? description;

  /// Текстовое сообщение / объявление от провайдера.
  final String? message;

  /// Лого (светлое).
  final String? logoUrl;

  /// Лого (тёмное).
  final String? logoDarkUrl;

  /// Брендовые цвета (ключ → hex).
  final Map<String, String> colors;

  /// Ссылка Telegram (канал или аккаунт).
  final String? telegramUrl;

  /// Ссылка на Telegram-бота.
  final String? botUrl;

  /// Сайт.
  final String? websiteUrl;

  /// Поддержка.
  final String? supportUrl;

  /// Покупка/продление.
  final String? buyUrl;

  /// Кастомные ссылки.
  final List<BrandLink> customLinks;

  /// Условия использования.
  final String? termsUrl;

  /// Политика конфиденциальности.
  final String? privacyUrl;

  /// Включена ли кнопка умного выбора сервера (`branding.features.smart_selection`).
  final bool? smartSelectionEnabled;

  /// Опциональный endpoint умного выбора от провайдера.
  final String? smartSelectionUrl;

  /// Узлы, скрытые из ручного списка при включённом умном выборе
  /// (`features.smart_selection.hide_node_ids`) — заглушки вроде
  /// «Автопилот», дублирующие встроенную кнопку.
  final List<String> smartSelectionHiddenNodeIds;

  /// Восстанавливает брендинг из JSON.
  factory SubscriptionBranding.fromJson(Map<String, dynamic> json) {
    final logo = json['logo'] is Map<String, dynamic>
        ? json['logo'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final links = json['links'] is Map<String, dynamic>
        ? json['links'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawColors = json['colors'];
    final support = json['support'] is Map<String, dynamic>
        ? json['support'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final features = json['features'] is Map<String, dynamic>
        ? json['features'] as Map<String, dynamic>
        : const <String, dynamic>{};

    // Контракт v2.1: объектная форма smart_selection
    // ({enabled, url, hide_node_ids}); старая форма — bool +
    // smart_selection_url — сохраняет обратную совместимость.
    final parsedSmart = SmartSelectionConfig.tryFromFeatures(features);
    final smartEnabled = parsedSmart?.enabled;
    final smartUrl = parsedSmart?.url;
    final hiddenIds = parsedSmart?.hideNodeIds ?? const <String>[];

    return SubscriptionBranding(
      appName: json['app_name'] as String?,
      companyName: json['company_name'] as String?,
      description: json['description'] as String?,
      message: json['message'] as String?,
      logoUrl: logo['url'] as String?,
      logoDarkUrl: logo['dark_url'] as String?,
      colors: _safeColors(rawColors),
      telegramUrl:
          links['telegram'] as String? ?? support['telegram'] as String?,
      botUrl: links['bot'] as String?,
      websiteUrl: links['website'] as String?,
      supportUrl: links['support'] as String? ?? support['url'] as String?,
      buyUrl: links['buy'] as String?,
      customLinks: List.unmodifiable([
        for (final entry in (links['custom'] as List? ?? const []))
          if (entry is Map<String, dynamic>) BrandLink.fromJson(entry),
      ]),
      termsUrl: json['terms_url'] as String?,
      privacyUrl: json['privacy_url'] as String?,
      smartSelectionEnabled: smartEnabled,
      smartSelectionUrl: smartUrl,
      smartSelectionHiddenNodeIds: hiddenIds,
    );
  }

  /// Типобезопасно извлекает цвета брендинга (битые значения пропускаются).
  static Map<String, String> _safeColors(Object? raw) {
    if (raw is! Map) return const <String, String>{};
    return Map.unmodifiable({
      for (final entry in raw.entries)
        if (entry.key is String && entry.value is String)
          entry.key as String: entry.value as String,
    });
  }

  /// Первая непустая ссылка для шапки.
  String? get primaryLinkUrl =>
      telegramUrl ?? websiteUrl ?? supportUrl ?? buyUrl;

  Map<String, dynamic> toJson() => {
        if (appName != null) 'app_name': appName,
        if (companyName != null) 'company_name': companyName,
        if (description != null) 'description': description,
        if (message != null) 'message': message,
        'logo': {
          if (logoUrl != null) 'url': logoUrl,
          if (logoDarkUrl != null) 'dark_url': logoDarkUrl,
        },
        'colors': colors,
        'links': {
          if (telegramUrl != null) 'telegram': telegramUrl,
          if (botUrl != null) 'bot': botUrl,
          if (websiteUrl != null) 'website': websiteUrl,
          if (supportUrl != null) 'support': supportUrl,
          if (buyUrl != null) 'buy': buyUrl,
          'custom': [for (final link in customLinks) link.toJson()],
        },
        if (termsUrl != null) 'terms_url': termsUrl,
        if (privacyUrl != null) 'privacy_url': privacyUrl,
        if (smartSelectionEnabled != null ||
            smartSelectionUrl != null ||
            smartSelectionHiddenNodeIds.isNotEmpty)
          'features': _smartSelectionToJson(),
      };

  /// Форма `smart_selection` в JSON: объект при `hide_node_ids`,
  /// иначе прежний bool-вид (обратная совместимость сериализации).
  Map<String, dynamic> _smartSelectionToJson() => {
        if (smartSelectionHiddenNodeIds.isNotEmpty)
          'smart_selection': {
            'enabled': smartSelectionEnabled ?? true,
            if (smartSelectionUrl != null) 'url': smartSelectionUrl,
            'hide_node_ids': smartSelectionHiddenNodeIds,
          }
        else ...{
          if (smartSelectionEnabled != null)
            'smart_selection': smartSelectionEnabled,
          if (smartSelectionUrl != null)
            'smart_selection_url': smartSelectionUrl,
        },
      };
}
