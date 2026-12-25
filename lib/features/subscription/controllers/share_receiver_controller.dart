/// Контроллер принимающей живой сессии (QR-код + автопоиск рядом + legacy v1).
library;

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/subscription_constants.dart';
import '../controllers/providers_controller.dart';
import '../models/share_models.dart';
import '../services/lan_share_discovery.dart';
import '../services/lan_share_session.dart';
import '../services/tv_share_transport.dart';
import '../services/vpn_subscription_url.dart';
import 'share_batch_importer.dart';

/// Этап экрана приёма подписок на телевизоре/ПК/телефоне.
enum ReceiveStage {
  /// Запуск локального порта и маяка.
  starting,

  /// Ожидание подключения по QR-коду или через автопоиск рядом.
  waiting,

  /// Пришло подключение из автопоиска — нужно сверить 4-значный код.
  verifySas,

  /// Живая сессия открыта — можно принимать пакеты подряд.
  connected,

  /// Ошибка запуска (например, нет локальной сети).
  error,
}

/// Callback явного подтверждения каждого входящего пакета (показывает домены).
typedef ReceiveDisclosureGuard = Future<bool> Function(
  List<ShareItemPayload> items,
  String sourceLabel,
);

/// Управляет приёмником `TvShareReceiver`, автопоиском и живым статусом.
class ShareReceiverController extends ChangeNotifier {
  /// Создаёт контроллер приёмника.
  ShareReceiverController({
    required this.deviceName,
    required this.deviceKind,
    this.providers,
    this.starter,
    this.onConfirmDisclosure,
    this.enableDiscovery = true,
  });

  /// Короткое локализованное имя этого устройства («Телевизор», «Компьютер»).
  final String deviceName;

  /// Тип устройства.
  final ShareDeviceKind deviceKind;

  /// Контроллер провайдеров для прямого добавления пакетов v2.
  final ProvidersController? providers;

  /// Переопределение запуска приёмника (для тестов).
  final Future<TvShareReceiver> Function()? starter;

  /// Подтверждение источника перед загрузкой каждого входящего пакета.
  final ReceiveDisclosureGuard? onConfirmDisclosure;

  /// Включать ли UDP-маяк автопоиска рядом.
  final bool enableDiscovery;

  TvShareReceiver? _receiver;
  LanShareDiscovery? _discovery;
  StreamSubscription<IncomingShareEvent>? _incomingSub;
  StreamSubscription<ShareSessionMessage>? _sessionSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  EncryptedShareSession? _session;
  Future<bool>? _remoteSasFuture;
  Future<void> _batchTail = Future<void>.value();

  ReceiveStage _stage = ReceiveStage.starting;
  String? _qrPayload;
  TvShareErrorKind? _errorKind;
  String? _sasCode;
  String? _pendingRemoteIp;
  bool _waitingSasApproval = false;
  String _peerName = '';
  ShareDeviceKind _peerKind = ShareDeviceKind.phone;
  String? _legacyReceivedUrl;
  bool _disposed = false;
  bool _receivingBatch = false;
  final List<ShareItemProgress> _items = <ShareItemProgress>[];

  /// Текущий этап экрана приёма.
  ReceiveStage get stage => _stage;

  /// Данные для отображения QR-кода.
  String? get qrPayload => _qrPayload;

  /// Ошибка запуска, если [stage] == [ReceiveStage.error].
  TvShareErrorKind? get errorKind => _errorKind;

  /// 4-значный код проверки при подключении из автопоиска.
  String? get sasCode => _sasCode;

  /// Пользователь уже нажал «Разрешить» и ждёт ответа второго экрана.
  bool get waitingSasApproval => _waitingSasApproval;

  /// Имя подключившегося устройства.
  String get peerName => _peerName;

  /// Тип подключившегося устройства.
  ShareDeviceKind get peerKind => _peerKind;

