/// Выбор следующего канала/протокола при failover и вызов обработчика переключения.
///
/// Выделено из [FailoverOrchestrator] для соблюдения SRP и лимита строк (AGENTS.md #1).
library;

import 'dart:async';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/failover_event.dart';
import 'package:fetu/features/failover/models/failover_strategy.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:flutter/foundation.dart';

/// Колбэк переключения протокола на активном туннеле.
typedef ProtocolSwitchHandler = Future<void> Function(ProtocolType target);

/// Колбэк переключения точного канала (протокол + транспорт).
typedef ChannelSwitchHandler = Future<void> Function(String channelKey);

/// Выбирает резервный канал/протокол и делегирует переключение в сервис туннеля.
class FailoverChannelSelector {
  const FailoverChannelSelector._();

  /// Отправляет событие failover в [controller], если поток ещё открыт.
  static void emitEvent(
    StreamController<FailoverEvent> controller, {
    required ProtocolType from,
    required ProtocolType to,
    required FailoverReason reason,
    required ProtocolHealth health,
    String? serverNodeId,
    String? errorDetails,
  }) {
    if (controller.isClosed) return;
    controller.add(
      FailoverEvent(
        timestamp: DateTime.now(),
        fromProtocol: from,
        toProtocol: to,
        reason: reason,
        health: health,
        serverNodeId: serverNodeId,
        errorDetails: errorDetails,
      ),
    );
  }

  /// Ищет кандидата по точному ключу канала (иначе по типу протокола).
  static ServerNode? findCandidate(
    List<ServerNode>? candidates,
    String? channelKey, {
    ProtocolType? fallbackProtocol,
  }) {
    if (candidates == null) return null;
    final key = channelKey?.trim();
    if (key != null && key.isNotEmpty) {
      for (final candidate in candidates) {
        if (candidate.candidateKey == key) return candidate;
      }
      for (final candidate in candidates) {
        if (candidate.effectiveChannelKey == key) return candidate;
      }
    }
    if (fallbackProtocol != null) {
      for (final candidate in candidates) {
        if (candidate.protocol == fallbackProtocol) return candidate;
      }
    }
    return null;
  }

  /// Первый доступный TCP-кандидат с непустым адресом и портом (для canary).
  static ServerNode? resolveCanaryTarget(
    List<ServerNode>? candidates, {
    String? entryId,
  }) {
    if (candidates == null) return null;
    final door = entryId?.trim().toLowerCase() ?? '';
    for (final node in candidates) {
      if (door.isNotEmpty &&
          (node.entryId?.trim().toLowerCase() ?? '') != door) {
        continue;
      }
      if (node.protocol.coreSupported &&
          node.supportsTcp &&
          node.address.isNotEmpty) {
        final port = node.config['port'] ?? node.config['server_port'];
        if (port is int && port > 0) return node;
      }
    }
    return null;
  }

  /// Определяет целевой канал/протокол при смене сети или `null`, если менять нечего.
  static ({ProtocolType protocol, String? channelKey})? resolveNetworkTarget({
    required ProtocolType currentProtocol,
    required String? currentChannelKey,
    required List<ServerNode>? availableCandidates,
    required List<ProtocolType>? availableProtocols,
    ProtocolType? preferredProtocol,
    String? preferredChannelKey,
    String? currentEntryId,
  }) {
    // Ручной модуль не заменяется сетевой эвристикой: остаётся до явного
    // переключения пользователем или до обычного failover по отказу.
    if (!currentProtocol.isAutoSelectable) return null;
    final wanted =
        _findOnDoor(availableCandidates, preferredChannelKey, currentEntryId) ??
            findCandidate(availableCandidates, preferredChannelKey);
    if (wanted != null &&
        wanted.isAutoSelectable &&
        !_sameChannel(currentChannelKey, wanted)) {
      return (protocol: wanted.protocol, channelKey: wanted.candidateKey);
    }
    if (preferredProtocol != null &&
        preferredProtocol.isAutoSelectable &&
        preferredProtocol != currentProtocol &&
        (availableProtocols?.contains(preferredProtocol) ?? true)) {
      final onDoor = _findProtocolOnDoor(
        availableCandidates,
        preferredProtocol,
        currentEntryId,
      );
      return (protocol: preferredProtocol, channelKey: onDoor?.candidateKey);
    }
    return null;
  }

  static ServerNode? _findOnDoor(
    List<ServerNode>? candidates,
    String? channelKey,
    String? entryId,
  ) {
    final door = entryId?.trim().toLowerCase() ?? '';
    final key = channelKey?.trim() ?? '';
    if (candidates == null || door.isEmpty || key.isEmpty) return null;
    for (final candidate in candidates) {
      final candidateDoor = candidate.entryId?.trim().toLowerCase() ?? '';
      if (candidateDoor == door && candidate.matchesSwitchKey(key)) {
        return candidate;
      }
    }
    return null;
  }

