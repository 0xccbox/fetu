/// Контроллер раздающего устройства (pull-режим: ПК/телефон → сканирующий телефон).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/share_models.dart';
import '../services/lan_share_discovery.dart';
import '../services/lan_share_session.dart';
import '../services/tv_share_transport.dart';

/// Этап экрана раздачи выбранных провайдеров по QR / автопоиску.
enum PullShareStage {
  /// Запуск порта и маяка.
  starting,

  /// Показ QR-кода раздачи, ожидание сканирования или подключения рядом.
  waiting,

  /// Подключилось устройство из автопоиска — ждём подтверждения 4-значного кода.
  verifySas,

  /// Выбранные подписки отправляются, ждём живые статусы.
  sending,

  /// Все статусы получены.
  done,

  /// Соединение оборвалось до подтверждения всех элементов.
  interrupted,

  /// Ошибка запуска локального порта.
  error,
}

/// Держит зашифрованную сессию `m=pull`, отдаёт выбранные провайдеры и показывает статус.
class SharePullHostController extends ChangeNotifier {
  /// Создаёт контроллер раздачи.
  SharePullHostController({
    required this.deviceName,
    required this.deviceKind,
    required this.selectedItems,
    this.starter,
    this.enableDiscovery = true,
  });

  /// Короткое имя раздающего устройства.
  final String deviceName;

  /// Тип раздающего устройства.
  final ShareDeviceKind deviceKind;

  /// Выбранные провайдеры, которые заберёт подключившееся устройство.
  final List<ShareItemPayload> selectedItems;

  /// Переопределение запуска сервера (для тестов).
  final Future<TvShareReceiver> Function()? starter;

  /// Объявлять ли сессию через автопоиск рядом.
  final bool enableDiscovery;

  TvShareReceiver? _receiver;
  LanShareDiscovery? _discovery;
  StreamSubscription<IncomingShareEvent>? _incomingSub;
  StreamSubscription<ShareSessionMessage>? _sessionSub;
  EncryptedShareSession? _session;
  Future<bool>? _remoteSasFuture;

  PullShareStage _stage = PullShareStage.starting;
  String? _qrPayload;
  String? _sasCode;
  String? _pendingRemoteIp;
  bool _waitingSasApproval = false;
  String _peerName = '';
  ShareDeviceKind _peerKind = ShareDeviceKind.phone;
  TvShareErrorKind? _errorKind;
  final Map<String, ShareItemStatus> _statuses = <String, ShareItemStatus>{};
  final Map<String, String?> _errorCodes = <String, String?>{};
  bool _disposed = false;

  /// Текущий этап.
  PullShareStage get stage => _stage;

  /// QR-строка раздачи (`fetu://tv?...&m=pull`).
  String? get qrPayload => _qrPayload;

  /// 4-значный код проверки при подключении из автопоиска рядом.
  String? get sasCode => _sasCode;

  /// Пользователь уже нажал «Разрешить» и ждёт ответа получателя.
  bool get waitingSasApproval => _waitingSasApproval;

  /// Имя получателя.
  String get peerName => _peerName;

  /// Тип получателя.
  ShareDeviceKind get peerKind => _peerKind;

  /// Ошибка запуска.
  TvShareErrorKind? get errorKind => _errorKind;

  /// Статус элемента по его `id`.
  ShareItemStatus statusOf(String id) =>
      _statuses[id] ?? ShareItemStatus.pending;

  /// Короткий код ошибки элемента (например, `cancelled` или `network`).
  String? errorCodeOf(String id) => _errorCodes[id];

  /// Запускает локальный сервер `m=pull` и UDP-маяк.
  Future<void> start() async {
    _stage = PullShareStage.starting;
    _errorKind = null;
    _notify();
    try {
      final receiver = await (starter != null
          ? starter!()
          : TvShareReceiver.start(
              mode: ShareQrMode.pull,
              deviceName: deviceName,
              deviceKind: deviceKind,
            ));
      if (_disposed) {
        await receiver.close();
        return;
      }
      _receiver = receiver;
      _qrPayload = receiver.qrPayload;
      _stage = PullShareStage.waiting;
      _incomingSub = receiver.incomingSessions.listen(_onIncoming);
      _notify();

      if (enableDiscovery) {
        final discovery = LanShareDiscovery();
        _discovery = discovery;
        await _startAdvertising();
      }
    } on TvShareException catch (e) {
      if (_disposed) return;
      _errorKind = e.kind;
      _stage = PullShareStage.error;
      _notify();
    } catch (_) {
      if (_disposed) return;
      _errorKind = TvShareErrorKind.noLocalNetwork;
      _stage = PullShareStage.error;
      _notify();
    }
  }

  Future<void> _startAdvertising() async {
    final receiver = _receiver;
    final discovery = _discovery;
    if (receiver == null || discovery == null || _disposed) return;
    await discovery.startAdvertising(
      name: deviceName,
      kind: deviceKind,
      role: ShareDeviceRole.send,
      tcpPort: receiver.endpoint.port,
      localIps: receiver.endpoint.candidateHosts,
    );
  }

  /// Повторно запускает раздачу после ошибки или обрыва связи.
  Future<void> retry() async {
    if (_receiver != null) {
      _statuses.clear();
      _errorCodes.clear();
      _resetToWaiting();
      return;
    }
    await start();
  }

