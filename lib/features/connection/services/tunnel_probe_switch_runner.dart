import 'dart:async';

import 'package:fetu/core/platform/vpn_method_channel.dart';

import '../../../core/constants/diagnostics_constants.dart';
import '../models/connection_state.dart';
import '../models/server_node.dart';
import 'cascade_relay_resolver.dart';
import 'tunnel_config_composer.dart';
import 'tunnel_live_switcher.dart';
import 'tunnel_notification_bridge.dart';
import 'tunnel_status_coordinator.dart';

/// Исполнитель быстрого перебора кандидатов при автоматическом failover.
///
/// Отличия от ручного `switchProtocol`:
/// - короткий зонд трафика (по умолчанию 1 попытка по 3 с вместо 2×4 с);
/// - без промежуточного отката к уже мёртвому каналу между итерациями (один общий
///   возврат в исходную точку делает [runBatch] только если ни один кандидат не ожил);
/// - публичный статус `connected` появляется только после реального прохождения трафика,
///   а между итерациями держится `connecting` (чтобы подписчики DI не останавливали перебор).
class TunnelProbeSwitchRunner {
  /// Создаёт раннер над общими зависимостями туннеля.
  TunnelProbeSwitchRunner({
    required TunnelConfigComposer config,
    required TunnelStatusCoordinator status,
    required TunnelNotificationBridge notification,
    required CascadeRelayResolver relayResolver,
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode? Function() currentNode,
    required ServerNode? Function() currentRelay,
    required List<ServerNode> Function() candidates,
    required int? Function() tunMtu,
    required bool Function() killSwitchEnabled,
    required void Function(ServerNode? node, List<ServerNode> candidates)
        updateSelection,
    required Future<T> Function<T>(Future<T> Function()) enqueue,
  })  : _config = config,
        _status = status,
        _notification = notification,
        _relayResolver = relayResolver,
        _channel = channel,
        _isMock = isMock,
        _currentNode = currentNode,
        _currentRelay = currentRelay,
        _candidates = candidates,
        _tunMtu = tunMtu,
        _killSwitchEnabled = killSwitchEnabled,
        _updateSelection = updateSelection,
        _enqueue = enqueue;

  final TunnelConfigComposer _config;
  final TunnelStatusCoordinator _status;
  final TunnelNotificationBridge _notification;
  final CascadeRelayResolver _relayResolver;
  final VpnMethodChannel? _channel;
  final bool _isMock;
  final ServerNode? Function() _currentNode;
  final ServerNode? Function() _currentRelay;
  final List<ServerNode> Function() _candidates;
  final int? Function() _tunMtu;
  final bool Function() _killSwitchEnabled;
  final void Function(ServerNode? node, List<ServerNode> candidates)
      _updateSelection;
  final Future<T> Function<T>(Future<T> Function()) _enqueue;

  /// Выполняет одну пробу канала через собственную сериализацию очереди.
  ///
  /// Проходит через общий `TunnelOperationQueue` сервиса (инвариант №2).
  Future<void> runQueued(ProtocolType? protocol, [String? channelKey]) =>
      _enqueue(() => run(protocol: protocol, channelKey: channelKey));

  /// Не захватывает очередь на весь цикл целиком (иначе вложенные [runQueued]
  /// ждали бы очередь, которую уже держит сам цикл — дедлок). Очередь
  /// сериализует каждую атомарную итерацию [runQueued] и финальный откат.
  Future<bool> runBatchQueued(Future<bool> Function() body) => runBatch(body);

