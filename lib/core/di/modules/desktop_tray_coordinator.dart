/// Координатор системного трея для desktop-платформ (Windows / Linux / macOS).
library;

import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:fetu/core/constants/desktop_constants.dart';
import 'package:fetu/core/platform/desktop_shell_channel.dart';
import 'package:fetu/core/utils/server_name.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/home_smart_selection.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/models/subscription_auto_selection.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ar.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_fa.dart';
import 'package:fetu/l10n/app_localizations_kk.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:fetu/l10n/app_localizations_tr.dart';
import 'package:fetu/l10n/app_localizations_ur.dart';
import 'package:flutter/widgets.dart' hide ConnectionState;

typedef _TrayPayload = ({
  String statusLabel,
  String showLabel,
  String toggleLabel,
  String quitLabel,
  bool canToggle,
});

/// Связывает нативный трей с состоянием VPN, языком и действиями подключения.
class DesktopTrayCoordinator with WidgetsBindingObserver {
  /// Создаёт координатор.
  DesktopTrayCoordinator({
    required DesktopShellChannel shell,
    required VpnConnectionService vpn,
    required ConnectionController connection,
    required SettingsController settings,
    required ProvidersController providers,
    required ServerListController servers,
    required NodeProtocolPreferenceController protocolPreferences,
    Future<void> Function()? onStandaloneDisconnect,
  })  : _shell = shell,
        _vpn = vpn,
        _connection = connection,
        _settings = settings,
        _providers = providers,
        _servers = servers,
        _protocolPreferences = protocolPreferences,
        _onStandaloneDisconnect = onStandaloneDisconnect;

  final DesktopShellChannel _shell;
  final VpnConnectionService _vpn;
  final ConnectionController _connection;
  final SettingsController _settings;
  final ProvidersController _providers;
  final ServerListController _servers;
  final NodeProtocolPreferenceController _protocolPreferences;
  final Future<void> Function()? _onStandaloneDisconnect;

  StreamSubscription<ConnectionState>? _stateSub;
  StreamSubscription<DesktopTrayAction>? _actionSub;
  _TrayPayload? _lastPayload;
  bool _started = false;
  bool _observingLocale = false;
  bool _toggling = false;
  bool _quitting = false;
  bool _disposed = false;

  /// Запускает подписки и отправляет начальное состояние трея.
  void start() {
    if (_disposed || _started) return;
    _started = true;
    _stateSub = _vpn.stateStream.listen((_) => _pushTrayState());
    _actionSub = _shell.trayActions.listen(_handleAction);
    _connection.addListener(_pushTrayState);
    _settings.addListener(_pushTrayState);
    _providers.addListener(_pushTrayState);
    try {
      WidgetsBinding.instance.addObserver(this);
      _observingLocale = true;
    } catch (_) {}
    _pushTrayState();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    _pushTrayState();
  }

  AppLocalizations _resolveLocalizations() {
    final forced = _settings.language.languageCode;
    final code = forced ?? PlatformDispatcher.instance.locale.languageCode;
    return switch (code) {
      'en' => AppLocalizationsEn(),
      'ur' => AppLocalizationsUr(),
      'tr' => AppLocalizationsTr(),
      'fa' => AppLocalizationsFa(),
      'ar' => AppLocalizationsAr(),
      'kk' => AppLocalizationsKk(),
      _ => AppLocalizationsRu(),
    };
  }

  void _pushTrayState() {
    if (_disposed) return;
    final l10n = _resolveLocalizations();
    final state = _vpn.currentState;
    final currentNode = _vpn.currentNode;
    final cleanName = currentNode == null
        ? null
        : cleanServerName(currentNode.name, fallback: currentNode.address);
    final statusSuffix = switch (state) {
      ConnectionState.connected => cleanName != null && cleanName.isNotEmpty
          ? '${l10n.homeStatusProtected} ($cleanName)'
          : l10n.homeStatusProtected,
      ConnectionState.connecting => l10n.statusConnecting,
      ConnectionState.disconnecting => l10n.statusDisconnecting,
      ConnectionState.error => l10n.statusError,
      ConnectionState.disconnected => l10n.homeStatusOff,
    };
    final canToggle = !_quitting &&
        !_toggling &&
        !_connection.isPreparing &&
        !state.isTransitioning &&
        (state.isActive || _findDefaultTarget() != null);
    final toggleLabel = state.isActive ? l10n.homeDisconnect : l10n.nodeConnect;

    final payload = (
      statusLabel: 'Fetu · $statusSuffix',
      showLabel: l10n.trayShowWindow,
      toggleLabel: toggleLabel,
      quitLabel: l10n.trayQuit,
      canToggle: canToggle,
    );
    if (_lastPayload == payload) return;
    _lastPayload = payload;

    unawaited(
      _shell.updateTrayState(
        statusLabel: payload.statusLabel,
        showLabel: payload.showLabel,
        toggleLabel: payload.toggleLabel,
        quitLabel: payload.quitLabel,
        canToggle: payload.canToggle,
      ),
    );
  }

