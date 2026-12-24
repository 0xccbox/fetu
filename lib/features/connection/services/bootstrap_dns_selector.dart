/// Выбор достижимого шифрованного bootstrap-DNS для текущей сети.
///
/// Ядро умеет использовать только один `default_domain_resolver`, поэтому
/// приложение само проверяет кандидатов (DNS провайдера, Cloudflare, Quad9)
/// и передаёт в конфиг первый работающий. Если не ответил никто — возвращает
/// `null`, и конфиг откатывается на локальный `bootstrap-dns`, а не ломается.
library;

import 'dart:async';
import 'dart:io';

import '../../settings/models/dns_settings.dart';

/// Проверка доступности одной конечной точки (для тестов подменяется).
typedef BootstrapEndpointProbe = Future<bool> Function(
  DnsEndpoint endpoint,
  Duration timeout,
);

/// Кэширующий селектор bootstrap-резолвера.
class BootstrapDnsSelector {
  /// Создаёт селектор.
  BootstrapDnsSelector({
    BootstrapEndpointProbe? probe,
    Duration timeout = const Duration(milliseconds: 1500),
    Duration cacheTtl = const Duration(minutes: 5),
  })  : _probe = probe ?? _defaultProbe,
        _timeout = timeout,
        _cacheTtl = cacheTtl;

  /// Общий экземпляр для продакшена.
  static final BootstrapDnsSelector instance = BootstrapDnsSelector();

  final BootstrapEndpointProbe _probe;
  final Duration _timeout;
  final Duration _cacheTtl;
  DateTime? _cachedAt;
  String? _cacheKey;
  DnsEndpoint? _selected;
  int _generation = 0;
  String? _inFlightKey;
  Future<DnsEndpoint?>? _inFlight;

  /// Выбранный достижимый резолвер; `null` — использовать локальный DNS.
  DnsEndpoint? get selected => _selected;

  /// Проверяет [candidates] и выбирает первый достижимый в порядке приоритета.
  Future<DnsEndpoint?> refresh(
    Iterable<DnsEndpoint?> candidates, {
    String cacheKey = 'default',
    bool force = false,
  }) async {
    final usable = <DnsEndpoint>[];
    final seen = <String>{};
    for (final candidate in candidates) {
      if (candidate == null || !_isProbeable(candidate)) continue;
      if (seen.add('${candidate.rawAddress}|${candidate.bootstrapIp}')) {
        usable.add(candidate);
      }
    }
    final key = '$cacheKey|${seen.join(',')}';
    final cachedAt = _cachedAt;
    if (!force &&
        key == _cacheKey &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _cacheTtl) {
      if (_inFlight != null && _inFlightKey != key) {
        _generation++;
        _inFlight = null;
        _inFlightKey = null;
      }
      return _selected;
    }
    if (!force && _inFlightKey == key && _inFlight != null) {
      return _inFlight!;
    }
    final generation = ++_generation;
    if (usable.isEmpty) {
      _inFlightKey = null;
      _inFlight = null;
      _cacheKey = key;
      _cachedAt = DateTime.now();
      _selected = null;
      return null;
    }
    final future = _runRefresh(usable, key, generation);
    _inFlightKey = key;
    _inFlight = future;
    return future;
  }

  Future<DnsEndpoint?> _runRefresh(
    List<DnsEndpoint> usable,
    String key,
    int generation,
  ) async {
    try {
      final results = await Future.wait([
        for (final endpoint in usable) _probeSafe(endpoint),
      ]);
      DnsEndpoint? selected;
      for (var i = 0; i < usable.length; i++) {
        if (results[i]) {
          selected = usable[i];
          break;
        }
      }
      if (generation != _generation) return _selected;
      _selected = selected;
      _cacheKey = key;
      _cachedAt = DateTime.now();
      return selected;
    } finally {
      if (generation == _generation) {
        _inFlight = null;
        _inFlightKey = null;
      }
    }
  }

  Future<bool> _probeSafe(DnsEndpoint endpoint) async {
    try {
      return await _probe(endpoint, _timeout).timeout(
        _timeout + const Duration(milliseconds: 300),
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    }
  }

  static bool _isProbeable(DnsEndpoint endpoint) {
    final scheme = endpoint.scheme;
    if (scheme != 'https' && scheme != 'tls') return false;
    if (endpoint.bootstrapIp != null) return true;
    final host = Uri.tryParse(endpoint.rawAddress)?.host ?? '';
    return host.isNotEmpty && InternetAddress.tryParse(host) != null;
  }

  static Future<bool> _defaultProbe(
    DnsEndpoint endpoint,
    Duration timeout,
  ) async {
    final uri = Uri.tryParse(endpoint.rawAddress);
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    final host = uri.host;
    final ip = endpoint.bootstrapIp ?? InternetAddress.tryParse(host)?.address;
    if (ip == null) return false;
    final port = uri.hasPort ? uri.port : (scheme == 'tls' ? 853 : 443);
    Socket? socket;
    try {
      socket = await Socket.connect(ip, port, timeout: timeout);
      final secure = await SecureSocket.secure(
        socket,
        host: host,
      ).timeout(timeout);
      await secure.close();
      return true;
    } catch (_) {
      socket?.destroy();
      return false;
    }
  }
}
