import 'dart:convert';
import 'dart:io';

import 'package:meta/meta.dart';

import '../services/dns_catalog.dart';

/// Категория публичного DNS-сервера в каталоге приложения.
enum DnsCategory {
  /// Быстрые и нейтральные DNS без фильтрации контента.
  general,

  /// Блокировка рекламы, трекеров и телеметрии.
  adblock,

  /// Защита от вредоносных сайтов, вирусов и фишинга.
  security,

  /// Семейная фильтрация (18+, SafeSearch).
  family,

  /// Независимые, некоммерческие и региональные DNS.
  regional,

  /// Персональный профиль (NextDNS) или произвольный URL/IP.
  custom,
}

/// Короткий смысловой бейдж на карточке DNS-провайдера.
enum DnsBadge {
  /// Строгий отказ от ведения журналов (No-Logs).
  noLogs,

  /// Блокирует рекламу и трекеры.
  adBlock,

  /// Защищает от фишинга и вредоносных доменов.
  security,

  /// Подходит для детей (фильтр 18+ / SafeSearch).
  familySafe,

  /// Высокая скорость / глобальная anycast-сеть.
  fast,

  /// Поддержка криптографической проверки DNSSEC.
  dnssec,

  /// Без фильтрации и цензуры.
  censorFree,
}

/// Политика приоритета между настройкой DNS в приложении и DNS подписки.
enum DnsPreferenceMode {
  /// Всегда использовать DNS, выбранный пользователем (игнорировать DNS подписки).
  alwaysSelected,

  /// Если подписка передала свой DNS — использовать его, иначе выбранный здесь.
  subscriptionFirst,
}

/// Откуда взялся фактически работающий сейчас DNS.
enum DnsEffectiveSource {
  /// Работает DNS из активной VPN-подписки.
  subscription,

  /// Работает пресет, выбранный пользователем.
  userPreset,

  /// Работает персональный профиль NextDNS пользователя.
  userNextDns,

  /// Работает пользовательский URL/IP DNS.
  userCustom,
}

/// Разобранная конечная точка DNS, готовая к сборке конфига `sing-box`.
@immutable
class DnsEndpoint {
  /// Создаёт конечную точку DNS.
  const DnsEndpoint({
    required this.rawAddress,
    this.bootstrapIp,
  });

  /// Основной публичный DoH по умолчанию (Cloudflare 1.1.1.1 с TLS SNI).
  static const DnsEndpoint defaultPrimary = DnsEndpoint(
    rawAddress: 'https://cloudflare-dns.com/dns-query',
    bootstrapIp: '1.1.1.1',
  );

  /// Резервный публичный DoH по умолчанию от независимого провайдера (Quad9).
  static const DnsEndpoint defaultFallback = DnsEndpoint(
    rawAddress: 'https://dns.quad9.net/dns-query',
    bootstrapIp: '9.9.9.9',
  );

  /// Исходный URL (`https://...`, `tls://...`, `quic://...`, `h3://...`) или IP.
  final String rawAddress;

  /// Опциональный проверенный IP-адрес сервера (для SNI-соединения без bootstrap DNS).
  final String? bootstrapIp;

  /// Схема адреса в нижнем регистре; голый IP трактуется как `udp`.
  String get scheme {
    final parsed = Uri.tryParse(rawAddress)?.scheme.toLowerCase() ?? '';
    return parsed.isEmpty ? 'udp' : parsed;
  }

  /// Тег защищённого DoH-резолвера внутри туннеля для разрешения доменных DoH/DoT.
  static const String encryptedResolverTag = 'tunnel-resolver';