  Future<void> _handleAction(DesktopTrayAction action) async {
    if (_disposed) return;
    switch (action) {
      case DesktopTrayAction.show:
        await _shell.showWindow();
      case DesktopTrayAction.toggle:
        await _toggleConnection();
      case DesktopTrayAction.quit:
        await _quitGracefully();
    }
  }

  Future<void> _toggleConnection() async {
    if (_disposed ||
        _quitting ||
        _toggling ||
        _connection.isPreparing ||
        _connection.state.isTransitioning) {
      return;
    }
    _toggling = true;
    _pushTrayState();
    var preparing = false;
    try {
      if (_connection.state.isActive) {
        try {
          await _connection.disconnect();
        } catch (_) {}
        return;
      }
      if (_vpn.currentState == ConnectionState.error) {
        if (_vpn.isKillSwitchActive) {
          await _shell.showWindow();
          return;
        }
        await _vpn.abortDeadTunnel().catchError((Object _) {});
        if (_disposed || _quitting) return;
      }
      final target = _findDefaultTarget();
      if (target == null) {
        await _shell.showWindow();
        return;
      }
      preparing = true;
      _connection.setPreparing(true);
      _pushTrayState();

      final channel = target.node.resolveChannelPreference(
        _protocolPreferences.channelPreferenceFor(target.node.id),
      );
      final chosen = channel?.protocol ??
          await _servers.autoProtocolFor(
            target.node,
            subscription: target.subscription,
          );
      if (_disposed ||
          _quitting ||
          _connection.state.isActive ||
          _connection.state.isTransitioning) {
        return;
      }
      final candidates = target.node.toAutoProtocolCandidates(
        preferred: chosen,
        preferredChannelKey: channel?.key,
        pinnedChannelKey: channel?.key,
      );
      if (candidates.isEmpty) {
        await _shell.showWindow();
        return;
      }
      unawaited(_servers.rememberServer(target.node));
      preparing = false;
      _connection.setPreparing(false);
      await _connection.connect(
        candidates.first,
        origin: target.node,
        fallbackNodes: candidates.skip(1).toList(growable: false),
        relayCandidates: HomeSmartSelection.relaysFor(
          target.subscription,
          target.node,
        ),
      );
    } catch (_) {
      if (!_disposed && !_quitting) {
        await _shell.showWindow();
      }
    } finally {
      if (preparing && !_disposed) {
        _connection.setPreparing(false);
      }
      _toggling = false;
      if (!_disposed) _pushTrayState();
    }
  }

  ({Subscription subscription, SubscriptionNode node})? _findDefaultTarget() {
    final lastId = _servers.lastServerNodeId;
    if (lastId != null) {
      for (final c in _providers.all) {
        if (c.isExpired) continue;
        final sub = c.subscription;
        if (sub == null) continue;
        for (final node in sub.selectableNodes) {
          if (node.id == lastId && _hasConnectableChannel(node)) {
            return (subscription: sub, node: node);
          }
        }
      }
    }
    for (final c in _providers.all) {
      if (c.isExpired) continue;
      final sub = c.subscription;
      if (sub == null) continue;
      for (final node in sub.selectableNodes) {
        if (_hasConnectableChannel(node)) {
          return (subscription: sub, node: node);
        }
      }
    }
    return null;
  }

  bool _hasConnectableChannel(SubscriptionNode node) {
    final pinned = node.resolveChannelPreference(
      _protocolPreferences.channelPreferenceFor(node.id),
    );
    return node
        .toAutoProtocolCandidates(pinnedChannelKey: pinned?.key)
        .isNotEmpty;
  }

  Future<void> _quitGracefully() async {
    if (_disposed || _quitting) return;
    _quitting = true;
    _pushTrayState();
    try {
      if (_onStandaloneDisconnect != null) {
        if (_vpn.hasActiveSession) {
          await _onStandaloneDisconnect().timeout(
            DesktopConstants.quitDisconnectTimeout,
            onTimeout: () {},
          );
        }
      } else {
        await _vpn.shutdownForQuit(DesktopConstants.quitDisconnectTimeout);
      }
    } catch (_) {
    } finally {
      if (!_disposed) {
        await _shell.confirmQuit();
      }
    }
  }

  /// Останавливает слушатели.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_stateSub?.cancel());
    unawaited(_actionSub?.cancel());
    _connection.removeListener(_pushTrayState);
    _settings.removeListener(_pushTrayState);
    _providers.removeListener(_pushTrayState);
    if (_observingLocale) {
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
      _observingLocale = false;
    }
  }
}
