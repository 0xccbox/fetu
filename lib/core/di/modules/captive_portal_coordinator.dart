import 'dart:async';

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:flutter/foundation.dart';

/// Координатор Captive Portal (Wi-Fi в отелях, кафе, транспорте).
///
/// При обнаружении портала:
/// - позволяет автоматически (при выключенном Kill Switch и разрешённой авто-паузе)
///   либо по явному подтверждению пользователя поставить VPN на паузу для
///   прохождения веб-авторизации, а затем сам возвращает защиту обратно;
/// - отдаёт домены проверки портала для обхода прокси, если `splitDnsEnabled == false`.
class CaptivePortalCoordinator extends ChangeNotifier {
  /// Создаёт координатор портала авторизации.
  CaptivePortalCoordinator({
    required NetworkProbeService probeService,
    required VpnConnectionService vpnService,
    required bool Function() killSwitchEnabled,
    required bool Function() autoPauseEnabled,
    required Future<void> Function(bool enabled) setKillSwitchEnabled,
    Future<bool> Function()? systemLockdownEnabled,
    Future<bool> Function()? openSystemVpnSettings,
    ValueChanged<bool>? onPortalMonitorStateChanged,
    Duration recheckInterval = const Duration(seconds: 5),
    Duration maxPauseDuration = const Duration(minutes: 5),
  })  : _probeService = probeService,
        _vpnService = vpnService,
        _killSwitchEnabled = killSwitchEnabled,
        _autoPauseEnabled = autoPauseEnabled,
        _setKillSwitchEnabled = setKillSwitchEnabled,
        _systemLockdownEnabled = systemLockdownEnabled,
        _openSystemVpnSettings = openSystemVpnSettings,
        _onPortalMonitorStateChanged = onPortalMonitorStateChanged,
        _recheckInterval = recheckInterval,
        _maxPauseDuration = maxPauseDuration;

  final NetworkProbeService _probeService;
  final VpnConnectionService _vpnService;
  final bool Function() _killSwitchEnabled;
  final bool Function() _autoPauseEnabled;
  final Future<void> Function(bool enabled) _setKillSwitchEnabled;
  final Future<bool> Function()? _systemLockdownEnabled;
  final Future<bool> Function()? _openSystemVpnSettings;
  final ValueChanged<bool>? _onPortalMonitorStateChanged;
  final Duration _recheckInterval;
  final Duration _maxPauseDuration;

  bool _isPortalDetected = false;
  bool _isPausedForLogin = false;
  bool _requiresExplicitConsent = false;
  bool _systemLockdownBlocksLogin = false;
  bool _restoreKillSwitchOnResume = false;
  String? _portalSsid;

  ServerNode? _savedNode;
  List<ServerNode> _savedCandidates = const <ServerNode>[];
  List<ServerNode> _savedRelays = const <ServerNode>[];
  bool _savedSmart = false;
  String? _savedSmartReason;

  Timer? _recheckTimer;
  DateTime? _pausedAt;
  bool _busy = false;
  bool _disposed = false;

  /// Обнаружен ли Captive Portal в текущей сети.
  bool get isPortalDetected => _isPortalDetected;

  /// Стоит ли VPN сейчас на временной паузе ради входа в Wi-Fi.
  bool get isPausedForLogin => _isPausedForLogin;

  /// Нужно ли явное действие пользователя (включён Kill Switch).
  bool get requiresExplicitConsent => _requiresExplicitConsent;

  /// Требует ли вход в Wi-Fi изменения системной настройки VPN.
  bool get systemLockdownBlocksLogin => _systemLockdownBlocksLogin;

  /// SSID текущей Wi-Fi сети (если ОС позволила его прочитать).
  String? get portalSsid => _portalSsid;

  /// Домены системных проверок порталов для временного обхода прокси и DNS.
  List<String> get bypassDomains =>
      _isPortalDetected ? _defaultCaptiveHostnames : const <String>[];

  static final List<String> _defaultCaptiveHostnames = List.unmodifiable({
    for (final raw in DiagnosticsConstants.captivePortalCheckUrls)
      Uri.parse(raw).host,
    'captive.apple.com',
    'www.msftconnecttest.com',
    'msftncsi.com',
  });

  /// Обрабатывает обнаружение портала авторизации.
  Future<void> onCaptiveDetected(NetworkSnapshot snapshot) async {
    if (_disposed) return;
    _isPortalDetected = true;
    _portalSsid = snapshot.ssid;

    final vpnActive = _vpnService.currentState == ConnectionState.connected ||
        _vpnService.currentState == ConnectionState.connecting;
    final canAutoPause = !_killSwitchEnabled() && _autoPauseEnabled();
    _requiresExplicitConsent = _killSwitchEnabled();

    if (vpnActive && canAutoPause && !_isPausedForLogin) {
      notifyListeners();
      await pauseVpnForLogin(automatic: true);
      return;
    }

    if (_vpnService.currentState == ConnectionState.connected) {
      unawaited(_vpnService.applySplitRules());
    }
    notifyListeners();
  }

