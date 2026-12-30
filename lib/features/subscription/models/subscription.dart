/// Подписка v2: агрегат всех блоков JSON-контракта.
///
/// См. `docs/reference/ФОРМАТ_API_ПОДПИСОК.md`.
library;

import 'package:meta/meta.dart';

import '../../connection/models/server_node.dart';
import '../services/subscription_url_rules.dart';
import 'cabinet_text.dart';
import 'provider_cabinet.dart';
import 'subscription_branding.dart';
import 'subscription_cascade.dart';
import 'subscription_dns.dart';
import 'subscription_network_hints.dart';
import 'subscription_node.dart';
import 'subscription_split_tunnel.dart';

final Expando<List<SubscriptionNode>> _selectableNodesCache =
    Expando<List<SubscriptionNode>>('selectableNodes');

/// Настройки обновления подписки (`update`).
@immutable
class SubscriptionUpdate {
  /// Создаёт блок обновления.
  const SubscriptionUpdate({
    required this.url,
    this.fallbackUrls = const <String>[],
    this.intervalSeconds = 3600,
    this.hasExplicitInterval = true,
    this.signaturePublicKey,
  });

  /// URL автообновления.
  final String url;

  /// Резервные URL обновления на случай недоступности основного домена.
  final List<String> fallbackUrls;

  /// Интервал обновления (секунды).
  final int intervalSeconds;

  /// Задал ли провайдер `interval` явно в JSON (иначе можно брать из заголовка).
  final bool hasExplicitInterval;

  /// Публичный ключ Ed25519 (base64) для проверки следующих обновлений.
  final String? signaturePublicKey;

