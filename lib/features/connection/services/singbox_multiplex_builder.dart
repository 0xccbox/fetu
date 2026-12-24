/// Сборка секции `multiplex` из параметров подписки для sing-box-lx.
library;

import '../../../core/utils/protocol_value_normalizer.dart';

/// Нормализует mux-настройки (`multiplex`/`mux`) в формат sing-box.
abstract final class SingBoxMultiplexBuilder {
  const SingBoxMultiplexBuilder._();

  static const Set<String> _protocols = {'h2mux', 'smux', 'yamux'};

  /// Возвращает секцию `multiplex` или `null`, если mux выключен/не задан.
  static Map<String, dynamic>? build(Map<String, dynamic> c) {
    final raw = c['multiplex'] ?? c['mux'];
    if (raw == null || raw == false) return null;
    if (raw == true) return {'enabled': true};
    if (raw is String) {
      final protocol = _protocol(raw);
      return protocol == null ? null : {'enabled': true, 'protocol': protocol};
    }
    if (raw is! Map) return null;
    final enabled = raw['enabled'] ?? raw['enable'];
    if (enabled == false || enabled == 0 || enabled == 'false') return null;
    final result = <String, dynamic>{'enabled': true};
    final protocol = _protocol(
      raw['protocol'] ?? raw['type'] ?? raw['mode'],
    );
    if (protocol != null) result['protocol'] = protocol;
    final maxConnections = _positiveInt(
      raw['max_connections'] ?? raw['maxConnections'] ?? raw['max-connections'],
    );
    if (maxConnections != null) result['max_connections'] = maxConnections;
    final minStreams = _positiveInt(
      raw['min_streams'] ?? raw['minStreams'] ?? raw['min-streams'],
    );
    if (minStreams != null) result['min_streams'] = minStreams;
    final maxStreams = _positiveInt(
      raw['max_streams'] ?? raw['maxStreams'] ?? raw['max-streams'],
    );
    if (maxStreams != null) result['max_streams'] = maxStreams;
    final padding = _bool(raw['padding']);
    if (padding != null) result['padding'] = padding;
    return result;
  }

  static String? _protocol(Object? raw) {
    final value = ProtocolValueNormalizer.nonEmptyString(raw)?.toLowerCase();
    if (value == null) return null;
    return _protocols.contains(value) ? value : null;
  }

  static int? _positiveInt(Object? raw) {
    final value = raw is num
        ? raw.toInt()
        : (raw is String ? int.tryParse(raw.trim()) : null);
    return value != null && value > 0 ? value : null;
  }

  static bool? _bool(Object? raw) {
    if (raw is bool) return raw;
    if (raw == 1 || raw == 0) return raw == 1;
    if (raw is String) {
      final value = raw.trim().toLowerCase();
      if (value == 'true' || value == '1') return true;
      if (value == 'false' || value == '0') return false;
    }
    return null;
  }
}
