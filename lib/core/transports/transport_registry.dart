/// Реестр транспортов Fetu: встроенные протоколы и будущие внешние модули.
library;

import '../platform/platform_capabilities.dart';
import 'transport_descriptor.dart';

/// Статический реестр паспортов транспортов.
abstract final class TransportRegistry {
  const TransportRegistry._();

  static const TransportLifecycleProfile _coreDefault =
      TransportLifecycleProfile(
    startupBudget: Duration(seconds: 60),
  );

  static const TransportLifecycleProfile _tlsOverHttp =
      TransportLifecycleProfile(
    startupBudget: Duration(seconds: 20),
    healthInterval: Duration(seconds: 10),
    healthProbeTimeout: Duration(seconds: 6),
  );

  static const List<TransportDescriptor> _descriptors = [
    TransportDescriptor(
      id: 'hysteria2',
      defaultPriority: 1,
      displayName: 'Hysteria 2',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: false, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'amneziaWg',
      defaultPriority: 2,
      displayName: 'AmneziaWG',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: false, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'vlessReality',
      defaultPriority: 3,
      displayName: 'VLESS Reality',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'anytls',
      defaultPriority: 4,
      displayName: 'AnyTLS',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'naive',
      defaultPriority: 5,
      displayName: 'NaiveProxy',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'mieru',
      defaultPriority: 6,
      displayName: 'Mieru',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: false),
      lifecycle: TransportLifecycleProfile(
        startupBudget: Duration(seconds: 20),
        autoSelectable: false,
      ),
      supported: false,
    ),
    TransportDescriptor(
      id: 'shadowsocks',
      defaultPriority: 7,
      displayName: 'Shadowsocks',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'wireguard',
      defaultPriority: 8,
      displayName: 'WireGuard',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: false, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'vless',
      defaultPriority: 9,
      displayName: 'VLESS',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'tuic',
      defaultPriority: 10,
      displayName: 'TUIC',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: false, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'vmess',
      defaultPriority: 11,
      displayName: 'VMess',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'shadowTls',
      defaultPriority: 12,
      displayName: 'ShadowTLS',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'trojan',
      defaultPriority: 13,
      displayName: 'Trojan',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _coreDefault,
    ),
    TransportDescriptor(
      id: 'trusttunnel',
      defaultPriority: 14,
      displayName: 'TrustTunnel',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _tlsOverHttp,
      ui: TransportUiMetadata(performance: TransportPerformanceClass.fast),
      safety: TransportSafetyPolicy(
        redactKeys: {'username', 'password'},
      ),
      uriSchemes: ['tt'],
      licenseNotice: 'TrustTunnel protocol, Apache-2.0 (AdGuard)',
    ),
    TransportDescriptor(
      id: 'masque',
      defaultPriority: 15,
      displayName: 'MASQUE',
      backend: TransportBackend.core,
      capabilities: TransportCapabilities(tcp: true, udp: true),
      lifecycle: _tlsOverHttp,
      ui: TransportUiMetadata(performance: TransportPerformanceClass.fast),
      safety: TransportSafetyPolicy(
        redactKeys: {'private_key', 'public_key'},
      ),
      uriSchemes: ['masque'],
      licenseNotice: 'MASQUE / CONNECT-IP (RFC 9484) in sing-box-lx',
    ),
    TransportDescriptor(
      id: 'olcrtc',
      defaultPriority: 16,
      displayName: 'OlcRTC',
      backend: TransportBackend.module,
      moduleId: 'olcrtc',
      capabilities: TransportCapabilities(
        tcp: true,
        udp: false,
        requiresDirectUpstream: true,
        requiresPhysicalDns: true,
      ),
      lifecycle: TransportLifecycleProfile(
        startupBudget: Duration(seconds: 45),
        readyProbeTimeout: Duration(seconds: 8),
        healthInterval: Duration(seconds: 15),
        healthProbeTimeout: Duration(seconds: 10),
        deadEndWindow: Duration(seconds: 30),
        autoSelectable: false,
      ),
      platforms: {
        PlatformKind.android,
        PlatformKind.macos,
        PlatformKind.windows,
        PlatformKind.linux,
      },
      androidAbis: {'arm64-v8a', 'x86_64'},
      safety: TransportSafetyPolicy(
        allowedConfigFields: {
          'provider',
          'transport',
          'room_id',
          'channel_id',
          'key',
          'dns_server',
          'dns_servers',
          'udp',
          'vp8_fps',
          'vp8_batch_size',
          'sei_fps',
          'sei_batch_size',
          'sei_fragment_size',
          'sei_ack_timeout_ms',
          'video_width',
          'video_height',
          'video_fps',
          'video_codec',
          'video_qr_size',
          'video_qr_recovery',
          'video_tile_module',
          'video_tile_rs',
          'direct_rules',
          'liveness_interval',
          'liveness_timeout',
          'liveness_failures',
          'max_session_duration',
          'debug',
          'engine_name',
          'engine_url',
          'engine_token',
          'token',
        },
        redactKeys: {
          'key',
          'room_id',
          'token',
          'engine_token',
          'engine_url',
        },
      ),
      ui: TransportUiMetadata(
        experimental: true,
        whitelistFriendly: true,
        performance: TransportPerformanceClass.medium,
      ),
      uriSchemes: ['olcrtc'],
      licenseNotice: 'OlcRTC (Ghostlane fork), Apache-2.0',
    ),
    TransportDescriptor(
      id: 'stormdns',
      defaultPriority: 17,
      displayName: 'StormDNS',
      backend: TransportBackend.module,
      moduleId: 'stormdns',
      capabilities: TransportCapabilities(
        tcp: true,
        udp: false,
        requiresDirectUpstream: true,
        requiresPhysicalDns: true,
      ),
      lifecycle: TransportLifecycleProfile(
        startupBudget: Duration(seconds: 120),
        readyProbeTimeout: Duration(seconds: 10),
        healthInterval: Duration(seconds: 30),
        healthProbeTimeout: Duration(seconds: 15),
        deadEndWindow: Duration(seconds: 60),
        autoSelectable: false,
      ),
      platforms: {
        PlatformKind.android,
        PlatformKind.macos,
        PlatformKind.windows,
        PlatformKind.linux,
      },
      androidAbis: {'arm64-v8a', 'x86_64'},
      safety: TransportSafetyPolicy(
        allowedConfigFields: {
          'domains',
          'encryption_method',
          'key',
          'resolvers',
          'query_type',
          'startup_mode',
          'resolver_balancing_strategy',
        },
        redactKeys: {'key'},
      ),
      ui: TransportUiMetadata(
        experimental: true,
        whitelistFriendly: true,
        performance: TransportPerformanceClass.slow,
      ),
      uriSchemes: ['stormdns', 'masterdns'],
      licenseNotice: 'StormDNS, MIT',
    ),
  ];

  static final Map<String, TransportDescriptor> _byId = {
    for (final descriptor in _descriptors) descriptor.id: descriptor,
  };

  /// Все зарегистрированные транспорты.
  static List<TransportDescriptor> get all =>
      List<TransportDescriptor>.unmodifiable(_descriptors);

  /// Паспорт по идентификатору (имени протокола).
  static TransportDescriptor? byId(String id) => _byId[id];

  /// Поддерживается ли транспорт с данным идентификатором.
  static bool isSupportedId(String id) => byId(id)?.supported ?? false;

  /// Доступен ли транспорт с идентификатором [id] на платформе/ABI.
  static bool isAvailable(
    String id,
    PlatformKind platform, {
    String? androidAbi,
  }) {
    final descriptor = byId(id);
    if (descriptor == null || !descriptor.supported) return false;
    return descriptor.isAvailableOn(platform, androidAbi: androidAbi);
  }

  /// Транспорты, доступные на платформе [platform], по приоритету.
  static List<TransportDescriptor> availableOn(
    PlatformKind platform, {
    String? androidAbi,
  }) =>
      List.unmodifiable(
        _descriptors
            .where(
              (descriptor) =>
                  descriptor.supported &&
                  descriptor.isAvailableOn(platform, androidAbi: androidAbi),
            )
            .toList()
          ..sort((a, b) => a.defaultPriority.compareTo(b.defaultPriority)),
      );
}
