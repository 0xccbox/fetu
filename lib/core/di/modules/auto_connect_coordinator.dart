/// Координатор автоматического запуска туннеля при старте и в недоверенном Wi-Fi.
library;

import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/home_smart_selection.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_auto_selection.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';

/// Отвечает за автоподключение при старте приложения и при входе в недоверенный Wi-Fi.
///
/// Не создаёт фоновых таймеров и не дублирует ручные подключения: при уже
/// активном или переходящем состоянии туннеля все триггеры безопасно пропускаются.
class AutoConnectCoordinator {
  /// Создаёт координатор автоподключения.
  AutoConnectCoordinator({
    required ConnectionController connection,
    required ProvidersController providers,
    required ServerListController servers,
    required NodeProtocolPreferenceController protocolPreferences,
    required NetworkRoamingController roaming,
    required SettingsController settings,
    bool Function()? canStart,
  })  : _connection = connection,
        _providers = providers,
        _servers = servers,
        _protocolPreferences = protocolPreferences,
        _roaming = roaming,
        _settings = settings,
        _canStart = canStart;

  final ConnectionController _connection;
  final ProvidersController _providers;
  final ServerListController _servers;
  final NodeProtocolPreferenceController _protocolPreferences;
  final NetworkRoamingController _roaming;
  final SettingsController _settings;
  final bool Function()? _canStart;

  bool _launchEvaluated = false;
  bool _inFlight = false;

  /// Выполняет однократное автоподключение после запуска приложения,
  /// если тумблер [SettingsController.autoConnectOnLaunch] включён.
  Future<void> runOnLaunchIfNeeded() async {
    if (_launchEvaluated) return;
    _launchEvaluated = true;
    if (!_settings.autoConnectOnLaunch) return;
    await _tryAutoConnect(reason: 'launch');
  }

  /// Подключает VPN при входе в недоверенный Wi-Fi, если включён соответствующий
  /// параметр в настройках и туннель сейчас отключён.
  Future<void> onUntrustedWifiDetected(NetworkSnapshot snapshot) async {
    await _roaming.updateSnapshot(snapshot);
    if (!_settings.autoConnectUntrustedWifi) return;
    if (snapshot.kind != NetworkKind.wifi || snapshot.isCaptivePortal) return;
    if (_roaming.isTrustedFingerprint(snapshot.fingerprint)) return;
    await _tryAutoConnect(reason: 'untrusted_wifi');
  }

  Future<void> _tryAutoConnect({required String reason}) async {
    if (_inFlight || _canStart?.call() == false) return;
    _inFlight = true;
    try {
      // Сохранённая подписка догружается уже после первого кадра: без ожидания
      // автоподключение увидело бы пустой список серверов и не сработало.
      await _providers.ready;
      await _connection.ensureInitialStateSynced();
      if (_isTunnelBusyOrActive()) return;
      final target = _pickDefaultNode();
      if (target == null) return;

      CoreEventLog.instance.record(
        'auto_connect',
        CoreLogLevel.info,
        'trigger=$reason',
      );
      final (source, node) = target;
      final channel = node.resolveChannelPreference(
        _protocolPreferences.channelPreferenceFor(node.id),
      );
      final preferred = channel?.protocol ??
          await _servers.autoProtocolFor(node, subscription: source);
      if (_isTunnelBusyOrActive()) return;

      final candidates = node.toAutoProtocolCandidates(
        preferred: preferred,
        preferredChannelKey: channel?.key,
        pinnedChannelKey: channel?.key,
      );
      if (candidates.isEmpty) return;
      final primary = candidates.first;
      final relays = HomeSmartSelection.relaysFor(source, node);
      await _connection.connect(
        primary,
        origin: node,
        fallbackNodes: candidates,
        relayCandidates: relays,
      );
    } on Object catch (e) {
      CoreEventLog.instance.record(
        'auto_connect',
        CoreLogLevel.warn,
        'auto-connect skipped (${e.runtimeType})',
      );
    } finally {
      _inFlight = false;
    }
  }

  bool _isTunnelBusyOrActive() =>
      _connection.state.isActive ||
      _connection.state.isTransitioning ||
      _connection.isKillSwitchActive ||
      _connection.hasActiveSession;

  (Subscription, SubscriptionNode)? _pickDefaultNode() {
    for (final provider in _providers.all) {
      final sub = provider.subscription;
      if (sub == null || provider.isExpired) continue;
      final node = sub.firstConnectableNode(
        preferred: _servers.defaultNode(sub),
        pinnedKeyFor: _protocolPreferences.channelPreferenceFor,
      );
      if (node != null) return (sub, node);
    }
    return null;
  }
}
