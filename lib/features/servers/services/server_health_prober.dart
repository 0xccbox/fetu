/// Зонд проверки доступности одного узла (TCP+TLS напрямую или в обход VPN).
///
/// Вынесен из `ServerHealthController` для соблюдения одной ответственности:
/// контроллер управляет очередью, кэшем и сроком годности, а здесь собрана
/// только логика зондирования одного [SubscriptionNode].
library;

import '../../../core/constants/server_constants.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/server_health.dart';
import 'ping_service.dart';
import 'tls_hello_probe.dart';

/// Зонд TCP в обход активного VPN (`null` — платформа не умеет обходить TUN).
typedef BypassTcpProbe = Future<bool?> Function(
  String host,
  int port,
  Duration timeout,
);

/// Зонд TLS в обход активного VPN (`null` — не поддерживается для хоста/ОС).
typedef BypassTlsProbe = Future<bool?> Function(
  String host,
  int port,
  String sni,
  Duration timeout,
);

/// Выполняет прямую (TCP + TLS ClientHello) или bypass-проверку одного узла.
class ServerHealthProber {
  /// Создаёт зонд поверх [PingService] и опциональных TLS/bypass-каналов.
  const ServerHealthProber({
    required PingService pingService,
    required TlsHelloProbe tlsProbe,
    BypassTcpProbe? bypassTcpProbe,
    BypassTlsProbe? bypassTlsProbe,
    Duration perNodeBudget = const Duration(seconds: 6),
    DateTime Function()? clock,
  })  : _pingService = pingService,
        _tlsProbe = tlsProbe,
        _bypassTcpProbe = bypassTcpProbe,
        _bypassTlsProbe = bypassTlsProbe,
        _perNodeBudget = perNodeBudget,
        _clock = clock;

  final PingService _pingService;
  final TlsHelloProbe _tlsProbe;
  final BypassTcpProbe? _bypassTcpProbe;
  final BypassTlsProbe? _bypassTlsProbe;
  final Duration _perNodeBudget;
  final DateTime Function()? _clock;

  DateTime _now() => (_clock ?? DateTime.now)();

  /// Есть ли настроенный bypass-зонд для работы при активном VPN.
  bool get supportsBypass => _bypassTcpProbe != null;

  /// Проверяет [node] напрямую либо в обход активного VPN ([bypassMode]).
  Future<ServerHealthResult> probe(
    SubscriptionNode node, {
    required bool bypassMode,
    required bool Function() canContinue,
  }) async {
    try {
      return bypassMode
          ? await _probeBypass(node, canContinue)
          : await _probeDirect(node, canContinue);
    } catch (_) {
      return ServerHealthResult(
        state: ServerHealthState.unreachable,
        checkedAt: _now(),
        method: bypassMode ? ServerHealthMethod.bypass : ServerHealthMethod.tcp,
      );
    }
  }

  Future<ServerHealthResult> _probeDirect(
    SubscriptionNode node,
    bool Function() canContinue,
  ) async {
    final targets = extractServerProbeTargets(node);
    final budget = Stopwatch()..start();
    final sample = await _pingService.measureNode(
      node,
      forceRefresh: true,
      shouldContinue: canContinue,
      allowBypass: false,
    );
    if (!sample.isReachable) {
      return ServerHealthResult(
        state: ServerHealthState.unreachable,
        checkedAt: _now(),
        method: ServerHealthMethod.tcp,
      );
    }
    final tlsTargets = [
      for (final t in targets)
        if (t.isTls) t,
    ];
    if (tlsTargets.isEmpty) {
      return ServerHealthResult(
        state: ServerHealthState.reachable,
        latencyMs: sample.latencyMs,
        checkedAt: sample.measuredAt,
        method: ServerHealthMethod.tcp,
      );
    }
    for (final target in tlsTargets) {
      final remaining = _perNodeBudget - budget.elapsed;
      if (!canContinue() || remaining <= Duration.zero) break;
      final timeout = remaining < ServerConstants.tlsProbeTimeout
          ? remaining
          : ServerConstants.tlsProbeTimeout;
      final rtt = await _tlsProbe(
        target.host,
        target.port,
        target.sni,
        timeout,
      );
      if (rtt != null) {
        return ServerHealthResult(
          state: ServerHealthState.reachable,
          latencyMs: rtt.inMilliseconds,
          checkedAt: _now(),
          method: ServerHealthMethod.tls,
        );
      }
    }
    // Если есть открытый plain-TCP протокол (например, Shadowsocks), не красим
    // узел в красный только из-за сброса TLS-канала.
    if (targets.any((t) => !t.isTls)) {
      return ServerHealthResult(
        state: ServerHealthState.reachable,
        latencyMs: sample.latencyMs,
        checkedAt: sample.measuredAt,
        method: ServerHealthMethod.tcp,
      );
    }
    return ServerHealthResult(
      state: ServerHealthState.unreachable,
      checkedAt: _now(),
      method: ServerHealthMethod.tls,
    );
  }

  Future<ServerHealthResult> _probeBypass(
    SubscriptionNode node,
    bool Function() canContinue,
  ) async {
    final tcpBypass = _bypassTcpProbe;
    final targets = extractServerProbeTargets(node);
    if (tcpBypass == null || targets.isEmpty) {
      return ServerHealthResult(
        state: ServerHealthState.unsupported,
        checkedAt: _now(),
        method: ServerHealthMethod.none,
      );
    }
    final budget = Stopwatch()..start();
    var sawFalse = false;
    var sawNull = false;
    for (final target in targets) {
      final remaining = _perNodeBudget - budget.elapsed;
      if (!canContinue() || remaining <= Duration.zero) break;
      final tcpTimeout = remaining < ServerConstants.tcpPingTimeout
          ? remaining
          : ServerConstants.tcpPingTimeout;
      final tcpOk = await tcpBypass(target.host, target.port, tcpTimeout);
      if (tcpOk == null) {
        sawNull = true;
        continue;
      }
      if (!tcpOk) {
        sawFalse = true;
        continue;
      }
      final tlsBypass = _bypassTlsProbe;
      var tlsVerified = false;
      final tlsRemaining = _perNodeBudget - budget.elapsed;
      if (target.isTls &&
          target.sni != null &&
          tlsBypass != null &&
          tlsRemaining > Duration.zero) {
        final tlsTimeout = tlsRemaining < ServerConstants.tlsProbeTimeout
            ? tlsRemaining
            : ServerConstants.tlsProbeTimeout;
        final tlsOk = await tlsBypass(
          target.host,
          target.port,
          target.sni!,
          tlsTimeout,
        );
        if (tlsOk == false) {
          sawFalse = true;
          continue;
        }
        tlsVerified = tlsOk == true;
      }
      return ServerHealthResult(
        state: ServerHealthState.reachable,
        checkedAt: _now(),
        method:
            tlsVerified ? ServerHealthMethod.bypass : ServerHealthMethod.tcp,
      );
    }
    if (sawFalse) {
      return ServerHealthResult(
        state: ServerHealthState.unreachable,
        checkedAt: _now(),
        method: ServerHealthMethod.bypass,
      );
    }
    // При активном VPN нельзя откатываться на прямой сокет: он уйдёт сквозь
    // туннель и нарисует ложную зелёную точку заблокированному серверу.
    if (sawNull) {
      return ServerHealthResult(
        state: ServerHealthState.unsupported,
        checkedAt: _now(),
        method: ServerHealthMethod.none,
      );
    }
    return ServerHealthResult(
      state: ServerHealthState.unreachable,
      checkedAt: _now(),
      method: ServerHealthMethod.bypass,
    );
  }
}
