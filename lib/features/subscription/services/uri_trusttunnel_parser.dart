/// Разбор официальных deep-link ссылок TrustTunnel (`tt://`).
///
/// Формат `DEEP_LINK.md`: `tt://?<base64url(TLV)>`, где TLV — набор полей
/// с varint-тегами и длинами (RFC 9000 §16). Ссылки только с `subscription_url`
/// без статических параметров не поддерживаются: вернуть узел не из чего.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../models/subscription_node.dart';
import 'uri_node_merger.dart';
import 'uri_parse_utils.dart';
import 'vpn_subscription_url.dart';

/// Парсер `tt://`-ссылок TrustTunnel.
class UriTrustTunnelParser {
  const UriTrustTunnelParser._();

  static const int _tagVersion = 0x00;
  static const int _tagHostname = 0x01;
  static const int _tagAddresses = 0x02;
  static const int _tagCustomSni = 0x03;
  static const int _tagHasIpv6 = 0x04;
  static const int _tagUsername = 0x05;
  static const int _tagPassword = 0x06;
  static const int _tagSkipVerification = 0x07;
  static const int _tagCertificate = 0x08;
  static const int _tagUpstreamProtocol = 0x09;
  static const int _tagAntiDpi = 0x0A;
  static const int _tagName = 0x0C;
  static const int _tagDnsUpstreams = 0x0D;
  static const int _tagSubscriptionUrl = 0x0E;
  static const int _tagTlsProfile = 0x10;
  static const int _maxSupportedVersion = 2;

  /// Разбирает строку `tt://...`; `null` для битых и неподдерживаемых ссылок.
  static SubscriptionNode? parse(String line) {
    final trimmed = line.trim();
    if (!trimmed.toLowerCase().startsWith('tt://')) return null;

    var body = trimmed.substring(5);
    var fragmentName = '';
    final hashIndex = body.indexOf('#');
    if (hashIndex >= 0) {
      fragmentName = UriParseUtils.safeDecode(body.substring(hashIndex + 1));
      body = body.substring(0, hashIndex);
    }
    if (body.startsWith('/')) body = body.substring(1);
    if (body.startsWith('?')) body = body.substring(1);
    final payload = body.trim();
    if (payload.isEmpty) return null;

    final Uint8List bytes;
    try {
      bytes = VpnSubscriptionUrl.decodeBase64(payload);
    } catch (_) {
      return null;
    }
    final fields = _parseTlv(bytes);
    if (fields == null) return null;
    final version = fields.varints[_tagVersion] ?? 0;
    if (version > _maxSupportedVersion) return null;

    final subscriptionUrl = fields.strings[_tagSubscriptionUrl];
    if (subscriptionUrl != null && !subscriptionUrl.startsWith('https://')) {
      return null;
    }

    final hostname = fields.strings[_tagHostname];
    final addresses = fields.stringLists[_tagAddresses] ?? const <String>[];
    final username = fields.strings[_tagUsername];
    final password = fields.strings[_tagPassword];
    if (hostname == null ||
        hostname.isEmpty ||
        addresses.isEmpty ||
        username == null ||
        username.isEmpty ||
        password == null ||
        password.isEmpty) {
      // Ссылка только с subscription_url (v2) требует отдельной загрузки
      // подписки — такой формат пока не поддерживаем.
      return null;
    }

    final endpoint = _parseAddress(addresses.first);
    if (endpoint == null) return null;
    final (host, port) = endpoint;
    final customSni = fields.strings[_tagCustomSni];
    final sni =
        (customSni != null && customSni.isNotEmpty) ? customSni : hostname;
    final upstream = fields.varints[_tagUpstreamProtocol] ?? 1;
    if (upstream != 1 && upstream != 2) return null;
    final quic = upstream == 2;
    final tlsProfile = fields.varints[_tagTlsProfile];
    final fingerprint = _tlsProfileFingerprint(tlsProfile);
    if (tlsProfile != null && fingerprint == null) return null;
    final antiDpi = fields.bools[_tagAntiDpi] == true;
    final skipVerification = fields.bools[_tagSkipVerification] == true;
    final dnsUpstreams = fields.stringLists[_tagDnsUpstreams];
    final certBytes = fields.bytes[_tagCertificate];
    final certificates = certBytes == null || certBytes.isEmpty
        ? null
        : _derChainToPem(certBytes);

    final tagName = fields.strings[_tagName]?.trim() ?? '';
    final fallbackName = tagName.isNotEmpty
        ? tagName
        : fragmentName.trim().isNotEmpty
            ? fragmentName.trim()
            : hostname;
    final name = UriNodeMerger.cleanNodeName(fallbackName);

    return UriNodeMerger.buildSingleProtocolNode(
      name: name.isEmpty ? '$host:$port' : name,
      host: host,
      type: 'trusttunnel',
      port: port,
      priority: 8,
      credentials: {
        'username': username,
        'password': password,
        'tls_sni': sni,
        if (skipVerification) 'tls_insecure': true,
        if (quic) 'quic': true,
        if (quic) 'quic_congestion_control': 'bbr',
        if (fingerprint != null) 'utls_fingerprint': fingerprint,
        if (antiDpi) 'tls_fragment': true,
        if (fields.bools[_tagHasIpv6] == false) 'has_ipv6': false,
        if (dnsUpstreams != null && dnsUpstreams.isNotEmpty)
          'dns_upstreams': dnsUpstreams,
        if (certificates != null && certificates.isNotEmpty)
          'certificate': certificates,
        if (subscriptionUrl != null) 'subscription_url': subscriptionUrl,
        'addresses': addresses,
      },
    );
  }

