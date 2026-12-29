/// Безопасная нормализация строковых значений, портов и длительностей
/// для конфигураций протоколов (sing-box / URI / JSON v2).
library;

/// Утилиты нормализации параметров VPN-протоколов.
abstract final class ProtocolValueNormalizer {
  static final RegExp _digitsOnly = RegExp(r'^\d+$');
  static final RegExp _goDuration =
      RegExp(r'^(\d+(?:\.\d+)?(?:ns|us|µs|μs|ms|s|m|h))+$');
  static final RegExp _rangePattern = RegExp(r'^(\d+)[-:]+(\d+)$');
  static final RegExp _httpHeaderName =
      RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$");
  static const Set<String> _quicCongestionControls = {
    'bbr',
    'bbr2',
    'cubic',
    'reno',
  };

  /// Безопасно возвращает непустую строку, не бросая [TypeError] на нестроковых значениях.
  static String? nonEmptyString(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Преобразует значение в Go-длительность (`30` / `'30'` → `'30s'`, `'45s'` → `'45s'`).
  ///
  /// Возвращает `null`, если значение некорректно или неположительно.
  static String? duration(Object? raw) {
    if (raw is int) {
      return raw > 0 ? '${raw}s' : null;
    }
    if (raw is double) {
      if (!raw.isFinite || raw <= 0) return null;
      final rounded = raw.round();
      return rounded > 0 ? '${rounded}s' : null;
    }
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (_digitsOnly.hasMatch(trimmed)) {
      final seconds = int.tryParse(trimmed);
      return (seconds != null && seconds > 0) ? '${seconds}s' : null;
    }
    return _goDuration.hasMatch(trimmed) ? trimmed : null;
  }

  /// Разбирает [raw] (`List` или строку через запятую) в список непустых строк.
  static List<String> stringList(Object? raw) {
    if (raw is List) {
      return [
        for (final item in raw)
          if (item != null && item.toString().trim().isNotEmpty)
            item.toString().trim(),
      ];
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return [
        for (final part in raw.split(','))
          if (part.trim().isNotEmpty) part.trim(),
      ];
    }
    return const <String>[];
  }

  static const Set<String> _networkTypes = {'tcp', 'udp'};

  /// Нормализует `network`/`network_list` ядра (`tcp`/`udp`).
  ///
  /// Возвращает строку для одного значения, список для нескольких и `null`,
  /// если список пуст или содержит неизвестную сеть.
  static Object? networkList(Object? raw) {
    final values = [
      for (final value in stringList(raw)) value.toLowerCase(),
    ];
    if (values.isEmpty) return null;
    if (values.any((value) => !_networkTypes.contains(value))) return null;
    return values.length == 1 ? values.first : values;
  }

  /// Нормализует диапазоны портов для Hysteria 2 `server_ports` (`a-b` → `a:b`, `p` → `p:p`)
  /// с проверкой границ `1 <= start <= end <= 65535`.
  static List<String> serverPorts(Object? raw) {
    final tokens = stringList(raw);
    final result = <String>[];
    for (final token in tokens) {
      if (_digitsOnly.hasMatch(token)) {
        final port = int.tryParse(token);
        if (port != null && port >= 1 && port <= 65535) {
          result.add('$port:$port');
        }
        continue;
      }
      final match = _rangePattern.firstMatch(token);
      if (match == null) continue;
      final start = int.tryParse(match.group(1)!);
      final end = int.tryParse(match.group(2)!);
      if (start != null &&
          end != null &&
          start >= 1 &&
          end <= 65535 &&
          start <= end) {
        result.add('$start:$end');
      }
    }
    return result;
  }

  /// Включает ли NaiveProxy UDP-over-TCP и какую версию протокола использовать.
  ///
  /// Принимает bool, флаг `true`/`1` из ссылок и объект
  /// `{"enabled": true, "version": 1}` из sing-box JSON. `null` — выключено
  /// или значение некорректно; версия по умолчанию — 2, как у ядра.
  static Object? naiveUdpOverTcp(Object? raw, {Object? version}) {
    var enabled = false;
    Object? ownVersion;
    if (raw is bool) {
      enabled = raw;
    } else if (raw is num) {
      enabled = raw != 0;
    } else if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      enabled =
          const {'1', '2', 'true', 'yes', 'on', 'enabled'}.contains(normalized);
      if (normalized == 'v1' || normalized == 'v2') {
        enabled = true;
        ownVersion = normalized.substring(1);
      }
    } else if (raw is Map) {
      enabled = _truthyFlag(raw['enabled']);
      ownVersion = raw['version'];
    } else {
      return null;
    }
    if (!enabled) return null;
    final selected = version != null
        ? _uotVersion(version)
        : ownVersion != null
            ? _uotVersion(ownVersion)
            : 2;
    if (selected == null) return null;
    return selected == 1
        ? <String, dynamic>{'enabled': true, 'version': 1}
        : true;
  }

