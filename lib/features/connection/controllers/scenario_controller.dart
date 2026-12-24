/// Управление сценариями защиты: пресеты, свои сценарии и применение.
///
/// Контроллер живёт на главном экране, хранит пользовательские сценарии в
/// [KeyValueStorage] и применяет выбранный набор через настройки, Split
/// Tunneling и [HomeSelectionController].
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/constants/settings_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../servers/controllers/server_list_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/controllers/subscription_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_node.dart';
import '../models/connection_scenario.dart';
import '../models/connection_state.dart' as vpn;
import 'home_selection_controller.dart';
import 'node_protocol_preference_controller.dart';

/// Итог применения сценария.
enum ScenarioApplyStatus {
  /// Настройки применены, подключение к серверу запущено.
  started,

  /// Настройки применены, но сохранённый сервер недоступен — подключён другой.
  startedWithFallback,

  /// Настройки применены, но подключаться не к чему.
  noServers,

  /// Сейчас идёт другое действие с подключением; сценарий не тронут.
  busy,
}

/// Результат применения сценария для показа понятного уведомления.
@immutable
class ScenarioApplyResult {
  /// Создаёт результат.
  const ScenarioApplyResult(this.status, {this.settingsPartial = false});

  /// Что произошло.
  final ScenarioApplyStatus status;

  /// Не все настройки удалось изменить.
  final bool settingsPartial;
}

/// Контроллер сценариев защиты.
class ScenarioController extends ChangeNotifier {
  /// Создаёт контроллер поверх существующих контроллеров приложения.
  ScenarioController({
    required this.selection,
    required this.providers,
    required this.servers,
    required this.settings,
    required this.splitTunnel,
    required this.protocolPreferences,
    KeyValueStorage? storage,
    VoidCallback? onSmartFallback,
  })  : _storage = storage,
        _onSmartFallback = onSmartFallback;

  /// Выбор и подключение серверов на главном экране.
  final HomeSelectionController selection;

  /// Основной и дополнительные провайдеры.
  final ProvidersController providers;

  /// Список серверов и последний запущенный узел.
  final ServerListController servers;

  /// Настройки полной защиты.
  final SettingsController settings;

  /// Режим маршрутизации и правила Split Tunneling.
  final SplitTunnelController splitTunnel;

  /// Закреплённые пользователем каналы узлов.
  final NodeProtocolPreferenceController protocolPreferences;

  final KeyValueStorage? _storage;
  final VoidCallback? _onSmartFallback;

  List<ConnectionScenario> _custom = const <ConnectionScenario>[];
  String? _applyingId;
  bool _initialized = false;
  bool _disposed = false;

  /// Идёт ли сохранение/загрузка своих сценариев.
  String? get applyingId => _applyingId;

  /// Все сценарии: сначала встроенные, затем пользовательские.
  List<ConnectionScenario> get scenarios => List.unmodifiable([
        ...ConnectionScenario.builtIns,
        ..._custom,
      ]);

  /// Только пользовательские сценарии.
  List<ConnectionScenario> get customScenarios => _custom;

  /// Можно ли сохранить ещё один свой сценарий.
  bool get canSaveCustom => _custom.length < ConnectionScenario.maxCustomCount;

  /// Есть ли действующая подписка с серверами для подключения.
  bool get hasAvailableServers => _findFallbackNode(null) != null;

