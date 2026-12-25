/// Результат проверки сервера без подключения VPN.
///
/// Результаты привязаны к стабильному ключу (`id` + адреса/порты + TLS/SNI),
/// поэтому не пропадают при пересоздании объектов после обновления подписки,
/// но автоматически устаревают через [ServerConstants.healthResultTtl].
library;

import 'dart:collection';

import 'package:meta/meta.dart';

import '../../../core/constants/server_constants.dart';
import '../../subscription/models/subscription_node.dart';
import '../services/tls_hello_probe.dart';

/// Состояние одного сервера после проверки доступности.
enum ServerHealthState {
  /// Проверка ещё идёт.
  checking,

  /// Сервер ответил (по TCP/TLS, в обход VPN или при реальном подключении).
  reachable,

  /// Сервер не ответил или соединение оборвано на уровне DPI.
  unreachable,

  /// У узла нет TCP-порта для проверки без подключения (например, UDP-only)
  /// либо текущая платформа не может обойти активный VPN.
  unsupported,
}

/// Каким способом получен результат проверки.
enum ServerHealthMethod {
  /// Прямое TCP-рукопожатие.
  tcp,

  /// TCP + TLS ClientHello с реальным SNI узла.
  tls,

  /// Проверка в обход активного VPN-туннеля.
  bypass,

  /// Итог реальной попытки подключения пользователя.
  liveConnection,

  /// Проверка не проводилась (например, UDP-only без подключения).
  none,
}

/// Стабильный ключ узла для сопоставления результатов проверки после
/// обновления подписки (когда объекты [SubscriptionNode] пересоздаются).
abstract final class ServerHealthKey {
  /// Возвращает ключ вида `id|host1:port1:tls:sni,...`.
  static String of(SubscriptionNode node) {
    final endpoints = <String>{};
    final fallbackHost = _normalize(node.primaryAddress);
    if (node.entries.isNotEmpty) {
      for (final entry in node.entries) {
        for (final protocol in node.protocols) {
          final host = _normalize(protocol.address).isNotEmpty
              ? _normalize(protocol.address)
              : _normalize(entry.address);
          final port = entry.portFor(protocol.type) ?? protocol.port;
          if (host.isEmpty || port < 1 || port > 65535) continue;
          final isTls = isTlsNodeProtocol(protocol);
          final sni = isTls
              ? (extractProtocolSni(protocol, fallbackHost: host) ?? '')
              : '';
          endpoints.add('$host:$port:$isTls:$sni');
        }
      }
    } else {
      for (final protocol in node.protocols) {
        final host = _normalize(protocol.address).isNotEmpty
            ? _normalize(protocol.address)
            : fallbackHost;
        if (host.isEmpty || protocol.port < 1 || protocol.port > 65535) {
          continue;
        }
        final isTls = isTlsNodeProtocol(protocol);
        final sni = isTls
            ? (extractProtocolSni(protocol, fallbackHost: host) ?? '')
            : '';
        endpoints.add('$host:${protocol.port}:$isTls:$sni');
      }
    }
    final sorted = endpoints.toList()..sort();
    return '${node.id.trim()}|${sorted.join(',')}';
  }

  /// Проверяет, соответствует ли [node] событию реального подключения.
  ///
  /// Требует совпадения непустого `nodeId` и (если передан адрес) принадлежности
  /// адреса узлу, чтобы один упавший сервер не красил соседей на общем IP/CDN.
  static bool matchesNode(
    SubscriptionNode node, {
    required String nodeId,
    required String nodeAddress,
  }) {
    final id = nodeId.trim();
    if (id.isEmpty || node.id.trim() != id) return false;
    final address = _normalize(nodeAddress);
    return address.isEmpty || node.ownsAddress(address);
  }

  static String _normalize(String? raw) =>
      raw == null ? '' : normalizeProbeHost(raw).toLowerCase();
}

/// Итог проверки одного узла.
@immutable
class ServerHealthResult {
  /// Создаёт результат проверки.
  const ServerHealthResult({
    required this.state,
    this.latencyMs,
    this.checkedAt,
    this.method = ServerHealthMethod.tcp,
  });

  /// Итоговое состояние.
  final ServerHealthState state;

  /// Время ответа, мс (только для [ServerHealthState.reachable]).
  final int? latencyMs;

  /// Когда получен результат.
  final DateTime? checkedAt;

  /// Способ проверки.
  final ServerHealthMethod method;

  /// Актуален ли результат на момент [now].
  bool isFreshAt(
    DateTime now, {
    Duration ttl = ServerConstants.healthResultTtl,
  }) {
    if (state == ServerHealthState.checking) return true;
    final at = checkedAt;
    if (at == null) return false;
    return now.difference(at) < ttl;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServerHealthResult &&
          state == other.state &&
          latencyMs == other.latencyMs &&
          checkedAt == other.checkedAt &&
          method == other.method;

  @override
  int get hashCode => Object.hash(state, latencyMs, checkedAt, method);
}

/// Снимок проверки серверов одного провайдера.
///
/// Ключи карты строятся через [ServerHealthKey.of]: после обновления подписки
/// свежий результат сохраняется для того же узла с теми же адресами и SNI, но
/// автоматически сбрасывается при смене адреса/SNI или истечении срока [ttl].
@immutable
class ServerHealthReport {
  /// Создаёт снимок отчёта.
  ServerHealthReport({
    required Map<String, ServerHealthResult> results,
    this.inProgress = false,
    this.checkedAt,
    this.ttl = ServerConstants.healthResultTtl,
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        results = UnmodifiableMapView<String, ServerHealthResult>(
          Map<String, ServerHealthResult>.of(results),
        );

  final DateTime Function() _clock;

  /// Результаты узлов, сгруппированные по [ServerHealthKey.of].
  final Map<String, ServerHealthResult> results;

  /// Идёт ли проверка сейчас.
  final bool inProgress;

  /// Когда завершилась (или последний раз обновилась) проверка.
  final DateTime? checkedAt;

  /// Срок годности записей отчёта.
  final Duration ttl;

  /// Результат для узла [node]; null — не проверялся или уже устарел.
  ServerHealthResult? resultFor(SubscriptionNode node, {DateTime? now}) {
    final result = results[ServerHealthKey.of(node)];
    if (result == null) return null;
    final reference = now ?? _clock();
    if (!result.isFreshAt(reference, ttl: ttl)) return null;
    return result;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ServerHealthReport ||
        inProgress != other.inProgress ||
        checkedAt != other.checkedAt ||
        ttl != other.ttl ||
        results.length != other.results.length) {
      return false;
    }
    for (final entry in results.entries) {
      if (other.results[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    var entriesHash = 0;
    for (final entry in results.entries) {
      entriesHash ^= Object.hash(entry.key, entry.value);
    }
    return Object.hash(inProgress, checkedAt, ttl, results.length, entriesHash);
  }
}