  /// Снимает квадратные скобки `[...]` у IPv6-хоста из `Uri.host`.
  static String _stripBrackets(String host) {
    final trimmed = host.trim();
    if (trimmed.startsWith('[') &&
        trimmed.endsWith(']') &&
        trimmed.length > 2) {
      return trimmed.substring(1, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Пытается разобрать и провалидировать пользовательский адрес DNS.
  ///
  /// Разрешены `https://`, `tls://`, `quic://`, `h3://`, `udp://`, `tcp://` и
  /// прямые IPv4/IPv6-адреса. Небезопасный `http://` отклонён.
  static DnsEndpoint? tryParse(String input, {String? bootstrapIp}) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final unbracketed = _stripBrackets(trimmed);
    final bareIp = InternetAddress.tryParse(unbracketed);
    if (bareIp != null) {
      return DnsEndpoint(rawAddress: trimmed, bootstrapIp: bareIp.address);
    }

    final hasScheme = trimmed.contains('://');
    if (hasScheme) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null || uri.host.trim().isEmpty) return null;
      final scheme = uri.scheme.toLowerCase();
      const allowed = {'https', 'tls', 'quic', 'h3', 'udp', 'tcp'};
      if (!allowed.contains(scheme)) return null;
      if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) return null;
      final cleanHost = _stripBrackets(uri.host);
      if (cleanHost.isEmpty) return null;
      return DnsEndpoint(
        rawAddress: trimmed,
        bootstrapIp: _validIpOrNull(bootstrapIp),
      );
    }

    // Формат host[:port] без схемы трактуем как UDP если это IPv4 или `[IPv6]:port`.
    final hostPort = Uri.tryParse('udp://$trimmed');
    if (hostPort != null) {
      final parsedHost =
          InternetAddress.tryParse(_stripBrackets(hostPort.host));
      if (parsedHost != null) {
        if (hostPort.hasPort && (hostPort.port < 1 || hostPort.port > 65535)) {
          return null;
        }
        return DnsEndpoint(
          rawAddress: 'udp://$trimmed',
          bootstrapIp: parsedHost.address,
        );
      }
    }
    return null;
  }

  static String? _validIpOrNull(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = InternetAddress.tryParse(_stripBrackets(value));
    return parsed?.address;
  }

  /// Доменное имя или IP-адрес для компактного отображения в UI.
  String get displayHost {
    final unbracketed = _stripBrackets(rawAddress);
    if (InternetAddress.tryParse(unbracketed) != null) return unbracketed;
    final uri = Uri.tryParse(rawAddress);
    if (uri == null || uri.host.isEmpty) return rawAddress;
    return _stripBrackets(uri.host);
  }

  /// Преобразует конечную точку в структуру сервера `dns.servers[]` sing-box 1.14+.
  ///
  /// Все удалённые DNS маршрутизируются строго через [detour] (`'proxy'`), либо
  /// без `detour`, если [detour] == `null` (прямой путь для bootstrap-DNS — явный
  /// `'detour': 'direct'` запрещён рантаймом sing-box 1.12+/1.14+),
  /// а доменные DoH/DoT без IP разрешаются через зашифрованный [domainResolver]
  /// (`'tunnel-resolver'`), исключая утечки в открытый DNS провайдера (правило 18).
  Map<String, dynamic> toSingBoxServer({
    required String tag,
    String? detour = 'proxy',
    String domainResolver = encryptedResolverTag,
  }) {
    final bareIp = InternetAddress.tryParse(_stripBrackets(rawAddress));
    if (bareIp != null) {
      return {
        'type': 'udp',
        'tag': tag,
        'server': bareIp.address,
        if (detour != null) 'detour': detour,
      };
    }

    final uri = Uri.parse(rawAddress);
    final scheme = uri.scheme.toLowerCase();
    final host = _stripBrackets(uri.host);
    final parsedHostIp = InternetAddress.tryParse(host);
    final isHostIp = parsedHostIp != null;
    final connectServer = bootstrapIp ?? parsedHostIp?.address ?? host;

    final map = <String, dynamic>{
      'type': scheme,
      'tag': tag,
      'server': connectServer,
      if (detour != null) 'detour': detour,
    };

    if (uri.hasPort) {
      final defaultPort = switch (scheme) {
        'https' || 'h3' => 443,
        'tls' || 'quic' => 853,
        _ => 53,
      };
      if (uri.port != defaultPort) {
        map['server_port'] = uri.port;
      }
    }

    if ((scheme == 'https' || scheme == 'h3') &&
        uri.path.isNotEmpty &&
        uri.path != '/dns-query') {
      map['path'] = uri.path;
    }

    final usesTls = scheme == 'https' ||
        scheme == 'tls' ||
        scheme == 'quic' ||
        scheme == 'h3';
    if (usesTls && !isHostIp && bootstrapIp != null) {
      // Подключаемся по проверенному IP, но проверяем TLS-сертификат и SNI по имени.
      map['tls'] = {
        'enabled': true,
        'server_name': host,
      };
    } else if (InternetAddress.tryParse(connectServer) == null) {
      map['domain_resolver'] = domainResolver;
    }

    return map;
  }

  @override
  bool operator ==(Object other) =>
      other is DnsEndpoint &&
      other.rawAddress == rawAddress &&
      other.bootstrapIp == bootstrapIp;

  @override
  int get hashCode => Object.hash(rawAddress, bootstrapIp);
}

