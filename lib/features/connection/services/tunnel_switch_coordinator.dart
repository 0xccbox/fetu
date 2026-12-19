import 'dart:async';

import '../../../core/constants/diagnostics_constants.dart';
import '../../../core/platform/vpn_method_channel.dart';
import '../models/connection_state.dart';
import '../models/server_node.dart';
import 'cascade_relay_resolver.dart';
import 'tunnel_config_composer.dart';
import 'tunnel_live_switcher.dart';
import 'tunnel_notification_bridge.dart';
import 'tunnel_status_coordinator.dart';

/// Исполнитель Zero-Drop переключений узла, протокола и каскадного релея.
///
/// Вынесено из [VpnConnectionService] для соблюдения SRP: изолирует сборку
/// кандидатов, откат при сбое `reloadConfig`, активацию Kill Switch при не-
/// обратимом откате и повторную верификацию трафика (AGENTS.md, #8 и #9).
class TunnelSwitchCoordinator {
  /// Создаёт координатор live-переключений.
  TunnelSwitchCoordinator({
    required TunnelLiveSwitcher liveSwitcher,
    required TunnelConfigComposer config,
    required TunnelStatusCoordinator status,
    required TunnelNotificationBridge notification,
    required CascadeRelayResolver relayResolver,
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode? Function() currentNode,
    required List<ServerNode> Function() protocolCandidates,
    required int? Function() tunMtu,
    required bool Function() killSwitchEnabled,
    required Future<void> Function() engageKillSwitch,
    required void Function(ServerNode? node, List<ServerNode> candidates)
        updateSelection,
  })  : _liveSwitcher = liveSwitcher,
        _config = config,
        _status = status,
        _notification = notification,
        _relayResolver = relayResolver,
        _channel = channel,
        _isMock = isMock,
        _currentNode = currentNode,
        _protocolCandidates = protocolCandidates,
        _tunMtu = tunMtu,
        _killSwitchEnabled = killSwitchEnabled,
        _engageKillSwitch = engageKillSwitch,
        _updateSelection = updateSelection;

  final TunnelLiveSwitcher _liveSwitcher;
  final TunnelConfigComposer _config;
  final TunnelStatusCoordinator _status;
  final TunnelNotificationBridge _notification;
  final CascadeRelayResolver _relayResolver;
  final VpnMethodChannel? _channel;
  final bool _isMock;
  final ServerNode? Function() _currentNode;
  final List<ServerNode> Function() _protocolCandidates;
  final int? Function() _tunMtu;
  final bool Function() _killSwitchEnabled;
  final Future<void> Function() _engageKillSwitch;
  final void Function(ServerNode? node, List<ServerNode> candidates)
      _updateSelection;

  bool get canReloadTunnel =>
      _status.current.isActive || _status.current == ConnectionState.error;

  void _markApplied() => _config.markNodeApplied(
        _currentNode(),
        relayNode: _relayResolver.currentRelayNode,
        tunMtu: _tunMtu(),
      );

  /// Переключает активный туннель на резервный каскадный узел без разрыва.
  Future<bool> switchToBackupRelay() async {
    final node = _currentNode();
    if (!canReloadTunnel || node == null) return false;
    final recovering = _status.current == ConnectionState.error;
    if (recovering) _status.beginRecovery();
    _config.sync();
    final switched = await _liveSwitcher.switchBackupRelay(
      channel: _channel,
      isMock: _isMock,
      exitNode: node,
      relayResolver: _relayResolver,
      splitRules: _config.splitRules,
      ruleSets: _config.ruleSets,
      routing: _config.routing,
      tunMtu: _tunMtu(),
      killSwitchEnabled: _killSwitchEnabled(),
    );
    if (!switched) {
      if (recovering) _status.cancelRecovery();
      return false;
    }
    _markApplied();
    unawaited(_status.persistSession());
    final ok = recovering
        ? await _status.finishRecoveryIfNeeded(verifyTraffic: true)
        : await _status.verifyActiveConnection();
    if (!ok) {
      _relayResolver.markFailed(_relayResolver.currentRelayNode ?? node);
      return false;
    }
    return true;
  }

