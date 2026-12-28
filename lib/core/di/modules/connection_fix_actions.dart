/// Реальные действия кнопки «Починить», собранные в композиционном корне.
///
/// Фича `failover` не имеет права импортировать сервисы подключения и
/// настроек, поэтому конкретные шаги живут здесь, а [ConnectionFixer] получает
/// их готовыми функциями.
library;

import 'dart:async';

import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/candidate_order.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_channel_info.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/models/failover_strategy.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/services/connection_fixer.dart';
import 'package:fetu/features/failover/services/failover_channel_selector.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/services/dns_catalog.dart';
import 'package:fetu/features/settings/services/dns_resolution_service.dart';

/// Шаги «Починить» поверх сервиса туннеля, настроек DNS и детектора сети.
///
/// На живом VPN ничего не отключается: смена канала идёт через
/// [VpnConnectionService.switchProtocol] (`reloadConfig`, Zero-Drop), смена DNS
/// — через настройки и `applySplitRules` (тоже `reloadConfig`). Если туннеля
/// нет (состояние `error`), делается новая попытка подключения с другим
/// первым каналом — это не разрыв живого VPN.
///
/// Текущий узел и каналы берутся из актуальной сессии сервиса (после
/// live-переключения/failover), а снимок последней попытки используется только
/// как запасной, когда сервис уже сбросил текущий узел после сбоя.
class ConnectionFixActions {
  /// Создаёт действия.
  ConnectionFixActions({
    required ConnectionController connection,
    required VpnConnectionService service,
    required SettingsController settings,
    required Future<NetworkRestriction> Function() assessRestriction,
    FailoverStrategy strategy = FailoverStrategy.defaultStrategy,
    Duration settleTimeout = FailoverConstants.connectionFixSettleTimeout,
  })  : _connection = connection,
        _service = service,
        _settings = settings,
        _assessRestriction = assessRestriction,
        _strategy = strategy,
        _settleTimeout = settleTimeout;

  final ConnectionController _connection;
  final VpnConnectionService _service;
  final SettingsController _settings;
  final Future<NetworkRestriction> Function() _assessRestriction;
  final FailoverStrategy _strategy;
  final Duration _settleTimeout;

  /// Схемы DNS, которые идут внутри туннеля (DoH/DoT/DoQ); UDP/TCP — нет.
  static const _encryptedSchemes = <String>{'https', 'tls', 'quic', 'h3'};

  /// Порядок резервных DNS, если автоматический резерв совпал с текущим.
  static const _dnsFallbackOrder = <String>[
    'cloudflare_standard',
    'quad9_recommended',
    'adguard_default',
  ];

  /// Шаг 1: не ограничил ли оператор доступ к зарубежным сайтам.
  Future<NetworkRestriction> checkRestriction() => _assessRestriction();

  /// Шаг 3: следующий протокол/канал узла.
  ///
  /// Живой VPN переключается через `reloadConfig` без `disconnect()`. Если
  /// подключения нет, повторяется попытка с первым следующим каналом
  /// текущего узла; уже сорвавшийся канал в порядок не возвращается.
  Future<bool> switchToNextProtocol(
    ConnectionFixCancellation cancellation,
  ) async {
    if (cancellation.isCancelled) return false;
    if (_service.currentState.isActive) {
      final node = _service.currentNode;
      if (node == null) return false;
      final candidates = _channelsWithCurrent(
        node,
        _service.protocolCandidates,
      );
      final next = _nextChannel(candidates, node);
      if (next == null) return false;
      return _connection.switchProtocol(
        next.protocol,
        channelKey: next.key,
        candidates: candidates,
      );
    }

    final selection = _currentSelection();
    if (selection == null) return false;
    final next = _nextChannel(selection.channels, selection.node);
    if (next == null) return false;
    ServerNode? target;
    for (final candidate in selection.channels) {
      if (candidate.candidateKey == next.key) {
        target = candidate;
        break;
      }
    }
    if (target == null) return false;
    final failedKey = selection.node.candidateKey;
    final ordered = CandidateOrder.byCurrentDoor(
      current: target,
      candidates: selection.channels,
      excludeCandidateKeys: <String>{failedKey},
    );
    if (cancellation.isCancelled) return false;
    await _connection.retryWithSelection(target, ordered);
    // Уже отправленный в ядро connect прервать нельзя: дожидаемся его итога,
    // чтобы не показать «отменено» до того, как подключение реально упало.
    return _waitForActive();
  }

