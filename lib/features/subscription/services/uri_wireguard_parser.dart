/// Разбор URI-ссылок `wireguard://`, `wg://`, `awg://` и `amneziawg://`.
library;

import 'dart:convert';

import '../models/subscription_node.dart';
import 'uri_extra_protocol_parsers.dart';
import 'uri_node_merger.dart';
import 'uri_parse_utils.dart';

/// Разбор WireGuard и AmneziaWG 2.0 / 3.x URI-ссылок с поддержкой AWG CPS и диапазонов.
class UriWireGuardParser {
  const UriWireGuardParser._();

  static const int _wireGuardPriority = 2;
  static const int _amneziaWgPriority = 1;
  static const int _defaultPort = 51820;
  static const int _keyBytes = 32;

  static const List<String> _intKeys = [
    'jc',
    'jmin',
    'jmax',
    's1',
    's2',
    's3',
    's4',
    'listen_port',
    'workers',
  ];

  static const List<String> _rangeKeys = [
    'h1',
    'h2',
    'h3',
    'h4',
    'content_padding_addition',
    'rekey_after_time',
    'rekey_timeout',
    'reject_after_time',
    'keepalive_timeout',
    'max_handshake_attempts',
  ];

  static const List<String> _stringKeys = [
    'i1',
    'i2',
    'i3',
    'i4',
    'i5',
    'id',
    'ip',
    'ib',
  ];

  static const List<String> _boolKeys = [
    'random_trailers',
    'disable_cookies',
  ];

  /// Разбирает `wireguard://`, `wg://`, `awg://` и `amneziawg://` в [SubscriptionNode].
  static SubscriptionNode? parse(String line) {
    final lower = line.toLowerCase();
    final isExplicitAwg =
        lower.startsWith('awg://') || lower.startsWith('amneziawg://');
    final schemeEnd = line.indexOf('://');
    if (schemeEnd <= 0) return null;
    var body = line.substring(schemeEnd + 3);
    var fragment = '';
    final hashIdx = body.indexOf('#');
    if (hashIdx >= 0) {
      fragment = UriParseUtils.safeDecode(body.substring(hashIdx + 1)).trim();
      body = body.substring(0, hashIdx);
    }
    var query = '';
    final queryIdx = body.indexOf('?');
    if (queryIdx >= 0) {
      query = body.substring(queryIdx + 1);
      body = body.substring(0, queryIdx);
    }
    final at = body.lastIndexOf('@');
    if (at <= 0) return null;

    final privateKey =
        _normalizeKey(UriParseUtils.safeDecode(body.substring(0, at)));
    var hostPort = body.substring(at + 1);
    if (hostPort.endsWith('/')) {
      hostPort = hostPort.substring(0, hostPort.length - 1);
    }
    final (String, int)? parsed;
    if (hostPort.startsWith('[')) {
      final close = hostPort.indexOf(']');
      if (close < 0) return null;
      final bracketed = hostPort.substring(0, close + 1);
      final hostUri = Uri.tryParse('ss://$bracketed');
      if (hostUri == null || hostUri.host.isEmpty) return null;
      final host = UriParseUtils.normalizeHost(hostUri.host);
      final rest = hostPort.substring(close + 1);
      if (rest.isEmpty) {
        parsed = (host, _defaultPort);
      } else if (rest.startsWith(':')) {
        final port = int.tryParse(rest.substring(1));
        parsed = port != null && UriParseUtils.isValidPort(port)
            ? (host, port)
            : null;
      } else {
        parsed = null;
      }
    } else if (hostPort.contains(':')) {
      parsed = UriParseUtils.splitHostPort(hostPort);
    } else {
      final host = UriParseUtils.normalizeHost(hostPort);
      parsed = host.isEmpty ? null : (host, _defaultPort);
    }
    if (parsed == null || parsed.$1.isEmpty) return null;

    final p = UriExtraProtocolParsers.parseQuery(query);
    final publicKey = _normalizeKey(
      p['publickey'] ?? p['public_key'] ?? p['peer_public_key'] ?? '',
    );
    if (privateKey == null || publicKey == null) return null;

    final psk = _normalizeKey(
      p['presharedkey'] ?? p['psk'] ?? p['pre_shared_key'] ?? '',
    );
    final addresses = [
      for (final item in _splitList(p['address'] ?? p['ip_address'] ?? ''))
        _withPrefix(item),
    ];
    final reserved = [
      for (final item in _splitList(p['reserved'] ?? ''))
        if (int.tryParse(item) case final value?) value,
    ];
    final mtu = int.tryParse(p['mtu'] ?? '');

    final awgCredentials = <String, dynamic>{};
    for (final key in _intKeys) {
      final parsedInt = int.tryParse((p[key] ?? '').trim());
      if (parsedInt != null && parsedInt > 0) awgCredentials[key] = parsedInt;
    }
    for (final key in _rangeKeys) {
      final raw = (p[key] ?? '').trim();
      if (raw.isNotEmpty) {
        awgCredentials[key] = int.tryParse(raw) ?? raw;
      }
    }
    for (final key in _stringKeys) {
      final raw = (p[key] ?? '').trim();
      if (raw.isNotEmpty) awgCredentials[key] = raw;
    }
    final hpkRaw = p['header_protection_key'] ?? p['hpk'] ?? '';
    final hpk = _normalizeKey(hpkRaw);
    if (hpkRaw.trim().isNotEmpty && hpk == null) return null;
    if (hpk != null) awgCredentials['header_protection_key'] = hpk;
    for (final key in _boolKeys) {
      if (UriParseUtils.isTruthyFlag(p[key])) awgCredentials[key] = true;
    }
    final keepalive =
        (p['persistent_keepalive_interval'] ?? p['keepalive'] ?? '').trim();

    final hasAwgParams = awgCredentials.keys.any(
      (k) => k != 'listen_port' && k != 'workers',
    );
    final type = (isExplicitAwg || hasAwgParams) ? 'amneziawg' : 'wireguard';
    final host = parsed.$1;
    final port = parsed.$2;
    final name = UriNodeMerger.cleanNodeName(fragment);
    return UriNodeMerger.buildSingleProtocolNode(
      name: name.isEmpty ? '$host:$port' : name,
      host: host,
      type: type,
      port: port,
      priority: type == 'amneziawg' ? _amneziaWgPriority : _wireGuardPriority,
      credentials: {
        'private_key': privateKey,
        'peer_public_key': publicKey,
        if (psk != null) 'pre_shared_key': psk,
        if (addresses.isNotEmpty) 'local_address': addresses,
        if (reserved.length == 3) 'reserved': reserved,
        if (mtu != null && mtu > 0) 'mtu': mtu,
        if (keepalive.isNotEmpty)
          'persistent_keepalive_interval': int.tryParse(keepalive) ?? keepalive,
        ...awgCredentials,
      },
    );
  }