  Future<void> run({
    ProtocolType? protocol,
    String? channelKey,
  }) async {
    final current = _currentNode();
    if (_status.isDisposed || current == null) {
      throw const LiveSwitchFailure('disposed', rolledBack: false);
    }
    if (_status.current == ConnectionState.disconnected ||
        _status.current == ConnectionState.disconnecting) {
      throw const LiveSwitchFailure('disconnected', rolledBack: false);
    }
    final previousCandidates = _candidates();
    final candidates =
        previousCandidates.isEmpty ? <ServerNode>[current] : previousCandidates;
    final chosen = resolveTarget(
      candidates: candidates,
      protocol: protocol,
      channelKey: channelKey,
    );
    if (chosen == null) {
      throw const LiveSwitchFailure('protocol_unavailable', rolledBack: true);
    }

    _config.sync(target: chosen);
    final configJson = await _config.generateAsync(
      chosen,
      relayNode: _relayResolver.currentRelayNode,
      tunMtu: _tunMtu(),
    );
    try {
      final channel = _channel;
      if (channel != null && !_isMock) {
        await channel.reloadConfig(
          configJson,
          killSwitchEnabled: _killSwitchEnabled(),
        );
      }
      _config.markApplied(configJson);
    } catch (_) {
      // Нативный сервис сам вернул lastGoodConfig, если reload не прошёл.
      _config.sync(target: current);
      _config.resetApplied();
      _updateSelection(current, previousCandidates);
      await _config.stopUnusedModules([
        current,
        _relayResolver.currentRelayNode,
      ]);
      throw const LiveSwitchFailure('reload_failed', rolledBack: true);
    }
    _updateSelection(chosen, candidates);
    await _config.markNodeAppliedAsync(
      chosen,
      relayNode: _relayResolver.currentRelayNode,
      tunMtu: _tunMtu(),
    );

    final ok = _isMock ||
        await _status.probeCandidateTraffic(
          DiagnosticsConstants.failoverSwitchProbeTimeout,
          DiagnosticsConstants.failoverSwitchProbeAttempts,
        );
    if (_status.isDisposed) return;
    if (!ok) {
      await _config.stopUnusedModules([
        current,
        _relayResolver.currentRelayNode,
      ]);
      throw LiveSwitchFailure(
        StateError(DiagnosticsConstants.trafficVerificationFailedError),
        rolledBack: false,
      );
    }
    _status.completeVerifiedConnection();
    await _config.stopUnusedModules([
      chosen,
      _relayResolver.currentRelayNode,
    ]);
    unawaited(_notification.push(chosen));
    unawaited(_status.persistSession());
  }

  /// Обертка одного цикла перебора в «конверт» статуса: на время перебора `connecting`,
  /// по итогу — подтверждённый `connected` либо один откат к исходному узлу и `error`.
  Future<bool> runBatch(Future<bool> Function() body) async {
    final statusBefore = _status.current;
    final previousNode = _currentNode();
    final rawCandidates = _candidates();
    final previousCandidates = rawCandidates.isEmpty && previousNode != null
        ? <ServerNode>[previousNode]
        : rawCandidates;
    if (statusBefore != ConnectionState.disconnected &&
        statusBefore != ConnectionState.disconnecting) {
      _status.beginRecovery();
    }
    var ok = false;
    try {
      ok = await body();
    } catch (_) {
      ok = false;
    }
    if (_status.isDisposed) return false;
    if (ok && _status.current == ConnectionState.connected) return true;

    if (statusBefore == ConnectionState.disconnected ||
        _status.current == ConnectionState.disconnected) {
      await _config.stopAllModules();
      _status.set(ConnectionState.disconnected);
      return false;
    }
    final node = previousNode;
    if (node != null && !_isMock) {
      var rollbackMatchesPrevious = false;
      try {
        final recovered = await _enqueue(() async {
          if (_status.isDisposed) return false;
          _config.sync(target: node);
          final cfg = await _config.generateAsync(
            node,
            relayNode: _currentRelay(),
            tunMtu: _tunMtu(),
          );
          await _channel?.reloadConfig(
            cfg,
            killSwitchEnabled: _killSwitchEnabled(),
          );
          _config.markApplied(cfg);
          _updateSelection(node, previousCandidates);
          rollbackMatchesPrevious = true;
          return _status.probeCandidateTraffic(
            DiagnosticsConstants.failoverSwitchProbeTimeout,
            1,
          );
        });
        if (_status.isDisposed) return false;
        if (recovered) {
          _status.completeVerifiedConnection();
          await _config.stopUnusedModules([node, _currentRelay()]);
          return false;
        }
      } catch (_) {
        // Если reload не прошёл и натив вернул прежний конфиг, синхронизируем выбор в памяти.
        if (!rollbackMatchesPrevious) {
          _config.sync(target: node);
          _config.resetApplied();
          _updateSelection(node, previousCandidates);
        }
      }
    }
    await _config.stopAllModules();
    if (!_status.isDisposed) _status.set(ConnectionState.error);
    return false;
  }

  /// Находит целевой кандидат по точному ключу канала либо типу протокола.
  static ServerNode? resolveTarget({
    required List<ServerNode> candidates,
    ProtocolType? protocol,
    String? channelKey,
  }) {
    final supported =
        candidates.where(TunnelConfigComposer.canGenerate).toList();
    if (supported.isEmpty) return null;
    final key = channelKey?.trim();
    if (key != null && key.isNotEmpty) {
      for (final candidate in supported) {
        if (candidate.candidateKey == key ||
            candidate.effectiveChannelKey == key ||
            candidate.matchesSwitchKey(key)) {
          return candidate;
        }
      }
      if (protocol == null) return null;
    }
    if (protocol != null) {
      for (final candidate in supported) {
        if (candidate.protocol == protocol) return candidate;
      }
      return null;
    }
    return supported.first;
  }
}
