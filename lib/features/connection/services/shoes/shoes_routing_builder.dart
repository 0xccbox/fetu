/// Секции TUN, DNS и `rules` конфигурации shoes.
///
/// Повторяет логику `SingBoxRoutingBuilder` на схеме shoes:
/// - 3-слойный приоритет (пользователь → локальная сеть → пакеты и `.srs` →
///   действие по умолчанию из [RoutingMode]);
/// - DNS через DoH/DoT внутри туннеля (`client_chain`), включая разрешение
///   имени DNS-сервера при отсутствии его числового адреса;
/// - блокировка STUN/DTLS и (в строгой изоляции) IPv6 и приватных сетей.
///
/// Особенности shoes, найденные в этапе 0:
/// - правила всегда блочные (`conditions: all: [...]`) — встроенная форма
///   `conditions: {network: udp}` не парсится в TUN;
/// - путь к `.srs` должен быть **абсолютным** — в shoes он разрешается
///   относительно файла конфига, а конфиг идёт строкой;
/// - правил по приложениям в ядре нет: [appFilters] переводит их в фильтры
///   `VpnService.Builder` на уровне ОС; блокировка одного приложения
///   средствами ОС невозможна и отклоняется.
library;

import 'dart:io' show InternetAddress;

import '../../../../core/constants/split_tunnel_constants.dart';
import '../../../../core/constants/strict_isolation_constants.dart';
import '../../../settings/models/dns_settings.dart';
import '../../../split_tunnel/models/routing_mode.dart';
import '../../../split_tunnel/models/routing_snapshot.dart';
import '../../../split_tunnel/models/rule_action.dart';
import '../../../split_tunnel/models/rule_type.dart';
import '../../../split_tunnel/models/split_rule.dart';
import '../../../split_tunnel/services/domain_matcher.dart';
import '../../models/config_generation_exception.dart'
    show
        ConfigGenerationException,
        ConfigGenerationFailure,
        DnsConfigGenerationException;
import '../../models/local_rule_set_ref.dart';
import '../../models/tun_app_filters.dart';
import '../../models/tunnel_core.dart';
import 'shoes_yaml.dart';

/// Имена групп конфигурации shoes (одни на весь конфиг).
abstract final class ShoesNames {
  /// Клиентская группа, через которую идёт весь туннелированный трафик.
  static const String tunnelGroup = 'tunnel';

  /// Группа туннельного DoH для доменных адресов пользовательских DNS-серверов.
  static const String dnsBootstrapGroup = 'tunnel-dns-bootstrap';

  /// Плейсхолдер fd TUN-устройства (заменяется в нативном слое на число).
  static const String deviceFdToken = '__FETU_DEVICE_FD__';
}

/// Построитель TUN/DNS/rules для shoes.
abstract final class ShoesRoutingBuilder {
  /// MTU TUN по умолчанию, как в shoes для Android.
  static const int defaultTunMtu = 9000;

  /// TUN-запись в том виде, в каком её принимает Android-обёртка:
  /// `device_fd` — плейсхолдер, который нативный слой заменяет числом.
  static Map<String, dynamic> buildTun({
    required Map<String, dynamic> dns,
    int? tunMtu,
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
  }) {
    final mode = routing?.mode ?? RoutingMode.global;
    final strict = routing?.strictIsolation ?? false;
    final ipv6 = routing?.ipv6Enabled ?? false;
    final bypassLocal = routing?.bypassLocalNetwork ?? false;
    final blockStun = routing?.blockStun ?? true;
    final blockStunPorts = routing?.blockStunPorts ?? false;

    final rules = <Map<String, dynamic>>[
      // Блокировки всегда первыми: STUN/DTLS, multicast, IPv6 в strict.
      if (blockStun) _blockRule(_udpProtoRule()),
      if (blockStunPorts) ...[
        _blockRule(_udpPortRule(StrictIsolationConstants.stunTurnPorts)),
        _blockRule(
          _udpPortRangeRule(StrictIsolationConstants.stunTurnPortRanges),
        ),
      ],
      _blockRule({
        'ip_cidr': ['224.0.0.0/4', 'ff00::/8'],
      }),
      if (!ipv6)
        _blockRule({
          'ip_cidr': ['::/0'],
        }),
      // Слой 1: правила пользователя (высший приоритет).
      ..._inlineRules(_capped(routing?.userRules ?? const <SplitRule>[])),
      // Домены подписки всегда напрямую, чтобы обновление не ломалось.
      ..._directDomainRule(_bypassDomains(routing)),
      // Локальная сеть: в строгой изоляции — блок (изоляция важнее), иначе
      // напрямую, если разрешено (smart).
      if (strict)
        _blockRule({'ip_cidr': _privateCidrs})
      else if (bypassLocal)
        _allowRule({'ip_cidr': _privateCidrs}, chain: 'direct'),
      // Слой 2: пакеты и дополнительные инлайн-правила.
      ..._inlineRules(
        _capped([
          ...(routing?.packRules ?? const <SplitRule>[]),
          ..._extraSplitRules(routing, splitRules, strict),
        ]),
      ),
      // Слой 2 (бинарный): локальные `.srs`-наборы.
      ..._srsRules(routing, ruleSets, strict),
      // Слой 3: действие по умолчанию из режима.
      _finalRule(mode),
    ];

    return {
      'device_fd': const ShoesRawScalar(ShoesNames.deviceFdToken),
      'mtu': tunMtu ?? defaultTunMtu,
      'tcp_enabled': true,
      'udp_enabled': true,
      'icmp_enabled': true,
      'dns_hijack': true,
      'dns': dns,
      'rules': rules,
    };
  }

