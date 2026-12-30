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

  Future<void> _markApplied() => _config.markNodeAppliedAsync(
        _currentNode(),
        relayNode: _relayResolver.currentRelayNode,
        tunMtu: _tunMtu(),
      );

  /// Переключает активный туннель на резервный каскадный узел без разрыва.
  Future<bool> switchToBackupRelay() async {
    final node = _currentNode();
    if (_status.isDisposed || !canReloadTunnel || node == null) return false;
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
      decorator: _config.decorateNode,
      modules: _config.moduleCoordinator,
    );
    if (_status.isDisposed) return false;
    if (!switched) {
      if (recovering) _status.cancelRecovery();
      return false;
    }
    await _markApplied();
    unawaited(_status.persistSession());
    final ok = recovering
        ? await _status.finishRecoveryIfNeeded(verifyTraffic: true)
        : await _status.verifyActiveConnection();
    if (_status.isDisposed) return false;
    if (!ok) {
      _relayResolver.markFailed(_relayResolver.currentRelayNode ?? node);
      return false;
    }
    await _config.stopUnusedModules([node, _relayResolver.currentRelayNode]);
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
      previousRelays: prevRelays,
      previousRelay: prevRelay,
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
        decorator: _config.decorateNode,
        modules: _config.moduleCoordinator,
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
    final previousRelays = _relayResolver.relayCandidates;
    final previousRelay = _relayResolver.currentRelayNode;
    final forceReload = _status.current == ConnectionState.error;
    final nextCandidates = (candidates != null && candidates.isNotEmpty)
        ? candidates
        : previousCandidates;
    await _runLiveSwitch(
      previousNode: current,
      previousCandidates: previousCandidates,
      previousRelays: previousRelays,
      previousRelay: previousRelay,
      action: () => _liveSwitcher.switchProtocol(
        channel: _channel,
        isMock: _isMock,
        protocol: protocol,
        channelKey: channelKey,
        current: current,
        candidates: nextCandidates,
        currentRelay: _relayResolver.currentRelayNode,
        splitRules: _config.splitRules,
        ruleSets: _config.ruleSets,
        routing: _config.routing,
        tunMtu: _tunMtu(),
        forceReload: forceReload,
        killSwitchEnabled: _killSwitchEnabled(),
        decorator: _config.decorateNode,
        modules: _config.moduleCoordinator,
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
    required List<ServerNode> previousRelays,
    required ServerNode? previousRelay,
    ServerNode? syncTarget,
    void Function()? onRollback,
    required Future<LiveSwitchResult> Function() action,
  }) async {
    if (_status.isDisposed) return;
    final recovering = _status.current == ConnectionState.error;
    if (recovering) _status.beginRecovery();
    _config.sync(target: syncTarget);
    try {
      await _adoptLiveSwitch(await action(), wasRecovering: recovering);
    } on LiveSwitchFailure catch (failure) {
      if (_status.isDisposed) rethrow;
      onRollback?.call();
      _updateSelection(previousNode, previousCandidates);
      _restoreConfigContext(previousNode);
      await _config.stopUnusedModules([previousNode, previousRelay]);
      if (recovering || !failure.rolledBack) {
        if (!failure.rolledBack && _killSwitchEnabled()) {
          await _engageKillSwitch();
        } else {
          _status.cancelRecovery();
        }
      }
      rethrow;
    } on StateError {
      if (_status.isDisposed) rethrow;
      // Ядро уже приняло новый конфиг, но трафик через него не прошёл:
      // возвращаем не только выбор в памяти, но и прежний конфиг ядра,
      // иначе `currentNode` и туннель расходятся до следующего переключателя.
      final rolledBack = await _rollbackAfterFailedVerification(
        previousNode: previousNode,
        previousRelays: previousRelays,
        previousRelay: previousRelay,
      );
      onRollback?.call();
      _updateSelection(previousNode, previousCandidates);
      await _config.stopUnusedModules([previousNode, previousRelay]);
      if (previousNode != null) {
        unawaited(_notification.push(previousNode));
        unawaited(_status.persistSession());
      }
      if (!rolledBack &&
          _killSwitchEnabled() &&
          _status.current != ConnectionState.disconnected &&
          _status.current != ConnectionState.disconnecting) {
        await _engageKillSwitch();
      } else if (recovering && _status.current == ConnectionState.error) {
        _status.cancelRecovery();
      }
      rethrow;
    }
  }

  void _restoreConfigContext(ServerNode? previousNode) {
    try {
      if (previousNode != null) _config.sync(target: previousNode);
    } catch (_) {
      // Следующий reload сам пересоберёт правила; снимок сбрасываем ниже.
    }
    _config.resetApplied();
  }

  Future<bool> _rollbackAfterFailedVerification({
    required ServerNode? previousNode,
    required List<ServerNode> previousRelays,
    required ServerNode? previousRelay,
  }) async {
    _relayResolver.reset(previousRelays);
    _relayResolver.setCurrent(previousRelay);
    final node = previousNode;
    if (node == null) {
      _config.resetApplied();
      return false;
    }
    final channel = _channel;
    if (_isMock || channel == null) {
      try {
        _config.sync(target: node);
        await _config.markNodeAppliedAsync(
          node,
          relayNode: previousRelay,
          tunMtu: _tunMtu(),
        );
        return true;
      } catch (_) {
        _config.resetApplied();
        return false;
      }
    }
    if (_status.current == ConnectionState.disconnected ||
        _status.current == ConnectionState.disconnecting) {
      _config.resetApplied();
      return false;
    }
    try {
      _config.sync(target: node);
      await channel.reloadConfig(
        await _config.generateAsync(
          node,
          relayNode: previousRelay,
          tunMtu: _tunMtu(),
        ),
        killSwitchEnabled: _killSwitchEnabled(),
      );
      await _config.markNodeAppliedAsync(
        node,
        relayNode: previousRelay,
        tunMtu: _tunMtu(),
      );
      return true;
    } catch (_) {
      _config.resetApplied();
      return false;
    }
  }

  Future<void> _adoptLiveSwitch(
    LiveSwitchResult result, {
    bool wasRecovering = false,
  }) async {
    if (_status.isDisposed) return;
    _updateSelection(result.node, result.candidates);
    await _markApplied();
    // Узел и протокол могли измениться — обновляем подпись уведомления и память сессии.
    unawaited(_notification.push(result.node));
    unawaited(_status.persistSession());
    // Тот же канал/конфиг (обновился только порядок резервов): ядро не
    // перезагружалось, а лишний зонд трафика задерживал бы UI на секунды.
    if (!wasRecovering && !result.reloaded) return;
    final ok = wasRecovering
        ? await _status.finishRecoveryIfNeeded(verifyTraffic: true)
        : await _status.verifyActiveConnection(
            timeout: DiagnosticsConstants.liveSwitchVerifyTimeout,
            attempts: DiagnosticsConstants.liveSwitchVerifyAttempts,
            retryDelay: DiagnosticsConstants.liveSwitchVerifyRetryDelay,
          );
    if (_status.isDisposed) return;
    if (!ok) {
      throw StateError(DiagnosticsConstants.trafficVerificationFailedError);
    }
    await _config.stopUnusedModules([
      result.node,
      _relayResolver.currentRelayNode,
    ]);
  }
}
