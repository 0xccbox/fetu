part of 'tunnel_live_switcher.dart';

extension TunnelLiveSwitcherSync on TunnelLiveSwitcher {
  /// Результат синхронизации активного узла с обновлённой подпиской.
  ///
  /// Возвращает новый узел, кандидаты и релей; `reloaded == true`, если ядро
  /// действительно получило новый конфиг (при неизменном конфиге `reloadConfig`
  /// не вызывается, чтобы не рвать текущие сокеты).
  Future<
      ({
        ServerNode node,
        List<ServerNode> candidates,
        ServerNode? relay,
        bool reloaded
      })> syncUpdatedNode({
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode updatedNode,
    required List<ServerNode> updatedCandidates,
    required List<ServerNode> updatedRelays,
    required ServerNode? currentNode,
    required ServerNode? currentRelay,
    required TunnelConfigComposer config,
    required int? tunMtu,
    bool? killSwitchEnabled,
  }) async {
    final candidates =
        TunnelLiveSwitcher.mergeCandidates(updatedNode, updatedCandidates);
    final target = currentNode == null
        ? updatedNode
        : candidates.firstWhere(
            (c) => c.candidateKey == currentNode.candidateKey,
            orElse: () => candidates.firstWhere(
              (c) => c.protocol == currentNode.protocol,
              orElse: () => updatedNode,
            ),
          );
    final nextRelay = _matchRelay(currentRelay, updatedRelays);
    config.sync(target: target);

    if (isMock || channel == null) {
      return (
        node: target,
        candidates: candidates,
        relay: nextRelay,
        reloaded: false,
      );
    }

    final configJson = await config.generateAsync(
      target,
      relayNode: nextRelay,
      tunMtu: tunMtu,
    );
    if (config.isUnchanged(configJson)) {
      return (
        node: target,
        candidates: candidates,
        relay: nextRelay,
        reloaded: false,
      );
    }

    try {
      await channel.reloadConfig(
        configJson,
        killSwitchEnabled: killSwitchEnabled,
      );
    } catch (_) {
      await config.stopUnusedModules([currentNode, currentRelay]);
      rethrow;
    }
    config.markApplied(configJson);
    await config.stopUnusedModules([target, nextRelay]);
    return (
      node: target,
      candidates: candidates,
      relay: nextRelay,
      reloaded: true,
    );
  }

  /// Перезагружает конфиг правил при изменении JSON либо по явному запросу.
  ///
  /// Возвращает `true`, если выполнялся живой `reloadConfig` (который уже
  /// атомарно передал `killSwitchEnabled` в нативный слой).
  Future<bool> applyRulesIfChanged({
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode? node,
    required ServerNode? relayNode,
    required TunnelConfigComposer config,
    required int? tunMtu,
    bool? killSwitchEnabled,
    bool forceReload = false,
    bool resetConnectionsOnUnchanged = false,
  }) async {
    if (isMock || node == null || channel == null) return false;
    config.sync();
    final configJson = await config.generateAsync(
      node,
      relayNode: relayNode,
      tunMtu: tunMtu,
    );
    if (config.isUnchanged(configJson) && !forceReload) {
      if (resetConnectionsOnUnchanged) {
        final resetOk = await channel.resetConnections();
        if (!resetOk) {
          await channel.reloadConfig(
            configJson,
            killSwitchEnabled: killSwitchEnabled,
          );
          config.markApplied(configJson);
          return true;
        }
      }
      return false;
    }
    await channel.reloadConfig(
      configJson,
      killSwitchEnabled: killSwitchEnabled,
    );
    config.markApplied(configJson);
    return true;
  }

  static ServerNode? _matchRelay(
    ServerNode? current,
    List<ServerNode> updatedRelays,
  ) {
    if (updatedRelays.isEmpty) return null;
    if (current != null) {
      for (final relay in updatedRelays) {
        if ((relay.isAutoSelectable || !current.isAutoSelectable) &&
            relay.id == current.id &&
            relay.effectiveChannelKey == current.effectiveChannelKey) {
          return relay;
        }
      }
      for (final relay in updatedRelays) {
        if ((relay.isAutoSelectable || !current.isAutoSelectable) &&
            relay.id == current.id &&
            relay.protocol == current.protocol) {
          return relay;
        }
      }
      for (final relay in updatedRelays) {
        if ((relay.isAutoSelectable || !current.isAutoSelectable) &&
            relay.id == current.id) {
          return relay;
        }
      }
    }
    for (final relay in updatedRelays) {
      if (relay.isAutoSelectable) return relay;
    }
    return null;
  }
}
