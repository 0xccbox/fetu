/// Разбор ссылок MASQUE (`masque://`) в формате WARP/LxBox.
///
/// Формат:
/// `masque://<privKey>@<host>:<port>?publickey=<pubKey>&address=<v4,v6>&profile=cloudflare&vhttp=h3[&sni=...][&disable_sni=1][&mtu=1280][&idle_timeout=5m][&keep_alive=30s]#<label>`.
/// Ключи — base64(DER) ECDSA P-256; приватный ключ передаётся в userinfo или
/// query (`privatekey`/`private_key`).
library;

import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/subscription_node.dart';
import 'uri_node_merger.dart';
import 'uri_parse_utils.dart';

/// Парсер `masque://`-ссылок.
class UriMasqueParser {
  const UriMasqueParser._();

  /// Разбирает строку `masque://...`; `null` для битых ссылок.
  static SubscriptionNode? parse(String line) {
    final trimmed = line.trim();
    if (!trimmed.toLowerCase().startsWith('masque://')) return null;
    final uri = _tryParseUri(trimmed);
    if (uri == null || uri.host.isEmpty) return null;
    final host = UriParseUtils.normalizeHost(uri.host);
    if (host.isEmpty) return null;
    final port = UriParseUtils.portOrFallback(uri);
    if (port == null) return null;

    final query = uri.queryParameters;
    final profile = _first(query, ['profile'])?.toLowerCase() ?? 'cloudflare';
    if (profile != 'cloudflare' && profile != 'standard') return null;
    final vhttpRaw = _first(query, ['vhttp', 'network'])?.toLowerCase();
    final vhttp = vhttpRaw ?? 'auto';
    if (vhttp != 'auto' && vhttp != 'h3' && vhttp != 'h2') return null;
    if (profile == 'standard' && vhttp == 'h2') return null;

    final privateKey = _nonEmpty(uri.userInfo) ??
        _keyParam(_first(query, ['privatekey', 'private_key']));
    final publicKey = _keyParam(_first(query, ['publickey', 'public_key']));
    if (profile == 'cloudflare' && (privateKey == null || publicKey == null)) {
      return null;
    }

    final addresses = _parseAddresses(query);
    if (addresses.$1 == null && addresses.$2 == null) return null;
    final mtu = int.tryParse(_first(query, ['mtu']) ?? '');
    if (_first(query, ['mtu']) != null && mtu == null) return null;
    final h2Capable =
        vhttp == 'h2' || (vhttp == 'auto' && profile != 'standard');
    if (mtu != null && (mtu < 0 || (h2Capable && mtu > 16000))) {
      return null;
    }
    final hostForUri = host.contains(':') ? '[$host]' : host;
    final uriValue = _first(query, ['uri']) ??
        (profile == 'standard'
            ? 'https://$hostForUri/.well-known/masque/ip/*/*/'
            : null);
    final sni = _first(query, ['sni', 'server_name']);
    final disableSni = _isTruthy(_first(query, ['disable_sni', 'disable-sni']));
    final idle = ProtocolValueNormalizer.duration(
      _first(query, ['idle_timeout', 'idle-timeout']),
    );
    final keepAlive = ProtocolValueNormalizer.duration(
      _first(query, ['keep_alive', 'keep_alive_period', 'keep-alive']),
    );
    final fragment = UriParseUtils.safeDecode(uri.fragment).trim();
    final name = UriNodeMerger.cleanNodeName(
      fragment.isEmpty ? '$host:$port' : fragment,
    );

    return UriNodeMerger.buildSingleProtocolNode(
      name: name.isEmpty ? '$host:$port' : name,
      host: host,
      type: 'masque',
      port: port,
      priority: 9,
      credentials: {
        'profile': profile,
        'vhttp': vhttp,
        if (privateKey != null) 'private_key': privateKey,
        if (publicKey != null) 'public_key': publicKey,
        if (addresses.$1 case final ip?) 'ip': ip,
        if (addresses.$2 case final ipv6?) 'ipv6': ipv6,
        if (uriValue != null) 'uri': uriValue,
        if (mtu != null) 'mtu': mtu,
        if (sni != null) 'tls_sni': sni,
        if (disableSni) 'disable_sni': true,
        if (idle != null) 'idle_timeout': idle,
        if (keepAlive != null) 'keep_alive_period': keepAlive,
      },
    );
  }

  static Uri? _tryParseUri(String raw) {
    final parsed = Uri.tryParse(raw);
    if (parsed != null) return parsed;
    // Base64 в userinfo может содержать неэкранированный `/`.
    final schemeEnd = raw.indexOf('://');
    final at = raw.indexOf('@', schemeEnd + 3);
    if (schemeEnd < 0 || at < 0) return null;
    final userInfo = raw.substring(schemeEnd + 3, at).replaceAll('/', '%2F');
    return Uri.tryParse(
      '${raw.substring(0, schemeEnd + 3)}$userInfo${raw.substring(at)}',
    );
  }

  static String? _first(Map<String, String> query, List<String> keys) {
    for (final key in keys) {
      final value = _nonEmpty(query[key]);
      if (value != null) return value;
    }
    return null;
  }

  static String? _keyParam(String? raw) {
    final value = _nonEmpty(raw);
    // В query стандартный base64 `+` мог быть декодирован как пробел.
    return value?.replaceAll(' ', '+');
  }

  static String? _nonEmpty(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    try {
      return Uri.decodeComponent(value).trim();
    } catch (_) {
      return value;
    }
  }

  static bool _isTruthy(String? value) {
    if (value == null) return false;
    final lower = value.trim().toLowerCase();
    return lower == '1' || lower == 'true' || lower == 'yes';
  }

  static (String?, String?) _parseAddresses(Map<String, String> query) {
    final raw = _first(query, ['address', 'addresses']);
    String? ip;
    String? ipv6;
    if (raw != null) {
      for (final part in raw.split(',')) {
        final value = part.trim();
        if (value.isEmpty) continue;
        if (value.contains(':')) {
          ipv6 ??= value;
        } else {
          ip ??= value;
        }
      }
    }
    ip ??= _first(query, ['ip', 'ipv4']);
    ipv6 ??= _first(query, ['ipv6']);
    return (ip, ipv6);
  }
}
