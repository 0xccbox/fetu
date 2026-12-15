/// Лексический разбор секции `proxies:` из Clash/Mihomo YAML без внешних пакетов.
///
/// Выделен из [PanelYamlSubscriptionParser] для соблюдения SRP и лимита 500 строк.
library;

/// Читает список прокси-карт из секции `proxies:` Clash/Mihomo YAML.
abstract final class PanelYamlProxiesReader {
  const PanelYamlProxiesReader._();

  static final RegExp _proxiesHeader = RegExp(r'^proxies\s*:\s*(?:#.*)?$');
  static final RegExp _unpaddedInt = RegExp(r'^(?:0|[1-9]\d{0,9})$');

  /// Возвращает разобранные записи `proxies:`, либо `null`, если секции нет.
  static List<Map<String, dynamic>>? tryReadProxies(String raw) {
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    final startIdx = _findProxiesSection(lines);
    if (startIdx < 0) return null;
    return _parseProxiesBlock(lines, startIdx + 1);
  }

  static int _findProxiesSection(List<String> lines) {
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trimLeft() != line) continue;
      if (_proxiesHeader.hasMatch(line.trim())) return i;
    }
    return -1;
  }

  static List<Map<String, dynamic>> _parseProxiesBlock(
    List<String> lines,
    int fromIndex,
  ) {
    final result = <Map<String, dynamic>>[];
    Map<String, dynamic>? current;
    var baseIndent = -1;
    final nestedStack = <(int indent, Map<String, dynamic> map)>[];
    String? activeListKey;
    Map<String, dynamic>? activeListParent;
    var activeListIndent = -1;

    void flushCurrent() {
      final entry = current;
      if (entry != null && entry.isNotEmpty) result.add(entry);
      current = null;
      nestedStack.clear();
      activeListKey = null;
      activeListParent = null;
    }

    for (var i = fromIndex; i < lines.length; i++) {
      final rawLine = lines[i];
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final indent = rawLine.length - rawLine.trimLeft().length;
      if (indent == 0 && !trimmed.startsWith('-')) break;

      if (trimmed.startsWith('- ') || trimmed == '-') {
        final listParent = activeListParent;
        final listKey = activeListKey;
        if (listParent != null &&
            listKey != null &&
            (indent > activeListIndent ||
                (indent == activeListIndent && indent != baseIndent))) {
          final itemText = stripComment(trimmed.substring(1).trim());
          final itemValue = parseScalar(itemText);
          final list = (listParent[listKey] as List<dynamic>? ?? <dynamic>[]);
          list.add(itemValue);
          listParent[listKey] = list;
          continue;
        }
        if (baseIndent < 0) baseIndent = indent;
        if (indent == baseIndent) {
          flushCurrent();
          activeListKey = null;
          final rawAfterDash = trimmed.substring(1).trim();
          final flowCandidate = stripComment(rawAfterDash).trim();
          if (flowCandidate.startsWith('{') && flowCandidate.endsWith('}')) {
            final flow = _parseFlowMap(flowCandidate);
            if (flow.isNotEmpty) result.add(flow);
            continue;
          }
          final entry = <String, dynamic>{};
          current = entry;
          nestedStack.add((indent + 2, entry));
          if (rawAfterDash.isNotEmpty) {
            _assignKeyValue(rawAfterDash, entry, indent + 2, (k, parent, ind) {
              activeListKey = k;
              activeListParent = parent;
              activeListIndent = ind;
            });
          }
          continue;
        }
      }

      if (current == null) continue;
      while (nestedStack.length > 1 && indent < nestedStack.last.$1) {
        nestedStack.removeLast();
      }
      final target = nestedStack.last.$2;
      final colonIdx = _findKeyColon(trimmed);
      if (colonIdx <= 0) continue;
      final key = _unquote(trimmed.substring(0, colonIdx).trim());
      final rest = trimmed.substring(colonIdx + 1).trim();
      activeListKey = null;
      activeListParent = null;

      if (rest.isEmpty || stripComment(rest).trim().isEmpty) {
        final next = _peekNextLine(lines, i + 1);
        if (next != null && next.trimmed.startsWith('-')) {
          target[key] = <dynamic>[];
          activeListKey = key;
          activeListParent = target;
          activeListIndent = indent;
        } else {
          final child = <String, dynamic>{};
          target[key] = child;
          nestedStack.add((indent + 1, child));
        }
      } else {
        target[key] = _parseScalarOrInline(rest, key: key);
      }
    }
    flushCurrent();
    return result;
  }

  static void _assignKeyValue(
    String pair,
    Map<String, dynamic> target,
    int indent,
    void Function(String, Map<String, dynamic>, int) onEmpty,
  ) {
    final colonIdx = _findKeyColon(pair);
    if (colonIdx <= 0) return;
    final key = _unquote(pair.substring(0, colonIdx).trim());
    final rest = pair.substring(colonIdx + 1).trim();
    if (rest.isEmpty || stripComment(rest).trim().isEmpty) {
      onEmpty(key, target, indent);
    } else {
      target[key] = _parseScalarOrInline(rest, key: key);
    }
  }

  static ({int indent, String trimmed})? _peekNextLine(
    List<String> lines,
    int start,
  ) {
    for (var i = start; i < lines.length; i++) {
      final t = lines[i].trim();
      if (t.isEmpty || t.startsWith('#')) continue;
      return (indent: lines[i].length - lines[i].trimLeft().length, trimmed: t);
    }
    return null;
  }

  static int _findKeyColon(String line) {
    var inSingle = false;
    var inDouble = false;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == "'" && !inDouble) {
        inSingle = !inSingle;
      } else if (c == '"' && !inSingle) {
        inDouble = !inDouble;
      } else if (c == ':' && !inSingle && !inDouble) {
        if (i + 1 == line.length || line[i + 1] == ' ') return i;
      }
    }
    return -1;
  }

  static Map<String, dynamic> _parseFlowMap(String raw) {
    final inner = raw.substring(1, raw.length - 1);
    final parts = _splitFlowComma(inner);
    final result = <String, dynamic>{};
    for (final part in parts) {
      final colonIdx = _findKeyColon(part);
      if (colonIdx <= 0) continue;
      final key = _unquote(part.substring(0, colonIdx).trim());
      final val = part.substring(colonIdx + 1).trim();
      result[key] = _parseScalarOrInline(val, key: key);
    }
    return result;
  }

  static List<String> _splitFlowComma(String text) {
    final result = <String>[];
    final buf = StringBuffer();
    var depthBrace = 0;
    var depthBracket = 0;
    var inSingle = false;
    var inDouble = false;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (c == "'" && !inDouble) {
        inSingle = !inSingle;
      } else if (c == '"' && !inSingle) {
        inDouble = !inDouble;
      } else if (!inSingle && !inDouble) {
        if (c == '{') depthBrace++;
        if (c == '}') depthBrace--;
        if (c == '[') depthBracket++;
        if (c == ']') depthBracket--;
        if (c == ',' && depthBrace == 0 && depthBracket == 0) {
          result.add(buf.toString().trim());
          buf.clear();
          continue;
        }
      }
      buf.write(c);
    }
    final tail = buf.toString().trim();
    if (tail.isNotEmpty) result.add(tail);
    return result;
  }

  static dynamic _parseScalarOrInline(String raw, {required String key}) {
    final cleaned = raw.trim();
    final isQuoted = (cleaned.startsWith('"') || cleaned.startsWith("'"));
    final trimmed =
        (key == 'name' && !isQuoted) ? cleaned : stripComment(cleaned).trim();
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      return _parseFlowMap(trimmed);
    }
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      final inner = trimmed.substring(1, trimmed.length - 1);
      return [
        for (final item in _splitFlowComma(inner))
          if (item.isNotEmpty) parseScalar(item),
      ];
    }
    return parseScalar(trimmed);
  }

  /// Разбирает скаляр YAML, не преобразуя значения с ведущим нулём (`01`) в int.
  static dynamic parseScalar(String raw) {
    final trimmed = raw.trim();
    if ((trimmed.startsWith('"') && trimmed.endsWith('"')) ||
        (trimmed.startsWith("'") && trimmed.endsWith("'"))) {
      return _unquote(trimmed);
    }
    final lower = trimmed.toLowerCase();
    if (lower == 'true') return true;
    if (lower == 'false') return false;
    if (lower == 'null' || lower == '~') return null;
    if (_unpaddedInt.hasMatch(trimmed)) {
      return int.tryParse(trimmed) ?? trimmed;
    }
    return trimmed;
  }

  static String _unquote(String s) {
    if (s.length >= 2 && s.startsWith('"') && s.endsWith('"')) {
      return s
          .substring(1, s.length - 1)
          .replaceAll(r'\"', '"')
          .replaceAll(r'\\', '\\');
    }
    if (s.length >= 2 && s.startsWith("'") && s.endsWith("'")) {
      return s.substring(1, s.length - 1).replaceAll("''", "'");
    }
    return s;
  }

  /// Удаляет хвостовой комментарий YAML (` # ...`), не затрагивая кавычки.
  static String stripComment(String raw) {
    var inSingle = false;
    var inDouble = false;
    for (var i = 0; i < raw.length; i++) {
      final c = raw[i];
      if (c == "'" && !inDouble) {
        inSingle = !inSingle;
      } else if (c == '"' && !inSingle) {
        inDouble = !inDouble;
      } else if (c == '#' &&
          !inSingle &&
          !inDouble &&
          i > 0 &&
          raw[i - 1] == ' ') {
        return raw.substring(0, i);
      }
    }
    return raw;
  }
}
