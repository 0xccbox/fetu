/// Тип протокола VPN с поддержкой failover.
///
/// Порядок приоритета для failover:
/// 1. Hysteria2 (UDP, приоритет 1)
/// 2. AmneziaWG (UDP, приоритет 2)
/// 3. VLESS Reality (TCP, приоритет 3)
/// 4. AnyTLS (TCP, приоритет 4)
/// 5. Naive (TCP, приоритет 5)
/// 6. Mieru (TCP, приоритет 6, не поддерживается ядром)
/// 7. Shadowsocks (TCP, приоритет 7, fallback)
/// 8. WireGuard / VLESS (общие), затем TUIC (UDP), VMess и ShadowTLS (TCP) —
///    совместимость с подписками сторонних сервисов.
/// 9. TrustTunnel и MASQUE (встроенные возможности sing-box-lx) — после
///    классических каналов; провайдер может поднять их выше через priority.
library;

import '../../../core/transports/transport_descriptor.dart';
import '../../../core/transports/transport_registry.dart';

/// Тип протокола VPN.
enum ProtocolType {
  hysteria2(priority: 1, isUdp: true),
  amneziaWg(priority: 2, isUdp: true, isEndpoint: true),
  vlessReality(priority: 3, isUdp: false),
  anytls(priority: 4, isUdp: false),
  naive(priority: 5, isUdp: false),
  mieru(
    priority: 6,
    isUdp: false,
    coreSupported: false,
    unsupportedReason: 'Mieru is not supported by the sing-box-lx core',
  ),
  shadowsocks(priority: 7, isUdp: false),
  wireguard(priority: 8, isUdp: true, isEndpoint: true),
  vless(priority: 9, isUdp: false),
  tuic(priority: 10, isUdp: true),
  vmess(priority: 11, isUdp: false),
  shadowTls(priority: 12, isUdp: false),
  trojan(priority: 13, isUdp: false),
  trusttunnel(priority: 14, isUdp: false),
  masque(priority: 15, isUdp: false),
  olcrtc(priority: 16, isUdp: false),
  stormdns(priority: 17, isUdp: false);

  const ProtocolType({
    required this.priority,
    required this.isUdp,
    this.coreSupported = true,
    this.isEndpoint = false,
    this.unsupportedReason,
  });

  /// Приоритет протокола (меньше = выше приоритет).
  final int priority;

  /// Статическая классификация «UDP-based» для выбора сети и UI.
  ///
  /// Для TrustTunnel и MASQUE `false`: у них есть TCP-режим (HTTP/2), но
  /// конкретный профиль может быть UDP-only (`TrustTunnel quic: true`,
  /// `MASQUE h3` или `profile: standard`) и не иметь HTTP/2 fallback.
  /// Для зондирования и выбора используйте [supportsTcpForConfig] /
  /// [isUdpOnlyForConfig].
  final bool isUdp;

  /// Умеет ли закреплённое ядро `sing-box-lx` собирать этот outbound/endpoint.
  ///
  /// Протокол может оставаться в enum ради обратной совместимости парсинга
  /// и UI, но не попадать в активную failover-цепочку, если генератор его
  /// не поддерживает.
  final bool coreSupported;

  /// Настраивается ли протокол как endpoint (`endpoints[]`), а не outbound.
  final bool isEndpoint;

  /// Причина, по которой [coreSupported] равен `false` (для диагностики).
  final String? unsupportedReason;

  /// Статическая классификация «TCP-based» (см. [isUdp]).
  ///
  /// Для конкретного профиля TrustTunnel/MASQUE используйте
  /// [supportsTcpForConfig] / [isUdpOnlyForConfig].
  bool get isTcp => !isUdp;

  /// Поддерживает ли конкретный профиль TCP-транспорт (для TCP-зонда).
  ///
  /// TrustTunnel: TCP есть только в режиме HTTP/2 (`quic` не включён).
  /// MASQUE: `standard` работает только через h3/UDP; `cloudflare` с
  /// `vhttp: h3` — только QUIC/UDP; `auto` и `h2` допускают TCP/h2.
  bool supportsTcpForConfig(Map<String, dynamic> config) {
    switch (this) {
      case ProtocolType.trusttunnel:
        return !_isTrustTunnelQuic(config);
      case ProtocolType.masque:
        final profile = _lowerNonEmpty(config['profile']) ?? 'cloudflare';
        if (profile == 'standard') return false;
        final vhttp = _lowerNonEmpty(config['vhttp']) ?? 'auto';
        return vhttp != 'h3';
      default:
        return isTcp;
    }
  }

  /// Работает ли конкретный профиль только через UDP (без TCP-fallback).
  bool isUdpOnlyForConfig(Map<String, dynamic> config) =>
      !supportsTcpForConfig(config);

