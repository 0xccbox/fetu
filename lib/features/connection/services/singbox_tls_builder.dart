/// Общий построитель блока `tls` (uTLS, Fragmentation, Reality) для sing-box-lx.
library;

import '../../../core/utils/protocol_value_normalizer.dart';

/// Собирает конфиг-блок `tls` для клиентских outbound-подключений sing-box-lx.
class SingBoxTlsBuilder {
  const SingBoxTlsBuilder._();

  static final RegExp _dottedVersion = RegExp(
    r'^(?:0|[1-9]\d?|1\d\d|2[0-4]\d|25[0-5])(?:\.(?:0|[1-9]\d?|1\d\d|2[0-4]\d|25[0-5])){2}$',
  );

  /// Собирает TLS-секцию; [reality] добавляется для VLESS Reality, [defaultAlpn]
  /// задаёт ALPN по умолчанию (например, `h3` для TUIC).
  static Map<String, dynamic> build(
    Map<String, dynamic> c, {
    Map<String, dynamic>? reality,
    List<String> defaultAlpn = const <String>[],
    String? defaultFingerprint,
  }) {
    final hasReality = reality != null;
    final sni = ProtocolValueNormalizer.nonEmptyString(c['tls_sni']);
    final alpn = ProtocolValueNormalizer.stringList(c['alpn']);
    final effectiveAlpn =
        hasReality ? const <String>[] : (alpn.isNotEmpty ? alpn : defaultAlpn);
    final fingerprint =
        ProtocolValueNormalizer.nonEmptyString(c['utls_fingerprint']) ??
            defaultFingerprint;
    final fragment = c['tls_fragment'] == true || c['fragment'] == true;
    final fragmentFallbackDelay = ProtocolValueNormalizer.duration(
      c['fragment_fallback_delay'] ?? c['tls_fragment_fallback_delay'],
    );
    final rawRecordFragment = c['tls_record_fragment'] ?? c['record_fragment'];
    final recordFragment = rawRecordFragment is bool ? rawRecordFragment : null;
    final ech = buildEch(c);

    return {
      'enabled': true,
      'insecure': c['tls_insecure'] == true,
      if (sni != null) 'server_name': sni,
      if (effectiveAlpn.isNotEmpty) 'alpn': effectiveAlpn,
      if (fragment) 'fragment': true,
      if (fragment && fragmentFallbackDelay != null)
        'fragment_fallback_delay': fragmentFallbackDelay,
      if (recordFragment != null) 'record_fragment': recordFragment,
      if (fingerprint != null)
        'utls': {'enabled': true, 'fingerprint': fingerprint},
      if (ech != null) 'ech': ech,
      if (reality != null) 'reality': reality,
    };
  }

  /// Собирает секцию `tls.ech` из `ech`-объекта или плоских ключей подписки.
  static Map<String, dynamic>? buildEch(Map<String, dynamic> c) {
    final raw = c['ech'];
    Map<String, dynamic>? source;
    if (raw is Map) source = Map<String, dynamic>.from(raw);
    if (source != null) {
      final enabled = source['enabled'] ?? source['enable'];
      if (enabled == false || enabled == 0 || enabled == 'false') return null;
    }
    final rawConfig = source != null
        ? (source['config'] ?? source['config_list'])
        : (c['ech_config'] ?? c['ech_config_list']);
    final config = _wrapEchPem(ProtocolValueNormalizer.stringList(rawConfig));
    final path = ProtocolValueNormalizer.nonEmptyString(
      source?['config_path'] ?? source?['configPath'] ?? c['ech_config_path'],
    );
    final query = ProtocolValueNormalizer.nonEmptyString(
      source?['query_server_name'] ??
          source?['queryServerName'] ??
          c['ech_query_server_name'],
    );
    if (config.isEmpty && path == null && query == null) return null;
    return {
      'enabled': true,
      if (config.isNotEmpty) 'config': config,
      if (path != null) 'config_path': path,
      if (query != null) 'query_server_name': query,
    };
  }

  /// sing-box принимает `tls.ech.config` только как PEM-блок `ECH CONFIGS`,
  /// а панели/Xray/Clash отдают base64 ECHConfigList — оборачиваем его сами.
  static List<String> _wrapEchPem(List<String> values) {
    if (values.isEmpty) return const <String>[];
    final joined = values.join('\n').trim();
    if (joined.contains('-----BEGIN ECH CONFIGS-----')) return [joined];
    final compact =
        values.map((value) => value.replaceAll(RegExp(r'\s+'), '')).join();
    if (compact.isEmpty) return const <String>[];
    final lines = <String>['-----BEGIN ECH CONFIGS-----'];
    for (var i = 0; i < compact.length; i += 64) {
      final end = i + 64 < compact.length ? i + 64 : compact.length;
      lines.add(compact.substring(i, end));
    }
    lines.add('-----END ECH CONFIGS-----');
    return lines;
  }

  /// Собирает TLS-секцию для `naive` outbound (Cronet).
  ///
  /// `sing-box-lx` (`protocol/naive/outbound.go`) отклоняет `utls`, `alpn`,
  /// `fragment`, `record_fragment`, `reality` и `insecure: true`, так как TLS
  /// целиком управляется движком Cronet.
  static Map<String, dynamic> buildNaive(Map<String, dynamic> c) {
    final sni = ProtocolValueNormalizer.nonEmptyString(c['tls_sni']);
    return {
      'enabled': true,
      if (sni != null) 'server_name': sni,
    };
  }

  /// Собирает блок `tls.reality` из проверенного map-блока (исключает пустые `client_version`).
  static Map<String, dynamic> buildReality(
    Map<String, dynamic> reality, {
    required String publicKey,
  }) {
    final keyShare = ProtocolValueNormalizer.nonEmptyString(
      reality['key_share'],
    )?.toLowerCase();
    final rawClientVersion = ProtocolValueNormalizer.nonEmptyString(
      reality['client_version'],
    );
    final validClientVersion =
        rawClientVersion != null && _dottedVersion.hasMatch(rawClientVersion)
            ? rawClientVersion
            : null;
    return {
      'enabled': true,
      'public_key': publicKey,
      'short_id':
          ProtocolValueNormalizer.nonEmptyString(reality['short_id']) ?? '',
      if (keyShare == 'hybrid' || keyShare == 'classical')
        'key_share': keyShare,
      if (validClientVersion != null) 'client_version': validClientVersion,
    };
  }
}
