/// Разбор и сопоставление IP-адресов и CIDR для правил маршрутизации.
///
/// Чистые функции без сети и платформенных зависимостей: используются
/// диагностикой маршрута (`RouteChecker`) и сортировкой правил.
library;

import 'dart:io' show InternetAddress, InternetAddressType;
import 'dart:typed_data' show Uint8List;

/// Утилиты IP/CIDR: нормализация, вхождение в подсеть, приватные диапазоны.
abstract final class IpMatcher {
  static const List<String> _privateV4 = <String>[
    '0.0.0.0/8',
    '10.0.0.0/8',
    '100.64.0.0/10',
    '127.0.0.0/8',
    '169.254.0.0/16',
    '172.16.0.0/12',
    '192.168.0.0/16',
  ];

  static const List<String> _privateV6 = <String>[
    '::/128',
    '::1/128',
    'fc00::/7',
    'fe80::/10',
  ];

  /// Разбирает IP-адрес из пользовательского ввода для проверки маршрута.
  ///
  /// Поддерживает `1.2.3.4`, `1.2.3.4:443`, `[2001:db8::1]:443`,
  /// `https://192.168.1.1:8080/path` и `2001:db8::1`. CIDR-нотацию
  /// возвращает как `null`: это описание сети, а не конкретного адреса.
  static InternetAddress? parseAddressInput(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.contains('://') && trimmed.contains('/')) return null;
    final host = extractHost(trimmed);
    if (host == null) return null;
    return InternetAddress.tryParse(host);
  }

  /// Нормализует IP или CIDR для правила `ip_cidr`; `null`, если ввод не IP.
  static String? normalizeRuleValue(String rawInput) {
    final value = rawInput.trim();
    if (value.isEmpty) return null;
    if (value.contains('://')) {
      final host = extractHost(value);
      final address = host == null ? null : InternetAddress.tryParse(host);
      return address?.address;
    }
    if (value.contains('/')) {
      final parts = value.split('/');
      if (parts.length != 2) return null;
      final address = InternetAddress.tryParse(parts[0].trim());
      final prefix = int.tryParse(parts[1].trim());
      if (address == null || prefix == null) return null;
      final maxBits = _bitsFor(address);
      if (prefix < 0 || prefix > maxBits) return null;
      return '${address.address}/$prefix';
    }
    final host = extractHost(value);
    final address = host == null ? null : InternetAddress.tryParse(host);
    return address?.address;
  }

  /// Извлекает хост из URL, `host:port`, `[IPv6]:port` или голого адреса.
  static String? extractHost(String rawInput) {
    var value = rawInput.trim();
    if (value.isEmpty) return null;
    if (value.contains('://')) {
      final uri = Uri.tryParse(value);
      if (uri == null || uri.host.trim().isEmpty) return null;
      return _stripBrackets(uri.host);
    }
    for (final separator in const <String>['/', '?', '#']) {
      final index = value.indexOf(separator);
      if (index != -1) value = value.substring(0, index);
    }
    final at = value.lastIndexOf('@');
    if (at != -1) value = value.substring(at + 1);
    if (value.startsWith('[')) {
      final close = value.indexOf(']');
      if (close <= 1) return null;
      return value.substring(1, close);
    }
    final colonCount = ':'.allMatches(value).length;
    if (colonCount == 1 && value.contains('.')) {
      value = value.substring(0, value.indexOf(':'));
    }
    return value.trim();
  }

  /// Входит ли IP-адрес [ip] в подсеть [cidr] (`10.0.0.0/8` или точный IP).
  static bool matchesCidr(String ip, String cidr) {
    final address = InternetAddress.tryParse(ip.trim());
    if (address == null) return false;
    return matchesCidrAddress(address, cidr);
  }

  /// Входит ли уже разобранный [address] в подсеть [cidr].
  static bool matchesCidrAddress(InternetAddress address, String cidr) {
    final parsed = _parseCidr(cidr);
    if (parsed == null || parsed.address.type != address.type) return false;
    final source = address.rawAddress;
    final network = parsed.address.rawAddress;
    final fullBytes = parsed.prefix ~/ 8;
    for (var i = 0; i < fullBytes; i++) {
      if (source[i] != network[i]) return false;
    }
    final remainder = parsed.prefix % 8;
    if (remainder == 0) return true;
    final mask = (0xff << (8 - remainder)) & 0xff;
    return (source[fullBytes] & mask) == (network[fullBytes] & mask);
  }

  /// Содержит ли подсеть [broader] всю подсеть [narrower] (включая равенство).
  static bool cidrContainsCidr(String broader, String narrower) {
    final outer = _parseCidr(broader);
    final inner = _parseCidr(narrower);
    if (outer == null || inner == null) return false;
    if (outer.address.type != inner.address.type) return false;
    if (outer.prefix > inner.prefix) return false;
    return matchesCidrAddress(
      inner.address,
      '${outer.address.address}/${outer.prefix}',
    );
  }

  /// Содержит ли подсеть [broader] подсеть [narrower] строго шире
  /// (равные CIDR не считаются более широкими).
  static bool cidrStrictlyContainsCidr(String broader, String narrower) {
    final outer = _parseCidr(broader);
    final inner = _parseCidr(narrower);
    if (outer == null || inner == null) return false;
    if (outer.address.type != inner.address.type) return false;
    if (outer.prefix >= inner.prefix) return false;
    return matchesCidrAddress(
      inner.address,
      '${outer.address.address}/${outer.prefix}',
    );
  }

  /// Совпадают ли две CIDR-записи с точностью до канонической формы.
  static bool cidrEquals(String a, String b) {
    final left = _parseCidr(a);
    final right = _parseCidr(b);
    if (left == null || right == null) return false;
    if (left.address.type != right.address.type) return false;
    if (left.prefix != right.prefix) return false;
    return matchesCidrAddress(
      right.address,
      '${left.address.address}/${left.prefix}',
    );
  }

  /// Групповой (multicast) адрес: ядро всегда отклоняет такой трафик.
  static bool isMulticast(InternetAddress address) {
    if (address.type == InternetAddressType.IPv4) {
      return matchesCidrAddress(address, '224.0.0.0/4');
    }
    return matchesCidrAddress(address, 'ff00::/8');
  }

  /// Приватный или служебный адрес (LAN, loopback, link-local, ULA, CGNAT).
  static bool isPrivate(InternetAddress address) {
    if (address.type == InternetAddressType.IPv4) {
      return _matchesAny(address, _privateV4);
    }
    final raw = address.rawAddress;
    if (raw.length == 16) {
      final mapped = _ipv4Mapped(raw);
      if (mapped != null) {
        return _matchesAny(
          InternetAddress.fromRawAddress(
            mapped,
            type: InternetAddressType.IPv4,
          ),
          _privateV4,
        );
      }
    }
    return _matchesAny(address, _privateV6);
  }

  static bool _matchesAny(InternetAddress address, List<String> cidrs) {
    for (final cidr in cidrs) {
      if (matchesCidrAddress(address, cidr)) return true;
    }
    return false;
  }

  static Uint8List? _ipv4Mapped(Uint8List raw) {
    for (var i = 0; i < 10; i++) {
      if (raw[i] != 0) return null;
    }
    if (raw[10] != 0xff || raw[11] != 0xff) return null;
    return Uint8List.fromList(raw.sublist(12, 16));
  }

  static int _bitsFor(InternetAddress address) =>
      address.type == InternetAddressType.IPv4 ? 32 : 128;

  static ({InternetAddress address, int prefix})? _parseCidr(String raw) {
    final parts = raw.trim().split('/');
    if (parts.length > 2 || parts.first.trim().isEmpty) return null;
    final address = InternetAddress.tryParse(parts.first.trim());
    if (address == null) return null;
    final maxBits = _bitsFor(address);
    final prefix = parts.length == 1 ? maxBits : int.tryParse(parts[1].trim());
    if (prefix == null || prefix < 0 || prefix > maxBits) return null;
    return (address: address, prefix: prefix);
  }

  static String _stripBrackets(String value) {
    final trimmed = value.trim();
    if (trimmed.startsWith('[') &&
        trimmed.endsWith(']') &&
        trimmed.length > 2) {
      return trimmed.substring(1, trimmed.length - 1);
    }
    return trimmed;
  }
}
