/// Сборка endpoint-конфигурации WireGuard и AmneziaWG 2.0 / 3.x для sing-box-lx.
library;

import 'dart:convert';
import 'dart:io';

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/config_generation_exception.dart';
import '../models/server_node.dart';

/// Строит WireGuard / AmneziaWG endpoint (`type: "wireguard"`).
class SingBoxWireGuardBuilder {
  const SingBoxWireGuardBuilder._();

  static final RegExp _rangePattern = RegExp(r'^(\d+)\s*-\s*(\d+)$');
  static final RegExp _masqueLabelPattern = RegExp(r'^[a-zA-Z0-9_-]{1,63}$');
  static const int _awgHeaderCipherKeyBytes = 32;
  static const int _awgHeaderCipherNonceBytes = 12;
  static const int _maxAwgUint32 = 0xFFFFFFFF;
  static const int _maxAwgJunkCount = 0xFFFF;
  static const int _maxAwgJunkBytes = 8 << 20;
  static const int _maxAwgS1 = 65379;
  static const int _maxAwgS2 = 65435;
  static const int _maxAwgS3 = 0xFFFF;
  static const int _maxAwgS4Datagram = 65495;
  static const int _maxAwgS4Windows = 1976;
  static const int _maxAwgS4Ios = 1660;
  static const int _maxAwgKeepalive = 0xFFFF;

  static int get _maxAwgS4 {
    if (Platform.isWindows) return _maxAwgS4Windows;
    if (Platform.isIOS) return _maxAwgS4Ios;
    return _maxAwgS4Datagram;
  }

  static const Set<String> _validMasqueProtocols = {
    'quic',
    'dns',
    'stun',
    'sip',
  };
  static const Set<String> _validMasqueBrowsers = {
    'chrome',
    'chrome-full',
    'firefox',
    'curl',
  };

  /// Целочисленные параметры AWG (`uint32` > 0).
  static const List<String> _intAwgKeys = [
    'jc',
    'jmin',
    'jmax',
    's1',
    's2',
    's3',
    's4',
  ];