  static bool _isTrustTunnelQuic(Map<String, dynamic> config) {
    if (config['quic'] == true) return true;
    final upstream = config['upstream_protocol'];
    if (upstream == 2) return true;
    return _lowerNonEmpty(upstream) == 'http3';
  }

  static String? _lowerNonEmpty(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim().toLowerCase();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Следующий протокол в цепочке failover.
  ProtocolType? get nextProtocol {
    final sorted = ProtocolType.values.toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    final currentIndex = sorted.indexOf(this);
    if (currentIndex == -1) return null;
    for (var i = currentIndex + 1; i < sorted.length; i++) {
      if (sorted[i].isAutoSelectable) return sorted[i];
    }
    return null;
  }

  /// Получить все TCP fallback протоколы, поддерживаемые ядром.
  static List<ProtocolType> get tcpFallbacks =>
      ProtocolType.values.where((p) => p.isTcp && p.isAutoSelectable).toList()
        ..sort((a, b) => a.priority.compareTo(b.priority));

  /// Получить все UDP протоколы.
  static List<ProtocolType> get udpProtocols =>
      ProtocolType.values.where((p) => p.isUdp).toList()
        ..sort((a, b) => a.priority.compareTo(b.priority));

  /// Человекочитаемое имя протокола для UI.
  String get displayName {
    switch (this) {
      case ProtocolType.hysteria2:
        return 'Hysteria 2';
      case ProtocolType.amneziaWg:
        return 'AmneziaWG';
      case ProtocolType.vlessReality:
        return 'VLESS Reality';
      case ProtocolType.anytls:
        return 'AnyTLS';
      case ProtocolType.naive:
        return 'NaiveProxy';
      case ProtocolType.mieru:
        return 'Mieru';
      case ProtocolType.shadowsocks:
        return 'Shadowsocks';
      case ProtocolType.wireguard:
        return 'WireGuard';
      case ProtocolType.vless:
        return 'VLESS';
      case ProtocolType.tuic:
        return 'TUIC';
      case ProtocolType.vmess:
        return 'VMess';
      case ProtocolType.shadowTls:
        return 'ShadowTLS';
      case ProtocolType.trojan:
        return 'Trojan';
      case ProtocolType.trusttunnel:
        return 'TrustTunnel';
      case ProtocolType.masque:
        return 'MASQUE';
      case ProtocolType.olcrtc:
        return 'OlcRTC';
      case ProtocolType.stormdns:
        return 'StormDNS';
    }
  }
}

/// Короткие метки протоколов для интерфейса: чипы уведомления,
/// строка «Протоколы» в «О приложении».
extension ProtocolShortLabel on ProtocolType {
  String get shortLabel => switch (this) {
        ProtocolType.hysteria2 => 'HY2',
        ProtocolType.amneziaWg => 'AWG',
        ProtocolType.vlessReality => 'Reality',
        ProtocolType.anytls => 'AnyTLS',
        ProtocolType.naive => 'Naive',
        ProtocolType.mieru => 'Mieru',
        ProtocolType.shadowsocks => 'SS',
        ProtocolType.wireguard => 'WG',
        ProtocolType.vless => 'VLESS',
        ProtocolType.tuic => 'TUIC',
        ProtocolType.vmess => 'VMess',
        ProtocolType.shadowTls => 'STLS',
        ProtocolType.trojan => 'Trojan',
        ProtocolType.trusttunnel => 'TT',
        ProtocolType.masque => 'MASQUE',
        ProtocolType.olcrtc => 'OlcRTC',
        ProtocolType.stormdns => 'StormDNS',
      };
}

/// Доступ к паспорту транспорта из перечисления протоколов.
extension ProtocolTransportInfo on ProtocolType {
  /// Паспорт транспорта; всегда зарегистрирован для каждого [ProtocolType].
  TransportDescriptor get transportDescriptor => TransportRegistry.byId(name)!;

  /// Поддерживается ли протокол текущей сборкой ядра.
  bool get isTransportSupported => transportDescriptor.supported;

  /// Запускается ли протокол внешним sidecar-модулем, а не ядром напрямую.
  bool get isModuleTransport =>
      transportDescriptor.backend == TransportBackend.module;

  /// Можно ли выбирать транспорт автоматически без явного выбора пользователя.
  ///
  /// Тяжёлые sidecar-модули имеют `autoSelectable=false`: их запускает только
  /// ручной выбор канала, а failover/«Авто»/автоподключение их пропускают.
  bool get isAutoSelectable =>
      coreSupported &&
      isTransportSupported &&
      transportDescriptor.lifecycle.autoSelectable;
}