  /// Секция DNS и, если нужно, закрытая группа для разрешения имени DNS-сервера.
  /// Оба слоя отправляют запросы через `tunnel`.
  ///
  /// Неподдерживаемый ядром адрес — [DnsConfigGenerationException], без
  /// молчаливой подмены на публичный DoH: UI не должен показывать один
  /// резолвер, а ядро — использовать другой.
  static ({Map<String, dynamic> config, Map<String, dynamic>? bootstrapGroup})
      buildDns({RoutingSnapshot? routing}) {
    final strategy =
        (routing?.ipv6Enabled ?? false) ? 'ipv4_then_ipv6' : 'ipv4_only';
    final primary = routing?.primaryDns ?? DnsEndpoint.defaultPrimary;
    final fallback = _fallbackOf(primary, routing?.fallbackDns);
    final servers = [
      dnsServer(primary, ipStrategy: strategy),
      if (fallback != null) dnsServer(fallback, ipStrategy: strategy),
    ];
    final defaultServer =
        dnsServer(DnsEndpoint.defaultPrimary, ipStrategy: strategy);
    return (
      config: {'servers': servers},
      bootstrapGroup:
          servers.any((server) => server.containsKey('bootstrap_url'))
              ? {
                  'dns_group': ShoesNames.dnsBootstrapGroup,
                  'dns_servers': [defaultServer],
                }
              : null,
    );
  }

  /// Сервер DoH/DoT/DoH3, который shoes умеет достигать через туннель.
  ///
  /// Бросает [DnsConfigGenerationException], если схема адреса не поддержана
  /// ядром (`quic`, `udp`, `tcp`, голый IP) — см. [TunnelCoreCapabilities.dnsSchemes].
  static Map<String, dynamic> dnsServer(
    DnsEndpoint endpoint, {
    required String ipStrategy,
  }) {
    final uri = Uri.tryParse(endpoint.rawAddress);
    if (uri == null ||
        !TunnelCore.shoes.capabilities.supportsDnsScheme(uri.scheme)) {
      throw const DnsConfigGenerationException(
        'Shoes DNS supports only https://, tls:// and h3:// addresses',
      );
    }
    final host = _stripBrackets(uri.host);
    if (host.isEmpty) {
      throw const DnsConfigGenerationException('DNS address has no host');
    }
    final hostIsIp = InternetAddress.tryParse(host) != null;
    final bootstrapIp = endpoint.bootstrapIp;
    final connectHost = !hostIsIp &&
            bootstrapIp != null &&
            InternetAddress.tryParse(_stripBrackets(bootstrapIp)) != null
        ? _stripBrackets(bootstrapIp)
        : host;
    // Uri сохраняет порт и заключает числовой IPv6 в квадратные скобки.
    final url = uri.replace(
      host: connectHost,
      path: uri.scheme != 'tls' && uri.path.isNotEmpty ? uri.path : '/',
    );
    return {
      'url': url.toString(),
      if (connectHost != host) 'server_name': host,
      if (!hostIsIp && connectHost == host)
        'bootstrap_url': ShoesNames.dnsBootstrapGroup,
      'client_chain': <Object>[ShoesNames.tunnelGroup],
      'ip_strategy': ipStrategy,
      'timeout_secs': 5,
    };
  }

  static DnsEndpoint? _fallbackOf(DnsEndpoint primary, DnsEndpoint? fallback) {
    final candidate = fallback ??
        (primary.rawAddress == DnsEndpoint.defaultFallback.rawAddress
            ? DnsEndpoint.defaultPrimary
            : DnsEndpoint.defaultFallback);
    return candidate.rawAddress == primary.rawAddress ? null : candidate;
  }

  // ---------------------------------------------------------------------------
  // Правила
  // ---------------------------------------------------------------------------