  static ServerNode? _findProtocolOnDoor(
    List<ServerNode>? candidates,
    ProtocolType protocol,
    String? entryId,
  ) {
    final door = entryId?.trim().toLowerCase() ?? '';
    if (candidates == null || door.isEmpty) return null;
    for (final candidate in candidates) {
      final candidateDoor = candidate.entryId?.trim().toLowerCase() ?? '';
      if (candidateDoor == door && candidate.protocol == protocol) {
        return candidate;
      }
    }
    return null;
  }

  /// Переключает напрямую на указанный [target]/[channelKey] при смене сети.
  static Future<String?> switchDirectly({
    required ProtocolType target,
    required String? channelKey,
    required List<ServerNode>? availableCandidates,
    required ProtocolSwitchHandler? onSwitchProtocol,
    required ChannelSwitchHandler? onSwitchChannel,
  }) async {
    final trimmed = channelKey?.trim();
    final preferred = trimmed == null || trimmed.isEmpty ? null : trimmed;
    final resolvedCandidate = preferred == null
        ? findCandidate(availableCandidates, null, fallbackProtocol: target)
        : findCandidate(availableCandidates, preferred);
    final resolvedKey =
        resolvedCandidate?.candidateKey ?? preferred ?? target.name;
    final pending = invokeSwitch(
      target: target,
      channelKey: resolvedKey,
      onSwitchProtocol: onSwitchProtocol,
      onSwitchChannel: onSwitchChannel,
    );
    if (pending != null) await pending;
    return resolvedKey;
  }

  /// Выбирает следующий доступный канал (`Reality XHTTP` → `VLESS Reality`
  /// и далее по приоритету), либо откатывается на выбор по типу протокола.
  static ({ProtocolType protocol, String key})? selectNext({
    required ProtocolType fromProtocol,
    required String? currentChannelKey,
    required List<ServerNode>? availableCandidates,
    required List<ProtocolType>? availableProtocols,
    required Set<String> failedChannelKeys,
    required Set<ProtocolType> failedProtocols,
    required FailoverStrategy strategy,
    required bool canWrapAfterRelaySwitch,
    required bool forceTcp,
  }) {
    if (availableCandidates != null) {
      if (availableCandidates.isEmpty) return null;
      final fromKey = currentChannelKey ?? fromProtocol.name;
      var startIndex = availableCandidates.indexWhere(
        (candidate) => candidate.candidateKey == fromKey,
      );
      if (startIndex < 0) {
        startIndex = availableCandidates.indexWhere(
          (candidate) => candidate.effectiveChannelKey == fromKey,
        );
      }
      if (startIndex < 0) {
        startIndex = availableCandidates.indexWhere(
          (candidate) => candidate.protocol == fromProtocol,
        );
      }
      bool isUsable(ServerNode candidate) =>
          candidate.isAutoSelectable &&
          !failedChannelKeys.contains(candidate.candidateKey) &&
          !(forceTcp && candidate.isUdpOnly);

      for (var i = startIndex + 1; i < availableCandidates.length; i++) {
        final candidate = availableCandidates[i];
        if (isUsable(candidate)) {
          return (
            protocol: candidate.protocol,
            key: candidate.candidateKey,
          );
        }
      }
      // Принудительный TCP-fallback (сотовая сеть) обязан найти рабочий
      // TCP-канал, даже если в порядке провайдера он стоит раньше текущего
      // UDP-канала: иначе переход на «стелс» молча оставался на UDP.
      if ((canWrapAfterRelaySwitch || forceTcp) && startIndex > 0) {
        for (var i = 0; i < startIndex; i++) {
          final candidate = availableCandidates[i];
          if (isUsable(candidate)) {
            return (
              protocol: candidate.protocol,
              key: candidate.candidateKey,
            );
          }
        }
      }
      return null;
    }

    final protocol = _selectNextProtocol(
      fromProtocol: fromProtocol,
      availableProtocols: availableProtocols,
      failedProtocols: failedProtocols,
      strategy: strategy,
      canWrapAfterRelaySwitch: canWrapAfterRelaySwitch,
      forceTcp: forceTcp,
    );
    return protocol == null ? null : (protocol: protocol, key: protocol.name);
  }

  static bool _sameChannel(String? current, ServerNode wanted) {
    if (current == null || current.isEmpty) return false;
    return current == wanted.candidateKey ||
        current == wanted.effectiveChannelKey ||
        current.startsWith('${wanted.effectiveChannelKey}@');
  }

