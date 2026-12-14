/// Сборка блока `transport` sing-box-lx (ws/grpc/http/httpupgrade/xhttp).
library;

import 'dart:convert';

import '../../../core/utils/protocol_value_normalizer.dart';

/// Строит блок `transport` из config-карты узла (включая XHTTP / SplitHTTP).
class SingBoxTransportBuilder {
  const SingBoxTransportBuilder._();

  static const Set<String> _validXhttpModes = {
    'auto',
    'packet-up',
    'stream-up',
    'stream-one',
  };

  static const List<String> _xhttpStringKeys = [
    'x_padding_bytes',
    'session_placement',
    'session_key',
    'seq_placement',
    'seq_key',
    'session_table',
    'session_length',
    'uplink_data_placement',
    'uplink_data_key',
    'uplink_chunk_size',
    'uplink_http_method',
    'x_padding_key',
    'x_padding_header',
    'x_padding_placement',
    'x_padding_method',
    'sc_max_each_post_bytes',
    'sc_min_posts_interval_ms',
  ];

  static const List<String> _xhttpXmuxRangeKeys = [
    'max_concurrency',
    'max_connections',
    'c_max_reuse_times',
    'h_max_request_times',
    'h_max_reusable_secs',
  ];

  static const Map<String, String> _camelAliases = {
    'xPaddingBytes': 'x_padding_bytes',
    'noGRPCHeader': 'no_grpc_header',
    'sessionPlacement': 'session_placement',
    'sessionKey': 'session_key',
    'seqPlacement': 'seq_placement',
    'seqKey': 'seq_key',
    'sessionTable': 'session_table',
    'sessionLength': 'session_length',
    'uplinkDataPlacement': 'uplink_data_placement',
    'uplinkDataKey': 'uplink_data_key',
    'uplinkChunkSize': 'uplink_chunk_size',
    'uplinkHTTPMethod': 'uplink_http_method',
    'xPaddingObfsMode': 'x_padding_obfs_mode',
    'xPaddingKey': 'x_padding_key',
    'xPaddingHeader': 'x_padding_header',
    'xPaddingPlacement': 'x_padding_placement',
    'xPaddingMethod': 'x_padding_method',
    'scMaxEachPostBytes': 'sc_max_each_post_bytes',
    'scMaxEachPostBytesMin': 'sc_max_each_post_bytes',
    'scMinPostsIntervalMs': 'sc_min_posts_interval_ms',
    'maxConcurrency': 'max_concurrency',
    'maxConnections': 'max_connections',
    'cMaxReuseTimes': 'c_max_reuse_times',
    'hMaxRequestTimes': 'h_max_request_times',
    'hMaxReusableSecs': 'h_max_reusable_secs',
    'hKeepAlivePeriod': 'h_keep_alive_period',
  };

  /// Возвращает блок transport или `null` для обычного TCP.
  ///
  /// Псевдонимы: `h2` → `http` (HTTP/2), `splithttp` → `xhttp` (sing-box-lx).
  static Map<String, dynamic>? build(Map<String, dynamic> config) {
    final raw = ProtocolValueNormalizer.nonEmptyString(config['transport'])
        ?.toLowerCase();
    if (raw == null || raw == 'tcp' || raw == 'raw') return null;
    final mapped = switch (raw) {
      'h2' => 'http',
      'splithttp' => 'xhttp',
      _ => raw,
    };
    if (mapped == 'xhttp') return _buildXhttp(config);

    final path = ProtocolValueNormalizer.nonEmptyString(config['path']);
    final hosts = ProtocolValueNormalizer.stringList(config['host']);
    final serviceName =
        ProtocolValueNormalizer.nonEmptyString(config['service_name']);
    return {
      'type': mapped,
      if (path != null) 'path': path,
      if (mapped == 'http' && hosts.isNotEmpty)
        'host': hosts
      else if (mapped == 'httpupgrade' && hosts.isNotEmpty)
        'host': hosts.first
      else if (mapped == 'ws' && hosts.isNotEmpty)
        'headers': {'Host': hosts.first},
      if (mapped == 'grpc' && serviceName != null) 'service_name': serviceName,
    };
  }