/// Пункт каталога публичных DNS-серверов.
@immutable
class DnsPreset {
  /// Создаёт пресет каталога DNS.
  const DnsPreset({
    required this.id,
    required this.providerBrand,
    required this.variantCode,
    required this.jurisdiction,
    required this.category,
    required this.badges,
    required this.primary,
    this.defaultFallbackId,
    this.requiresProfileId = false,
    this.isCustom = false,
  });

  /// Устойчивый идентификатор для хранилища.
  final String id;

  /// Название провайдера (`AdGuard DNS`, `Cloudflare`, `Quad9`, ...).
  final String providerBrand;

  /// Код варианта внутри бренда (`default`, `family`, `security`, ...).
  final String variantCode;

  /// Страна / юрисдикция юрлица или ключевой ноды (`CY`, `US`, `CH`, `EU`, ...).
  final String jurisdiction;

  /// Группа фильтрации для вкладок/секций шторки.
  final DnsCategory category;

  /// Короткие теги свойств.
  final List<DnsBadge> badges;

  /// Основная конечная точка.
  final DnsEndpoint primary;

  /// Идентификатор рекомендуемого резервного пресета от другого провайдера.
  final String? defaultFallbackId;

  /// Требуется ли ввод ID профиля (например, NextDNS).
  final bool requiresProfileId;

  /// Пользовательский произвольный URL/IP.
  final bool isCustom;
}

/// Сохранённые пользователем настройки DNS.
@immutable
class DnsSettings {
  /// Создаёт настройки DNS.
  const DnsSettings({
    this.presetId = defaultPresetId,
    this.preferenceMode = DnsPreferenceMode.subscriptionFirst,
    this.customAddress,
    this.nextDnsProfileId,
    this.fallbackPresetId,
  });

  /// Пресет по умолчанию (совпадает с историческим `1.1.1.1` без фильтрации).
  static const String defaultPresetId = 'cloudflare_standard';

  /// Специальный идентификатор пользовательского DNS.
  static const String customPresetId = 'custom';

  /// Специальный идентификатор NextDNS с профилем пользователя.
  static const String nextDnsPresetId = 'nextdns_custom';

  /// Выбранный пресет из каталога (`defaultPresetId`, `adguard_default`, `custom`, ...).
  final String presetId;

  /// Приоритет при наличии DNS у активной VPN-подписки.
  final DnsPreferenceMode preferenceMode;

  /// Произвольный URL/IP пользователя при `presetId == 'custom'`.
  final String? customAddress;

  /// Идентификатор профиля NextDNS при `presetId == 'nextdns_custom'`.
  final String? nextDnsProfileId;

  /// Переопределённый пользователем резервный пресет (`null` — автоматический резерв).
  final String? fallbackPresetId;

  /// Копия с изменёнными полями.
  DnsSettings copyWith({
    String? presetId,
    DnsPreferenceMode? preferenceMode,
    String? customAddress,
    bool clearCustomAddress = false,
    String? nextDnsProfileId,
    bool clearNextDnsProfileId = false,
    String? fallbackPresetId,
    bool clearFallbackPresetId = false,
  }) =>
      DnsSettings(
        presetId: presetId ?? this.presetId,
        preferenceMode: preferenceMode ?? this.preferenceMode,
        customAddress:
            clearCustomAddress ? null : (customAddress ?? this.customAddress),
        nextDnsProfileId: clearNextDnsProfileId
            ? null
            : (nextDnsProfileId ?? this.nextDnsProfileId),
        fallbackPresetId: clearFallbackPresetId
            ? null
            : (fallbackPresetId ?? this.fallbackPresetId),
      );