  void _onIncoming(IncomingShareEvent event) {
    if (_disposed) return;
    if (_session != null && !_session!.isClosed) {
      final extra = switch (event) {
        IncomingQrSession(:final session) => session,
        IncomingSasSession(:final session) => session,
      };
      unawaited(extra.close());
      return;
    }
    switch (event) {
      case IncomingQrSession(:final session):
        _receiver?.setV2SessionActive(true);
        _discovery?.stopAdvertising();
        unawaited(_sendBatch(session));
      case IncomingSasSession(
          :final session,
          :final sasCode,
          :final peerName,
          :final peerKind,
          :final remoteConfirmed,
          :final remoteIp,
        ):
        _session = session;
        _remoteSasFuture = remoteConfirmed;
        _sasCode = sasCode;
        _pendingRemoteIp = remoteIp;
        _waitingSasApproval = false;
        _peerName = peerName;
        _peerKind = peerKind;
        _stage = PullShareStage.verifySas;
        _receiver?.setV2SessionActive(true);
        _discovery?.stopAdvertising();
        _notify();
        unawaited(
          remoteConfirmed.then((ok) {
            if (_disposed || !identical(_session, session)) return;
            if (!ok) {
              _receiver?.recordSasFailure(remoteIp: remoteIp);
              _resetToWaiting();
            }
          }),
        );
    }
  }

  /// Подтверждает 4-значный код и передаёт пакет строго после ответа получателя.
  Future<void> approveSas() async {
    final session = _session;
    final remoteConfirmed = _remoteSasFuture;
    final remoteIp = _pendingRemoteIp;
    if (session == null ||
        remoteConfirmed == null ||
        _stage != PullShareStage.verifySas ||
        _waitingSasApproval) {
      return;
    }
    _waitingSasApproval = true;
    _notify();
    try {
      await session.sendSasDecision(accepted: true);
      final ok = await remoteConfirmed;
      if (_disposed || !identical(_session, session)) return;
      if (!ok) {
        _receiver?.recordSasFailure(remoteIp: remoteIp);
        _resetToWaiting();
        return;
      }
      await _sendBatch(session);
    } catch (_) {
      if (!_disposed && identical(_session, session)) {
        _receiver?.recordSasFailure(remoteIp: remoteIp);
        _resetToWaiting();
      }
    }
  }

  /// Отклоняет подключение.
  Future<void> rejectSas() async {
    final session = _session;
    _receiver?.recordSasFailure(remoteIp: _pendingRemoteIp);
    if (session != null) {
      try {
        await session.sendSasDecision(accepted: false);
      } catch (_) {}
    }
    _resetToWaiting();
  }

  Future<void> _sendBatch(EncryptedShareSession session) async {
    _session = session;
    _remoteSasFuture = null;
    _sasCode = null;
    _pendingRemoteIp = null;
    _waitingSasApproval = false;
    _stage = PullShareStage.sending;
    for (final item in selectedItems) {
      _statuses[item.id] = ShareItemStatus.pending;
      _errorCodes.remove(item.id);
    }
    _notify();
    await _sessionSub?.cancel();
    _sessionSub = session.messages.listen(
      (message) {
        if (_disposed) return;
        switch (message) {
          case ShareHelloMessage(:final peer):
            if (peer.name.isNotEmpty) _peerName = peer.name;
            _peerKind = peer.kind;
            _notify();
          case ShareProgressMessage(:final items):
            for (final item in items) {
              _statuses[item.id] = item.status;
              _errorCodes[item.id] = item.errorCode;
            }
            if (_allFinished()) _stage = PullShareStage.done;
            _notify();
          case ShareBatchMessage():
          case ShareCloseMessage():
            break;
        }
      },
      onDone: () {
        if (!_disposed && identical(_session, session)) {
          _session = null;
          _receiver?.setV2SessionActive(false);
          if (_stage != PullShareStage.done) {
            _stage = _allFinished()
                ? PullShareStage.done
                : PullShareStage.interrupted;
          }
          _notify();
        }
      },
    );
    try {
      await session.send(
        ShareHelloMessage(
          SharePeerHello(
            name: deviceName,
            kind: deviceKind,
            role: ShareDeviceRole.send,
          ),
        ),
      );
      await session.send(ShareBatchMessage(selectedItems));
    } catch (_) {
      if (!_disposed && identical(_session, session)) {
        _stage = PullShareStage.interrupted;
        _receiver?.setV2SessionActive(false);
        _notify();
      }
    }
  }

  bool _allFinished() => selectedItems.every((e) {
        final s = statusOf(e.id);
        return s == ShareItemStatus.added ||
            s == ShareItemStatus.updated ||
            s == ShareItemStatus.limitReached ||
            s == ShareItemStatus.failed;
      });

  void _resetToWaiting() {
    final old = _session;
    final oldSub = _sessionSub;
    _session = null;
    _sessionSub = null;
    _remoteSasFuture = null;
    _sasCode = null;
    _pendingRemoteIp = null;
    _peerName = '';
    _peerKind = ShareDeviceKind.phone;
    _waitingSasApproval = false;
    _stage = PullShareStage.waiting;
    _receiver?.setV2SessionActive(false);
    unawaited(oldSub?.cancel());
    unawaited(old?.close());
    unawaited(_startAdvertising());
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_incomingSub?.cancel());
    unawaited(_sessionSub?.cancel());
    unawaited(_session?.close());
    unawaited(_discovery?.dispose());
    unawaited(_receiver?.close());
    super.dispose();
  }
}