  static Map<String, dynamic> _buildXhttp(Map<String, dynamic> config) {
    final merged = <String, dynamic>{};
    _mergeMap(merged, config['extra']);
    _mergeMap(merged, config['xhttp']);
    _mergeMap(merged, config);

    final modeRaw =
        ProtocolValueNormalizer.nonEmptyString(merged['mode'])?.toLowerCase();
    final mode =
        modeRaw != null && _validXhttpModes.contains(modeRaw) ? modeRaw : null;
    final path = ProtocolValueNormalizer.nonEmptyString(merged['path']);
    final hosts = ProtocolValueNormalizer.stringList(merged['host']);
    final headers = _normalizeHeaders(merged['headers']);
    final xmux = _normalizeXmux(merged['xmux']);

    return {
      'type': 'xhttp',
      if (hosts.isNotEmpty) 'host': hosts.first,
      if (path != null) 'path': path,
      if (mode != null) 'mode': mode,
      if (headers != null && headers.isNotEmpty) 'headers': headers,
      if (_isTrue(merged['no_grpc_header'])) 'no_grpc_header': true,
      if (_isTrue(merged['x_padding_obfs_mode'])) 'x_padding_obfs_mode': true,
      for (final key in _xhttpStringKeys)
        if (_stringOrRange(merged[key]) case final val?) key: val,
      if (xmux != null && xmux.isNotEmpty) 'xmux': xmux,
    };
  }

  static void _mergeMap(Map<String, dynamic> target, Object? source) {
    Map<dynamic, dynamic>? rawMap;
    if (source is Map) {
      rawMap = source;
    } else if (source is String && source.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(source);
        if (decoded is Map) rawMap = decoded;
      } catch (_) {}
    }
    if (rawMap == null) return;
    rawMap.forEach((rawKey, value) {
      if (rawKey == null || value == null) return;
      final key = _camelAliases['$rawKey'] ?? '$rawKey';
      target[key] = value;
    });
  }

  static Map<String, dynamic>? _normalizeHeaders(Object? raw) {
    if (raw is! Map) return null;
    final result = <String, dynamic>{};
    raw.forEach((k, v) {
      final name = ProtocolValueNormalizer.nonEmptyString('$k');
      if (name == null || v == null) return;
      if (v is List) {
        final values = ProtocolValueNormalizer.stringList(v);
        if (values.isNotEmpty) result[name] = values;
      } else {
        final value = ProtocolValueNormalizer.nonEmptyString('$v');
        if (value != null) result[name] = value;
      }
    });
    return result.isEmpty ? null : result;
  }

  static Map<String, dynamic>? _normalizeXmux(Object? raw) {
    if (raw is! Map) return null;
    final flat = <String, dynamic>{};
    _mergeMap(flat, raw);
    final result = <String, dynamic>{};
    for (final key in _xhttpXmuxRangeKeys) {
      final value = flat[key];
      if (value is num) {
        result[key] = value.toInt().toString();
      } else if (value is List && value.length == 2) {
        final a = value[0];
        final b = value[1];
        if (a is num && b is num) result[key] = [a.toInt(), b.toInt()];
      } else if (value is Map) {
        final range = _stringOrRange(value);
        if (range != null) result[key] = range;
      } else if (value is String && value.trim().isNotEmpty) {
        result[key] = value.trim();
      }
    }
    final keepAlive = flat['h_keep_alive_period'];
    if (keepAlive is num) {
      result['h_keep_alive_period'] = keepAlive.toInt();
    } else if (keepAlive is String) {
      final parsed = int.tryParse(keepAlive.trim());
      if (parsed != null) result['h_keep_alive_period'] = parsed;
    }
    // В sing-box-lx (`v2ray-xhttp`) max_concurrency и max_connections взаимоисключаемы.
    if (_hasPositiveXmuxRange(result['max_concurrency']) &&
        _hasPositiveXmuxRange(result['max_connections'])) {
      result.remove('max_connections');
    }
    return result.isEmpty ? null : result;
  }

  static bool _hasPositiveXmuxRange(Object? raw) {
    if (raw == null) return false;
    if (raw is List && raw.length == 2) {
      final b = raw[1];
      return b is num && b > 0;
    }
    if (raw is String) {
      final parts = raw.split('-');
      final last = int.tryParse(parts.last.trim());
      return last != null && last > 0;
    }
    return false;
  }

  static String? _stringOrRange(Object? raw) {
    if (raw is num) return raw.toInt().toString();
    if (raw is Map) {
      final from = raw['from'];
      final to = raw['to'];
      if (from is num && to is num) return '${from.toInt()}-${to.toInt()}';
    }
    return ProtocolValueNormalizer.nonEmptyString(raw);
  }

  static bool _isTrue(Object? raw) =>
      raw == true ||
      raw == 1 ||
      (raw is String &&
          (raw.trim() == '1' || raw.trim().toLowerCase() == 'true'));
}