  static _TlvFields? _parseTlv(Uint8List bytes) {
    final fields = _TlvFields();
    var offset = 0;
    while (offset < bytes.length) {
      final tagResult = _readVarint(bytes, offset);
      if (tagResult == null) return null;
      final (tag, afterTag) = tagResult;
      final lengthResult = _readVarint(bytes, afterTag);
      if (lengthResult == null) return null;
      final (length, afterLength) = lengthResult;
      if (length < 0 || afterLength + length > bytes.length) return null;
      final value = bytes.sublist(afterLength, afterLength + length);
      offset = afterLength + length;

      switch (tag) {
        case _tagVersion:
          final parsed = _decodeVarint(value);
          if (parsed == null) return null;
          fields.varints[tag] = parsed;
        case _tagHostname:
        case _tagCustomSni:
        case _tagUsername:
        case _tagPassword:
        case _tagName:
        case _tagSubscriptionUrl:
          fields.strings[tag] = utf8.decode(value, allowMalformed: true).trim();
        case _tagAddresses:
          final text = utf8.decode(value, allowMalformed: true).trim();
          if (text.isNotEmpty) {
            (fields.stringLists[tag] ??= <String>[]).add(text);
          }
        case _tagDnsUpstreams:
          final list = _decodeStringList(value);
          if (list == null) return null;
          fields.stringLists[tag] = list;
        case _tagHasIpv6:
        case _tagSkipVerification:
        case _tagAntiDpi:
          fields.bools[tag] = value.isNotEmpty && value.first != 0;
        case _tagCertificate:
          fields.bytes[tag] = value;
        case _tagUpstreamProtocol:
        case _tagTlsProfile:
          if (value.length != 1) return null;
          fields.varints[tag] = value.first;
        default:
          // Неизвестные теги игнорируем для прямой совместимости.
          break;
      }
    }
    return fields;
  }

  static (int, int)? _readVarint(Uint8List bytes, int offset) {
    if (offset >= bytes.length) return null;
    final first = bytes[offset];
    final prefix = first >> 6;
    final length = 1 << prefix;
    if (offset + length > bytes.length) return null;
    var value = first & 0x3f;
    for (var i = 1; i < length; i++) {
      value = (value << 8) | bytes[offset + i];
    }
    return (value, offset + length);
  }

