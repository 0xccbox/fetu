/// Сборка блока `transport` sing-box-lx (ws/grpc/http/httpupgrade/xhttp).
library;

import 'dart:convert';

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/node_channel.dart';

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
    'session_key',
    'seq_key',
    'uplink_data_key',
    'uplink_http_method',
    'x_padding_key',
    'x_padding_header',
  ];

  static const List<String> _xhttpRangeKeys = [
    'x_padding_bytes',
    'uplink_chunk_size',
    'sc_max_each_post_bytes',
    'sc_min_posts_interval_ms',
  ];

  static final RegExp _rangeStringPattern = RegExp(r'^(\d+)\s*-\s*(\d+)$');
  static final RegExp _httpMethodPattern = RegExp(r'^[A-Za-z]+$');
  static final RegExp _headerNamePattern =
      RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$");
  static const int _maxRangeValue = 0x7FFFFFFF;
  static const int _maxKeepAlivePeriod = 0x7FFFFFFF;
  static const Map<String, int> _sessionTableSizes = {
    'ALPHABET': 26,
    'Alphabet': 52,
    'BASE36': 36,
    'Base62': 62,
    'HEX': 16,
    'alphabet': 26,
    'base36': 36,
    'hex': 16,
    'number': 10,
  };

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
    final mapped = NodeChannelKey.normalizeTransport(
      ProtocolValueNormalizer.nonEmptyString(config['transport']),
    );
    if (mapped == null || mapped == 'tcp') return null;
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
    final sessionPlacement = _oneOf(merged['session_placement'], const {
      'path',
      'query',
      'header',
      'cookie',
    });
    final seqPlacement = _oneOf(merged['seq_placement'], const {
      'path',
      'query',
      'header',
      'cookie',
    });
    final rawUplinkPlacement = _oneOf(merged['uplink_data_placement'], const {
      'body',
      'auto',
      'header',
      'cookie',
    });
    final uplinkPlacement =
        (rawUplinkPlacement == 'header' || rawUplinkPlacement == 'cookie') &&
                mode != 'packet-up'
            ? null
            : rawUplinkPlacement;
    final xPaddingPlacement = _oneOf(merged['x_padding_placement'], const {
      'cookie',
      'header',
      'query',
      'queryInHeader',
    });
    final xPaddingMethod = _oneOf(merged['x_padding_method'], const {
      'repeat-x',
      'tokenish',
    });
    final sessionTable =
        ProtocolValueNormalizer.nonEmptyString(merged['session_table']);
    final sessionLength = _stringOrRange(merged['session_length']);
    final sessionId = sessionTable != null &&
            sessionLength != null &&
            _isValidSessionId(sessionTable, sessionLength)
        ? (sessionTable, sessionLength)
        : null;

    return {
      'type': 'xhttp',
      if (hosts.isNotEmpty) 'host': hosts.first,
      if (path != null) 'path': path,
      if (mode != null) 'mode': mode,
      if (headers != null && headers.isNotEmpty) 'headers': headers,
      if (_isTrue(merged['no_grpc_header'])) 'no_grpc_header': true,
      if (_isTrue(merged['x_padding_obfs_mode'])) 'x_padding_obfs_mode': true,
      if (sessionPlacement != null) 'session_placement': sessionPlacement,
      if (seqPlacement != null) 'seq_placement': seqPlacement,
      if (sessionId != null) ...{
        'session_table': sessionId.$1,
        'session_length': sessionId.$2,
      },
      if (uplinkPlacement != null) 'uplink_data_placement': uplinkPlacement,
      if (xPaddingPlacement != null) 'x_padding_placement': xPaddingPlacement,
      if (xPaddingMethod != null) 'x_padding_method': xPaddingMethod,
      for (final key in _xhttpRangeKeys)
        if (_stringOrRange(merged[key]) case final val?) key: val,
      for (final key in _xhttpStringKeys)
        if (_normalizeXhttpString(key, merged[key]) case final val?) key: val,
      if (xmux != null && xmux.isNotEmpty) 'xmux': xmux,
    };
  }

  static String? _oneOf(Object? raw, Set<String> allowed) {
    final value = ProtocolValueNormalizer.nonEmptyString(raw);
    if (value == null || !allowed.contains(value)) return null;
    return value;
  }

  static String? _normalizeXhttpString(String key, Object? raw) {
    final value = ProtocolValueNormalizer.nonEmptyString(raw);
    if (value == null) return null;
    if (key == 'uplink_http_method') {
      if (!_httpMethodPattern.hasMatch(value)) return null;
      return value.toUpperCase();
    }
    return value;
  }

  static bool _isAscii(String value) {
    for (final unit in value.codeUnits) {
      if (unit > 0x7F) return false;
    }
    return true;
  }

  static bool _isValidSessionId(String table, String lengthRange) {
    if (!_isAscii(table)) return false;
    final minLength = int.tryParse(lengthRange.split('-').first);
    if (minLength == null || minLength <= 0) return false;
    final alphabetSize = _sessionTableSizes[table] ?? table.length;
    if (alphabetSize <= 1) return false;
    const minSpace = 0x80000000;
    var space = 1;
    for (var i = 0; i < minLength; i++) {
      space *= alphabetSize;
      if (space >= minSpace) return true;
    }
    return space >= minSpace;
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
      if (name == null || !_headerNamePattern.hasMatch(name) || v == null) {
        return;
      }
      if (v is List) {
        final values = <String>[];
        for (final item in v) {
          if (item == null) continue;
          final rawValue = '$item';
          if (!_validHeaderValue(rawValue)) return;
          final value = rawValue.trim();
          if (value.isNotEmpty) values.add(value);
        }
        if (values.isNotEmpty) result[name] = values;
      } else {
        final rawValue = '$v';
        if (!_validHeaderValue(rawValue)) return;
        final value = rawValue.trim();
        if (value.isNotEmpty) result[name] = value;
      }
    });
    return result.isEmpty ? null : result;
  }

  static bool _validHeaderValue(String value) =>
      !value.contains('\r') && !value.contains('\n') && !value.contains('\x00');

  static Map<String, dynamic>? _normalizeXmux(Object? raw) {
    if (raw is! Map) return null;
    final flat = <String, dynamic>{};
    _mergeMap(flat, raw);
    final result = <String, dynamic>{};
    for (final key in _xhttpXmuxRangeKeys) {
      final value = flat[key];
      if (value is List && value.length == 2) {
        final a = value[0];
        final b = value[1];
        if (a is num && b is num) {
          final pair = _normalizedPair(a, b);
          if (pair != null) result[key] = [pair.$1, pair.$2];
        }
      } else {
        final range = _stringOrRange(value);
        if (range != null) result[key] = range;
      }
    }
    final keepAlive = flat['h_keep_alive_period'];
    if (keepAlive is num) {
      if (keepAlive.isFinite &&
          keepAlive >= -_maxKeepAlivePeriod &&
          keepAlive <= _maxKeepAlivePeriod &&
          keepAlive == keepAlive.toInt()) {
        result['h_keep_alive_period'] = keepAlive.toInt();
      }
    } else if (keepAlive is String) {
      final parsed = int.tryParse(keepAlive.trim());
      if (parsed != null &&
          parsed >= -_maxKeepAlivePeriod &&
          parsed <= _maxKeepAlivePeriod) {
        result['h_keep_alive_period'] = parsed;
      }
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
    if (raw is num) {
      if (!raw.isFinite || raw < 0 || raw > _maxRangeValue) return null;
      if (raw != raw.toInt()) return null;
      return _formatSingle(raw.toInt());
    }
    if (raw is Map) {
      final from = raw['from'];
      final to = raw['to'];
      if (from is num && to is num) {
        final pair = _normalizedPair(from, to);
        return pair == null ? null : '${pair.$1}-${pair.$2}';
      }
      return null;
    }
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final match = _rangeStringPattern.firstMatch(trimmed);
    if (match != null) {
      final start = int.tryParse(match.group(1)!);
      final end = int.tryParse(match.group(2)!);
      if (start == null || end == null) return null;
      return _formatPair(start, end);
    }
    final single = int.tryParse(trimmed);
    if (single == null) return null;
    return _formatSingle(single);
  }

  static String? _formatSingle(int value) {
    if (value < 0 || value > _maxRangeValue) return null;
    return '$value';
  }

  static String? _formatPair(int start, int end) {
    final pair = _normalizedIntPair(start, end);
    return pair == null ? null : '${pair.$1}-${pair.$2}';
  }

  static (int, int)? _normalizedPair(num a, num b) {
    if (!a.isFinite || !b.isFinite) return null;
    if (a < 0 ||
        b < 0 ||
        a > _maxRangeValue ||
        b > _maxRangeValue ||
        a != a.toInt() ||
        b != b.toInt()) {
      return null;
    }
    return _normalizedIntPair(a.toInt(), b.toInt());
  }

  static (int, int)? _normalizedIntPair(int start, int end) {
    if (start < 0 || end < 0) return null;
    if (start > _maxRangeValue || end > _maxRangeValue) return null;
    return start <= end ? (start, end) : (end, start);
  }

  static bool _isTrue(Object? raw) =>
      raw == true ||
      raw == 1 ||
      (raw is String &&
          (raw.trim() == '1' || raw.trim().toLowerCase() == 'true'));
}