  /// Шаг 4: другой DNS из каталога и повторная попытка.
  ///
  /// Выбирается только зашифрованный DNS (`https`/`tls`/`quic`/`h3`): он идёт
  /// внутри туннеля, `bootstrap-dns` и `remote-dns` собирает существующий
  /// генератор без `detour: direct`. Чтобы DNS подписки не перекрыл выбор,
  /// включается режим «всегда выбранный пользователем» (исходный резервный
  /// DNS сохраняется). Если починка не удалась, отменена или не уложилась в
  /// время, прежние настройки возвращаются — человек не должен остаться с
  /// незаметно изменённым DNS.
  Future<bool> switchToAlternativeDns(
    ConnectionFixCancellation cancellation,
  ) async {
    if (cancellation.isCancelled) return false;
    final previous = _settings.dnsSettings;
    final resolved = DnsResolutionService.resolve(
      settings: previous,
      subscriptionDns: _settings.activeSubscriptionDns,
    );
    final alternative = _alternativeDns(
      currentPresetId: previous.presetId,
      currentPrimary: resolved.primary.rawAddress,
    );
    if (alternative == null) return false;

    final live = _service.currentState.isActive;
    final selection = live ? null : _currentSelection();
    if (!live &&
        (_connection.state != ConnectionState.error || selection == null)) {
      return false;
    }
    if (cancellation.isCancelled) return false;

    final next = previous.copyWith(
      presetId: alternative.id,
      preferenceMode: DnsPreferenceMode.alwaysSelected,
    );
    await _settings.setDnsSettings(next);
    if (_settings.errorMessage != null || cancellation.isCancelled) {
      await _restoreDns(previous);
      return false;
    }
    // На живом туннеле setDnsSettings уже применил конфиг через Zero-Drop
    // reload; остаётся убедиться, что сессия не развалилась.
    if (live) {
      if (!_service.currentState.isActive || cancellation.isCancelled) {
        await _restoreDns(previous);
        return false;
      }
      return true;
    }

    final node = selection!.node;
    final ordered = CandidateOrder.byCurrentDoor(
      current: node,
      candidates: selection.channels,
    );
    if (cancellation.isCancelled) {
      await _restoreDns(previous);
      return false;
    }
    await _connection.retryWithSelection(node, ordered);
    final fixed = await _waitForActive(cancellation);
    if (!fixed || cancellation.isCancelled) {
      await _restoreDns(previous);
      return false;
    }
    return true;
  }

  Future<void> _restoreDns(DnsSettings previous) async {
    if (_settings.dnsSettings != previous) {
      await _settings.setDnsSettings(previous);
    }
  }

  DnsPreset? _alternativeDns({
    required String currentPresetId,
    required String currentPrimary,
  }) {
    bool usable(DnsPreset preset) =>
        preset.id != DnsSettings.customPresetId &&
        preset.id != DnsSettings.nextDnsPresetId &&
        _encryptedSchemes.contains(preset.primary.scheme) &&
        preset.primary.rawAddress != currentPrimary;

    final preferred = DnsCatalog.automaticFallbackFor(currentPresetId);
    if (usable(preferred)) return preferred;
    for (final id in _dnsFallbackOrder) {
      final preset = DnsCatalog.byId(id);
      if (usable(preset)) return preset;
    }
    return null;
  }

  ({ProtocolType protocol, String key})? _nextChannel(
    List<ServerNode> candidates,
    ServerNode current,
  ) {
    // Сначала порядок протоколов из FailoverStrategy (как в обычном failover),
    // внутри одного протокола — порядок каналов из подписки.
    final available = _orderedByStrategy(
      TunnelChannelInfo.availableCandidates(candidates),
      current,
    );
    if (available.isEmpty) return null;
    return FailoverChannelSelector.selectNext(
      fromProtocol: current.protocol,
      currentChannelKey: current.candidateKey,
      availableCandidates: available,
      availableProtocols: TunnelChannelInfo.available(available),
      // Канал, на котором сорвалось, повторять нельзя; остальные можно
      // перебрать по кругу, не выходя за пределы узла.
      failedChannelKeys: <String>{current.candidateKey},
      failedProtocols: <ProtocolType>{},
      strategy: _strategy,
      canWrapAfterRelaySwitch: true,
      forceTcp: false,
    );
  }