  /// Переключает туннель на другой выходной узел без разрыва сессии.
  Future<void> switchNode(
    ServerNode node, {
    List<ServerNode> fallbackNodes = const <ServerNode>[],
    List<ServerNode> relayCandidates = const <ServerNode>[],
    bool isSmart = false,
    String? smartReason,
  }) async {
    if (!canReloadTunnel) return;
    final prevNode = _currentNode();
    final prevCandidates = _protocolCandidates();
    final prevRelays = _relayResolver.relayCandidates;
    final prevRelay = _relayResolver.currentRelayNode;
    final prevSmart = _status.isSmartSession;
    final prevReason = _status.smartReason;

    final candidates = TunnelLiveSwitcher.mergeCandidates(node, fallbackNodes);
    _updateSelection(prevNode, candidates);
    _relayResolver.reset(relayCandidates);
    _status.setSmartSession(isSmart: isSmart, reason: smartReason);

    await _runLiveSwitch(
      previousNode: prevNode,
      previousCandidates: prevCandidates,
      syncTarget: node,
      onRollback: () =>
          _status.setSmartSession(isSmart: prevSmart, reason: prevReason),
      action: () => _liveSwitcher.switchNode(
        channel: _channel,
        isMock: _isMock,
        target: node,
        candidates: candidates,
        relayResolver: _relayResolver,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _tunMtu(),
        previousNode: prevNode,
        previousRelays: prevRelays,
        previousRelay: prevRelay,
        killSwitchEnabled: _killSwitchEnabled(),
      ),
    );
  }

  /// Переключает канал активного узла (`null` — автоматический порядок).
  ///
  /// [channelKey] — точный канал (протокол + транспорт).
  Future<void> switchProtocol(
    ProtocolType? protocol, {
    String? channelKey,
    List<ServerNode>? candidates,
  }) async {
    final current = _currentNode();
    if (!canReloadTunnel || current == null) return;
    final previousCandidates = _protocolCandidates();
    final forceReload = _status.current == ConnectionState.error;
    await _runLiveSwitch(
      previousNode: current,
      previousCandidates: previousCandidates,
      action: () => _liveSwitcher.switchProtocol(
        channel: _channel,
        isMock: _isMock,
        protocol: protocol,
        channelKey: channelKey,
        current: current,
        candidates: (candidates != null && candidates.isNotEmpty)
            ? candidates
            : previousCandidates,
        currentRelay: _relayResolver.currentRelayNode,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _tunMtu(),
        forceReload: forceReload,
        killSwitchEnabled: _killSwitchEnabled(),
      ),
    );
  }

  /// Переключает точный канал по ключу (используется failover-ом).
  Future<void> switchChannel(String channelKey) async {
    final current = _currentNode();
    if (!canReloadTunnel || current == null) return;
    final candidates = _protocolCandidates();
    ServerNode? target;
    for (final candidate in candidates) {
      if (candidate.candidateKey == channelKey) {
        target = candidate;
        break;
      }
    }
    if (target == null) {
      for (final candidate in candidates) {
        if (candidate.effectiveChannelKey == channelKey) {
          target = candidate;
          break;
        }
      }
    }
    if (target == null) {
      throw LiveSwitchFailure(
        StateError('channel_unavailable'),
        rolledBack: true,
      );
    }
    await switchProtocol(
      target.protocol,
      channelKey: target.candidateKey,
      candidates: candidates,
    );
  }

  Future<void> _runLiveSwitch({
    required ServerNode? previousNode,
    required List<ServerNode> previousCandidates,
    ServerNode? syncTarget,
    void Function()? onRollback,
    required Future<LiveSwitchResult> Function() action,
  }) async {
    final recovering = _status.current == ConnectionState.error;
    if (recovering) _status.beginRecovery();
    _config.sync(target: syncTarget);
    try {
      await _adoptLiveSwitch(await action(), wasRecovering: recovering);
    } on LiveSwitchFailure catch (failure) {
      onRollback?.call();
      _updateSelection(previousNode, previousCandidates);
      if (recovering || !failure.rolledBack) {
        if (!failure.rolledBack && _killSwitchEnabled()) {
          await _engageKillSwitch();
        } else {
          _status.cancelRecovery();
        }
      }
      rethrow;
    } on StateError {
      if (!recovering) {
        onRollback?.call();
        _updateSelection(previousNode, previousCandidates);
      }
      rethrow;
    }
  }

  Future<void> _adoptLiveSwitch(
    LiveSwitchResult result, {
    bool wasRecovering = false,
  }) async {
    _updateSelection(result.node, result.candidates);
    _markApplied();
    // Узел и протокол могли измениться — обновляем подпись уведомления и память сессии.
    unawaited(_notification.push(result.node));
    unawaited(_status.persistSession());
    final ok = wasRecovering
        ? await _status.finishRecoveryIfNeeded(verifyTraffic: true)
        : await _status.verifyActiveConnection();
    if (!ok) {
      throw StateError(DiagnosticsConstants.trafficVerificationFailedError);
    }
  }
}