  /// Поля диапазонов AWG (`uint32` или `"min-max"`).
  static const List<String> _rangeAwgKeys = [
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

  /// Строковые CPS и AWG 2.0 поля (`header_protection_key` и маскарад проверяются отдельно).
  static const List<String> _stringAwgKeys = [
    'i1',
    'i2',
    'i3',
    'i4',
    'i5',
  ];

  /// Генерирует JSON-секцию `endpoints[]` для WireGuard или AmneziaWG 2.0/3.x.
  static Map<String, dynamic> buildEndpoint(
    ServerNode node, {
    required String tag,
    String? detour,
  }) {
    final config = node.config;
    final port = _positiveInt(config['port']);
    final privateKey =
        ProtocolValueNormalizer.nonEmptyString(config['private_key']);
    final peerPublicKey =
        ProtocolValueNormalizer.nonEmptyString(config['peer_public_key']);
    if (port == null || privateKey == null || peerPublicKey == null) {
      throw ConfigGenerationException(
        'WireGuard config missing required fields: port, private_key, peer_public_key',
        protocol: node.protocol,
      );
    }

    final rawLocal = config['local_address'];
    final localAddresses = switch (rawLocal) {
      final List list => [
          for (final item in list)
            if (item != null && item.toString().trim().isNotEmpty)
              item.toString().trim(),
        ],
      final String s when s.trim().isNotEmpty => [s.trim()],
      _ => const ['10.0.0.2/32'],
    };

    final psk =
        ProtocolValueNormalizer.nonEmptyString(config['pre_shared_key']);
    final listenPort = _positiveInt(config['listen_port']);
    final udpTimeout = ProtocolValueNormalizer.duration(config['udp_timeout']);
    final workers = _positiveInt(config['workers']);
    final keepalive = parseAwgRange(
      config['persistent_keepalive_interval'] ?? config['keepalive'],
    );
    final mtu = _positiveInt(config['mtu']);

    _validateAwgBounds(config, node.protocol);
    final hpk = _normalizeHeaderProtectionKey(config, node.protocol);
    final masque = _normalizeMasque(config, node.protocol);

    return {
      'type': 'wireguard',
      'tag': tag,
      if (mtu != null) 'mtu': mtu,
      'address': localAddresses.isNotEmpty ? localAddresses : ['10.0.0.2/32'],
      'private_key': privateKey,
      if (listenPort != null) 'listen_port': listenPort,
      if (udpTimeout != null) 'udp_timeout': udpTimeout,
      if (workers != null) 'workers': workers,
      for (final key in _intAwgKeys)
        if (_positiveInt(config[key]) case final value?) key: value,
      for (final key in _rangeAwgKeys)
        if (parseAwgRange(config[key]) case final value?) key: value,
      for (final key in _stringAwgKeys)
        if (ProtocolValueNormalizer.nonEmptyString(config[key])
            case final value?)
          key: value,
      if (hpk != null) 'header_protection_key': hpk,
      ...masque,
      if (_isTrue(config['random_trailers'])) 'random_trailers': true,
      if (_isTrue(config['disable_cookies'])) 'disable_cookies': true,
      if (detour != null) 'detour': detour,
      'peers': [
        {
          'address': node.address,
          'port': port,
          'public_key': peerPublicKey,
          if (psk != null) 'pre_shared_key': psk,
          'allowed_ips': const ['0.0.0.0/0', '::/0'],
          if (keepalive != null) 'persistent_keepalive_interval': keepalive,
          if (config['reserved'] is List) 'reserved': config['reserved'],
        },
      ],
    };
  }

  /// Нормализует `AWGRange`: целое число `N > 0` → `int`, диапазон → `"min-max"`.
  static Object? parseAwgRange(Object? raw) {
    if (raw is int) {
      return raw > 0 && raw <= _maxAwgUint32 ? raw : null;
    }
    if (raw is num) {
      final value = raw.toInt();
      return value > 0 && value <= _maxAwgUint32 ? value : null;
    }
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final single = int.tryParse(trimmed);
    if (single != null) {
      return single > 0 && single <= _maxAwgUint32 ? single : null;
    }
    final match = _rangePattern.firstMatch(trimmed);
    if (match == null) return null;
    final start = int.tryParse(match.group(1)!);
    final end = int.tryParse(match.group(2)!);
    if (start == null ||
        end == null ||
        start > end ||
        end <= 0 ||
        end > _maxAwgUint32) {
      return null;
    }
    return start == end ? start : '$start-$end';
  }

  static int? _positiveInt(Object? raw) {
    if (raw is int) return raw > 0 ? raw : null;
    if (raw is num) {
      final v = raw.toInt();
      return v > 0 ? v : null;
    }
    if (raw is String) {
      final v = int.tryParse(raw.trim());
      return v != null && v > 0 ? v : null;
    }
    return null;
  }

  static bool _isTrue(Object? raw) =>
      raw == true ||
      raw == 1 ||
      (raw is String &&
          (raw.trim() == '1' || raw.trim().toLowerCase() == 'true'));

  static void _validateAwgBounds(
    Map<String, dynamic> config,
    ProtocolType protocol,
  ) {
    final jmin = _positiveInt(config['jmin']) ?? 0;
    final jmax = _positiveInt(config['jmax']) ?? 0;
    if (jmin > jmax) {
      throw ConfigGenerationException(
        'AmneziaWG jmin ($jmin) must be <= jmax ($jmax)',
        protocol: protocol,
      );
    }
    if (jmin > _maxAwgUint32 || jmax > _maxAwgUint32) {
      throw ConfigGenerationException(
        'AmneziaWG jmin/jmax must fit uint32',
        protocol: protocol,
      );
    }
    final jc = _positiveInt(config['jc']) ?? 0;
    if (jc > _maxAwgJunkCount) {
      throw ConfigGenerationException(
        'AmneziaWG jc ($jc) must be <= $_maxAwgJunkCount',
        protocol: protocol,
      );
    }
    if (jc > 0 && jmax > _maxAwgJunkCount) {
      throw ConfigGenerationException(
        'AmneziaWG jmax ($jmax) must be <= $_maxAwgJunkCount when jc is set',
        protocol: protocol,
      );
    }
    if (jc * jmax > _maxAwgJunkBytes) {
      throw ConfigGenerationException(
        'AmneziaWG jc ($jc) * jmax ($jmax) must be <= $_maxAwgJunkBytes bytes',
        protocol: protocol,
      );
    }
    final maxS4 = _maxAwgS4;
    for (final entry in <String, int>{
      's1': _maxAwgS1,
      's2': _maxAwgS2,
      's3': _maxAwgS3,
      's4': maxS4,
    }.entries) {
      final value = _positiveInt(config[entry.key]);
      if (value != null && value > entry.value) {
        throw ConfigGenerationException(
          'AmneziaWG ${entry.key} ($value) must be <= ${entry.value}',
          protocol: protocol,
        );
      }
    }
    final keepaliveRaw =
        config['persistent_keepalive_interval'] ?? config['keepalive'];
    final keepaliveEnd = _rangeEnd(keepaliveRaw);
    if (keepaliveEnd != null && keepaliveEnd > _maxAwgKeepalive) {
      throw ConfigGenerationException(
        'AmneziaWG persistent_keepalive_interval ($keepaliveEnd) '
        'must be <= $_maxAwgKeepalive',
        protocol: protocol,
      );
    }
  }

  static int? _rangeEnd(Object? raw) {
    if (raw is num) return raw.isFinite ? raw.toInt() : null;
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final dash = trimmed.indexOf('-');
    final endPart = dash < 0 ? trimmed : trimmed.substring(dash + 1).trim();
    return int.tryParse(endPart);
  }

  /// Проверяет AWG 3.x `header_protection_key`: нулевой ключ опускается (в ядре
  /// означает «выключено» и отклоняется схемой), ненулевой требует `s1..s4 >= 12`.
  static String? _normalizeHeaderProtectionKey(
    Map<String, dynamic> config,
    ProtocolType protocol,
  ) {
    final raw =
        ProtocolValueNormalizer.nonEmptyString(config['header_protection_key']);
    if (raw == null) return null;

    final List<int> decoded;
    try {
      decoded = base64Decode(base64.normalize(raw));
    } catch (_) {
      throw ConfigGenerationException(
        'AmneziaWG header_protection_key must be valid base64',
        protocol: protocol,
      );
    }
    if (decoded.length != _awgHeaderCipherKeyBytes) {
      throw ConfigGenerationException(
        'AmneziaWG header_protection_key must decode to 32 bytes',
        protocol: protocol,
      );
    }
    if (decoded.every((b) => b == 0)) return null;

    for (final key in const ['s1', 's2', 's3', 's4']) {
      final padding = _positiveInt(config[key]) ?? 0;
      if (padding < _awgHeaderCipherNonceBytes) {
        throw ConfigGenerationException(
          'AmneziaWG header_protection_key requires $key >= 12',
          protocol: protocol,
        );
      }
    }
    return base64Encode(decoded);
  }

  /// Проверяет WireSock-маскарад `id`/`ip`/`ib`: несовместим с явным `i1`.
  static Map<String, String> _normalizeMasque(
    Map<String, dynamic> config,
    ProtocolType protocol,
  ) {
    final i1 = ProtocolValueNormalizer.nonEmptyString(config['i1']);
    final id = ProtocolValueNormalizer.nonEmptyString(config['id']);
    final ip =
        ProtocolValueNormalizer.nonEmptyString(config['ip'])?.toLowerCase();
    final ib =
        ProtocolValueNormalizer.nonEmptyString(config['ib'])?.toLowerCase();
    if (id == null && ip == null && ib == null) return const {};

    if (i1 != null) {
      throw ConfigGenerationException(
        'AmneziaWG id/ip/ib masquerade conflicts with i1',
        protocol: protocol,
      );
    }
    if (ip == null || !_validMasqueProtocols.contains(ip)) {
      throw ConfigGenerationException(
        'AmneziaWG ip must be one of quic|dns|stun|sip when masquerade is set',
        protocol: protocol,
      );
    }
    if (id != null && !_isValidMasqueDomain(id)) {
      throw ConfigGenerationException(
        'AmneziaWG masquerade id is not a valid LDH hostname',
        protocol: protocol,
      );
    }
    if (ip == 'quic' && id == null) {
      throw ConfigGenerationException(
        'AmneziaWG masquerade ip=quic requires id domain',
        protocol: protocol,
      );
    }
    if (ib != null) {
      if (!_validMasqueBrowsers.contains(ib) || ip != 'quic') {
        throw ConfigGenerationException(
          'AmneziaWG ib is only valid with ip=quic',
          protocol: protocol,
        );
      }
    }
    return {
      if (id != null) 'id': id,
      'ip': ip,
      if (ib != null) 'ib': ib,
    };
  }

  static bool _isValidMasqueDomain(String domain) {
    final trimmed =
        domain.endsWith('.') ? domain.substring(0, domain.length - 1) : domain;
    if (trimmed.isEmpty || trimmed.length > 253 || trimmed.startsWith('.')) {
      return false;
    }
    for (final label in trimmed.split('.')) {
      if (!_masqueLabelPattern.hasMatch(label) ||
          label.startsWith('-') ||
          label.endsWith('-')) {
        return false;
      }
    }
    return true;
  }
}