  static ProtocolType? _selectNextProtocol({
    required ProtocolType fromProtocol,
    required List<ProtocolType>? availableProtocols,
    required Set<ProtocolType> failedProtocols,
    required FailoverStrategy strategy,
    required bool canWrapAfterRelaySwitch,
    required bool forceTcp,
  }) {
    if (availableProtocols != null && availableProtocols.isEmpty) {
      return null;
    }
    final ordered = availableProtocols ?? strategy.protocolOrder;
    final startIndex = ordered.indexOf(fromProtocol);
    bool isUsable(ProtocolType candidate) =>
        candidate.isAutoSelectable &&
        !failedProtocols.contains(candidate) &&
        !(forceTcp && strategy.isUdpProtocol(candidate));

    for (var i = startIndex + 1; i < ordered.length; i++) {
      if (isUsable(ordered[i])) return ordered[i];
    }
    if ((canWrapAfterRelaySwitch || forceTcp) && startIndex > 0) {
      for (var i = 0; i < startIndex; i++) {
        if (isUsable(ordered[i])) return ordered[i];
      }
    }
    return null;
  }

  /// Выполняет переключение с приоритетом точного ключа канала при наличии.
  ///
  /// Возвращает `null`, если обработчики не привязаны (синхронный путь в тестах).
  static Future<void>? invokeSwitch({
    required ProtocolType target,
    String? channelKey,
    ProtocolSwitchHandler? onSwitchProtocol,
    ChannelSwitchHandler? onSwitchChannel,
  }) {
    final key = channelKey?.trim();
    final hasExplicitKey = key != null && key.isNotEmpty && key != target.name;
    if (hasExplicitKey) {
      if (onSwitchChannel != null) return onSwitchChannel(key);
      if (onSwitchProtocol != null) return onSwitchProtocol(target);
      return null;
    }
    if (onSwitchProtocol != null) return onSwitchProtocol(target);
    if (key != null && key.isNotEmpty && onSwitchChannel != null) {
      return onSwitchChannel(key);
    }
    return null;
  }

  /// Перебирает резервные каналы узла, пока один из них не переключится.
  ///
  /// При успехе вызывает [onApplied] сразу после переключения и возвращает `true`.
  static Future<bool> switchFirstAlive({
    required ProtocolType fromProtocol,
    required String? currentChannelKey,
    required List<ServerNode>? availableCandidates,
    required List<ProtocolType>? availableProtocols,
    required Set<String> failedChannelKeys,
    required Set<ProtocolType> failedProtocols,
    required FailoverStrategy strategy,
    required bool canWrapAfterRelaySwitch,
    required bool forceTcp,
    required bool Function() isAborted,
    required void Function(ProtocolType protocol, String key) onApplied,
    ProtocolSwitchHandler? onSwitchProtocol,
    ChannelSwitchHandler? onSwitchChannel,
  }) async {
    final fromKey = currentChannelKey ?? fromProtocol.name;
    failedProtocols.add(fromProtocol);
    failedChannelKeys.add(fromKey);
    while (true) {
      final next = selectNext(
        fromProtocol: fromProtocol,
        currentChannelKey: currentChannelKey,
        availableCandidates: availableCandidates,
        availableProtocols: availableProtocols,
        failedChannelKeys: failedChannelKeys,
        failedProtocols: failedProtocols,
        strategy: strategy,
        canWrapAfterRelaySwitch: canWrapAfterRelaySwitch,
        forceTcp: forceTcp,
      );
      if (next == null || next.key == fromKey) return false;

      if (kDebugMode) {
        debugPrint(
          '[FailoverOrchestrator] Failover: '
          '${fromProtocol.displayName} → ${next.protocol.displayName} '
          '(${next.key})',
        );
      }

      try {
        final pending = invokeSwitch(
          target: next.protocol,
          channelKey: next.key,
          onSwitchProtocol: onSwitchProtocol,
          onSwitchChannel: onSwitchChannel,
        );
        if (pending != null) await pending;
      } catch (e) {
        if (isAborted()) return false;
        if (kDebugMode) {
          debugPrint(
            '[FailoverOrchestrator] Ошибка переключения: ${e.runtimeType}',
          );
        }
        failedProtocols.add(next.protocol);
        failedChannelKeys.add(next.key);
        continue;
      }
      if (isAborted()) return false;
      onApplied(next.protocol, next.key);
      return true;
    }
  }

  /// Пробует переключиться на резервный каскадный узел и сообщает об успехе.
  static Future<bool> trySwitchBackupRelay({
    required bool strictSameExitOnly,
    required Future<bool> Function()? relayHandler,
    required bool Function() isAborted,
    required VoidCallback onSuccess,
  }) async {
    if (strictSameExitOnly || relayHandler == null || !await relayHandler()) {
      return false;
    }
    if (isAborted()) return false;
    if (kDebugMode) {
      debugPrint('[FailoverOrchestrator] Выполнен переход на резервный каскад');
    }
    onSuccess();
    return true;
  }
}
