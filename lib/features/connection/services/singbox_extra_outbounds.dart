/// Исходящие sing-box для протоколов совместимости: VMess, TUIC, ShadowTLS.
///
/// Выделено из `SingBoxConfigGenerator` (AGENTS.md #1, SRP): основной
/// генератор отвечает за каркас конфига и фирменные протоколы.
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/config_generation_exception.dart';
import '../models/server_node.dart';
import 'singbox_tls_builder.dart';
import 'singbox_transport_builder.dart';

/// Генерация исходящих сторонних протоколов.
class SingBoxExtraOutbounds {
  const SingBoxExtraOutbounds._();

  /// ALPN TUIC по умолчанию (QUIC/HTTP3).
  static const List<String> tuicDefaultAlpn = ['h3'];

  /// Суффикс тега внутреннего исходящего ShadowTLS.
  static const String shadowTlsTagSuffix = '-shadowtls';

  /// VMess: опциональный TLS, транспорт ws/grpc/http/httpupgrade/xhttp.
  static Map<String, dynamic> vmess(ServerNode node, String tag) {
    final c = node.config;
    final port = c['port'];
    final uuid = ProtocolValueNormalizer.nonEmptyString(c['uuid']);
    if (port is! int || port <= 0 || uuid == null) {
      throw const ConfigGenerationException(
        'VMess config missing required fields: port, uuid',
        protocol: ProtocolType.vmess,
      );
    }
    final transport = SingBoxTransportBuilder.build(c);
    final tlsEnabled = c['tls_enabled'] == true;
    final alterId = c['alter_id'];
    return {
      'type': 'vmess',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'uuid': uuid,
      'security':
          ProtocolValueNormalizer.nonEmptyString(c['security']) ?? 'auto',
      if (alterId is int && alterId > 0) 'alter_id': alterId,
      if (transport != null) 'transport': transport,
      if (tlsEnabled) 'tls': _tls(c),
    };
  }

  /// Trojan: TCP + TLS, опциональные транспорт и multiplex.
  static Map<String, dynamic> trojan(ServerNode node, String tag) {
    final c = node.config;
    final port = c['port'] ?? c['server_port'];
    final password = ProtocolValueNormalizer.nonEmptyString(c['password']);
    if (port is! int || port <= 0 || password == null) {
      throw const ConfigGenerationException(
        'Trojan config missing required fields: port, password',
        protocol: ProtocolType.trojan,
      );
    }
    final transport = SingBoxTransportBuilder.build(c);
    return {
      'type': 'trojan',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'password': password,
      if (transport != null) 'transport': transport,
      'tls': _tls(c),
    };
  }

  /// TUIC v5 (QUIC): TLS обязателен, по умолчанию ALPN `h3`.
  static Map<String, dynamic> tuic(ServerNode node, String tag) {
    final c = node.config;
    final port = c['port'];
    final uuid = ProtocolValueNormalizer.nonEmptyString(c['uuid']);
    final password = ProtocolValueNormalizer.nonEmptyString(c['password']);
    if (port is! int || port <= 0 || uuid == null || password == null) {
      throw const ConfigGenerationException(
        'TUIC config missing required fields: port, uuid, password',
        protocol: ProtocolType.tuic,
      );
    }
    return {
      'type': 'tuic',
      'tag': tag,
      'server': node.address,
      'server_port': port,
      'uuid': uuid,
      'password': password,
      'congestion_control':
          ProtocolValueNormalizer.nonEmptyString(c['congestion_control']) ??
              'bbr',
      'udp_relay_mode':
          ProtocolValueNormalizer.nonEmptyString(c['udp_relay_mode']) ??
              'native',
      if (c['zero_rtt_handshake'] == true) 'zero_rtt_handshake': true,
      'tls': _tls(c, defaultAlpn: tuicDefaultAlpn),
    };
  }

  /// ShadowTLS: два исходящих — Shadowsocks (тег [tag]) поверх ShadowTLS.
  ///
  /// Shadowsocks использует `detour` на ShadowTLS, а тот — на [detour]
  /// (входной каскадный узел), если он задан.
  static List<Map<String, dynamic>> shadowTls(
    ServerNode node,
    String tag, {
    String? detour,
  }) {
    final c = node.config;
    final port = c['port'];
    final method = ProtocolValueNormalizer.nonEmptyString(c['method']);
    final password = ProtocolValueNormalizer.nonEmptyString(c['password']);
    final tlsPassword =
        ProtocolValueNormalizer.nonEmptyString(c['shadowtls_password']);
    final version =
        c['shadowtls_version'] is int ? c['shadowtls_version'] as int : 3;
    if (port is! int ||
        port <= 0 ||
        method == null ||
        password == null ||
        version < 1 ||
        version > 3 ||
        (version >= 2 && tlsPassword == null)) {
      throw const ConfigGenerationException(
        'ShadowTLS config missing required fields: port, method, password, '
        'shadowtls_password',
        protocol: ProtocolType.shadowTls,
      );
    }
    final tlsTag = '$tag$shadowTlsTagSuffix';
    return [
      {
        'type': 'shadowsocks',
        'tag': tag,
        'server': node.address,
        'server_port': port,
        'method': method,
        'password': password,
        'detour': tlsTag,
      },
      {
        'type': 'shadowtls',
        'tag': tlsTag,
        'server': node.address,
        'server_port': port,
        'version': version,
        if (tlsPassword != null && version >= 2) 'password': tlsPassword,
        'tls': _tls(c, defaultFingerprint: 'chrome'),
        if (detour != null) 'detour': detour,
      },
    ];
  }

  static Map<String, dynamic> _tls(
    Map<String, dynamic> c, {
    List<String> defaultAlpn = const <String>[],
    String? defaultFingerprint,
  }) =>
      SingBoxTlsBuilder.build(
        c,
        defaultAlpn: defaultAlpn,
        defaultFingerprint: defaultFingerprint,
      );
}
