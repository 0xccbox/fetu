/// Контроллер отправки выбранных провайдеров по живой сессии `FTV2` / v1.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/share_models.dart';
import '../services/device_key_issuer.dart';
import '../services/lan_share_diagnostics.dart';
import '../services/lan_share_session.dart';
import '../services/tv_share_protocol.dart';
import '../services/tv_share_transport.dart';
import 'tv_send_batch_preparer.dart';

export 'tv_send_batch_preparer.dart' show TvSendError;

/// Функция отправки одиночного URL (переопределяется в тестах и для v1).
typedef TvUrlSenderFn = Future<void> Function({
  required TvShareEndpoint endpoint,
  required String subscriptionUrl,
});

/// Управляет подключением (`QR v2` / `nearby SAS` / `legacy v1`), выбором
/// провайдеров, выдачей отдельных ключей и живыми статусами доставки.
class TvSendSessionController extends ChangeNotifier {
  /// Создаёт контроллер отправки.
  TvSendSessionController({
    required this.options,
    required this.localName,
    required this.localKind,
    this.endpoint,
    this.nearbyDevice,
    Set<String>? initialSelectedIds,
    this.sender,
    this.sessionConnector,
    DeviceKeyIssuer? issuer,
  })  : _issuer = issuer ?? DeviceKeyIssuer(),
        _selectedIds = pickInitialShareProviderIds(options, initialSelectedIds),
        _customMode = options.isEmpty;

  final List<ShareableProvider> options;
  final String localName;
  final ShareDeviceKind localKind;
  final TvShareEndpoint? endpoint;
  final NearbyShareDevice? nearbyDevice;
  final TvUrlSenderFn? sender;
  final Future<EncryptedShareSession> Function()? sessionConnector;

  final DeviceKeyIssuer _issuer;
  final Set<String> _selectedIds;
  final Map<String, String> _idempotencyKeys = {};
  final Map<String, IssuedShareKeyEntry> _issuedCache = {};
  final Map<String, ShareItemStatus> _statuses = {};
  final Map<String, String?> _errorCodes = {};

  EncryptedShareSession? _session;
  StreamSubscription<ShareSessionMessage>? _sub;
  Future<void>? _connectFuture;
  Future<bool>? _remoteSasFuture;
  SharePeerHello? _remoteHello;
  String? _sasCode;
  bool _waitingSasApproval = false;
  bool _publicHostConfirmed = false;
  bool _customMode;
  bool _sending = false;
  bool _issueNew = true;
  bool _sessionConnected = false;
  bool _didSendBatch = false;
  bool _disposed = false;
  List<ReplaceableDevice> _replaceable = const [];
  String? _replaceProviderId;
  int? _replaceId;
  TvSendError? _error;
  ShareNetworkDiagnosis _diagnosis = ShareNetworkDiagnosis.unknown;

  Set<String> get selectedIds => Set.unmodifiable(_selectedIds);
  bool get customMode => _customMode;
  bool get sending => _sending;
  bool get issueNew => _issueNew;
  bool get sessionConnected => _sessionConnected;
  bool get didSendBatch => _didSendBatch;
  SharePeerHello? get remoteHello => _remoteHello;
  String? get sasCode => _sasCode;
  bool get waitingSasApproval => _waitingSasApproval;
  List<ReplaceableDevice> get replaceable => _replaceable;
  int? get replaceId => _replaceId;
  TvSendError? get error => _error;
  ShareNetworkDiagnosis get diagnosis => _diagnosis;

  /// Нужно ли явное подтверждение пользователя из-за не-RFC1918 адреса.
  bool get needsPublicHostConfirm =>
      sender == null &&
      sessionConnector == null &&
      endpoint != null &&
      !endpoint!.isPrivateNetwork &&
      !_publicHostConfirmed;

  ShareItemStatus? statusOf(String id) => _statuses[id];
  String? errorCodeOf(String id) => _errorCodes[id];

  /// Есть ли этот провайдер уже на принимающем устройстве (по сессионному HMAC).
  bool willUpdate(ShareableProvider provider) =>
      _remoteHello?.hasUrl(provider.url, fpKey: _session?.fingerprintKey) ??
      false;

  bool get hasSelectedOwnKey =>
      !_customMode &&
      options.any((p) => _selectedIds.contains(p.id) && p.supportsDeviceKey);

  /// Подтверждает подключение к адресу вне домашней сети и запускает сессию.
  Future<void> confirmPublicHost() async {
    _publicHostConfirmed = true;
    _notify();
    await connectIfLive();
  }