  /// Сериализует настройки в JSON для хранилища.
  String toJsonString() => jsonEncode({
        'preset_id': presetId,
        'preference_mode': preferenceMode == DnsPreferenceMode.alwaysSelected
            ? 'always_selected'
            : 'subscription_first',
        if (customAddress != null && customAddress!.trim().isNotEmpty)
          'custom_address': customAddress!.trim(),
        if (nextDnsProfileId != null && nextDnsProfileId!.trim().isNotEmpty)
          'nextdns_profile_id': nextDnsProfileId!.trim(),
        if (fallbackPresetId != null && fallbackPresetId!.trim().isNotEmpty)
          'fallback_preset_id': fallbackPresetId!.trim(),
      });

  static String? _text(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? _knownPresetId(String? id) =>
      id != null && DnsCatalog.isKnownPresetId(id) ? id : null;

  /// Разбирает настройки из JSON; повреждённое поле не сбрасывает остальные.
  static DnsSettings fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const DnsSettings();
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return const DnsSettings();
      final modeRaw = map['preference_mode'];
      final mode = modeRaw is String && modeRaw == 'always_selected'
          ? DnsPreferenceMode.alwaysSelected
          : DnsPreferenceMode.subscriptionFirst;
      final rawNextDns = _text(map['nextdns_profile_id']);
      final nextDns =
          rawNextDns != null && DnsCatalog.nextDnsEndpoint(rawNextDns) != null
              ? rawNextDns
              : null;
      final rawCustom = _text(map['custom_address']);
      final custom =
          rawCustom != null && DnsEndpoint.tryParse(rawCustom) != null
              ? rawCustom
              : null;
      var presetId = _knownPresetId(_text(map['preset_id'])) ?? defaultPresetId;
      if ((presetId == customPresetId && custom == null) ||
          (presetId == nextDnsPresetId && nextDns == null)) {
        presetId = defaultPresetId;
      }
      final rawFallback = _knownPresetId(_text(map['fallback_preset_id']));
      final fallback =
          rawFallback == customPresetId || rawFallback == nextDnsPresetId
              ? null
              : rawFallback;
      return DnsSettings(
        presetId: presetId,
        preferenceMode: mode,
        customAddress: custom,
        nextDnsProfileId: nextDns,
        fallbackPresetId: fallback,
      );
    } catch (_) {
      return const DnsSettings();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is DnsSettings &&
      other.presetId == presetId &&
      other.preferenceMode == preferenceMode &&
      other.customAddress == customAddress &&
      other.nextDnsProfileId == nextDnsProfileId &&
      other.fallbackPresetId == fallbackPresetId;

  @override
  int get hashCode => Object.hash(
        presetId,
        preferenceMode,
        customAddress,
        nextDnsProfileId,
        fallbackPresetId,
      );
}

/// Результат разрешения активной DNS-пары (основной + резервный) для туннеля и UI.
@immutable
class ResolvedDnsConfig {
  /// Создаёт итоговую конфигурацию DNS.
  const ResolvedDnsConfig({
    required this.primary,
    required this.fallback,
    required this.source,
    required this.activePreset,
    this.subscriptionDnsLabel,
    this.subscriptionHasDns = false,
    this.isOverridingSubscription = false,
  });

  /// Основной DNS-резолвер (`remote-dns`).
  final DnsEndpoint primary;

  /// Резервный DNS-резолвер (`remote-dns-fallback`), отличный от основного.
  final DnsEndpoint? fallback;

  /// Источник активного DNS (подписка или выбор пользователя).
  final DnsEffectiveSource source;

  /// Пресет, соответствующий настройке пользователя (или используемому фолбэку).
  final DnsPreset activePreset;

  /// Имя/метка DNS от активной подписки (если передана).
  final String? subscriptionDnsLabel;

  /// Передала ли активная подписка собственный DNS.
  final bool subscriptionHasDns;

  /// Перекрыл ли пользовательский DNS настройки подписки (`alwaysSelected`).
  final bool isOverridingSubscription;
}