  static List<String> _splitList(String value) => [
        for (final item in value.split(','))
          if (item.trim().isNotEmpty) item.trim(),
      ];

  static String _withPrefix(String address) {
    if (address.contains('/')) return address;
    return address.contains(':') ? '$address/128' : '$address/32';
  }

  /// Приводит ключ WireGuard (base64 или base64url, с паддингом или без) к
  /// каноническому base64 из 32 байт. Возвращает `null`, если ключ неверный.
  static String? _normalizeKey(String key) {
    final original = key.trim().replaceAll(' ', '+');
    var encoded = original;
    if (encoded.isEmpty) return null;
    final needsCanonicalization =
        encoded.contains('-') || encoded.contains('_') || encoded.length != 44;
    encoded = encoded.replaceAll('-', '+').replaceAll('_', '/');
    while (encoded.length % 4 != 0) {
      encoded += '=';
    }
    List<int>? bytes;
    try {
      bytes = base64Decode(encoded);
    } on FormatException {
      bytes = _decodeLenientTrailingBits(encoded);
    }
    if (bytes == null || bytes.length != _keyBytes) return null;
    return needsCanonicalization ? base64Encode(bytes) : original;
  }

  /// Некоторые панели кодируют последний символ base64 с ненулевыми
  /// неиспользуемыми битами. Для ключа это те же 32 байта — принимаем.
  static List<int>? _decodeLenientTrailingBits(String encoded) {
    const alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
    final padding = encoded.endsWith('==')
        ? 2
        : encoded.endsWith('=')
            ? 1
            : 0;
    if (padding == 0) return null;
    final lastData = encoded.length - padding - 1;
    if (lastData < 0) return null;
    final index = alphabet.indexOf(encoded[lastData]);
    if (index < 0) return null;
    final mask = padding == 1 ? 0x30 : 0x3C;
    final fixed = String.fromCharCodes([
      ...encoded.substring(0, lastData).codeUnits,
      alphabet.codeUnitAt(index & mask),
      ...encoded.substring(lastData + 1).codeUnits,
    ]);
    try {
      return base64Decode(fixed);
    } on FormatException {
      return null;
    }
  }
}