  /// Запускает фоновое подключение к живому каналу.
  Future<void> connectIfLive() async {
    if (sender != null || needsPublicHostConfirm) return;
    if (sessionConnector != null) {
      await (_connectFuture = _connectQrLive());
    } else if (nearbyDevice != null) {
      await (_connectFuture = _startNearbySas());
    } else if (endpoint != null && endpoint!.version >= 2) {
      await (_connectFuture = _connectQrLive());
    }
  }

  Future<void> _connectQrLive() async {
    try {
      final session = sessionConnector != null
          ? await sessionConnector!()
          : await EncryptedShareSession.connectWithQr(
              endpoint!,
              clientHello: SharePeerHello(
                name: localName,
                kind: localKind,
                role: ShareDeviceRole.send,
              ),
            );
      if (_disposed) {
        await session.close();
        return;
      }
      await _bindSession(session, sendHello: false);
    } catch (_) {
      // Ошибка сети покажется при нажатии «Отправить» (без отката v2→v1).
    }
  }

  Future<void> _startNearbySas() async {
    EncryptedShareSession? opened;
    try {
      final result = await EncryptedShareSession.connectWithSas(
        device: nearbyDevice!,
        localName: localName,
        localKind: localKind,
      );
      opened = result.session;
      if (_disposed) {
        await opened.close();
        return;
      }
      _session = opened;
      _remoteSasFuture = result.remoteConfirmed;
      _sasCode = result.sasCode;
      _waitingSasApproval = false;
      _notify();
      unawaited(
        result.remoteConfirmed.then((ok) {
          if (_disposed || !identical(_session, opened)) return;
          if (!ok) {
            _resetSasError(
              opened!.isClosed
                  ? TvSendError.sasTimeout
                  : TvSendError.sasDeclined,
            );
          }
        }),
      );
    } catch (_) {
      await opened?.close();
      _diagnosis = await LanShareDiagnostics.diagnose();
      _error = TvSendError.network;
      _notify();
    }
  }

  void _resetSasError(TvSendError err) {
    final old = _session;
    _session = null;
    _remoteSasFuture = null;
    _sasCode = null;
    _waitingSasApproval = false;
    _error = err;
    unawaited(old?.close());
    _notify();
  }

  /// Подтверждает совпадение 4-значного кода (ждёт взаимного подтверждения).
  Future<void> confirmSas() async {
    final session = _session;
    final remoteConfirmed = _remoteSasFuture;
    if (session == null || remoteConfirmed == null || _waitingSasApproval) {
      return;
    }
    _waitingSasApproval = true;
    _error = null;
    _notify();
    try {
      await session.sendSasDecision(accepted: true);
      final ok = await remoteConfirmed;
      if (_disposed || !identical(_session, session)) return;
      if (!ok) {
        _resetSasError(
          session.isClosed ? TvSendError.sasTimeout : TvSendError.sasDeclined,
        );
        return;
      }
      await _bindSession(session);
    } catch (_) {
      if (!_disposed && identical(_session, session)) {
        _resetSasError(TvSendError.sasTimeout);
      }
    }
  }

  /// Отклоняет подключение.
  Future<void> cancelSas() async {
    final session = _session;
    _remoteSasFuture = null;
    _sasCode = null;
    _waitingSasApproval = false;
    if (session != null) {
      try {
        await session.sendSasDecision(accepted: false);
      } catch (_) {}
      await session.close();
    }
    _session = null;
    _notify();
  }

  Future<void> _bindSession(
    EncryptedShareSession session, {
    bool sendHello = true,
  }) async {
    _session = session;
    _remoteSasFuture = null;
    await _sub?.cancel();
    _sub = session.messages.listen(
      (msg) {
        if (_disposed) return;
        switch (msg) {
          case ShareHelloMessage(:final peer):
            _remoteHello = peer;
            _notify();
          case ShareProgressMessage(:final items):
            for (final item in items) {
              _statuses[item.id] = item.status;
              _errorCodes[item.id] = item.errorCode;
            }
            _notify();
          case ShareBatchMessage():
          case ShareCloseMessage():
            break;
        }
      },
      onDone: () {
        if (!_disposed && identical(_session, session)) {
          _sessionConnected = false;
          _notify();
        }
      },
    );
    if (sendHello) {
      await session.send(
        ShareHelloMessage(
          SharePeerHello(
            name: localName,
            kind: localKind,
            role: ShareDeviceRole.send,
          ),
        ),
      );
    }
    _sasCode = null;
    _waitingSasApproval = false;
    _sessionConnected = true;
    _notify();
  }

