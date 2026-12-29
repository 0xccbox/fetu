/// Генератор YAML-конфигурации внешнего модуля OlcRTC.
library;

import 'dart:convert';

import 'olcrtc_config.dart';

/// Собирает YAML для `olcrtc <config.yaml>` из проверенных параметров.
abstract final class OlcRtcYamlBuilder {
  const OlcRtcYamlBuilder._();

  /// Строит YAML-файл для `olcrtc <config.yaml>`.
  static String buildYaml({
    required Map<String, dynamic> config,
    required String host,
    required int port,
    required List<String> dnsServers,
  }) {
    final normalized = OlcRtcConfig.normalize(config);
    OlcRtcConfig.validate(normalized);
    final provider = normalized['provider'] as String;
    final transport = normalized['transport'] as String;
    final dns = _resolveDns(normalized, dnsServers);
    final out = StringBuffer()
      ..writeln('mode: cnc')
      ..writeln('auth:')
      ..writeln('  provider: ${_yamlString(provider)}');
    final authToken = _nonEmpty(normalized['token']);
    if (authToken != null) out.writeln('  token: ${_yamlString(authToken)}');
    final engineUrl = _nonEmpty(normalized['engine_url']);
    final engineName = _nonEmpty(normalized['engine_name']);
    final engineToken = _nonEmpty(normalized['engine_token']);
    if (engineUrl != null) {
      out.writeln('  engine_url: ${_yamlString(engineUrl)}');
    }
    if (engineName != null) {
      out.writeln('  engine_name: ${_yamlString(engineName)}');
    }
    if (engineToken != null) {
      out.writeln('  engine_token: ${_yamlString(engineToken)}');
    }
    final roomId = (normalized['room_id'] as String).trim();
    out
      ..writeln('room:')
      ..writeln('  id: ${_yamlString(roomId)}');
    final channel = _nonEmpty(normalized['channel_id']);
    if (channel != null) out.writeln('  channel: ${_yamlString(channel)}');
    out
      ..writeln('crypto:')
      ..writeln('  key: ${_yamlString(normalized['key'] as String)}')
      ..writeln('net:')
      ..writeln('  transport: ${_yamlString(transport)}')
      ..writeln('  dns: ${_yamlString(dns)}')
      ..writeln('socks:')
      ..writeln('  host: ${_yamlString(host)}')
      ..writeln('  port: $port')
      ..writeln('udp:')
      ..writeln('  enabled: false');
    _writeTransportSection(out, normalized, transport);
    final direct = normalized['direct_rules'];
    if (direct is List && direct.isNotEmpty) {
      out.writeln('route:');
      out.writeln('  direct:');
      for (final rule in direct) {
        out.writeln('    - ${_yamlString((rule as String).trim())}');
      }
    }
    final livenessInterval = normalized['liveness_interval'];
    final livenessTimeout = normalized['liveness_timeout'];
    final livenessFailures = normalized['liveness_failures'];
    if (livenessInterval != null ||
        livenessTimeout != null ||
        livenessFailures != null) {
      out.writeln('liveness:');
      if (livenessInterval is int) {
        out.writeln('  interval: ${livenessInterval}s');
      }
      if (livenessTimeout is int) out.writeln('  timeout: ${livenessTimeout}s');
      if (livenessFailures is int) out.writeln('  failures: $livenessFailures');
    }
    final maxSession = _nonEmpty(normalized['max_session_duration']);
    if (maxSession != null) {
      out
        ..writeln('lifecycle:')
        ..writeln('  max_session_duration: ${_yamlString(maxSession)}');
    }
    out.writeln('debug: ${normalized['debug'] == true ? 'true' : 'false'}');
    return out.toString();
  }

  static void _writeTransportSection(
    StringBuffer out,
    Map<String, dynamic> config,
    String transport,
  ) {
    if (transport == 'vp8channel') {
      out.writeln('vp8:');
      out.writeln('  fps: ${config['vp8_fps'] ?? 60}');
      out.writeln('  batch_size: ${config['vp8_batch_size'] ?? 64}');
    } else if (transport == 'seichannel') {
      out
        ..writeln('sei:')
        ..writeln('  fps: ${config['sei_fps'] ?? 30}')
        ..writeln('  batch_size: ${config['sei_batch_size'] ?? 64}')
        ..writeln('  fragment_size: ${config['sei_fragment_size'] ?? 900}')
        ..writeln('  ack_timeout_ms: ${config['sei_ack_timeout_ms'] ?? 2000}');
    } else if (transport == 'videochannel') {
      out
        ..writeln('video:')
        ..writeln('  width: ${config['video_width'] ?? 1920}')
        ..writeln('  height: ${config['video_height'] ?? 1080}')
        ..writeln('  fps: ${config['video_fps'] ?? 30}')
        ..writeln('  codec: ${_yamlString(config['video_codec'] ?? 'qrcode')}');
      if (config['video_qr_size'] != null) {
        out.writeln('  qr_size: ${config['video_qr_size']}');
      }
      if (config['video_qr_recovery'] != null) {
        out.writeln(
          '  qr_recovery: ${_yamlString(config['video_qr_recovery'])}',
        );
      }
      if (config['video_tile_module'] != null) {
        out.writeln('  tile_module: ${config['video_tile_module']}');
      }
      if (config['video_tile_rs'] != null) {
        out.writeln('  tile_rs: ${config['video_tile_rs']}');
      }
    }
  }

  static String _resolveDns(
    Map<String, dynamic> config,
    List<String> dnsServers,
  ) {
    final explicit = _nonEmpty(config['dns_server']);
    if (explicit != null) return OlcRtcConfig.normalizeDnsEndpoint(explicit);
    final list = config['dns_servers'];
    if (list is List && list.isNotEmpty) {
      return OlcRtcConfig.normalizeDnsEndpoint('${list.first}');
    }
    for (final server in dnsServers) {
      if (server.trim().isNotEmpty) {
        return OlcRtcConfig.normalizeDnsEndpoint(server);
      }
    }
    return '1.1.1.1:53';
  }

  static String? _nonEmpty(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _yamlString(Object? raw) => jsonEncode('$raw');
}