  /// Приватные подсети (RFC1918, link-local, ULA) — то же, что `ip_is_private`.
  static const List<String> _privateCidrs = [
    '10.0.0.0/8',
    '172.16.0.0/12',
    '192.168.0.0/16',
    '169.254.0.0/16',
    '100.64.0.0/10',
    '127.0.0.0/8',
    'fe80::/10',
    'fc00::/7',
  ];

  static Map<String, dynamic> _udpProtoRule() => {
        'all': [
          {'network': 'udp'},
          {
            'protocol': ['stun', 'dtls'],
          },
        ],
      };

  static Map<String, dynamic> _udpPortRule(List<int> ports) => {
        'all': [
          {'network': 'udp'},
          {
            'destination_port': <Object>[...ports],
          },
        ],
      };

  static Map<String, dynamic> _udpPortRangeRule(List<String> ranges) => {
        'all': [
          {'network': 'udp'},
          {
            'destination_port_range': <Object>[...ranges],
          },
        ],
      };

  /// Правило-блокировка с условием [expression].
  static Map<String, dynamic> _blockRule(Map<String, dynamic> expression) => {
        'conditions': expression,
        'action': 'block',
      };

  /// Правило `allow` с цепочкой [chain] (`tunnel` или `direct`).
  static Map<String, dynamic> _allowRule(
    Map<String, dynamic> expression, {
    required String chain,
  }) =>
      {
        'conditions': expression,
        'action': 'allow',
        'client_chain': <Object>[chain],
      };

  static Map<String, dynamic> _finalRule(RoutingMode mode) => {
        'conditions': {'any_destination': true},
        'action': 'allow',
        'client_chain': <Object>[
          mode.defaultAction == RuleAction.proxy
              ? ShoesNames.tunnelGroup
              : 'direct',
        ],
      };

  static List<Map<String, dynamic>> _directDomainRule(List<String> domains) {
    if (domains.isEmpty) return const <Map<String, dynamic>>[];
    return [
      _allowRule({'domain_suffix': domains}, chain: 'direct'),
    ];
  }

  /// Имя Android-пакета: минимум два сегмента через точку (`com.example.app`).
  static final _packagePattern = RegExp(r'^[A-Za-z0-9_]+(?:\.[A-Za-z0-9_]+)+$');

  /// Правила «по приложениям» как фильтры Android `VpnService.Builder`.
  ///
  /// shoes не видит принадлежность соединения приложению, поэтому прямые и
  /// прокси-приложения разделяет ОС: в режимах global/smart приложения с
  /// действием `direct` исключаются из TUN, в selective приложения с
  /// действием `proxy` становятся единственными внутри TUN. Блокировка
  /// одного приложения на уровне ОС невозможна — такое правило отклоняется
  /// [ConfigGenerationException] (аналога `package_name → reject` нет).
  ///
  /// Сбор источников правил повторяет [buildTun]: личные правила всегда,
  /// пакеты всегда, дополнительные правила — вне строгой изоляции.
  static TunAppFilters appFilters({
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
  }) {
    final mode = routing?.mode ?? RoutingMode.global;
    final strict = routing?.strictIsolation ?? false;
    final include = <String>{};
    final exclude = <String>{};
    for (final rule in _appRules(routing, splitRules, strict)) {
      final packages = _splitPackages(rule.pattern);
      if (packages.isEmpty) continue;
      switch (rule.action) {
        case RuleAction.block:
          throw const ConfigGenerationException(
            'Shoes cannot block a single app on Android. '
            'Use sing-box to keep that rule active.',
            failure: ConfigGenerationFailure.unsupportedRouting,
          );
        case RuleAction.direct:
          // В selective прямой маршрут и так действие по умолчанию.
          if (mode != RoutingMode.selective) exclude.addAll(packages);
        case RuleAction.proxy:
          // В global/smart прокси и так действие по умолчанию.
          if (mode == RoutingMode.selective) include.addAll(packages);
      }
    }
    return TunAppFilters(
      includePackages: List.unmodifiable(include),
      excludePackages: List.unmodifiable(exclude),
    );
  }

  /// Активные правила приложений из тех же слоёв, что и правила [buildTun].
  static Iterable<SplitRule> _appRules(
    RoutingSnapshot? routing,
    List<SplitRule> splitRules,
    bool strict,
  ) {
    final userRules = routing?.userRules ?? splitRules;
    final extraRules = routing == null
        ? const <SplitRule>[]
        : _extraSplitRules(routing, splitRules, strict);
    return [
      for (final rule in [
        ...userRules,
        ...?routing?.packRules,
        ...extraRules,
      ])
        if (rule.enabled && rule.type == RuleType.app) rule,
    ];
  }