  void _clearReplaceState() {
    _replaceable = const [];
    _replaceId = null;
    _replaceProviderId = null;
  }

  void toggleProvider(String id, bool checked) {
    _customMode = false;
    _error = null;
    _clearReplaceState();
    checked ? _selectedIds.add(id) : _selectedIds.remove(id);
    _notify();
  }

  void toggleSelectAll() {
    _customMode = false;
    _error = null;
    _clearReplaceState();
    if (_selectedIds.length == options.length) {
      _selectedIds.clear();
    } else {
      _selectedIds
        ..clear()
        ..addAll(options.map((p) => p.id));
    }
    _notify();
  }

  void setCustomMode(bool enabled) {
    _customMode = enabled;
    _error = null;
    _clearReplaceState();
    _notify();
  }

  void setIssueNew(bool enabled) {
    _issueNew = enabled;
    _clearReplaceState();
    _error = null;
    _notify();
  }

  void setReplaceId(int? id) {
    _replaceId = id;
    _error = null;
    _notify();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    _notify();
  }

  List<ShareItemPayload>? selectedForBundle(String customUrlRaw) {
    final result = selectProvidersForBundle(
      customMode: _customMode,
      customUrlRaw: customUrlRaw,
      options: options,
      selectedIds: _selectedIds,
    );
    if (result is TvBatchReady) return result.items;
    _error = (result as TvBatchFailed).error;
    _notify();
    return null;
  }

  /// Отправляет выбранные провайдеры. Возвращает `true`, если лист нужно закрыть (v1).
  Future<bool> send({
    required String customUrlRaw,
    required String deviceName,
  }) async {
    if (_sending || needsPublicHostConfirm) return false;
    _sending = true;
    _error = null;
    _notify();

    final prep = await prepareTvShareBatch(
      customMode: _customMode,
      customUrlRaw: customUrlRaw,
      options: options,
      selectedIds: _selectedIds,
      issueNew: _issueNew,
      deviceName: deviceName.trim(),
      issuer: _issuer,
      idempotencyKeys: _idempotencyKeys,
      issuedCache: _issuedCache,
      replaceProviderId: _replaceProviderId,
      replaceable: _replaceable,
      replaceId: _replaceId,
    );
    if (_disposed) return false;
    if (prep is TvBatchFailed) {
      _error = prep.error;
      if (prep.error == TvSendError.noFreeSlot) {
        _replaceProviderId = prep.replaceProviderId;
        _replaceable = prep.replaceable;
        _replaceId = null;
      }
      _sending = false;
      _notify();
      return false;
    }
    final items = (prep as TvBatchReady).items;
    final inFlight = _connectFuture;
    if (inFlight != null) {
      await inFlight;
      if (_disposed) return false;
    }
    if (_session != null && !_session!.isClosed && _sessionConnected) {
      return _sendOverLiveSession(items);
    }
    final target = endpoint;
    if (target == null) return _failNetwork();
    // Без тихого отката v2→v1: при разрыве переподключаемся только по FTV2.
    if (sender == null && target.version >= 2) {
      await _connectQrLive();
      if (_disposed) return false;
      if (_session != null && !_session!.isClosed && _sessionConnected) {
        return _sendOverLiveSession(items);
      }
      return _failNetwork();
    }
    try {
      await (sender ?? TvShareSender.sendUrl)(
        endpoint: target,
        subscriptionUrl: items.first.url,
      );
      _sending = false;
      _notify();
      return true;
    } on TvShareException catch (e) {
      if (e.kind == TvShareErrorKind.rejected) {
        _sending = false;
        _error = TvSendError.rejected;
        _notify();
        return false;
      }
      return _failNetwork();
    } catch (_) {
      return _failNetwork();
    }
  }

  Future<bool> _sendOverLiveSession(List<ShareItemPayload> items) async {
    try {
      for (final item in items) {
        _statuses[item.id] = ShareItemStatus.pending;
        _errorCodes.remove(item.id);
      }
      _notify();
      await _session!.send(ShareBatchMessage(items));
      _sending = false;
      _didSendBatch = true;
      _notify();
      return false;
    } catch (_) {
      _sessionConnected = false;
      return _failNetwork();
    }
  }

  Future<bool> _failNetwork() async {
    _diagnosis = await LanShareDiagnostics.diagnose();
    _sending = false;
    _error = TvSendError.network;
    _notify();
    return false;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_sub?.cancel());
    unawaited(_session?.close());
    super.dispose();
  }
}