  /// Одиночная ссылка от старого клиента v1 (UI закроет диалог и вернёт её).
  String? get legacyReceivedUrl => _legacyReceivedUrl;

  /// Живой список принятых в этой сессии провайдеров.
  List<ShareItemProgress> get items => List.unmodifiable(_items);

  /// Идёт ли прямо сейчас загрузка пакета.
  bool get isReceivingBatch => _receivingBatch;

  /// Есть ли хотя бы один успешно принятый или обновлённый провайдер.
  bool get hasImportedAny => _items.any(
        (item) =>
            item.status == ShareItemStatus.added ||
            item.status == ShareItemStatus.updated,
      );

  /// Запускает локальный сокет, подписку на v1/v2 и UDP-маяк автопоиска.
  Future<void> start() async {
    _stage = ReceiveStage.starting;
    _errorKind = null;
    _notify();
    try {
      final receiver = await (starter != null
          ? starter!()
          : TvShareReceiver.start(
              deviceName: deviceName,
              deviceKind: deviceKind,
            ));
      if (_disposed) {
        await receiver.close();
        return;
      }
      _receiver = receiver;
      _qrPayload = receiver.qrPayload;
      _stage = ReceiveStage.waiting;
      _notify();

      _incomingSub = receiver.incomingSessions.listen(_onIncomingSession);
      unawaited(
        receiver.waitForUrl().then((url) {
          if (_disposed) return;
          _legacyReceivedUrl = url;
          _notify();
        }).catchError((_) {}),
      );

      if (enableDiscovery) {
        final discovery = LanShareDiscovery();
        _discovery = discovery;
        await _startAdvertising();
        _connectivitySub = Connectivity().onConnectivityChanged.listen((_) {
          if (_disposed || _stage != ReceiveStage.waiting) return;
          unawaited(_refreshDiscoveryIps());
        });
      }
    } on TvShareException catch (e) {
      if (_disposed) return;
      _errorKind = e.kind;
      _stage = ReceiveStage.error;
      _notify();
    } catch (_) {
      if (_disposed) return;
      _errorKind = TvShareErrorKind.noLocalNetwork;
      _stage = ReceiveStage.error;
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
      role: ShareDeviceRole.receive,
      tcpPort: receiver.endpoint.port,
      localIps: receiver.endpoint.candidateHosts,
    );
  }

  Future<void> _refreshDiscoveryIps() async {
    try {
      final ips = await TvShareReceiver.findLanIpv4Candidates();
      if (!_disposed && ips.isNotEmpty) {
        _discovery?.updateLocalIps(ips);
      }
    } catch (_) {}
  }

  /// Повторяет запуск приёмника после ошибки сети.
  Future<void> retry() async {
    await _incomingSub?.cancel();
    _incomingSub = null;
    await _receiver?.close();
    _receiver = null;
    await start();
  }

  /// Возвращает экран приёма в режим ожидания для получения ещё одного пакета.
  void receiveMore() {
    _resetToWaiting();
  }