  /// Допустимый алгоритм управления перегрузкой QUIC для NaiveProxy.
  ///
  /// Ядро отвергает весь конфиг на неизвестном значении, поэтому такое
  /// необязательное поле безопаснее отбросить.
  static String? naiveQuicCongestionControl(Object? raw) {
    final normalized = nonEmptyString(raw)?.toLowerCase();
    if (normalized == null || !_quicCongestionControls.contains(normalized)) {
      return null;
    }
    return normalized;
  }

  /// Нормализует дополнительные HTTP-заголовки NaiveProxy.
  ///
  /// Строка — de-facto формат URI `extra-headers` (`Header: value\r\n...`).
  /// Map — `extra_headers` из sing-box JSON; значение может быть строкой или
  /// списком строк. Пары с недопустимым именем/переводом строки отбрасываются,
  /// чтобы заголовок не мог сломать запрос или весь конфиг.
  static Map<String, dynamic>? httpHeaders(Object? raw) {
    final result = <String, dynamic>{};
    if (raw is String) {
      for (final line in raw.split(RegExp(r'\r?\n'))) {
        final colon = line.indexOf(':');
        if (colon <= 0) continue;
        _putHttpHeader(
          result,
          line.substring(0, colon).trim(),
          line.substring(colon + 1).trim(),
        );
      }
    } else if (raw is Map) {
      raw.forEach((key, value) {
        if (key is String) _putHttpHeader(result, key, value);
      });
    }
    return result.isEmpty ? null : Map<String, dynamic>.unmodifiable(result);
  }

  static bool _truthyFlag(Object? raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is! String) return false;
    return const {'1', '2', 'true', 'yes', 'on', 'enabled'}
        .contains(raw.trim().toLowerCase());
  }

  static int? _uotVersion(Object? raw) {
    final int? version;
    if (raw is num) {
      version = raw == 1 || raw == 2 ? raw.toInt() : null;
    } else if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      version = int.tryParse(
        normalized.startsWith('v') ? normalized.substring(1) : normalized,
      );
    } else {
      version = null;
    }
    return version == 1 || version == 2 ? version : null;
  }

  static void _putHttpHeader(
    Map<String, dynamic> target,
    String rawName,
    Object? rawValue,
  ) {
    final name = rawName.trim();
    if (!_httpHeaderName.hasMatch(name)) return;
    // Cronet сам добавляет случайный Padding; переопределение из подписки
    // отключило бы штатную защиту от анализа трафика.
    if (name.toLowerCase() == 'padding') return;
    if (rawValue is String) {
      if (_validHttpHeaderValue(rawValue)) target[name] = rawValue;
      return;
    }
    if (rawValue is! List || rawValue.isEmpty) return;
    final values = <String>[];
    for (final item in rawValue) {
      if (item is! String || !_validHttpHeaderValue(item)) return;
      values.add(item);
    }
    target[name] = List<String>.unmodifiable(values);
  }

  static bool _validHttpHeaderValue(String value) =>
      !value.contains('\r') && !value.contains('\n') && !value.contains('\x00');
}