  /// Шаблон правила на имена пакетов: `com.a, com.b` → отдельные имена.
  static List<String> _splitPackages(String pattern) => [
        for (final token in pattern.split(RegExp(r'[,\s]+')))
          if (token.isNotEmpty && _packagePattern.hasMatch(token)) token,
      ];

  /// Потолок встроенных правил, как у sing-box: хвост сверх лимита отбрасывается,
  /// большие списки подключаются наборами `.srs`.
  static List<SplitRule> _capped(List<SplitRule> rules) {
    final active = rules
        .where((rule) => rule.enabled && rule.type != RuleType.app)
        .toList();
    return active.length > SplitTunnelConstants.maxInlineRules
        ? active.sublist(0, SplitTunnelConstants.maxInlineRules)
        : active;
  }

  /// Инлайн-правила пользователя/паков в блочной форме shoes.
  ///
  /// Правила приложений сюда не попадают: для shoes их применяет ОС
  /// (см. [appFilters]), в YAML ядра их нечем выразить.
  static List<Map<String, dynamic>> _inlineRules(List<SplitRule> rules) {
    final result = <Map<String, dynamic>>[];
    for (final rule in rules) {
      if (!rule.enabled) continue;
      if (rule.type == RuleType.app) continue;
      final expression = _expression(rule);
      if (expression == null) continue;
      if (rule.action == RuleAction.block) {
        result.add(_blockRule(expression));
      } else {
        result.add(
          _allowRule(expression, chain: _chainFor(rule.action)),
        );
      }
    }
    return result;
  }

  static String _chainFor(RuleAction action) =>
      action == RuleAction.proxy ? ShoesNames.tunnelGroup : 'direct';

  /// Условие правила в форме предиката shoes (`{all: [...]}`) или `null`.
  static Map<String, dynamic>? _expression(SplitRule rule) {
    final values = rule.type.isMultiValue
        ? [
            for (final v in rule.pattern.split(RegExp(r'[,\s]+')))
              if (v.isNotEmpty) v,
          ]
        : [rule.pattern];
    if (values.isEmpty) return null;
    final key = switch (rule.type) {
      RuleType.domain => 'domain',
      RuleType.domainSuffix => 'domain_suffix',
      RuleType.domainKeyword => 'domain_keyword',
      RuleType.domainRegex => 'domain_regex',
      RuleType.ipCidr => 'ip_cidr',
      RuleType.geoip => 'ip_cidr',
      RuleType.app => null,
    };
    if (key == null) return null;
    if (rule.type == RuleType.geoip) {
      // Только `private` реально поддерживается; коды стран — в .srs.
      final isPrivate = values.any(
        (v) => v.toLowerCase() == 'private',
      );
      if (!isPrivate) return null;
      return {'ip_cidr': _privateCidrs};
    }
    return {key: values};
  }

  static List<SplitRule> _extraSplitRules(
    RoutingSnapshot? routing,
    List<SplitRule> extra,
    bool strict,
  ) {
    if (routing == null || extra.isEmpty) return extra;
    final seen = {
      for (final r in routing.userRules) r.id,
      for (final r in routing.packRules) r.id,
    };
    return [
      for (final r in extra)
        if (seen.add(r.id) && (!strict || r.action == RuleAction.block)) r,
    ];
  }

  /// Правила для локальных `.srs`-наборов (абсолютный путь обязателен).
  static List<Map<String, dynamic>> _srsRules(
    RoutingSnapshot? routing,
    List<LocalRuleSetRef> extra,
    bool strict,
  ) {
    final strictIsolation = routing?.strictIsolation ?? false || strict;
    final merged = <LocalRuleSetRef>[];
    final seenTags = <String>{};
    for (final ref in [
      if (routing != null) ...routing.ruleSets,
      ...extra,
    ]) {
      if (strictIsolation && ref.action != RuleAction.block) continue;
      if (ref.tag.isEmpty || ref.path.isEmpty) continue;
      if (seenTags.add(ref.tag)) merged.add(ref);
    }
    return [
      for (final ref in merged)
        if (ref.action == RuleAction.block)
          _blockRule({'path': ref.path})
        else
          _allowRule({'path': ref.path}, chain: _chainFor(ref.action)),
    ];
  }

  static List<String> _bypassDomains(RoutingSnapshot? routing) {
    final raw = <String>[
      ...?routing?.bypassDomains,
      ...?routing?.captiveBypassDomains,
    ];
    final seen = <String>{};
    return [
      for (final item in raw)
        if (DomainMatcher.normalize(item) case final normalized
            when normalized.isNotEmpty && seen.add(normalized))
          normalized,
    ];
  }

  static String _stripBrackets(String host) {
    final trimmed = host.trim();
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      return trimmed.substring(1, trimmed.length - 1);
    }
    return trimmed;
  }
}
