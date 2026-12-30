/// Пользовательский `.srs`-набор правил по HTTPS-ссылке.
library;

import 'package:meta/meta.dart';

import 'routing_pack.dart';
import 'rule_action.dart';
import 'rule_set_source_spec.dart';

/// Иммутабельная запись пользовательского геофайла `.srs`.
@immutable
class CustomRuleSet {
  /// Создаёт пользовательский `.srs`-источник.
  const CustomRuleSet({
    required this.id,
    required this.name,
    required this.url,
    required this.action,
    this.enabled = true,
    this.isIpOnly = false,
  });

  /// Стабильный идентификатор (`custom:<timestamp>`).
  final String id;

  /// Человекочитаемое название в UI.
  final String name;

  /// HTTPS-ссылка на `.srs`-файл.
  final String url;

  /// Действие при совпадении (`proxy`, `direct`, `block`).
  final RuleAction action;

  /// Включён ли список.
  final bool enabled;

  /// Признак IP-only списка (например, `geoip-*.srs`).
  final bool isIpOnly;

  /// Тег кэша и `route.rule_set` в `sing-box`.
  String get sourceId => id.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  /// Преобразует запись в [RoutingPack] для единого конвейера маршрутизации.
  RoutingPack toRoutingPack() {
    final category = switch (action) {
      RuleAction.block => RoutingPackCategory.privacyBlock,
      RuleAction.direct => RoutingPackCategory.globalService,
      RuleAction.proxy => RoutingPackCategory.unblockProxy,
      RuleAction.server => RoutingPackCategory.unblockProxy,
    };
    final ipOnly = isIpOnly || looksIpOnly(url, name);
    return RoutingPack(
      id: id,
      title: name,
      action: action,
      category: category,
      source: RoutingPackSource.custom,
      ruleSetUrls: [url],
      ruleSetSources: [
        RuleSetSourceSpec(
          id: sourceId,
          packId: id,
          urls: [url],
          action: action,
          isIpOnly: ipOnly,
        ),
      ],
      enabledByDefault: enabled,
      isIpOnly: ipOnly,
    );
  }

  /// Проверяет и нормализует HTTPS-ссылку на `.srs`-файл.
  ///
  /// Возвращает `null` для небезопасных или некорректных адресов: не HTTPS,
  /// `user:pass@`, пробелы, пустой хост или битый порт.
  static String? normalizeHttpsUrl(String rawUrl) {
    final cleanUrl = rawUrl.trim();
    if (cleanUrl.isEmpty || RegExp(r'\s').hasMatch(cleanUrl)) return null;
    final uri = Uri.tryParse(cleanUrl);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        !uri.hasAuthority ||
        uri.userInfo.isNotEmpty ||
        uri.authority.contains('@') ||
        uri.host.trim().isEmpty ||
        (uri.hasPort && (uri.port < 1 || uri.port > 65535))) {
      return null;
    }
    return uri.removeFragment().toString();
  }

  /// Восстанавливает запись из JSON хранилища.
  static CustomRuleSet? fromJson(Map<String, dynamic> json) {
    String text(Object? value) => value is String ? value.trim() : '';
    final id = text(json['id']);
    final url = normalizeHttpsUrl(text(json['url']));
    if (id.isEmpty || url == null) return null;
    final rawName = text(json['name']);
    return CustomRuleSet(
      id: id,
      name: rawName.isEmpty ? inferNameFromUrl(url) : rawName,
      url: url,
      action: RuleAction.fromName(
        json['action'] is String ? json['action'] as String : null,
      ),
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
      isIpOnly: json['is_ip_only'] is bool ? json['is_ip_only'] as bool : false,
    );
  }

  /// Сериализует запись в JSON.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'action': action.name,
        'enabled': enabled,
        if (isIpOnly) 'is_ip_only': isIpOnly,
      };

  /// Копия с изменёнными полями.
  CustomRuleSet copyWith({
    String? id,
    String? name,
    String? url,
    RuleAction? action,
    bool? enabled,
    bool? isIpOnly,
  }) =>
      CustomRuleSet(
        id: id ?? this.id,
        name: name ?? this.name,
        url: url ?? this.url,
        action: action ?? this.action,
        enabled: enabled ?? this.enabled,
        isIpOnly: isIpOnly ?? this.isIpOnly,
      );

  /// Извлекает понятное название из хвоста URL, если пользователь не ввёл имя.
  static String inferNameFromUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    final segment = uri?.pathSegments.lastWhere(
          (s) => s.trim().isNotEmpty,
          orElse: () => '',
        ) ??
        '';
    final clean =
        segment.replaceAll(RegExp(r'\.srs$', caseSensitive: false), '');
    if (clean.isNotEmpty) return clean;
    final host = uri?.host ?? '';
    return host.isNotEmpty ? host : 'custom-ruleset';
  }

  /// Проверяет по URL или имени, содержит ли список в основном IP/CIDR-правила.
  static bool looksIpOnly(String url, [String name = '']) {
    final lower = '${url.toLowerCase()} ${name.toLowerCase()}';
    return lower.contains('geoip') ||
        lower.contains('cidr') ||
        lower.contains('asn') ||
        lower.contains('-ip') ||
        lower.contains('_ip') ||
        lower.contains('ip-') ||
        lower.contains('ip_') ||
        lower.contains('/ips') ||
        lower.contains('ru-blocked.srs');
  }
}