  List<ServerNode> _orderedByStrategy(
    List<ServerNode> available,
    ServerNode current,
  ) {
    if (available.length < 2) return available;
    final order = <ProtocolType, int>{
      for (var i = 0; i < _strategy.protocolOrder.length; i++)
        _strategy.protocolOrder[i]: i,
    };
    final currentDoor = current.entryId?.trim().toLowerCase() ?? '';
    final doors = <String>[];
    for (final candidate in <ServerNode>[current, ...available]) {
      final door = candidate.entryId?.trim().toLowerCase() ?? '';
      if (!doors.contains(door)) doors.add(door);
    }
    final result = <ServerNode>[];
    for (final door in doors) {
      final group = <ServerNode>[
        for (final candidate in available)
          if ((candidate.entryId?.trim().toLowerCase() ?? '') == door)
            candidate,
      ];
      if (group.isEmpty) continue;
      final indexed = group.asMap().entries.toList()
        ..sort((a, b) {
          final left = order[a.value.protocol] ?? order.length;
          final right = order[b.value.protocol] ?? order.length;
          if (left != right) return left.compareTo(right);
          return a.key.compareTo(b.key);
        });
      final sorted = [for (final entry in indexed) entry.value];
      if (door == currentDoor) {
        final index = sorted.indexWhere(
          (candidate) => candidate.candidateKey == current.candidateKey,
        );
        if (index > 0) {
          // Не просто в начало: сохраняем циклический порядок стратегии
          // (текущий → следующие за ним → оставшиеся до него).
          result.addAll(sorted.sublist(index));
          result.addAll(sorted.sublist(0, index));
          continue;
        }
      }
      result.addAll(sorted);
    }
    return result;
  }

  /// Текущий узел и поддерживаемые каналы: сначала из живой сессии сервиса,
  /// затем из снимка последней попытки (когда сервис уже сбросил узел).
  ({ServerNode node, List<ServerNode> channels})? _currentSelection() {
    final serviceNode = _service.currentNode;
    if (serviceNode != null) {
      final channels = _channelsWithCurrent(
        serviceNode,
        _service.protocolCandidates,
      );
      if (channels.isNotEmpty) return (node: serviceNode, channels: channels);
    }
    final attempt = _connection.lastConnectAttempt;
    if (attempt != null) {
      final channels = TunnelChannelInfo.availableCandidates(
        _uniqueChannels(<ServerNode>[attempt.node, ...attempt.fallbackNodes])
            .toList(growable: false),
      );
      if (channels.isNotEmpty) return (node: attempt.node, channels: channels);
    }
    return null;
  }

  List<ServerNode> _channelsWithCurrent(
    ServerNode node,
    List<ServerNode> channels,
  ) =>
      TunnelChannelInfo.availableCandidates(
        _uniqueChannels(<ServerNode>[node, ...channels])
            .toList(growable: false),
      );

  Iterable<ServerNode> _uniqueChannels(List<ServerNode> nodes) sync* {
    final seen = <String>{};
    for (final node in nodes) {
      if (seen.add('${node.id}|${node.candidateKey}')) yield node;
    }
  }

  /// Ждёт, пока попытка подключения станет активной или честно упадёт.
  ///
  /// Если передан [cancellation] (шаг DNS), отмена/таймаут быстро прекращают
  /// ожидание, чтобы действие успело вернуть прежние настройки.
  Future<bool> _waitForActive([ConnectionFixCancellation? cancellation]) async {
    bool settled(ConnectionState state) =>
        state.isActive ||
        state == ConnectionState.error ||
        state == ConnectionState.disconnected;
    final current = _service.currentState;
    if (settled(current)) return current.isActive;

    final completer = Completer<bool>();
    void complete(ConnectionState state) {
      if (completer.isCompleted) return;
      if (state.isActive) {
        completer.complete(true);
      } else if (state == ConnectionState.error ||
          state == ConnectionState.disconnected) {
        completer.complete(false);
      }
    }

    final subscription = _service.stateStream.listen(complete);
    final timer = Timer(_settleTimeout, () {
      if (!completer.isCompleted) completer.complete(false);
    });
    if (cancellation != null) {
      unawaited(
        cancellation.whenCancelled.then((_) {
          if (!completer.isCompleted) completer.complete(false);
        }),
      );
    }
    try {
      complete(_service.currentState);
      return await completer.future;
    } finally {
      timer.cancel();
      await subscription.cancel();
    }
  }
}