  static int? _decodeVarint(Uint8List bytes) {
    final result = _readVarint(bytes, 0);
    if (result == null || result.$2 != bytes.length) return null;
    return result.$1;
  }

  /// Разбирает String[] из значения TLV (последовательность length-prefixed
  /// UTF-8 строк).
  static List<String>? _decodeStringList(Uint8List bytes) {
    final result = <String>[];
    var offset = 0;
    while (offset < bytes.length) {
      final lengthResult = _readVarint(bytes, offset);
      if (lengthResult == null) return null;
      final (length, start) = lengthResult;
      if (length < 0 || start + length > bytes.length) return null;
      final text = utf8.decode(
        bytes.sublist(start, start + length),
        allowMalformed: true,
      );
      if (text.isNotEmpty) result.add(text);
      offset = start + length;
    }
    return result;
  }

  /// Переводит числовой `tls_profile` из deep link в отпечаток uTLS ядра.
  static String? _tlsProfileFingerprint(int? profile) {
    switch (profile) {
      case null:
      case 0:
        return 'chrome';
      case 1:
        return 'chrome';
      case 2:
        return 'safari';
      case 3:
        return 'firefox';
      case 4:
        return 'android';
      case 5:
      case 6:
        return 'none';
      default:
        return null;
    }
  }

  static (String, int)? _parseAddress(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse('tcp://$trimmed');
    if (uri != null && uri.host.isNotEmpty) {
      final port = uri.hasPort ? uri.port : 443;
      if (!UriParseUtils.isValidPort(port)) return null;
      final host = UriParseUtils.normalizeHost(uri.host);
      return host.isEmpty ? null : (host, port);
    }
    final colon = trimmed.lastIndexOf(':');
    if (colon <= 0) {
      final host = UriParseUtils.normalizeHost(trimmed);
      return host.isEmpty ? null : (host, 443);
    }
    final port = int.tryParse(trimmed.substring(colon + 1));
    final host = UriParseUtils.normalizeHost(trimmed.substring(0, colon));
    if (host.isEmpty || port == null || !UriParseUtils.isValidPort(port)) {
      return null;
    }
    return (host, port);
  }

  /// Разворачивает цепочку DER-сертификатов в PEM-строки для `tls.certificate`.
  static List<String>? _derChainToPem(List<int> bytes) {
    final result = <String>[];
    var offset = 0;
    while (offset + 2 <= bytes.length) {
      if (bytes[offset] != 0x30) return result.isEmpty ? null : result;
      var cursor = offset + 1;
      var length = bytes[cursor++];
      if (length & 0x80 != 0) {
        final count = length & 0x7f;
        if (count == 0 || count > 4 || cursor + count > bytes.length) {
          return result.isEmpty ? null : result;
        }
        length = 0;
        for (var i = 0; i < count; i++) {
          length = (length << 8) | bytes[cursor++];
        }
      }
      final end = cursor + length;
      if (end > bytes.length) return result.isEmpty ? null : result;
      final der = base64.encode(bytes.sublist(offset, end));
      final lines = <String>['-----BEGIN CERTIFICATE-----'];
      for (var i = 0; i < der.length; i += 64) {
        final chunkEnd = i + 64 < der.length ? i + 64 : der.length;
        lines.add(der.substring(i, chunkEnd));
      }
      lines.add('-----END CERTIFICATE-----');
      result.add(lines.join('\n'));
      offset = end;
    }
    return result.isEmpty ? null : result;
  }
}

class _TlvFields {
  final Map<int, int> varints = <int, int>{};
  final Map<int, String> strings = <int, String>{};
  final Map<int, List<String>> stringLists = <int, List<String>>{};
  final Map<int, bool> bools = <int, bool>{};
  final Map<int, Uint8List> bytes = <int, Uint8List>{};
}