  void _onIncomingSession(IncomingShareEvent event) {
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
        unawaited(_activateSession(session));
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
        _stage = ReceiveStage.verifySas;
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

  /// Пользователь подтвердил на экране, что 4-значный код совпадает.
  Future<void> approveSas() async {
    final session = _session;
    final remoteConfirmed = _remoteSasFuture;
    final remoteIp = _pendingRemoteIp;
    if (session == null ||
        remoteConfirmed == null ||
        _stage != ReceiveStage.verifySas ||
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
      await _activateSession(session);
    } catch (_) {
      if (!_disposed && identical(_session, session)) {
        _receiver?.recordSasFailure(remoteIp: remoteIp);
        _resetToWaiting();
      }
    }
  }

  /// Пользователь отклонил подключение с несовпадающим кодом.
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

  Future<void> _activateSession(EncryptedShareSession session) async {
    _session = session;
    _remoteSasFuture = null;
    _sasCode = null;
    _pendingRemoteIp = null;
    _waitingSasApproval = false;
    _stage = ReceiveStage.connected;
    _receiver?.setV2SessionActive(true);
    _discovery?.stopAdvertising();
    _notify();
    await _sessionSub?.cancel();
    _sessionSub = session.messages.listen(
      _onSessionMessage,
      onDone: () {
        if (!_disposed && identical(_session, session)) {
          _session = null;
          _receiver?.setV2SessionActive(false);
          if (_items.isEmpty) {
            _stage = ReceiveStage.waiting;
            unawaited(_startAdvertising());
          }
          _notify();
        }
      },
    );
    try {
      await _sendHello(session);
    } catch (_) {}
  }

  Future<void> _sendHello(EncryptedShareSession session) async {
    final p = providers;
    final used = p == null ? 0 : (p.primaryOccupied ? 1 : 0) + p.extras.length;
    final fps = p == null
        ? const <String>[]
        : <String>[
            for (final c in p.all)
              if ((c.subscriptionUrl ?? '').trim().isNotEmpty)
                sessionUrlFingerprint(
                  VpnSubscriptionUrl.sanitizeUrl(c.subscriptionUrl!),
                  session.fingerprintKey,
                ),
          ];
    if (session.isClosed) return;
    await session.send(
      ShareHelloMessage(
        SharePeerHello(
          name: deviceName,
          kind: deviceKind,
          role: ShareDeviceRole.receive,
          usedSlots: used,
          maxSlots: SubscriptionConstants.maxExtraProviders + 1,
          existingFingerprints: fps,
        ),
      ),
    );
  }

  void _onSessionMessage(ShareSessionMessage message) {
    if (_disposed) return;
    switch (message) {
      case ShareHelloMessage(:final peer):
        if (peer.name.isNotEmpty) _peerName = peer.name;
        _peerKind = peer.kind;
        _notify();
      case ShareBatchMessage(:final items):
        _batchTail =
            _batchTail.then((_) => _processBatch(items)).catchError((_) {});
      case ShareProgressMessage():
      case ShareCloseMessage():
        break;
    }
  }

  Future<void> _processBatch(List<ShareItemPayload> incoming) async {
    final session = _session;
    final p = providers;
    if (_disposed || session == null || p == null) return;
    final uniqueIncoming = deduplicateIncomingBatch(incoming);
    if (uniqueIncoming.isEmpty) return;

    _receivingBatch = true;
    try {
      await runIncomingSubscriptionBatch(
        items: uniqueIncoming,
        providers: p,
        confirmBatch: (batch) => onConfirmDisclosure != null
            ? onConfirmDisclosure!(batch, _peerName)
            : Future.value(true),
        isCancelled: () => _disposed,
        onProgress: (batch) async {
          for (final item in batch) {
            _upsertItem(item);
          }
          _notify();
          await _pushProgress(session, batch);
        },
      );
      await _sendHello(session);
    } catch (_) {
      // Ошибка отдельного пакета не должна вечно блокировать экран приёма.
    } finally {
      _receivingBatch = false;
      _notify();
    }
  }

  void _upsertItem(ShareItemProgress item) {
    final index = _items.indexWhere((e) => e.id == item.id);
    if (index >= 0) {
      _items[index] = item;
    } else {
      _items.add(item);
    }
  }

  Future<void> _pushProgress(
    EncryptedShareSession session,
    List<ShareItemProgress> batch,
  ) async {
    if (session.isClosed) return;
    try {
      await session.send(ShareProgressMessage(batch));
    } catch (_) {}
  }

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
    _stage = ReceiveStage.waiting;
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
    unawaited(_connectivitySub?.cancel());
    unawaited(_incomingSub?.cancel());
    unawaited(_sessionSub?.cancel());
    unawaited(_session?.close());
    unawaited(_discovery?.dispose());
    unawaited(_receiver?.close());
    super.dispose();
  }
}