  /// Читает пользовательские сценарии из хранилища.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    final storage = _storage;
    if (storage == null) return;
    try {
      final raw = await storage.read(
        key: SettingsConstants.connectionScenariosStorageKey,
      );
      if (_disposed || raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final loaded = <ConnectionScenario>[];
      final ids = <String>{};
      for (final entry in decoded) {
        final scenario = ConnectionScenario.tryFromJson(entry);
        if (scenario == null || !scenario.isCustom) continue;
        if (!ids.add(scenario.id)) continue;
        loaded.add(scenario);
        if (loaded.length >= ConnectionScenario.maxCustomCount) break;
      }
      // Если человек успел сохранить сценарий до окончания чтения, не теряем его.
      for (final current in _custom) {
        if (loaded.length >= ConnectionScenario.maxCustomCount) break;
        if (ids.add(current.id)) loaded.add(current);
      }
      _custom = List.unmodifiable(loaded);
      _notifySafe();
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[ScenarioController] read failed: ${error.runtimeType}',
        );
      }
    }
  }

  /// Совпадают ли настройки сценария с текущими.
  bool isActive(ConnectionScenario scenario) =>
      settings.strictIsolationEnabled == scenario.strictIsolation &&
      splitTunnel.mode == scenario.routingMode;

  /// Сохраняет текущие настройки и сервер как новый сценарий.
  ///
  /// Возвращает null, если название пустое/слишком длинное или достигнут лимит.
  Future<ConnectionScenario?> saveCurrent(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty ||
        name.length > ConnectionScenario.maxNameLength ||
        !canSaveCustom) {
      return null;
    }
    final scenario = _capture(id: _nextCustomId(), name: name);
    _custom = List.unmodifiable([..._custom, scenario]);
    _notifySafe();
    await _persist();
    return scenario;
  }

  /// Удаляет пользовательский сценарий.
  Future<void> deleteCustom(String id) async {
    final before = _custom.length;
    _custom = List.unmodifiable([
      for (final scenario in _custom)
        if (scenario.id != id) scenario,
    ]);
    if (_custom.length == before) return;
    _notifySafe();
    await _persist();
  }

  /// Применяет сценарий: настройки и запуск подключения.
  Future<ScenarioApplyResult> apply(ConnectionScenario scenario) async {
    if (_disposed || _applyingId != null) {
      return const ScenarioApplyResult(ScenarioApplyStatus.busy);
    }
    final connection = selection.connection;
    if (connection.switchingNodeId != null ||
        connection.isPreparing ||
        servers.isMeasuring ||
        connection.state == vpn.ConnectionState.disconnecting) {
      return const ScenarioApplyResult(ScenarioApplyStatus.busy);
    }

    _applyingId = scenario.id;
    _notifySafe();
    try {
      var settingsPartial = false;

      if (settings.strictIsolationEnabled != scenario.strictIsolation) {
        await settings.setStrictIsolationEnabled(scenario.strictIsolation);
        if (settings.strictIsolationEnabled != scenario.strictIsolation) {
          settingsPartial = true;
        }
      }
      if (_disposed) {
        return const ScenarioApplyResult(ScenarioApplyStatus.busy);
      }

      if (splitTunnel.mode != scenario.routingMode) {
        await splitTunnel.setRoutingMode(scenario.routingMode);
        if (splitTunnel.mode != scenario.routingMode ||
            splitTunnel.errorCode != null) {
          settingsPartial = true;
        }
      }
      if (_disposed) {
        return const ScenarioApplyResult(ScenarioApplyStatus.busy);
      }

      if (scenario.hasPinnedNode) {
        final pinned = _findPinnedNode(scenario);
        if (pinned != null) {
          if (!selection.canSelect(pinned.source)) {
            return ScenarioApplyResult(
              ScenarioApplyStatus.busy,
              settingsPartial: settingsPartial,
            );
          }
          unawaited(
            selection.connectScenarioNode(
              pinned.node,
              channelKey: scenario.channelKey,
            ),
          );
          return ScenarioApplyResult(
            ScenarioApplyStatus.started,
            settingsPartial: settingsPartial,
          );
        }
      } else if (scenario.smartSelection) {
        final smartOwner = _findSmartOwner(scenario.providerKey);
        if (smartOwner != null) {
          final source = smartOwner.subscription;
          if (source == null || !selection.canSelect(source)) {
            return ScenarioApplyResult(
              ScenarioApplyStatus.busy,
              settingsPartial: settingsPartial,
            );
          }
          unawaited(_connectSmart(source, scenario.providerKey));
          return ScenarioApplyResult(
            ScenarioApplyStatus.started,
            settingsPartial: settingsPartial,
          );
        }
      }

      final fallback = _findFallbackNode(scenario.providerKey);
      if (fallback == null) {
        return ScenarioApplyResult(
          ScenarioApplyStatus.noServers,
          settingsPartial: settingsPartial,
        );
      }
      if (!selection.canSelect(fallback.source)) {
        return ScenarioApplyResult(
          ScenarioApplyStatus.busy,
          settingsPartial: settingsPartial,
        );
      }
      unawaited(selection.connectScenarioFallback(fallback.node));
      final preferredUnavailable = scenario.isCustom &&
          (scenario.hasPinnedNode || scenario.smartSelection);
      return ScenarioApplyResult(
        preferredUnavailable
            ? ScenarioApplyStatus.startedWithFallback
            : ScenarioApplyStatus.started,
        settingsPartial: settingsPartial,
      );
    } finally {
      _applyingId = null;
      _notifySafe();
    }
  }

  Future<void> _connectSmart(Subscription source, String? providerKey) async {
    final outcome = await selection.smartSelect(source);
    if (_disposed || outcome != SmartSelectOutcome.unavailable) return;
    final fallback = _findFallbackNode(providerKey);
    if (fallback == null || !selection.canSelect(fallback.source)) return;
    unawaited(selection.connectScenarioFallback(fallback.node));
    _onSmartFallback?.call();
  }

  ConnectionScenario _capture({required String id, required String name}) {
    final chosen = selection.selection;
    final smart = selection.isSmartActive || (chosen?.smart ?? false);
    final node = selection.current ?? chosen?.node;
    String? providerKey;
    String? nodeId;
    String? nodeLabel;
    String? channelKey;

    if (smart) {
      final source = node == null ? null : selection.sourceOf(node);
      providerKey = providers.ownerOf(source)?.storageKey;
    } else if (node != null) {
      final source = selection.sourceOf(node);
      final owner = providers.ownerOf(source);
      if (source != null && owner != null) {
        providerKey = owner.storageKey;
        nodeId = node.id;
        nodeLabel = node.name;
        channelKey = protocolPreferences.channelPreferenceFor(node.id);
      }
    }

    return ConnectionScenario(
      id: id,
      preset: ScenarioPreset.custom,
      customName: name,
      routingMode: splitTunnel.mode,
      strictIsolation: settings.strictIsolationEnabled,
      smartSelection: smart,
      providerKey: providerKey,
      nodeId: nodeId,
      nodeLabel: nodeLabel,
      channelKey: channelKey,
    );
  }

  String _nextCustomId() {
    var stamp = DateTime.now().microsecondsSinceEpoch;
    while (_custom.any((s) => s.id == 'custom:$stamp')) {
      stamp++;
    }
    return 'custom:$stamp';
  }

  List<SubscriptionController> _orderedProviders(String? preferredKey) {
    final all = providers.all;
    if (preferredKey == null) return all;
    final preferred = _providerByKey(preferredKey);
    if (preferred == null) return all;
    return [
      preferred,
      for (final controller in all)
        if (!identical(controller, preferred)) controller,
    ];
  }

  SubscriptionController? _providerByKey(String? key) {
    if (key == null) return null;
    for (final controller in providers.all) {
      if (controller.storageKey == key) return controller;
    }
    return null;
  }

  SubscriptionController? _findSmartOwner(String? providerKey) {
    final scoped = providerKey == null ? null : _providerByKey(providerKey);
    if (providerKey != null && scoped != null) {
      final source = scoped.subscription;
      if (!scoped.isExpired &&
          source != null &&
          source.isSmartSelectionEnabled &&
          source.selectableNodes.isNotEmpty) {
        return scoped;
      }
      return null;
    }
    for (final controller in providers.all) {
      if (controller.isExpired) continue;
      final source = controller.subscription;
      if (source != null &&
          source.isSmartSelectionEnabled &&
          source.selectableNodes.isNotEmpty) {
        return controller;
      }
    }
    return null;
  }

  ({SubscriptionNode node, Subscription source})? _findPinnedNode(
    ConnectionScenario scenario,
  ) {
    final nodeId = scenario.nodeId;
    if (nodeId == null || nodeId.isEmpty) return null;
    final scoped = scenario.providerKey == null
        ? null
        : _providerByKey(scenario.providerKey);
    final controllers =
        scoped == null ? providers.all : <SubscriptionController>[scoped];
    for (final controller in controllers) {
      if (controller.isExpired) continue;
      final source = controller.subscription;
      if (source == null) continue;
      for (final node in source.selectableNodes) {
        if (node.id == nodeId) {
          return (node: node, source: source);
        }
      }
    }
    return null;
  }

  ({SubscriptionNode node, Subscription source})? _findFallbackNode(
    String? preferredKey,
  ) {
    for (final controller in _orderedProviders(preferredKey)) {
      if (controller.isExpired) continue;
      final source = controller.subscription;
      if (source == null) continue;
      final node = servers.defaultNode(source);
      if (node != null) return (node: node, source: source);
    }
    return null;
  }

  Future<void> _persist() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      if (_custom.isEmpty) {
        await storage.delete(
          key: SettingsConstants.connectionScenariosStorageKey,
        );
        return;
      }
      await storage.write(
        key: SettingsConstants.connectionScenariosStorageKey,
        value: jsonEncode([for (final s in _custom) s.toJson()]),
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[ScenarioController] write failed: ${error.runtimeType}',
        );
      }
    }
  }

  void _notifySafe() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