  /// Ставит VPN (и при явном согласии — Kill Switch) на временную паузу для входа.
  Future<void> pauseVpnForLogin({bool automatic = false}) async {
    if (_busy || _disposed || _isPausedForLogin) return;
    _busy = true;
    try {
      final lockdown = await _systemLockdownEnabled?.call() ?? false;
      if (_disposed || (automatic && !_isPortalDetected)) return;
      _systemLockdownBlocksLogin = lockdown;
      if (lockdown) {
        if (!automatic) await _openSystemVpnSettings?.call();
        return;
      }
      final node = _vpnService.currentNode;
      if (node != null) {
        _savedNode = node;
        _savedCandidates = List.unmodifiable(_vpnService.protocolCandidates);
        _savedRelays = List.unmodifiable(_vpnService.relayCandidates);
        _savedSmart = _vpnService.isSmartSession;
        _savedSmartReason = _vpnService.smartReason;
      }
      _restoreKillSwitchOnResume = _killSwitchEnabled();
      if (_restoreKillSwitchOnResume) {
        await _setKillSwitchEnabled(false);
      }
      await _vpnService.disconnect();
      if (_disposed) return;
      _isPausedForLogin = true;
      _requiresExplicitConsent = false;
      _pausedAt = DateTime.now();
      _onPortalMonitorStateChanged?.call(true);
      _startRecheckTimer();
    } catch (_) {
      // Если пауза не удалась — пользователь может отключить VPN вручную.
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Запускает возврат VPN и восстановление Kill Switch после входа в Wi-Fi.
  Future<void> resumeVpnNow() async {
    if (_busy || _disposed) return;
    _busy = true;
    _stopRecheckTimer();
    try {
      final shouldRestoreKs = _restoreKillSwitchOnResume;
      final node = _savedNode;
      final candidates = _savedCandidates;
      final relays = _savedRelays;
      final smart = _savedSmart;
      final reason = _savedSmartReason;

      _clearSavedSession();
      _isPausedForLogin = false;
      _isPortalDetected = false;
      _requiresExplicitConsent = false;
      _onPortalMonitorStateChanged?.call(false);

      if (shouldRestoreKs) {
        await _setKillSwitchEnabled(true);
      }
      if (_disposed) return;
      if (node != null &&
          _vpnService.currentState == ConnectionState.disconnected) {
        await _vpnService.connect(
          node,
          fallbackNodes: candidates,
          relayCandidates: relays,
          isSmart: smart,
          smartReason: reason,
        );
      }
    } catch (_) {
      // Пользователь сможет переподключиться вручную с главного экрана.
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Вызывается, когда проверка сети показала исчезновение Captive Portal.
  Future<void> onCaptiveCleared() async {
    if (_disposed) return;
    if (_isPausedForLogin) {
      await resumeVpnNow();
      return;
    }
    if (_isPortalDetected) {
      _isPortalDetected = false;
      _portalSsid = null;
      _requiresExplicitConsent = false;
      _systemLockdownBlocksLogin = false;
      if (_vpnService.currentState == ConnectionState.connected) {
        unawaited(_vpnService.applySplitRules());
      }
      notifyListeners();
    }
  }

  /// Скрывает баннер без авто-переподключения, восстанавливая временный Kill Switch.
  void dismiss() {
    if (_disposed) return;
    _stopRecheckTimer();
    _onPortalMonitorStateChanged?.call(false);
    final shouldRestoreKs = _restoreKillSwitchOnResume;
    _isPortalDetected = false;
    _isPausedForLogin = false;
    _requiresExplicitConsent = false;
    _clearSavedSession();
    if (shouldRestoreKs) {
      unawaited(_setKillSwitchEnabled(true));
    }
    if (!_disposed) notifyListeners();
  }

  void _startRecheckTimer() {
    if (_disposed) return;
    _stopRecheckTimer();
    _recheckTimer = Timer.periodic(_recheckInterval, (_) {
      unawaited(_pollPortalStatus());
    });
  }

  Future<void> _pollPortalStatus() async {
    if (_disposed || !_isPausedForLogin) {
      _stopRecheckTimer();
      return;
    }
    final startedAt = _pausedAt;
    if (startedAt != null &&
        DateTime.now().difference(startedAt) > _maxPauseDuration) {
      _stopRecheckTimer();
      return;
    }
    final snapshot =
        await _probeService.probeCurrentNetwork(checkCaptive: true);
    if (_disposed || !_isPausedForLogin) return;
    if (snapshot.kind != NetworkKind.none && !snapshot.isCaptivePortal) {
      await resumeVpnNow();
    }
  }

  void _stopRecheckTimer() {
    _recheckTimer?.cancel();
    _recheckTimer = null;
  }

  void _clearSavedSession() {
    _savedNode = null;
    _savedCandidates = const <ServerNode>[];
    _savedRelays = const <ServerNode>[];
    _savedSmart = false;
    _savedSmartReason = null;
    _restoreKillSwitchOnResume = false;
    _systemLockdownBlocksLogin = false;
    _pausedAt = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _stopRecheckTimer();
    super.dispose();
  }
}