  /// Восстанавливает блок из JSON.
  factory SubscriptionUpdate.fromJson(Map<String, dynamic> json) {
    final rawFallbacks = json['fallback_urls'] ?? json['mirrors'];
    final rawInterval = json['interval'];
    return SubscriptionUpdate(
      url: (json['url'] as String? ?? '').trim(),
      fallbackUrls: List.unmodifiable([
        for (final item in (rawFallbacks is List ? rawFallbacks : const []))
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ]),
      intervalSeconds: (rawInterval as num?)?.toInt() ?? 3600,
      hasExplicitInterval: rawInterval is num,
      signaturePublicKey: json['signature_public_key'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        if (fallbackUrls.isNotEmpty) 'fallback_urls': fallbackUrls,
        if (hasExplicitInterval) 'interval': intervalSeconds,
        if (signaturePublicKey != null)
          'signature_public_key': signaturePublicKey,
      };

  /// Копия без неподтверждённого публичного ключа подписи.
  SubscriptionUpdate withoutSignaturePublicKey() => SubscriptionUpdate(
        url: url,
        fallbackUrls: fallbackUrls,
        intervalSeconds: intervalSeconds,
        hasExplicitInterval: hasExplicitInterval,
      );
}

/// Иммутабельная подписка провайдера.
@immutable
class Subscription {
  /// Создаёт подписку.
  const Subscription({
    required this.version,
    required this.name,
    required this.nodes,
    this.description,
    this.expireAt,
    this.createdAt,
    this.update,
    this.splitTunnel,
    this.cascade,
    this.networkHints,
    this.smartSelection,
    this.dns,
    this.healthCheckUrls = const <Uri>[],
    this.heavyCheckUrls = const <Uri>[],
    this.branding,
    this.cabinet,
  });

  /// Версия формата контракта.
  final int version;

  /// Название сервиса.
  final String name;

  /// Описание.
  final String? description;

  /// Дата окончания подписки.
  final DateTime? expireAt;

  /// Дата генерации конфига.
  final DateTime? createdAt;

  /// Настройки автообновления.
  final SubscriptionUpdate? update;

  /// Узлы подписки.
  final List<SubscriptionNode> nodes;

  /// Split Tunneling-правила провайдера.
  final SubscriptionSplitTunnel? splitTunnel;

  /// Конфигурация мульти-каскадов (`features.cascade`).
  final SubscriptionCascade? cascade;

  /// Подсказки сетевых параметров под разные сети (`features.network_hints`).
  final SubscriptionNetworkHints? networkHints;

  /// Корневые настройки умного выбора (`features.smart_selection`).
  final SmartSelectionConfig? smartSelection;

  /// Рекомендованный провайдером DNS (`features.dns`).
  final SubscriptionDnsConfig? dns;

  /// Независимые check-URL от провайдера (`features.health_check_urls`).
  final List<Uri> healthCheckUrls;

  /// Адреса тяжёлой пробы от провайдера (`features.heavy_check_urls`).
  ///
  /// Должны отдавать не меньше 32 КБ: по объёму скачанного клиент отличает
  /// живой канал от «замерзшего» (первые 14–24 КБ проходят, дальше тишина).
  /// Пустой список — тяжёлая проба не выполняется.
  final List<Uri> heavyCheckUrls;

  /// White-label брендинг.
  final SubscriptionBranding? branding;

  /// Кабинет провайдера.
  final ProviderCabinet? cabinet;

  /// Истекла ли подписка.
  bool get isExpired => expireAt != null && expireAt!.isBefore(DateTime.now());

  /// Включён ли умный выбор сервера для этой подписки
  /// (`features.smart_selection` на корневом уровне или в `branding.features`).
  bool get isSmartSelectionEnabled =>
      nodes.isNotEmpty &&
      ((smartSelection?.enabled ?? branding?.smartSelectionEnabled) ?? false);

  /// URL микросервиса умного выбора (`features.smart_selection.url` или в `branding`).
  String? get smartSelectionUrl =>
      smartSelection?.url ?? branding?.smartSelectionUrl;

  /// Таймаут запроса умного выбора, если задан в подписке.
  Duration? get smartSelectionTimeout => smartSelection?.timeout;

  /// TTL кэша ответа умного выбора, если задан в подписке.
  Duration? get smartSelectionCacheTtl => smartSelection?.cacheTtl;

  /// Узлы для ручного выбора: без заглушек умного выбора.
  ///
  /// Скрываются только при включённом умном выборе; из модели ничего не
  /// удаляется. Заглушка определяется явным
  /// `features.smart_selection.hide_node_ids` либо автоопределением
  /// «Автопилота» — подписки, созданные до контракта v2.1, не содержат
  /// `hide_node_ids`, но дублировать встроенный выбор всё равно нельзя.
  /// Если скрыты все — показываем все, чтобы не оставить без серверов.
  List<SubscriptionNode> get selectableNodes {
    if (!isSmartSelectionEnabled) return nodes;
    final cached = _selectableNodesCache[this];
    if (cached != null) return cached;
    final hiddenIds = <String>{
      ...?smartSelection?.hideNodeIds,
      ...?branding?.smartSelectionHiddenNodeIds,
    };
    final visible = nodes
        .where(
          (node) =>
              !hiddenIds.contains(node.id) && !isAutopilotPlaceholder(node),
        )
        .toList();
    final List<SubscriptionNode> result =
        visible.isEmpty ? nodes : List<SubscriptionNode>.unmodifiable(visible);
    _selectableNodesCache[this] = result;
    return result;
  }

  /// Является ли узел серверной заглушкой «Автопилот / Лучший сервер».
  ///
  /// Признаки: служебный id (`auto`, `autopilot`, `smart`, `best`),
  /// бейдж-роль или название, явно описывающее автоматический выбор.
  /// Обычные серверы («Германия», «Best Germany») не затрагиваются.
  static bool isAutopilotPlaceholder(SubscriptionNode node) {
    final id = node.id.trim().toLowerCase();
    if (_autopilotRoleTokens.contains(id)) return true;

    for (final badge in node.badges) {
      if (_autopilotRoleTokens.contains(badge.trim().toLowerCase())) {
        return true;
      }
    }

    final name = node.name.toLowerCase();
    return _autopilotNameTokens.any(name.contains);
  }

  /// Служебные id/бейджи узла-заглушки.
  static const Set<String> _autopilotRoleTokens = {
    'auto',
    'autopilot',
    'smart',
    'best',
    'best_node',
  };

  /// Названия, которыми провайдеры помечают автопилот.
  static const List<String> _autopilotNameTokens = [
    'автопилот',
    'autopilot',
    'умный выбор',
    'smart selection',
    'лучший сервер',
    'best server',
  ];

  /// Копия подписки без неподтверждённого ключа подписи обновлений.
  Subscription withoutSignaturePublicKey() {
    final current = update;
    if (current == null || current.signaturePublicKey == null) return this;
    return Subscription(
      version: version,
      name: name,
      nodes: nodes,
      description: description,
      expireAt: expireAt,
      createdAt: createdAt,
      update: current.withoutSignaturePublicKey(),
      splitTunnel: splitTunnel,
      cascade: cascade,
      networkHints: networkHints,
      smartSelection: smartSelection,
      dns: dns,
      healthCheckUrls: healthCheckUrls,
      heavyCheckUrls: heavyCheckUrls,
      branding: branding,
      cabinet: cabinet,
    );
  }

  /// Копия подписки с другим кабинетом и при необходимости уточнённым именем.
  Subscription withCabinet(
    ProviderCabinet? value, {
    String? name,
  }) =>
      Subscription(
        version: version,
        name: name ?? this.name,
        nodes: nodes,
        description: description,
        expireAt: expireAt,
        createdAt: createdAt,
        update: update,
        splitTunnel: splitTunnel,
        cascade: cascade,
        networkHints: networkHints,
        smartSelection: smartSelection,
        dns: dns,
        healthCheckUrls: healthCheckUrls,
        heavyCheckUrls: heavyCheckUrls,
        branding: branding,
        cabinet: value,
      );

  /// Текстовое сообщение или объявление от VPN-сервиса на языке по умолчанию.
  String? get providerMessage => providerMessageFor('');

  /// Сообщение провайдера для главного экрана на языке [languageCode].
  ///
  /// Порядок: сообщение cabinet.messages для home → объявление →
  /// `branding.message` → описание сервиса.
  String? providerMessageFor(String languageCode) {
    final homeMessage = cabinet?.dashboard?.messagesFor('home').firstOrNull;
    if (homeMessage != null) {
      final text =
          (homeMessage.text ?? homeMessage.title)?.withoutAccountMetaLines();
      if (text != null) return text.resolve(languageCode);
    }
    final announcement = cabinet?.activeAnnouncements.firstOrNull;
    final announceRaw = announcement?.message ?? announcement?.title;
    final announceText = announceRaw == null
        ? null
        : CabinetTextSanitizer.stripAccountMetaLines(announceRaw);
    if (announceText != null && announceText.isNotEmpty) {
      return announceText;
    }
    if (branding?.message != null && branding!.message!.trim().isNotEmpty) {
      return branding!.message!.trim();
    }
    if (branding?.description != null &&
        branding!.description!.trim().isNotEmpty) {
      return branding!.description!.trim();
    }
    if (description != null && description!.trim().isNotEmpty) {
      return description!.trim();
    }
    return null;
  }

  /// Восстанавливает подписку из JSON контракта.
  ///
  /// Повреждённые блоки пропускаются; критичные поля валидируются
  /// отдельно в парсере (`SubscriptionParser`).
  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
        version: (json['version'] as num?)?.toInt() ?? 0,
        name: (json['name'] as String? ?? '').trim(),
        description: json['description'] as String?,
        expireAt: DateTime.tryParse(json['expire_at'] as String? ?? ''),
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
        update: json['update'] is Map<String, dynamic>
            ? SubscriptionUpdate.fromJson(
                json['update'] as Map<String, dynamic>,
              )
            : null,
        nodes: List.unmodifiable([
          for (final entry in (json['nodes'] as List? ?? const []))
            if (entry is Map<String, dynamic>) SubscriptionNode.fromJson(entry),
        ]),
        splitTunnel: _splitTunnelFrom(json),
        cascade: _cascadeFrom(json),
        networkHints: _networkHintsFrom(json),
        smartSelection: _smartSelectionFrom(json),
        dns: _dnsFrom(json),
        healthCheckUrls: _healthCheckUrlsFrom(json),
        heavyCheckUrls: _heavyCheckUrlsFrom(json),
        branding: json['branding'] is Map<String, dynamic>
            ? SubscriptionBranding.fromJson(
                json['branding'] as Map<String, dynamic>,
              )
            : null,
        cabinet: ProviderCabinet.fromJson(json),
      );

  static SubscriptionSplitTunnel? _splitTunnelFrom(
    Map<String, dynamic> json,
  ) {
    final features = json['features'];
    if (features is! Map<String, dynamic>) return null;
    final split = features['split_tunnel'];
    if (split is! Map<String, dynamic>) return null;
    return SubscriptionSplitTunnel.fromJson(split);
  }

  static SubscriptionCascade? _cascadeFrom(
    Map<String, dynamic> json,
  ) {
    final features = json['features'];
    if (features is! Map<String, dynamic>) return null;
    final cascade = features['cascade'];
    if (cascade is! Map<String, dynamic>) return null;
    return SubscriptionCascade.fromJson(cascade);
  }

  static SubscriptionNetworkHints? _networkHintsFrom(
    Map<String, dynamic> json,
  ) {
    final features = json['features'];
    if (features is! Map<String, dynamic>) return null;
    final hints = features['network_hints'] ?? features['hints'];
    if (hints is! Map<String, dynamic> && hints is! List) return null;
    if (hints is List) {
      return SubscriptionNetworkHints.fromJson({'rules': hints});
    }
    return SubscriptionNetworkHints.fromJson(hints as Map<String, dynamic>);
  }

  static SmartSelectionConfig? _smartSelectionFrom(Map<String, dynamic> json) {
    final features = json['features'];
    if (features is! Map<String, dynamic>) return null;
    return SmartSelectionConfig.tryFromFeatures(features);
  }

  static SubscriptionDnsConfig? _dnsFrom(Map<String, dynamic> json) {
    final features = json['features'];
    if (features is Map<String, dynamic>) {
      final parsed = SubscriptionDnsConfig.fromJson(features['dns']);
      if (parsed != null) return parsed;
    }
    return SubscriptionDnsConfig.fromJson(json['dns']);
  }

  static List<Uri> _healthCheckUrlsFrom(Map<String, dynamic> json) {
    final features = json['features'];
    final raw = (features is Map<String, dynamic>
            ? (features['health_check_urls'] ?? features['check_urls'])
            : null) ??
        json['health_check_urls'] ??
        json['check_urls'];
    return _urlListFrom(raw);
  }

  static List<Uri> _heavyCheckUrlsFrom(Map<String, dynamic> json) {
    final features = json['features'];
    final raw = (features is Map<String, dynamic>
            ? features['heavy_check_urls']
            : null) ??
        json['heavy_check_urls'];
    return _urlListFrom(raw);
  }

  /// Приводит список строк к списку HTTPS-адресов без дублей и мусора.
  static List<Uri> _urlListFrom(Object? raw) {
    if (raw is! List) return const <Uri>[];
    final result = <Uri>[];
    final seen = <String>{};
    for (final item in raw) {
      if (item is! String) continue;
      final uri = SubscriptionUrlRules.parse(item.trim(), allowHttp: false);
      if (uri == null) continue;
      if (seen.add(uri.toString())) {
        result.add(uri);
      }
    }
    return List.unmodifiable(result);
  }

  /// Возвращает список входных каскадных узлов для выходного узла [node].
  List<ServerNode> resolveRelayCandidates(SubscriptionNode node) =>
      cascade?.resolveRelayServerNodes(node.id) ?? const <ServerNode>[];

  /// Сериализует подписку в JSON (диагностика/восстановление).
  Map<String, dynamic> toJson() => {
        'version': version,
        'name': name,
        if (description != null) 'description': description,
        if (expireAt != null) 'expire_at': expireAt!.toIso8601String(),
        if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
        if (update != null) 'update': update!.toJson(),
        'nodes': [for (final node in nodes) node.toJson()],
        'features': {
          if (splitTunnel != null) 'split_tunnel': splitTunnel!.toJson(),
          if (cascade != null) 'cascade': cascade!.toJson(),
          if (networkHints != null) 'network_hints': networkHints!.toJson(),
          if (smartSelection != null) ...smartSelection!.toFeaturesJson(),
          if (dns != null) 'dns': dns!.toJson(),
          if (healthCheckUrls.isNotEmpty)
            'health_check_urls': [
              for (final u in healthCheckUrls) u.toString(),
            ],
          if (heavyCheckUrls.isNotEmpty)
            'heavy_check_urls': [
              for (final u in heavyCheckUrls) u.toString(),
            ],
        },
        if (branding != null) 'branding': branding!.toJson(),
        if (cabinet != null) ...cabinet!.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      other is Subscription &&
      other.version == version &&
      other.name == name &&
      other.expireAt == expireAt;

  @override
  int get hashCode => Object.hash(version, name, expireAt);

  @override
  String toString() => 'Subscription(v$version, $name, ${nodes.length} nodes, '
      'expired: $isExpired)';
}
