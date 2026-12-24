/// Синхронизация правил маршрутизации и обновлённой подписки с живым туннелем.
library;

import 'dart:async';

import '../../../core/platform/vpn_method_channel.dart';
import '../models/connection_state.dart';
import '../models/server_node.dart';
import 'cascade_relay_resolver.dart';
import 'tunnel_config_composer.dart';
import 'tunnel_live_switcher.dart';
import 'tunnel_notification_bridge.dart';
import 'tunnel_status_coordinator.dart';

/// Применяет изменения Split Tunneling и обновлённых узлов подписки к
/// активному туннелю через Zero-Drop Live Reload.
///
/// Выделен из `VpnConnectionService` (AGENTS.md №1, SRP).
class TunnelRulesSync {
  /// Создаёт координатор синхронизации правил и подписки.
  TunnelRulesSync({
    required TunnelLiveSwitcher liveSwitcher,
    required TunnelConfigComposer config,
    required TunnelStatusCoordinator status,
    required TunnelNotificationBridge notification,
    required CascadeRelayResolver relayResolver,
    required VpnMethodChannel? channel,
    required bool isMock,
    required ServerNode? Function() currentNode,
    required int? Function() tunMtu,
    required void Function(ServerNode node, List<ServerNode> candidates)
        adoptNode,
    Future<void> Function(bool enabled)? setNativeKillSwitch,
  })  : _liveSwitcher = liveSwitcher,
        _config = config,
        _status = status,
        _notification = notification,
        _relayResolver = relayResolver,
        _channel = channel,
        _isMock = isMock,
        _currentNode = currentNode,
        _tunMtu = tunMtu,
        _adoptNode = adoptNode,
        _setNativeKillSwitch = setNativeKillSwitch;

  final TunnelLiveSwitcher _liveSwitcher;
  final TunnelConfigComposer _config;
  final TunnelStatusCoordinator _status;
  final TunnelNotificationBridge _notification;
  final CascadeRelayResolver _relayResolver;
  final VpnMethodChannel? _channel;
  final bool _isMock;
  final ServerNode? Function() _currentNode;
  final int? Function() _tunMtu;
  final void Function(ServerNode node, List<ServerNode> candidates) _adoptNode;
  final Future<void> Function(bool enabled)? _setNativeKillSwitch;
  bool _pendingStrictReset = false;

  /// Применяет режим «Строгая изоляция»: атомарно перезагружает маршрутизацию,
  /// сбрасывает старые соединения и синхронизирует нативный Kill Switch.
  Future<void> applyStrictIsolation({
    required bool effectiveKillSwitch,
    required bool enabled,
  }) async {
    if (_status.current == ConnectionState.disconnected) {
      _pendingStrictReset = false;
      if (!effectiveKillSwitch) {
        await _setNativeKillSwitch?.call(false);
      }
      return;
    }
    if (_status.current == ConnectionState.error) {
      _pendingStrictReset = false;
      // Снятие изоляции в hold-режиме обязано разблокировать сеть; в обычной
      // не-hold ошибке запрещаем взводить WFP/Blackhole до повторного connect().
      if (_status.isKillSwitchHold || !effectiveKillSwitch) {
        await _setNativeKillSwitch?.call(effectiveKillSwitch);
      }
      return;
    }
    if (_status.current.isTransitioning) {
      _pendingStrictReset = enabled;
      _status.deferRulesFlush();
      return;
    }
    _pendingStrictReset = false;
    final reloaded = await _liveSwitcher.applyRulesIfChanged(
      channel: _channel,
      isMock: _isMock,
      node: _currentNode(),
      relayNode: _relayResolver.currentRelayNode,
      config: _config,
      tunMtu: _tunMtu(),
      killSwitchEnabled: effectiveKillSwitch,
      resetConnectionsOnUnchanged: enabled,
    );
    // При неизменном конфиге reloadConfig не вызывался — обновляем нативный Kill Switch отдельно.
    if (!reloaded) {
      await _setNativeKillSwitch?.call(effectiveKillSwitch);
    }
  }

  /// Применяет изменившиеся правила маршрутизации, если туннель подключён.
  Future<void> applyIfChanged({
    bool? killSwitchEnabled,
    bool forceReload = false,
    bool resetConnectionsOnUnchanged = false,
  }) async {
    if (_status.current != ConnectionState.connected) {
      if (_status.current.isTransitioning) _status.deferRulesFlush();
      return;
    }
    final resetSockets = resetConnectionsOnUnchanged || _pendingStrictReset;
    _pendingStrictReset = false;
    final reloaded = await _liveSwitcher.applyRulesIfChanged(
      channel: _channel,
      isMock: _isMock,
      node: _currentNode(),
      relayNode: _relayResolver.currentRelayNode,
      config: _config,
      tunMtu: _tunMtu(),
      killSwitchEnabled: killSwitchEnabled,
      forceReload: forceReload,
      resetConnectionsOnUnchanged: resetSockets,
    );
    if (!reloaded && killSwitchEnabled != null) {
      await _setNativeKillSwitch?.call(killSwitchEnabled);
    }
  }

  /// Перезагружает живой туннель с новым уровнем стелса (фрагментация/отпечаток).
  Future<bool> escalateStealth() async {
    if (_status.current != ConnectionState.connected) return false;
    return _liveSwitcher.applyRulesIfChanged(
      channel: _channel,
      isMock: _isMock,
      node: _currentNode(),
      relayNode: _relayResolver.currentRelayNode,
      config: _config,
      tunMtu: _tunMtu(),
      forceReload: true,
      resetConnectionsOnUnchanged: true,
    );
  }

  /// Синхронизирует активный туннель с обновлённым узлом подписки.
  Future<void> syncSubscription({
    ServerNode? updatedNode,
    List<ServerNode> updatedCandidates = const <ServerNode>[],
    List<ServerNode> updatedRelays = const <ServerNode>[],
    bool? killSwitchEnabled,
  }) async {
    if (updatedNode == null) {
      await applyIfChanged(killSwitchEnabled: killSwitchEnabled);
      return;
    }
    if (_status.current != ConnectionState.connected) {
      if (_status.current.isTransitioning) _status.deferRulesFlush();
      return;
    }
    final result = await _liveSwitcher.syncUpdatedNode(
      channel: _channel,
      isMock: _isMock,
      updatedNode: updatedNode,
      updatedCandidates: updatedCandidates,
      updatedRelays: updatedRelays,
      currentNode: _currentNode(),
      currentRelay: _relayResolver.currentRelayNode,
      config: _config,
      tunMtu: _tunMtu(),
      killSwitchEnabled: killSwitchEnabled,
    );
    _relayResolver.reset(updatedRelays);
    _relayResolver.setCurrent(result.relay);
    _adoptNode(result.node, result.candidates);
    if (result.reloaded) {
      unawaited(_notification.push(result.node));
      unawaited(_status.persistSession());
    }
  }
}
